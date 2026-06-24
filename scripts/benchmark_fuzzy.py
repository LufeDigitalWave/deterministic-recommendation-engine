"""
Benchmark pg_trgm vs LIKE puro vs (mock) embedding search.

Roda 1000 queries de sinônimo e mede P50/P95/P99 de cada estratégia.

Uso:
    DATABASE_URL=postgresql://user:pass@host:5432/engine python scripts/benchmark_fuzzy.py
"""
import os
import random
import statistics
import time
from contextlib import contextmanager

try:
    import psycopg2
except ImportError:
    print("pip install psycopg2-binary")
    raise SystemExit(1)


SAMPLE_QUERIES = [
    "haltere", "halter", "haltres",  # typo
    "anilha", "peso", "pesos",
    "elastico", "elastoco",  # typo
    "colchonete", "tatame", "mat",
    "kettlebell", "kett",
    "barra", "barbell",
    "sem equipamento", "nenhum", "bodyweight",
    "bumbum", "gluteo", "glúteo",
    "peito", "peitoral",
    "joelho", "dor joelho", "lesao joelho",
    "gestante", "gravida",
    "iniciante", "pressao alta",
]


@contextmanager
def timer():
    start = time.perf_counter()
    yield lambda: (time.perf_counter() - start) * 1000  # ms


def percentile(data: list[float], p: int) -> float:
    if not data:
        return 0
    s = sorted(data)
    k = (len(s) - 1) * p / 100
    f = int(k)
    c = min(f + 1, len(s) - 1)
    return s[f] + (s[c] - s[f]) * (k - f)


def bench_pg_trgm(conn, queries: list[str]) -> list[float]:
    times = []
    cur = conn.cursor()
    cur.execute("SET pg_trgm.similarity_threshold = 0.4;")
    for q in queries:
        with timer() as t:
            cur.execute(
                """
                SELECT canonical, similarity(popular, %s) AS sim
                FROM recsys.equipment_synonyms
                WHERE popular %% %s
                ORDER BY sim DESC
                LIMIT 1
                """,
                (q, q),
            )
            cur.fetchall()
        times.append(t())
    cur.close()
    return times


def bench_like(conn, queries: list[str]) -> list[float]:
    times = []
    cur = conn.cursor()
    for q in queries:
        with timer() as t:
            cur.execute(
                """
                SELECT canonical
                FROM recsys.equipment_synonyms
                WHERE popular LIKE %s
                LIMIT 1
                """,
                (f"%{q}%",),
            )
            cur.fetchall()
        times.append(t())
    cur.close()
    return times


def report(label: str, times: list[float]):
    if not times:
        print(f"{label}: no data")
        return
    print(
        f"{label:30} "
        f"P50={percentile(times, 50):6.2f}ms  "
        f"P95={percentile(times, 95):6.2f}ms  "
        f"P99={percentile(times, 99):6.2f}ms  "
        f"mean={statistics.mean(times):6.2f}ms"
    )


def main():
    dsn = os.environ.get("DATABASE_URL")
    if not dsn:
        print("Set DATABASE_URL env var")
        raise SystemExit(1)

    conn = psycopg2.connect(dsn)

    # Repete cada query 30x pra estabilizar
    queries = SAMPLE_QUERIES * 30
    random.shuffle(queries)

    print(f"Running {len(queries)} queries per strategy...\n")

    # Warm-up
    bench_pg_trgm(conn, queries[:10])
    bench_like(conn, queries[:10])

    print("=" * 70)
    report("pg_trgm GIN", bench_pg_trgm(conn, queries))
    report("LIKE %X%", bench_like(conn, queries))
    print("=" * 70)

    conn.close()


if __name__ == "__main__":
    main()
