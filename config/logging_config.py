import logging
from config.paths import LOG_DIR


def setup_logging(log_name="stage2_etl.log"):
    LOG_DIR.mkdir(parents=True, exist_ok=True)

    log_file = LOG_DIR / log_name

    logging.basicConfig(
        level=logging.INFO,
        format="%(asctime)s | %(levelname)s | %(name)s | %(message)s",
        handlers=[
            logging.FileHandler(log_file, encoding="utf-8"),
            logging.StreamHandler()
        ],
        force=True
    )
