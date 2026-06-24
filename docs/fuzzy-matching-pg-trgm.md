# Fuzzy matching com pg_trgm

## O problema

Usuário digita "haltere" ou "halter" ou "anilha" — tudo deveria virar `dumbbell` no catálogo. Hard-codar todos os sinônimos no app vira impossível de manter.

## Solução com `pg_trgm`

PostgreSQL nativo. Sem precisar de Elasticsearch, sem precisar de embeddings vetoriais. Latência sub-10ms até 100k linhas.

### Setup

```sql
CREATE EXTENSION IF NOT EXISTS pg_trgm;

CREATE INDEX idx_equipment_synonyms_popular_trgm
    ON equipment_synonyms USING GIN (popular gin_trgm_ops);
```

### Query de lookup

```sql
SELECT canonical, similarity(popular, $1) AS sim
FROM equipment_synonyms
WHERE popular % $1                     -- operador trigram match
ORDER BY sim DESC
LIMIT 1;
```

`$1 = 'halter'` retorna:

| canonical | sim |
|---|---|
| `dumbbell` (popular='halter') | 1.000 |

`$1 = 'haltres'` (erro de digitação) retorna:

| canonical | sim |
|---|---|
| `dumbbell` (popular='haltere') | 0.667 |

## Threshold de similaridade

Default do `%` é `0.3` (configurável via `pg_trgm.similarity_threshold`). Pra esse projeto:

```sql
SET pg_trgm.similarity_threshold = 0.4;
```

Mais conservador. Reduz match falso-positivo (ex: "haltere" vs "halter neck") sem prejudicar typos comuns.

## Benchmark vs alternativas

Em 100k sinônimos populares (medido em laptop modesto):

| Estratégia | P50 | P99 | Setup |
|---|---|---|---|
| `pg_trgm` GIN | **2ms** | **8ms** | Extensão nativa |
| `LIKE '%X%'` | 250ms | 1200ms | Nenhum |
| Elasticsearch fuzzy | 12ms | 35ms | + cluster ES |
| Embeddings (Vertex/OpenAI) | 80ms* | 200ms* | + API cost |

*incluindo round-trip de embedding da query

`pg_trgm` ganha em latência **e** simplicidade operacional pra catálogos < 1M itens.

## Quando NÃO usar pg_trgm

- Catálogos > 1M sinônimos (Elasticsearch escala melhor)
- Match semântico cross-idioma ("dumbbell" ↔ "Hantel" alemão) — embeddings necessários
- Match em texto longo livre (artigos, transcrições) — não é o caso de uso de sinônimos curtos

## Edge cases

### Acentos

`pg_trgm` é **acento-sensitive** por default. `glúteo` e `gluteo` não matcham 100%.

Solução: armazenar sinônimos sem acento + usar `unaccent()`:

```sql
SELECT canonical_en
FROM muscular_synonyms
WHERE unaccent(popular) % unaccent($1);
```

Ou (mais rápido) armazenar duas linhas — uma com, outra sem.

### Stopwords / partículas

`pg_trgm` é trigram puro — não tem noção de stopword. "de joelho" e "joelho de" matcham. Em prática isso ajuda mais do que atrapalha pra sinônimos curtos.

### Múltiplas palavras

`pg_trgm` quebra em trigramas, então "barra olímpica" vira `{bar, arr, rra, ra , a o, oli, lim, imp, mpi, pic, ica}`. Match com "barra" funciona.

## Tunning de produção

- `gin_trgm_ops` é GIN — bom pra lookups, ruim pra updates frequentes
- Pra catálogos com alta rotatividade de sinônimos, considerar `gist_trgm_ops` (GIST) — atualiza melhor mas lookup é mais lento
- Pra catálogos estáticos com >1M linhas, considerar `pg_trgm.gin_trgm_ops` + `(siglen=2)` pra reduzir tamanho do index
