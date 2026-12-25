from pathlib import Path

from psycopg.rows import dict_row
from psycopg_pool import ConnectionPool

from . import config

pool = ConnectionPool(config.DATABASE_URL, min_size=1, max_size=8, open=False,
                      kwargs={"row_factory": dict_row, "autocommit": True,
                              # "Tomorrow" and ::date must mean the local day in every query.
                              "options": f"-c TimeZone={config.TZ_NAME}"})


def init():
    pool.open(wait=True, timeout=60)
    with pool.connection() as c:
        # The API and the worker start together; the lock keeps them from racing on DDL.
        c.execute("SELECT pg_advisory_lock(7411)")
        try:
            c.execute(Path(__file__).with_name("schema.sql").read_text())
        finally:
            c.execute("SELECT pg_advisory_unlock(7411)")


def q(sql, params=None):
    with pool.connection() as c:
        cur = c.execute(sql, params)
        return cur.fetchall() if cur.description else []


def q1(sql, params=None):
    rows = q(sql, params)
    return rows[0] if rows else None
