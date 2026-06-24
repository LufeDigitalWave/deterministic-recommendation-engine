-- Índices otimizados para fuzzy match + filtros hard

SET search_path TO recsys, public;

-- ===== pg_trgm GIN para fuzzy match =====
-- Usado pelos lookups de sinônimo via operador % e similarity()
CREATE INDEX idx_equipment_synonyms_popular_trgm
    ON equipment_synonyms USING GIN (popular gin_trgm_ops);

CREATE INDEX idx_muscular_synonyms_popular_trgm
    ON muscular_synonyms USING GIN (popular gin_trgm_ops);

CREATE INDEX idx_restrictions_synonyms_popular_trgm
    ON restrictions_synonyms USING GIN (popular gin_trgm_ops);

CREATE INDEX idx_instructors_aliases_trgm
    ON instructors USING GIN (aliases);

-- ===== B-tree para filtros hard de equipamento =====
-- Index expression na metadata->equipment pra acelerar containment
CREATE INDEX idx_content_equipment_gin
    ON content_catalog USING GIN ((metadata->'equipment'));

CREATE INDEX idx_content_muscle_groups_gin
    ON content_catalog USING GIN ((metadata->'muscle_groups'));

CREATE INDEX idx_content_objective_tags_gin
    ON content_catalog USING GIN ((metadata->'objective_tags'));

-- ===== B-tree para filtros simples =====
CREATE INDEX idx_content_duration
    ON content_catalog (duration_minutes) WHERE is_active = true;

CREATE INDEX idx_content_impact_level
    ON content_catalog ((metadata->>'impact_level')) WHERE is_active = true;

CREATE INDEX idx_content_age_segment
    ON content_catalog ((metadata->>'age_segment')) WHERE is_active = true;

CREATE INDEX idx_content_difficulty
    ON content_catalog ((metadata->>'difficulty_technical')) WHERE is_active = true;

CREATE INDEX idx_content_extraction_confidence
    ON content_catalog (extraction_confidence) WHERE is_active = true;

CREATE INDEX idx_content_instructor
    ON content_catalog (instructor_id) WHERE is_active = true;

-- ===== algorithm_weights — performance de lookup =====
CREATE INDEX idx_algorithm_weights_active
    ON algorithm_weights (category, weight_name) WHERE is_active = true;

-- ===== restrictions hard_filter — quick lookup =====
CREATE INDEX idx_restrictions_hard_filter
    ON restrictions_synonyms (canonical_en) WHERE hard_filter = true;
