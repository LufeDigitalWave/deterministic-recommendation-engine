-- Deterministic Recommendation Engine — Schema core
-- Compatível com PostgreSQL 14+ (Supabase, RDS, self-hosted)
--
-- Tabelas (6):
--   instructors           — catálogo de profissionais/criadores
--   equipment_synonyms    — sinônimo coloquial → canônico
--   muscular_synonyms     — agrupamento muscular/categoria
--   restrictions_synonyms — restrições com hard_filter + score_penalty
--   algorithm_weights     — pesos versionados (flag is_active)
--   content_catalog       — itens recomendáveis com metadata JSONB

CREATE EXTENSION IF NOT EXISTS pg_trgm;
CREATE EXTENSION IF NOT EXISTS "uuid-ossp";

-- ===== Schema dedicado pro engine =====
CREATE SCHEMA IF NOT EXISTS recsys;
SET search_path TO recsys, public;

-- ===== instructors =====
CREATE TABLE instructors (
    id          UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    name        TEXT NOT NULL,
    slug        TEXT NOT NULL UNIQUE,
    aliases     TEXT[] DEFAULT '{}',  -- nomes alternativos, abreviações, programas que conduz
    is_active   BOOLEAN NOT NULL DEFAULT true,
    metadata    JSONB DEFAULT '{}',
    created_at  TIMESTAMPTZ NOT NULL DEFAULT now()
);

COMMENT ON TABLE instructors IS 'Catálogo de profissionais/criadores. Aliases pega coloquialismos.';
COMMENT ON COLUMN instructors.aliases IS 'Ex: ["Ana", "Anita", "Programa Yoga Burn"] — matching fuzzy via pg_trgm.';

-- ===== equipment_synonyms =====
CREATE TABLE equipment_synonyms (
    popular     TEXT NOT NULL,   -- como o usuário fala ("haltere", "anilha", "peso")
    canonical   TEXT NOT NULL,   -- forma canônica usada no catálogo ("dumbbell")
    description TEXT,
    PRIMARY KEY (popular, canonical)
);

COMMENT ON COLUMN equipment_synonyms.popular IS 'Termo coloquial — pode ter erro ortográfico, gíria regional.';
COMMENT ON COLUMN equipment_synonyms.canonical IS 'Slug usado em content_catalog.metadata.equipment[].';

-- ===== muscular_synonyms =====
CREATE TABLE muscular_synonyms (
    popular           TEXT NOT NULL,
    canonical_pt      TEXT NOT NULL,   -- "glúteo"
    canonical_en      TEXT NOT NULL,   -- "glutes"
    movement_pattern  TEXT,            -- "squat", "hinge", "push", "pull", "carry", "rotation"
    PRIMARY KEY (popular, canonical_en)
);

-- ===== restrictions_synonyms =====
-- Restrições disparam filtro hard ou penalty no scoring.
CREATE TABLE restrictions_synonyms (
    popular        TEXT NOT NULL,
    canonical_pt   TEXT NOT NULL,
    canonical_en   TEXT NOT NULL,
    severity       TEXT NOT NULL CHECK (severity IN ('low', 'medium', 'high', 'critical')),
    hard_filter    BOOLEAN NOT NULL DEFAULT false,  -- true = NUNCA pode aparecer pra esse perfil
    score_penalty  INT NOT NULL DEFAULT 0,          -- aplicado quando hard_filter=false
    body_region    TEXT,                            -- "knee", "shoulder", "lower_back", "abdomen"
    PRIMARY KEY (popular, canonical_en)
);

COMMENT ON COLUMN restrictions_synonyms.hard_filter IS 'Se true, item com essa restrição NUNCA aparece — princípio da precaução.';
COMMENT ON COLUMN restrictions_synonyms.score_penalty IS 'Quando soft (hard_filter=false), desconta no scoring (S_final - P).';

-- ===== algorithm_weights =====
-- Pesos versionados em tabela. Calibrar = UPDATE, não deploy.
CREATE TABLE algorithm_weights (
    id           UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    version      TEXT NOT NULL,
    category     TEXT NOT NULL,        -- 's_obj', 's_esf', 's_pref', 'm_trainer_bonus'
    weight_name  TEXT NOT NULL,
    value        NUMERIC(10,4) NOT NULL,
    is_active    BOOLEAN NOT NULL DEFAULT false,
    notes        TEXT,
    created_at   TIMESTAMPTZ NOT NULL DEFAULT now(),
    UNIQUE (version, category, weight_name)
);

-- Apenas 1 versão ativa por vez (constraint via index parcial)
CREATE UNIQUE INDEX uq_algorithm_weights_active_version
    ON algorithm_weights (version) WHERE is_active = true;

-- ===== content_catalog =====
-- Itens recomendáveis. metadata JSONB pra evoluir sem migration.
CREATE TABLE content_catalog (
    id                       UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    title                    TEXT NOT NULL,
    instructor_id            UUID REFERENCES instructors(id),
    duration_minutes         INT NOT NULL CHECK (duration_minutes > 0),
    extraction_confidence    NUMERIC(3,2) NOT NULL DEFAULT 1.00
                             CHECK (extraction_confidence BETWEEN 0 AND 1),
    is_active                BOOLEAN NOT NULL DEFAULT true,
    metadata                 JSONB NOT NULL DEFAULT '{}',
    /*
      metadata schema sugerido:
      {
        "impact_level": "low|medium|high",
        "movement_pattern": "squat|hinge|push|pull|carry|rotation",
        "difficulty_technical": "basic|intermediate|complex",
        "age_segment": "general|maternal|postpartum|senior",   // null = general
        "rpe_estimate": 1-10,
        "energy_tone": "calm|focused|hype",
        "equipment": ["dumbbell", "mat"],          // canonical
        "muscle_groups": ["glutes", "quads"],      // canonical_en
        "objective_tags": ["fat_loss", "strength"]
      }
    */
    created_at               TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at               TIMESTAMPTZ NOT NULL DEFAULT now()
);

COMMENT ON COLUMN content_catalog.extraction_confidence IS
    'Confiança da extração de metadata (ex: via pipeline de IA). < 0.7 assume pior caso no filtro hard. < 0.5 sai do pool.';

-- ===== view de auditoria =====
CREATE OR REPLACE VIEW v_content_with_instructor AS
SELECT
    c.id,
    c.title,
    c.duration_minutes,
    c.extraction_confidence,
    c.metadata->>'impact_level' AS impact_level,
    c.metadata->>'movement_pattern' AS movement_pattern,
    c.metadata->>'difficulty_technical' AS difficulty_technical,
    c.metadata->>'age_segment' AS age_segment,
    (c.metadata->>'rpe_estimate')::INT AS rpe_estimate,
    c.metadata->'equipment' AS equipment,
    c.metadata->'muscle_groups' AS muscle_groups,
    c.metadata->'objective_tags' AS objective_tags,
    i.name AS instructor_name,
    i.slug AS instructor_slug
FROM content_catalog c
LEFT JOIN instructors i ON i.id = c.instructor_id
WHERE c.is_active = true;
