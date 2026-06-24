# Pipeline em 5 etapas — visão detalhada

## Etapa 1: Coleta Conversacional

Um agente IA (LangChain Agent, GPT-4/Claude/Gemini intercambiável) faz **6 perguntas essenciais** + **1 pergunta de rede de segurança** + captação contextual passiva.

### Q1-Q6 essenciais

1. Objetivo principal (perda de peso, força, mobilidade, condicionamento, recovery)
2. Frequência semanal disponível
3. Duração média por sessão
4. Equipamentos disponíveis
5. Nível de experiência percebido
6. Restrições/lesões conhecidas

### Q7 rede de segurança

> "Existe alguma condição que eu deveria saber? (gravidez, pós-parto, condição cardíaca, etc)"

Resposta dispara confirmação verbal obrigatória se cair em bucket sensível. Princípio: **prefira perguntar 2x do que perder a chance de avisar**.

### Captação passiva

- Tom de energia da conversa (calm / focused / hype) — pega no NLP
- Modalidade preferida implícita ("eu adoro yoga" → tag implícita)
- Instrutor mencionado por nome → match fuzzy via `instructors.aliases`

### Output da Etapa 1

`user_profile.json` validado por schema. Confirmação verbal obrigatória pra `age_segment ∈ {maternal, postpartum}` antes de gerar plano.

## Etapa 2: Normalização

4 lookups de sinônimo + 1 rebaixamento de nível.

### Lookups via `pg_trgm`

- Equipamento (`haltere` → `dumbbell`)
- Músculo (`bumbum` → `glutes`)
- Restrição (`joelho` → `knee_pain` com `hard_filter=true`)
- Instrutor (`programa-yoga-burn` → instructor.id via alias)

### Rebaixamento de nível por inatividade

Se usuário diz "sou avançado" mas declara ter parado há > 6 meses:

```
nivel_declarado = "advanced"
ultima_atividade > 6 meses → nivel_efetivo = "beginner"
```

Sinal de segurança. Não confiamos só no que o usuário se rotula.

## Etapa 3: Filtros Hard

4 filtros em ordem. **Booleanos**. Não negociam.

### 3.1 Segurança (sempre primeiro)

```sql
NOT EXISTS (
  SELECT 1 FROM restrictions_synonyms r
  WHERE r.canonical_en = ANY($user.restrictions)
    AND r.hard_filter = true
    AND content_violates(item, r)
)
```

`content_violates(item, restriction)` retorna true se:

- `restriction.body_region = 'knee'` e `item.movement_pattern IN ('squat','jump')` e `item.impact_level = 'high'`
- `restriction.canonical_en = 'pregnancy'` e `item.age_segment NOT IN ('general','maternal')`
- ... (matriz de violação documentada por restrição)

### 3.2 Equipamento

```sql
metadata->'equipment' <@ jsonb_build_array(<user.equipment>)
```

Item só passa se seus equipamentos forem **subset** dos disponíveis.

### 3.3 Duração

```sql
duration_minutes BETWEEN ($user.preferred - 5) AND ($user.preferred + 5)
```

Janela ±5min no nível 1 (saudável). Cresce conforme relaxa.

### 3.4 Nível técnico

```sql
metadata->>'difficulty_technical' = $user.nivel_efetivo
OR ($user.nivel_efetivo = 'intermediate' AND metadata->>'difficulty_technical' = 'basic')
```

Iniciante NUNCA recebe `complex`. Avançado pode receber `intermediate` por baixo (não chato).

### Princípio da precaução

Quando `extraction_confidence < 0.7`:

```sql
COALESCE(metadata->>'impact_level', 'high') -- assume HIGH se vazio
COALESCE(metadata->>'difficulty_technical', 'complex')  -- assume COMPLEX
```

Quando `extraction_confidence < 0.5` → item sai do pool inteiramente.

## Etapa 4: Scoring multilayer

Detalhe completo em [scoring-multilayer.md](scoring-multilayer.md).

Resumo:

```
S_final = max(0, S_obj + S_esf + S_pref - P) × M
```

Pesos vivem em `algorithm_weights` com `is_active=true`. Calibrar = `UPDATE`, não deploy.

## Etapa 5: Periodização

Distribui as N aulas em 5 semanas com 3 regras:

1. **`N_req = freq × 5`** — quantidade total alvo
2. **Alternar grupos musculares** — nunca 2 sessões consecutivas mesmo grupo
3. **Nunca 3 HIGH impact seguidos** — recovery forçado a cada 2 HIGH
4. **Recovery quando `freq > 4`** — pelo menos 1 sessão `recovery` por semana

### Pool alvo

`pool_alvo = N_req × 2` — pra dar margem de escolha pra periodização sem refazer o pipeline.

Se pool < alvo, dispara protocolo de relaxamento (ver [relaxamento-5-niveis.md](relaxamento-5-niveis.md)).
