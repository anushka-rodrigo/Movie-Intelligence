import json
import logging

from config.paths import PROCESSED_DATA_DIR
from src.scripts.stage2_modules.stage2_fingerprint_data import calculate_sha256
from src.scripts.stage2_modules.stage2_load import MANIFEST_NAME
from src.scripts.stage3_modules.stage3_load_specs import expected_csv_header

logger = logging.getLogger(__name__)


class PrecheckError(Exception):
    """The processed files are not what the Stage 2 pipeline produced. Nothing was loaded."""


def check_processed_files(load_order):
    """Check every processed CSV BEFORE the database is touched.

    Each file must exist, have the expected header, and match the SHA-256 fingerprint that the
    Stage 2 pipeline recorded. Every problem is collected, so they can all be fixed in one go.
    Returns the manifest (rows and fingerprint per file) when everything is fine.
    """
    manifest_path = PROCESSED_DATA_DIR / MANIFEST_NAME
    if not manifest_path.exists():
        raise PrecheckError(
            f"{MANIFEST_NAME} is missing from {PROCESSED_DATA_DIR}. "
            "Run the Stage 2 pipeline first: python -m src.scripts.stage2_pipeline"
        )

    with open(manifest_path, "r", encoding="utf-8") as file:
        manifest = json.load(file)

    problems = []

    for spec in load_order:
        filename = f"{spec['table']}.csv"
        path = PROCESSED_DATA_DIR / filename

        if filename not in manifest:
            problems.append(f"{filename}: not listed in {MANIFEST_NAME}")
            continue

        if not path.exists():
            problems.append(f"{filename}: file is missing")
            continue

        with open(path, "r", encoding="utf-8") as file:
            header = file.readline().strip()
        if header != expected_csv_header(spec):
            problems.append(
                f"{filename}: unexpected columns. Expected '{expected_csv_header(spec)}', found '{header}'"
            )

        logger.info("Checking fingerprint of %s", filename)
        if calculate_sha256(path) != manifest[filename]["sha256"]:
            problems.append(
                f"{filename}: fingerprint does not match the manifest "
                "(the file changed after the pipeline wrote it)"
            )

    if problems:
        details = "\n  - ".join(problems)
        raise PrecheckError(
            f"{len(problems)} problem(s) found. No data was loaded and the database was not touched.\n"
            f"  - {details}\n"
            "To fix this, re-run the Stage 2 pipeline: python -m src.scripts.stage2_pipeline"
        )

    return manifest
