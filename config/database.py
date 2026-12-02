import os

from dotenv import load_dotenv

from config.paths import PROJECT_ROOT

# The schema (a named folder of tables) that sql/schema.sql creates
SCHEMA_NAME = "movie_intelligence"

REQUIRED_SETTINGS = ["DB_HOST", "DB_PORT", "DB_NAME", "DB_USER", "DB_PASSWORD"]


def get_connection_settings():
    """Read the database connection settings from the .env file in the project root.

    The password lives only in .env, which Git ignores. It is never written to the log.
    """
    load_dotenv(PROJECT_ROOT / ".env")

    missing = [name for name in REQUIRED_SETTINGS if not os.getenv(name)]
    if missing:
        raise RuntimeError(f"Missing settings in .env: {', '.join(missing)}")

    return {
        "host": os.environ["DB_HOST"],
        "port": int(os.environ["DB_PORT"]),
        "dbname": os.environ["DB_NAME"],
        "user": os.environ["DB_USER"],
        "password": os.environ["DB_PASSWORD"],
    }
