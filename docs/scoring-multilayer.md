# Scoring multilayer — fórmula completa

## Fórmula

```
S_final = max(0, S_obj + S_esf + S_pref - P) × M
```

Onde:

| Variável | Faixa | Significado |
|---|---|---|
| `S_obj` | 0-50 | Match objetivo do usuário × tipo do item (matriz em `algorithm_weights`) |
| `S_esf` | 0-35 | Match esforço — RPE solicitado × RPE estimado + difficulty técnico |
| `S_pref` | 0-15 | Preferências — equipamento, movimento, tom de energia |
| `P` | 0-∞ | Penalty acumulado de restrições soft (`hard_filter=false`) |
| `M` | {1.00, 1.10} | Multiplicador de instrutor favorito |

## Por que multiplicador, não bônus aditivo

Trainer favorito como **multiplicador** (`× M`) em vez de adicionar pontos garante que:

- Itens com instrutor favorito **sobem** no ranking (efeito desejado)
- Itens com instrutor favorito mas score baixo **NÃO dominam** itens fortes de outros instrutores
- Item ruim (`S = 10`) com favorito → `11`. Item ótimo (`S = 90`) sem favorito → `90`. Ranking correto.

Se fosse bônus aditivo (`+10` por favorito), itens medíocres do instrutor favorito poderiam aparecer acima de itens ótimos de outros — ranking errado.

## Por que `max(0, ...)`

Garante que penalty não derruba score abaixo de zero. Item com penalty alto fica `score = 0`, não negativo (que afetaria proporção pro `× M`).

## Por que preferência "não declarada" = peso máximo

Se o usuário não declarou preferência por equipamento, **todos os itens recebem `S_pref` máximo** pra equipamento (15 pontos).

Alternativa seria dar 0 ou neutro — mas isso **enviesaria o ranking pra quem declarou**, dando vantagem artificial a itens que matcham. O efeito que queremos é: usuário sem preferência declarada → preferência não influencia ranking.

## Princípio da precaução em filtro hard

`extraction_confidence < 0.7` → assume pior caso (HIGH impact, COMPLEX technique).
`extraction_confidence < 0.5` → item sai do pool inteiramente.

Motivação: se a extração de metadata falhou, não dá pra confiar que o item é seguro pra perfis vulneráveis. Melhor errar pra mais (mais conservador) que pra menos.

## Exemplo de cálculo

**Input do usuário:**
- Objetivo: `fat_loss`, `endurance`
- Frequência: 4×/semana
- RPE solicitado: 7
- Equipamento disponível: `dumbbell`, `mat`
- Instrutor favorito: `demo-a`
- Restrição: `joelho` (hard_filter, body_region=knee)

**Item candidato:**
- `Demo Class 042`
- Instrutor: `demo-a` (favorito ✅)
- Duration: 35min
- Confidence: 0.95
- Metadata: `impact=medium, movement=squat, difficulty=intermediate, age_segment=general, rpe=7, energy=focused, equipment=["dumbbell","mat"], muscle_groups=["glutes","quads"], objective_tags=["fat_loss","endurance"]`

**Cálculo passo a passo:**

```
Filtro hard:
  ✅ age_segment=general → libera (não é maternal/postpartum/senior)
  ⚠️  joelho + impact=medium + movement=squat → check restrictions_synonyms
      knee_pain.hard_filter=true mas item.impact != high → passa por agora
  ✅ equipment={dumbbell,mat} ⊆ user.disponível
  ✅ duration=35min → cabe

S_obj:
  fat_loss × hiit (proxy de objective_tags) = 0  (item não é hiit)
  fat_loss × endurance = lookup → mas item TEM "endurance" tag
  → match = 45.0 (fat_loss_x_cardio proxy)

S_esf:
  RPE solicitado=7, RPE item=7, diff=0 → 35.0
  tech_match_exact (difficulty=intermediate, sol=intermediate) → +15.0
  total = 35 + 15 = 50.0  → cap em 35.0

S_pref:
  equipment_exact (dumbbell ✅) → 8.0
  movement_pattern_pref (não declarado) → undefined_pref = 15.0
  energy_tone_pref (não declarado) → contado dentro do 15.0
  total = max 15.0

P:
  Sem restrição soft → 0

M:
  instructor_id == favorito → 1.10

S_final = max(0, 45 + 35 + 15 - 0) × 1.10 = 95 × 1.10 = 104.5
```

## Edge cases

### Penalty derruba abaixo de zero

```
S = 5 + 5 + 5 - 30 = -15
S_final = max(0, -15) × 1.10 = 0
```

Item fica `score = 0`. Ranking põe no fim, mas não é negativo (não afeta `× M`).

### Confidence baixa em catálogo

```
Item.confidence = 0.45 → SAI DO POOL antes do scoring
Item.confidence = 0.65 → assume impact=high, difficulty=complex no filtro hard
```

### Trainer favorito com S_obj=0

```
S_obj = 0 (objetivo não match)
S_esf = 0
S_pref = 15
P = 0
M = 1.10

S_final = max(0, 0+0+15-0) × 1.10 = 16.5
```

Item aparece, mas com score muito baixo. Não vai dominar.

## Tech debt aceito

A matriz `objetivo × tipo` (S_obj lookups) hoje está parcialmente em JavaScript no nó do n8n. Spec recomenda mover **toda** ela pra `algorithm_weights` pra permitir calibração sem deploy. Implementação futura.
