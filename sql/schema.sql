-- =====================================================================
-- Movie Intelligence: PostgreSQL schema
-- Stage 3: Design the PostgreSQL Database
--
-- Builds the whole schema from scratch. Safe to run again at any time:
-- it drops the schema first, then recreates every table.
-- Source of truth for the design: documents 29, 30 and 31.
--
-- NOTE: indexes that are built AFTER loading (decision D27) are not here;
-- they live in sql/indexes.sql. Only the indexes that PostgreSQL creates
-- automatically (primary keys and UNIQUE constraints) exist after this file.
-- =====================================================================

-- ---------------------------------------------------------------------
-- 0. Start from a clean schema
--    DROP ... CASCADE deletes everything inside the schema. That is safe
--    here because the data can always be reloaded from data/processed.
-- ---------------------------------------------------------------------
DROP SCHEMA IF EXISTS movie_intelligence CASCADE;
CREATE SCHEMA movie_intelligence;

-- Every table below is created inside this schema (for this session only)
SET search_path TO movie_intelligence;


-- =====================================================================
-- 1. LOOKUP TABLES (small tables of ids and names; nothing points out of them)
-- =====================================================================

CREATE TABLE spoken_languages (
    language_code  TEXT  NOT NULL,
    language_name  TEXT,                       -- 59 of 133 names are missing
    CONSTRAINT pk_spoken_languages PRIMARY KEY (language_code)
);

CREATE TABLE genres (
    genre_id    INTEGER  NOT NULL,
    genre_name  TEXT     NOT NULL,
    CONSTRAINT pk_genres PRIMARY KEY (genre_id),
    CONSTRAINT uq_genres_genre_name UNIQUE (genre_name)
);

CREATE TABLE keywords (
    keyword_id    INTEGER  NOT NULL,
    keyword_name  TEXT     NOT NULL,
    CONSTRAINT pk_keywords PRIMARY KEY (keyword_id),
    CONSTRAINT uq_keywords_keyword_name UNIQUE (keyword_name)
);

CREATE TABLE people (
    person_id  INTEGER  NOT NULL,
    name       TEXT     NOT NULL,              -- not unique: different people share names
    CONSTRAINT pk_people PRIMARY KEY (person_id)
);

CREATE TABLE production_companies (
    company_id    INTEGER  NOT NULL,
    company_name  TEXT     NOT NULL,           -- not unique
    CONSTRAINT pk_production_companies PRIMARY KEY (company_id)
);

CREATE TABLE production_countries (
    country_code  TEXT  NOT NULL,              -- includes 'NA' (Namibia): it is text, not missing
    country_name  TEXT  NOT NULL,              -- not unique: CD and CG are both "Congo"
    CONSTRAINT pk_production_countries PRIMARY KEY (country_code)
);


-- =====================================================================
-- 2. THE CORE TABLE
--    Column order here is the logical order of document 29. It is NOT the
--    order of the columns in movies.csv, so the loader must name the
--    columns explicitly.
-- =====================================================================

CREATE TABLE movies (
    movie_id                      INTEGER           NOT NULL,   -- TMDB id
    imdb_id                       TEXT,                         -- 17 missing; several NULLs are allowed under UNIQUE
    title                         TEXT              NOT NULL,
    original_title                TEXT              NOT NULL,
    original_language             TEXT,
    overview                      TEXT,
    tagline                       TEXT,
    status                        TEXT,
    release_date                  DATE,
    runtime                       SMALLINT,
    budget                        BIGINT,
    revenue                       BIGINT,
    popularity                    DOUBLE PRECISION  NOT NULL,
    vote_average                  NUMERIC(3,1),
    vote_count                    INTEGER           NOT NULL,
    adult                         BOOLEAN           NOT NULL,
    video                         BOOLEAN           NOT NULL,
    collection_id                 INTEGER,
    collection_name               TEXT,
    budget_review                 BOOLEAN           NOT NULL,
    revenue_review                BOOLEAN           NOT NULL,
    long_runtime                  BOOLEAN           NOT NULL,
    vote_average_zero_with_votes  BOOLEAN           NOT NULL,

    CONSTRAINT pk_movies PRIMARY KEY (movie_id),
    CONSTRAINT uq_movies_imdb_id UNIQUE (imdb_id),
    CONSTRAINT fk_movies_original_language
        FOREIGN KEY (original_language) REFERENCES spoken_languages (language_code)
        ON DELETE RESTRICT,
    CONSTRAINT ck_movies_status
        CHECK (status IN ('Released', 'Rumored', 'Post Production', 'In Production', 'Planned', 'Canceled')),
    CONSTRAINT ck_movies_runtime       CHECK (runtime > 0),
    CONSTRAINT ck_movies_budget        CHECK (budget > 0),
    CONSTRAINT ck_movies_revenue       CHECK (revenue > 0),
    CONSTRAINT ck_movies_popularity    CHECK (popularity >= 0),
    CONSTRAINT ck_movies_vote_average  CHECK (vote_average BETWEEN 0 AND 10),
    CONSTRAINT ck_movies_vote_count    CHECK (vote_count >= 0),
    -- a collection id and a collection name are either both present or both missing
    CONSTRAINT ck_movies_collection
        CHECK ((collection_id IS NULL) = (collection_name IS NULL))
);


-- =====================================================================
-- 3. LINK TABLES (many-to-many between movies and a lookup table)
--    Deleting a movie removes its link rows (CASCADE).
--    Deleting a lookup row that is still used is refused (RESTRICT).
-- =====================================================================

CREATE TABLE movie_genres (
    movie_id  INTEGER  NOT NULL,
    genre_id  INTEGER  NOT NULL,
    CONSTRAINT pk_movie_genres PRIMARY KEY (movie_id, genre_id),
    CONSTRAINT fk_movie_genres_movie
        FOREIGN KEY (movie_id) REFERENCES movies (movie_id) ON DELETE CASCADE,
    CONSTRAINT fk_movie_genres_genre
        FOREIGN KEY (genre_id) REFERENCES genres (genre_id) ON DELETE RESTRICT
);

CREATE TABLE movie_keywords (
    movie_id    INTEGER  NOT NULL,
    keyword_id  INTEGER  NOT NULL,
    CONSTRAINT pk_movie_keywords PRIMARY KEY (movie_id, keyword_id),
    CONSTRAINT fk_movie_keywords_movie
        FOREIGN KEY (movie_id) REFERENCES movies (movie_id) ON DELETE CASCADE,
    CONSTRAINT fk_movie_keywords_keyword
        FOREIGN KEY (keyword_id) REFERENCES keywords (keyword_id) ON DELETE RESTRICT
);

CREATE TABLE movie_production_companies (
    movie_id    INTEGER  NOT NULL,
    company_id  INTEGER  NOT NULL,
    CONSTRAINT pk_movie_production_companies PRIMARY KEY (movie_id, company_id),
    CONSTRAINT fk_movie_production_companies_movie
        FOREIGN KEY (movie_id) REFERENCES movies (movie_id) ON DELETE CASCADE,
    CONSTRAINT fk_movie_production_companies_company
        FOREIGN KEY (company_id) REFERENCES production_companies (company_id) ON DELETE RESTRICT
);

CREATE TABLE movie_production_countries (
    movie_id      INTEGER  NOT NULL,
    country_code  TEXT     NOT NULL,
    CONSTRAINT pk_movie_production_countries PRIMARY KEY (movie_id, country_code),
    CONSTRAINT fk_movie_production_countries_movie
        FOREIGN KEY (movie_id) REFERENCES movies (movie_id) ON DELETE CASCADE,
    CONSTRAINT fk_movie_production_countries_country
        FOREIGN KEY (country_code) REFERENCES production_countries (country_code) ON DELETE RESTRICT
);

CREATE TABLE movie_spoken_languages (
    movie_id       INTEGER  NOT NULL,
    language_code  TEXT     NOT NULL,
    CONSTRAINT pk_movie_spoken_languages PRIMARY KEY (movie_id, language_code),
    CONSTRAINT fk_movie_spoken_languages_movie
        FOREIGN KEY (movie_id) REFERENCES movies (movie_id) ON DELETE CASCADE,
    CONSTRAINT fk_movie_spoken_languages_language
        FOREIGN KEY (language_code) REFERENCES spoken_languages (language_code) ON DELETE RESTRICT
);


-- =====================================================================
-- 4. CREDIT TABLES (one row per credit, each with its own TMDB credit id)
--    The csv columns "order" is called cast_order here, because ORDER is a
--    reserved SQL word.
-- =====================================================================

CREATE TABLE movie_cast (
    credit_id   TEXT      NOT NULL,
    movie_id    INTEGER   NOT NULL,
    person_id   INTEGER   NOT NULL,
    character   TEXT,                           -- 25,767 missing
    cast_order  SMALLINT  NOT NULL,
    gender      SMALLINT,                       -- 1 or 2; "not specified" is stored as missing
    CONSTRAINT pk_movie_cast PRIMARY KEY (credit_id),
    CONSTRAINT fk_movie_cast_movie
        FOREIGN KEY (movie_id) REFERENCES movies (movie_id) ON DELETE CASCADE,
    CONSTRAINT fk_movie_cast_person
        FOREIGN KEY (person_id) REFERENCES people (person_id) ON DELETE RESTRICT,
    CONSTRAINT ck_movie_cast_cast_order CHECK (cast_order >= 0),
    CONSTRAINT ck_movie_cast_gender     CHECK (gender IN (1, 2))
);

CREATE TABLE movie_crew (
    credit_id   TEXT      NOT NULL,
    movie_id    INTEGER   NOT NULL,
    person_id   INTEGER   NOT NULL,
    department  TEXT      NOT NULL,
    job         TEXT      NOT NULL,
    gender      SMALLINT,
    CONSTRAINT pk_movie_crew PRIMARY KEY (credit_id),
    CONSTRAINT fk_movie_crew_movie
        FOREIGN KEY (movie_id) REFERENCES movies (movie_id) ON DELETE CASCADE,
    CONSTRAINT fk_movie_crew_person
        FOREIGN KEY (person_id) REFERENCES people (person_id) ON DELETE RESTRICT,
    CONSTRAINT ck_movie_crew_gender CHECK (gender IN (1, 2))
);


-- =====================================================================
-- 5. THE MOVIELENS SIDE
-- =====================================================================

-- The trusted bridge: one MovieLens id per movie
CREATE TABLE movie_links (
    movielens_id   INTEGER  NOT NULL,
    imdb_id        TEXT     NOT NULL,
    movie_id       INTEGER  NOT NULL,
    imdb_conflict  BOOLEAN  NOT NULL,
    CONSTRAINT pk_movie_links PRIMARY KEY (movielens_id),
    CONSTRAINT uq_movie_links_imdb_id  UNIQUE (imdb_id),
    CONSTRAINT uq_movie_links_movie_id UNIQUE (movie_id),
    CONSTRAINT fk_movie_links_movie
        FOREIGN KEY (movie_id) REFERENCES movies (movie_id) ON DELETE CASCADE
);

-- Quarantine: mappings that cannot be trusted.
-- Deliberately NO foreign keys: 161 of its TMDB ids do not exist in movies.
CREATE TABLE movie_links_excluded (
    movielens_id      INTEGER  NOT NULL,
    imdb_id           TEXT     NOT NULL,
    movie_id          INTEGER  NOT NULL,
    shared_tmdb_id    BOOLEAN  NOT NULL,
    exclusion_reason  TEXT     NOT NULL,
    CONSTRAINT pk_movie_links_excluded PRIMARY KEY (movielens_id),
    CONSTRAINT ck_movie_links_excluded_reason
        CHECK (exclusion_reason IN ('shared_tmdb_id', 'tmdb_id_not_in_metadata'))
);

-- 26 million rows.
-- Deliberately NO foreign keys: 52,160 ratings have no safe bridge row, and
-- there is no users table. The csv column "timestamp" is called rated_at here.
-- rated_at is UTC (TIMESTAMP, not TIMESTAMPTZ).
CREATE TABLE ratings (
    user_id       INTEGER       NOT NULL,
    movielens_id  INTEGER       NOT NULL,
    rating        NUMERIC(2,1)  NOT NULL,
    rated_at      TIMESTAMP     NOT NULL,
    CONSTRAINT pk_ratings PRIMARY KEY (user_id, movielens_id),
    CONSTRAINT ck_ratings_rating CHECK (rating BETWEEN 0.5 AND 5.0)
);


-- =====================================================================
-- 6. Confirmation: this should list 17 tables
-- =====================================================================
SELECT table_name
FROM information_schema.tables
WHERE table_schema = 'movie_intelligence'
ORDER BY table_name;