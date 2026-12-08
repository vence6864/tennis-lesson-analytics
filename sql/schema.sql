-- Tennis club lesson database (SQLite)

DROP TABLE IF EXISTS lessons;
DROP TABLE IF EXISTS coaches;
DROP TABLE IF EXISTS members;
DROP TABLE IF EXISTS lesson_types;

CREATE TABLE coaches (
    coach_id               INTEGER PRIMARY KEY,
    coach_name             TEXT NOT NULL,
    role                   TEXT NOT NULL,
    weekly_hours_available INTEGER NOT NULL
);

CREATE TABLE members (
    member_id   INTEGER PRIMARY KEY,
    age_group   TEXT NOT NULL,
    skill_level TEXT NOT NULL
);

CREATE TABLE lesson_types (
    lesson_type TEXT PRIMARY KEY,
    minutes     INTEGER NOT NULL,
    price       REAL NOT NULL,
    max_players INTEGER NOT NULL
);

CREATE TABLE lessons (
    lesson_id         INTEGER PRIMARY KEY,
    lesson_date       TEXT NOT NULL,      -- ISO date, YYYY-MM-DD
    start_time        TEXT NOT NULL,      -- HH:MM
    court             INTEGER NOT NULL,
    coach_id          INTEGER NOT NULL REFERENCES coaches(coach_id),
    member_id         INTEGER NOT NULL REFERENCES members(member_id),
    lesson_type       TEXT NOT NULL REFERENCES lesson_types(lesson_type),
    minutes           INTEGER NOT NULL,
    players           INTEGER NOT NULL,
    price_per_unit    REAL NOT NULL,
    revenue           REAL NOT NULL,
    booked_days_ahead INTEGER NOT NULL,
    status            TEXT NOT NULL CHECK (status IN ('Completed', 'Cancelled', 'No-Show')),
    rain_day          INTEGER NOT NULL
);

CREATE INDEX idx_lessons_date  ON lessons(lesson_date);
CREATE INDEX idx_lessons_coach ON lessons(coach_id);
