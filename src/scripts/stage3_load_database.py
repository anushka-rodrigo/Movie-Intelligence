import logging
import sys
import time

import psycopg

from config.database import get_connection_settings
from config.logging_config import setup_logging
from config.paths import SQL_DIR
from src.scripts.stage3_modules.stage3_database import copy_csv, run_sql_file, verify_row_counts
from src.scripts.stage3_modules.stage3_load_specs import LOAD_ORDER
from src.scripts.stage3_modules.stage3_precheck import PrecheckError, check_processed_files


def main():
    setup_logging("stage3_load.log")
    logger = logging.getLogger(__name__)
    started = time.time()

    logger.info("Starting Stage 3 database load.")

    # 1. Check the files. The database is not touched until every file is fine.
    try:
        manifest = check_processed_files(LOAD_ORDER)
    except PrecheckError as error:
        logger.error("Pre-check failed.\n%s", error)
        sys.exit(1)

    # 2. Everything below happens in ONE transaction: it is committed only if every step works.
    #    If any step fails, the whole transaction is rolled back and the database stays as it was.
    try:
        settings = get_connection_settings()
        with psycopg.connect(**settings) as connection:
            with connection.cursor() as cursor:
                logger.info("Rebuilding the schema from sql/schema.sql")
                run_sql_file(cursor, SQL_DIR / "schema.sql")

                for spec in LOAD_ORDER:
                    table_started = time.time()
                    copy_csv(cursor, spec)
                    logger.info("Loaded %s in %.1f seconds", spec["table"], time.time() - table_started)

                logger.info("Verifying row counts against the manifest.")
                verify_row_counts(cursor, LOAD_ORDER, manifest)
        # Leaving the "with psycopg.connect" block above is what commits the transaction.

        logger.info("Stage 3 database load completed in %.0f seconds.", time.time() - started)

    except Exception:
        logger.exception("Stage 3 database load failed. The transaction was rolled back, the database is unchanged.")
        sys.exit(1)


if __name__ == "__main__":
    main()
