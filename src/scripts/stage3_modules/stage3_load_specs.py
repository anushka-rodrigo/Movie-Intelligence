# The tables in the order they must be loaded: every table comes AFTER the tables it points at
# (its foreign keys). This is the ER diagram read from the bottom up.
#
# "columns" are the database column names, in the SAME ORDER as the columns in the CSV file.
# The loader names the columns explicitly, so the order of the columns in the database table
# (which is the logical order of document 29) does not have to match the CSV.
#
# "csv_names" lists the few columns whose name in the CSV differs from the database name,
# because the CSV name is a reserved SQL word ("order") or a type name ("timestamp").

LOAD_ORDER = [
    # Lookup tables: nothing points out of them
    {"table": "spoken_languages", "columns": ["language_code", "language_name"]},
    {"table": "genres", "columns": ["genre_id", "genre_name"]},
    {"table": "keywords", "columns": ["keyword_id", "keyword_name"]},
    {"table": "people", "columns": ["person_id", "name"]},
    {"table": "production_companies", "columns": ["company_id", "company_name"]},
    {"table": "production_countries", "columns": ["country_code", "country_name"]},

    # The core table (points at spoken_languages)
    {
        "table": "movies",
        "columns": [
            "adult", "budget", "movie_id", "imdb_id", "original_language", "original_title",
            "overview", "popularity", "release_date", "revenue", "runtime", "status", "tagline",
            "title", "video", "vote_average", "vote_count", "budget_review", "revenue_review",
            "long_runtime", "vote_average_zero_with_votes", "collection_id", "collection_name",
        ],
    },

    # Link tables (point at movies and at a lookup table)
    {"table": "movie_genres", "columns": ["movie_id", "genre_id"]},
    {"table": "movie_keywords", "columns": ["movie_id", "keyword_id"]},
    {"table": "movie_production_companies", "columns": ["movie_id", "company_id"]},
    {"table": "movie_production_countries", "columns": ["movie_id", "country_code"]},
    {"table": "movie_spoken_languages", "columns": ["movie_id", "language_code"]},

    # Credit tables (point at movies and people)
    {
        "table": "movie_cast",
        "columns": ["credit_id", "movie_id", "person_id", "character", "cast_order", "gender"],
        "csv_names": {"cast_order": "order"},
    },
    {"table": "movie_crew", "columns": ["credit_id", "movie_id", "person_id", "department", "job", "gender"]},

    # The MovieLens side
    {"table": "movie_links", "columns": ["movielens_id", "imdb_id", "movie_id", "imdb_conflict"]},
    {
        "table": "movie_links_excluded",
        "columns": ["movielens_id", "imdb_id", "movie_id", "shared_tmdb_id", "exclusion_reason"],
    },
    {
        "table": "ratings",
        "columns": ["user_id", "movielens_id", "rating", "rated_at"],
        "csv_names": {"rated_at": "timestamp"},
    },
]


def expected_csv_header(spec):
    """The first line the CSV file must have, with the CSV names of the columns."""
    csv_names = spec.get("csv_names", {})
    return ",".join(csv_names.get(column, column) for column in spec["columns"])
