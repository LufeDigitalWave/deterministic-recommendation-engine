# Protocolo de relaxamento em 5 níveis

## Princípio inegociável

> **Filtros de SEGURANÇA nunca relaxam.** Em nenhum nível.

Itens com `restrictions_synonyms.hard_filter = true` aplicados ao perfil do usuário ficam permanentemente fora do pool. Período.

O relaxamento só afrouxa: **duração**, **preferência declarada**, **equipamento adjacente**.

## Por que 5 níveis e não 3

A intuição é "soft / medium / hard relax". Na prática:

- 3 níveis pulam estados intermediários úteis
- Cobertura analítica de produção mostrou que **5 níveis** evitam ~80% dos casos de pool vazio
- O nível 5 (catastrófico) força fallback explícito — não silencioso

## Os 5 níveis

| Nível | Nome | Duração | Equipamento | Preferência |
|---|---|---|---|---|
| **N1** | Saudável | ±5min | exato | exato |
| **N2** | Apertado | ±10min | exato | adjacente |
| **N3** | Insuficiente | ±10min | adjacente | qualquer |
| **N4** | Crítico | ±15min | qualquer compatível | qualquer |
| **N5** | Catastrófico | (qualquer) | (qualquer) | (qualquer) → **fallback** |

### Definições

- **Equipamento adjacente**: definido por tabela. Ex: `dumbbell` ↔ `kettlebell` ↔ `resistance_band`. `none` é adjacente a qualquer um (bodyweight rola).
- **Preferência qualquer**: ignora `movement_pattern` e `energy_tone` no scoring (mantém `S_pref` no neutro alto).
- **Catastrófico**: retorna um `fallback_plan_id` predefinido (UUID hardcoded em config) — uma lista neutra "safe" pra qualquer perfil. Logado pra auditoria.

## Algoritmo (pseudocódigo)

```python
def gerar_pool(user, content_pool, weights, target_size):
    for nivel in [N1, N2, N3, N4]:
        pool_filtrado = aplicar_filtros_soft(content_pool, user, nivel)
        if len(pool_filtrado) >= target_size:
            return pool_filtrado, nivel

    # N5 — catastrófico
    log_warning(user, "pool catastrófico — usando fallback")
    return fallback_plan_pool(), N5
```

## Telemetria obrigatória

Cada chamada loga:

```json
{
  "user_id": "...",
  "request_id": "...",
  "nivel_alcancado": "N3",
  "pool_size": 42,
  "target_size": 40,
  "filtros_relaxados": ["preferência", "equipamento"],
  "filtros_hard_aplicados": ["knee_pain", "general_age_segment"],
  "tempo_total_ms": 247
}
```

Por que importa:

- Se distribuição de níveis está enviesando pra N4/N5, catálogo está estreito demais → time de produto precisa popular
- Se filtro hard mais comum é `pregnancy`, vale criar bucket dedicado de conteúdo "maternal" no catálogo

## Anti-pattern: relaxar segurança em N5

Em produção a tentação é: "se não tem nada, devolve qualquer coisa". **Nunca**. Item unsafe pra uma gestante NÃO PODE aparecer em N5 só porque o pool ficou vazio.

O fallback do N5 é **uma curadoria predefinida** marcada como universalmente segura (low impact, basic difficulty, age_segment=general, sem restrições). Curadoria humana, não algorítmica.

## Edge case: filtro de duração zero

Se usuário pede duração `0min`, sistema retorna erro de validação **antes** do pipeline rodar. Não é relaxamento — é input inválido.
