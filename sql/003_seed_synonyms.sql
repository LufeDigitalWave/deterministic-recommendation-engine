-- Seed de sinônimos canônicos (~100 termos coloquiais → canônicos)
-- Domínio de exemplo: fitness/wellness. Adapte pro seu vertical.

SET search_path TO recsys, public;

-- ===== equipment_synonyms =====
INSERT INTO equipment_synonyms (popular, canonical, description) VALUES
    ('halter',          'dumbbell',       'Sinônimo regional comum'),
    ('haltere',         'dumbbell',       'Português BR'),
    ('halteres',        'dumbbell',       'Plural'),
    ('dumbbell',        'dumbbell',       'Forma canônica'),
    ('anilha',          'dumbbell',       'Coloquial — anilha pequena = haltere'),
    ('peso',            'dumbbell',       'Termo genérico'),
    ('pesos',           'dumbbell',       'Plural'),
    ('barra',           'barbell',        'Forma canônica'),
    ('barbell',         'barbell',        'Inglês'),
    ('kettlebell',      'kettlebell',     'Forma canônica'),
    ('kett',            'kettlebell',     'Abreviação'),
    ('elastico',        'resistance_band','Sem acento'),
    ('elástico',        'resistance_band','Com acento'),
    ('faixa',           'resistance_band','Sinônimo'),
    ('band',            'resistance_band','Inglês'),
    ('miniband',        'resistance_band','Subtipo'),
    ('superband',       'resistance_band','Subtipo'),
    ('colchonete',      'mat',            'Tatame de yoga/pilates'),
    ('tatame',          'mat',            'Regional'),
    ('mat',             'mat',            'Inglês'),
    ('yoga mat',        'mat',            'Especificação'),
    ('bola',            'stability_ball', 'Fitball'),
    ('fitball',         'stability_ball', 'Inglês'),
    ('bola suica',      'stability_ball', 'Sem acento'),
    ('corda',           'jump_rope',      'Pular'),
    ('corda de pular',  'jump_rope',      'Especificação'),
    ('jump rope',       'jump_rope',      'Inglês'),
    ('step',            'step',           'Forma canônica'),
    ('caixa',           'box',            'Plyo box'),
    ('plyo box',        'box',            'Especificação'),
    ('sem equipamento', 'none',           'Bodyweight'),
    ('nenhum',          'none',           'Sinônimo'),
    ('peso corporal',   'none',           'Bodyweight em PT'),
    ('bodyweight',      'none',           'Inglês')
ON CONFLICT DO NOTHING;

-- ===== muscular_synonyms =====
INSERT INTO muscular_synonyms (popular, canonical_pt, canonical_en, movement_pattern) VALUES
    ('bumbum',     'glúteo',     'glutes',     'hinge'),
    ('gluteo',     'glúteo',     'glutes',     'hinge'),
    ('glúteo',     'glúteo',     'glutes',     'hinge'),
    ('gluteos',    'glúteo',     'glutes',     'hinge'),
    ('coxa',       'quadríceps', 'quads',      'squat'),
    ('quadríceps', 'quadríceps', 'quads',      'squat'),
    ('quad',       'quadríceps', 'quads',      'squat'),
    ('posterior',  'isquiotibiais','hamstrings','hinge'),
    ('panturrilha','panturrilha','calves',     'jump'),
    ('peito',      'peitoral',   'chest',      'push'),
    ('peitoral',   'peitoral',   'chest',      'push'),
    ('costas',     'dorsal',     'back',       'pull'),
    ('dorsal',     'dorsal',     'back',       'pull'),
    ('latissimo',  'dorsal',     'back',       'pull'),
    ('ombro',      'ombro',      'shoulders',  'push'),
    ('deltoide',   'ombro',      'shoulders',  'push'),
    ('biceps',     'bíceps',     'biceps',     'pull'),
    ('triceps',    'tríceps',    'triceps',    'push'),
    ('braço',      'braço',      'arms',       'mixed'),
    ('abdomen',    'abdômen',    'core',       'rotation'),
    ('abdominal',  'abdômen',    'core',       'rotation'),
    ('core',       'abdômen',    'core',       'rotation'),
    ('barriga',    'abdômen',    'core',       'rotation'),
    ('lombar',     'lombar',     'lower_back', 'hinge'),
    ('full body',  'corpo todo', 'full_body',  'mixed'),
    ('corpo todo', 'corpo todo', 'full_body',  'mixed')
ON CONFLICT DO NOTHING;

-- ===== restrictions_synonyms =====
-- hard_filter=true → item NUNCA aparece pra esse perfil
-- hard_filter=false → desconta score (penalty) mas pode aparecer
INSERT INTO restrictions_synonyms (popular, canonical_pt, canonical_en, severity, hard_filter, score_penalty, body_region) VALUES
    -- Joelho — alto impacto fica hard
    ('joelho',        'dor no joelho',  'knee_pain',     'high',     true,  0,  'knee'),
    ('lesão joelho',  'lesão no joelho','knee_injury',   'critical', true,  0,  'knee'),
    ('menisco',       'menisco',        'meniscus',      'critical', true,  0,  'knee'),

    -- Ombro
    ('ombro',         'dor no ombro',   'shoulder_pain', 'high',     true,  0,  'shoulder'),
    ('manguito',      'manguito rotador','rotator_cuff', 'critical', true,  0,  'shoulder'),

    -- Coluna lombar
    ('lombar',        'dor lombar',     'lower_back_pain','high',    true,  0,  'lower_back'),
    ('hernia',        'hérnia de disco','disc_herniation','critical',true,  0,  'lower_back'),

    -- Fases de vida (rede de segurança)
    ('gestante',      'gestante',       'pregnancy',     'critical', true,  0,  'abdomen'),
    ('gravida',       'gestante',       'pregnancy',     'critical', true,  0,  'abdomen'),
    ('posparto',      'pós-parto',      'postpartum',    'high',     true,  0,  'abdomen'),
    ('pos parto',     'pós-parto',      'postpartum',    'high',     true,  0,  'abdomen'),

    -- Soft (penalty, mas pode aparecer)
    ('iniciante',     'iniciante',      'beginner',      'low',      false, 10, NULL),
    ('cansado',       'fadiga',         'fatigue',       'low',      false, 5,  NULL),
    ('pressao alta',  'hipertensão',    'hypertension',  'medium',   false, 20, NULL)
ON CONFLICT DO NOTHING;
