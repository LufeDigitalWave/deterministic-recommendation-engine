"""
Ingest em batch do catálogo a partir de CSV.

CSV esperado (header obrigatório):
    title, instructor_slug, duration_minutes, impact_level, movement_pattern,
    difficulty_technical, age_segment, rpe_estimate, energy_tone,
    equipment, muscle_groups, objective_tags, extraction_confidence

`equipment`, `muscle_groups`, `objective_tags` são listas pipe-separated:
    "dumbbell|mat"

Uso:
    DATABASE_URL=... python scripts/seed_from_csv.py --file catalog.csv
"""
import argparse
import csv
import os
import sys

try:
    import psycopg2
    from psycopg2.extras import Json
except ImportError:
    print("pip install psycopg2-binary")
    sys.exit(1)


def parse_list(s: str) -> list[str]:
    if not s or s.strip() == "":
        return []
    return [x.strip() for x in s.split("|") if x.strip()]


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--file", required=True)
    parser.add_argument("--dry-run", action="store_true")
    args = parser.parse_args()

    dsn = os.environ["DATABASE_URL"]
    conn = psycopg2.connect(dsn)
    cur = conn.cursor()

    cur.execute("SELECT id, slug FROM recsys.instructors")
    instructor_by_slug = {slug: iid for iid, slug in cur.fetchall()}

    inserted = 0
    skipped = 0

    with open(args.file, newline="", encoding="utf-8") as f:
        reader = csv.DictReader(f)
        for row in reader:
            slug = row.get("instructor_slug", "").strip()
            instructor_id = instructor_by_slug.get(slug)
            if slug and not instructor_id:
                print(f"  SKIP (instructor {slug!r} não encontrado): {row['title']}")
                skipped += 1
                continue

            metadata = {
                "impact_level": row["impact_level"],
                "movement_pattern": row["movement_pattern"],
                "difficulty_technical": row["difficulty_technical"],
                "age_segment": row["age_segment"] or "general",
                "rpe_estimate": int(row["rpe_estimate"]) if row["rpe_estimate"] else None,
                "energy_tone": row["energy_tone"],
                "equipment": parse_list(row["equipment"]),
                "muscle_groups": parse_list(row["muscle_groups"]),
                "objective_tags": parse_list(row["objective_tags"]),
            }

            if args.dry_run:
                print(f"  DRY: {row['title']} {metadata}")
                inserted += 1
                continue

            cur.execute(
                """
                INSERT INTO recsys.content_catalog
                    (title, instructor_id, duration_minutes, extraction_confidence, metadata)
                VALUES (%s, %s, %s, %s, %s)
                ON CONFLICT DO NOTHING
                """,
                (
                    row["title"],
                    instructor_id,
                    int(row["duration_minutes"]),
                    float(row.get("extraction_confidence") or 1.0),
                    Json(metadata),
                ),
            )
            inserted += 1

    if not args.dry_run:
        conn.commit()

    cur.close()
    conn.close()
    print(f"\n[+] inserted={inserted}  skipped={skipped}")


if __name__ == "__main__":
    main()
