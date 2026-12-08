"""
Build the SQLite database from the CSVs, then run every query in sql/analysis.sql
and save each result to output/<query name>.csv.

Usage:  python scripts/run_analysis.py
"""

from pathlib import Path
import re
import sqlite3

import pandas as pd

ROOT = Path(__file__).resolve().parents[1]
DATA, SQL, OUT = ROOT / "data", ROOT / "sql", ROOT / "output"
OUT.mkdir(exist_ok=True)
DB_PATH = DATA / "club_lessons.db"


def build_database() -> sqlite3.Connection:
    if DB_PATH.exists():
        DB_PATH.unlink()
    con = sqlite3.connect(DB_PATH)
    con.executescript((SQL / "schema.sql").read_text())
    for table in ["coaches", "members", "lesson_types", "lessons"]:
        df = pd.read_csv(DATA / f"{table}.csv")
        df.to_sql(table, con, if_exists="append", index=False)
    con.commit()
    return con


def split_queries(sql_text: str) -> dict[str, str]:
    """Split analysis.sql into {name: query} using '-- name:' markers."""
    parts = re.split(r"^-- name:\s*(\S+)\s*$", sql_text, flags=re.MULTILINE)
    return {parts[i]: parts[i + 1].strip() for i in range(1, len(parts), 2)}


def main() -> None:
    con = build_database()
    queries = split_queries((SQL / "analysis.sql").read_text())
    for name, query in queries.items():
        result = pd.read_sql_query(query, con)
        result.to_csv(OUT / f"{name}.csv", index=False)
        print(f"\n=== {name} ===")
        print(result.to_string(index=False))
    con.close()


if __name__ == "__main__":
    main()
