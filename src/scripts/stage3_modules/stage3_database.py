import logging

from psycopg import sql

from config.database import SCHEMA_NAME
from config.paths import PROCESSED_DATA_DIR

logger = logging.getLogger(__name__)

CHUNK_SIZE = 1024 * 1024  # stream each file to the database 1 MB at a time


def run_sql_file(cursor, path):
    """Run every statement in a .sql file (for example sql/schema.sql)."""
    cursor.execute(path.read_text(encoding="utf-8"))


def copy_csv(cursor, spec):
    """Stream one processed CSV into its table with COPY, naming the columns explicitly."""
    table = spec["table"]
    path = PROCESSED_DATA_DIR / f"{table}.csv"

    # sql.Identifier quotes table and column names safely
    query = sql.SQL("COPY {table} ({columns}) FROM STDIN WITH (FORMAT csv, HEADER true, ENCODING 'UTF8')").format(
        table=sql.Identifier(SCHEMA_NAME, table),
        columns=sql.SQL(", ").join(sql.Identifier(column) for column in spec["columns"]),
    )

    with open(path, "rb") as file, cursor.copy(query) as copy:
        while chunk := file.read(CHUNK_SIZE):
            copy.write(chunk)


def count_rows(cursor, table):
    cursor.execute(sql.SQL("SELECT count(*) FROM {}").format(sql.Identifier(SCHEMA_NAME, table)))
    return cursor.fetchone()[0]


def verify_row_counts(cursor, load_order, manifest):
    """Every table in the database must hold exactly the rows the pipeline recorded."""
    problems = []

    for spec in load_order:
        table = spec["table"]
        expected = manifest[f"{table}.csv"]["rows"]
        found = count_rows(cursor, table)
        if found != expected:
            problems.append(f"{table}: expected {expected:,} rows, database has {found:,}")
        else:
            logger.info("Verified %s: %s rows", table, f"{found:,}")

    if problems:
        raise RuntimeError("Row counts do not match the manifest:\n  - " + "\n  - ".join(problems))
