-- Pesos versionados — v0.1 ativa
-- Para calibrar sem deploy:
--   1. Cria nova versão com is_active=false
--   2. Testa em ambiente paralelo
--   3. UPDATE algorithm_weights SET is_active = (version = 'v0.2') WHERE version IN ('v0.1', 'v0.2');

SET search_path TO recsys, public;

INSERT INTO algorithm_weights (version, category, weight_name, value, is_active, notes) VALUES
    -- S_obj (Score objetivo) — 0-50 — matriz objetivo × tipo de item
    ('v0.1', 's_obj', 'fat_loss_x_hiit',        50.0, true, 'Match perfeito objetivo gordura × HIIT'),
    ('v0.1', 's_obj', 'fat_loss_x_cardio',      45.0, true, ''),
    ('v0.1', 's_obj', 'fat_loss_x_strength',    35.0, true, ''),
    ('v0.1', 's_obj', 'fat_loss_x_mobility',    15.0, true, 'Pouco match — mas tolerado'),
    ('v0.1', 's_obj', 'strength_x_strength',    50.0, true, ''),
    ('v0.1', 's_obj', 'strength_x_hiit',        30.0, true, ''),
    ('v0.1', 's_obj', 'strength_x_mobility',    20.0, true, ''),
    ('v0.1', 's_obj', 'mobility_x_mobility',    50.0, true, ''),
    ('v0.1', 's_obj', 'mobility_x_recovery',    45.0, true, ''),
    ('v0.1', 's_obj', 'endurance_x_cardio',     50.0, true, ''),
    ('v0.1', 's_obj', 'endurance_x_hiit',       40.0, true, ''),

    -- S_esf (Score esforço) — 0-35 — RPE × difficulty
    ('v0.1', 's_esf', 'rpe_diff_0_to_2',        35.0, true, 'RPE solicitado bate em ±2'),
    ('v0.1', 's_esf', 'rpe_diff_3_to_4',        20.0, true, ''),
    ('v0.1', 's_esf', 'rpe_diff_5_plus',        5.0,  true, 'Muito distante — quase zero'),
    ('v0.1', 's_esf', 'tech_match_exact',       15.0, true, 'Bônus quando difficulty == solicitado'),
    ('v0.1', 's_esf', 'tech_match_adjacent',    5.0,  true, ''),

    -- S_pref (Score preferência) — 0-15 — equipamento, padrão, tom
    ('v0.1', 's_pref', 'equipment_exact',       8.0,  true, 'Equipamento solicitado bate'),
    ('v0.1', 's_pref', 'equipment_adjacent',    3.0,  true, ''),
    ('v0.1', 's_pref', 'movement_pattern_pref', 4.0,  true, ''),
    ('v0.1', 's_pref', 'energy_tone_pref',      3.0,  true, ''),
    ('v0.1', 's_pref', 'undefined_pref',        15.0, true, 'Preferência não declarada = peso máximo (neutro)'),

    -- M (Multiplicador) — instrutor favorito
    ('v0.1', 'm_trainer_bonus', 'multiplier',   1.10, true, 'Multiplicador 1.10 quando instrutor preferido'),
    ('v0.1', 'm_trainer_bonus', 'default',      1.00, true, 'Sem bônus pra não-preferido'),

    -- Periodização — quantidade de aulas por frequência semanal
    ('v0.1', 'periodization', 'classes_per_freq', 5.0,  true, 'N_req = freq × 5 (5 semanas)'),
    ('v0.1', 'periodization', 'pool_multiplier',  2.0,  true, 'Pool alvo = N_req × 2'),
    ('v0.1', 'periodization', 'max_high_seq',     2.0,  true, 'Nunca 3 HIGH impact seguidos'),
    ('v0.1', 'periodization', 'recovery_freq',    5.0,  true, 'Recovery quando freq > 4/semana')
ON CONFLICT (version, category, weight_name) DO NOTHING;

-- Verificação
DO $$
DECLARE
    cnt INT;
BEGIN
    SELECT COUNT(*) INTO cnt FROM algorithm_weights WHERE is_active = true;
    RAISE NOTICE 'Weights ativos: %', cnt;
END $$;
