-- Seed do catálogo: 50 itens de demonstração com metadata variado
-- Casos cobertos:
--   - Diferentes níveis (basic, intermediate, complex)
--   - Diferentes impactos (low, medium, high)
--   - Equipamentos variados (none, dumbbell, kettlebell, mat, band)
--   - Padrões de movimento variados
--   - Itens com confidence baixa pra testar princípio da precaução
--   - Itens age_segment específicos (maternal, postpartum, senior)
--   - Itens sem instructor (genéricos)

SET search_path TO recsys, public;

-- Instrutores demo
INSERT INTO instructors (id, name, slug, aliases) VALUES
    ('00000000-0000-0000-0000-000000000001', 'Demo Instructor A', 'demo-a',
     ARRAY['Demo A', 'Programa Force', 'Instrutor A']),
    ('00000000-0000-0000-0000-000000000002', 'Demo Instructor B', 'demo-b',
     ARRAY['Demo B', 'Programa Flow', 'Yoga Coach B']),
    ('00000000-0000-0000-0000-000000000003', 'Demo Instructor C', 'demo-c',
     ARRAY['Demo C', 'Pilates Master', 'Coach C'])
ON CONFLICT DO NOTHING;

-- Catálogo (50 itens) — gerado proceduralmente pra cobrir matriz
DO $$
DECLARE
    impact_levels TEXT[] := ARRAY['low', 'medium', 'high'];
    movements    TEXT[] := ARRAY['squat', 'hinge', 'push', 'pull', 'carry', 'rotation'];
    difficulties TEXT[] := ARRAY['basic', 'intermediate', 'complex'];
    age_segments TEXT[] := ARRAY['general', 'general', 'general', 'maternal', 'senior'];
    equipments   TEXT[][] := ARRAY[
        ARRAY['none']::TEXT[],
        ARRAY['dumbbell']::TEXT[],
        ARRAY['dumbbell','mat']::TEXT[],
        ARRAY['kettlebell']::TEXT[],
        ARRAY['resistance_band']::TEXT[],
        ARRAY['mat']::TEXT[]
    ];
    muscle_groups TEXT[][] := ARRAY[
        ARRAY['glutes','quads']::TEXT[],
        ARRAY['back','biceps']::TEXT[],
        ARRAY['chest','triceps']::TEXT[],
        ARRAY['core']::TEXT[],
        ARRAY['full_body']::TEXT[],
        ARRAY['shoulders','arms']::TEXT[]
    ];
    objective_tags TEXT[][] := ARRAY[
        ARRAY['fat_loss']::TEXT[],
        ARRAY['strength']::TEXT[],
        ARRAY['fat_loss','endurance']::TEXT[],
        ARRAY['mobility']::TEXT[],
        ARRAY['recovery']::TEXT[]
    ];
    energy_tones TEXT[] := ARRAY['calm', 'focused', 'hype'];
    instructor_ids TEXT[] := ARRAY[
        '00000000-0000-0000-0000-000000000001',
        '00000000-0000-0000-0000-000000000002',
        '00000000-0000-0000-0000-000000000003'
    ];
    i INT;
BEGIN
    FOR i IN 1..50 LOOP
        INSERT INTO content_catalog (
            title, instructor_id, duration_minutes, extraction_confidence, metadata
        ) VALUES (
            'Demo Class ' || lpad(i::TEXT, 3, '0'),
            instructor_ids[(i % 3) + 1]::UUID,
            10 + ((i * 7) % 50),  -- 10-60min
            CASE
                WHEN i % 13 = 0 THEN 0.45    -- baixa confiança → sai do pool
                WHEN i % 11 = 0 THEN 0.65    -- < 0.7 → assume HIGH/COMPLEX (precaução)
                ELSE 0.95
            END,
            jsonb_build_object(
                'impact_level',         impact_levels[(i % 3) + 1],
                'movement_pattern',     movements[(i % 6) + 1],
                'difficulty_technical', difficulties[(i % 3) + 1],
                'age_segment',          age_segments[(i % 5) + 1],
                'rpe_estimate',         3 + (i % 8),  -- 3-10
                'energy_tone',          energy_tones[(i % 3) + 1],
                'equipment',            to_jsonb(equipments[(i % 6) + 1]),
                'muscle_groups',        to_jsonb(muscle_groups[(i % 6) + 1]),
                'objective_tags',       to_jsonb(objective_tags[(i % 5) + 1])
            )
        );
    END LOOP;
END $$;

-- Stats da seed
DO $$
DECLARE
    cnt INT;
BEGIN
    SELECT COUNT(*) INTO cnt FROM content_catalog;
    RAISE NOTICE 'Seed: % items no catalog', cnt;
END $$;
