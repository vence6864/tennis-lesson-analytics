"""
Generate a simulated summer of tennis lesson bookings at a private club.

The data is SIMULATED. It is modeled on how a seasonal club racquets program
runs (coaches, lesson types, time slots, member ages), but it contains no real
members, coaches or prices.

Output: data/lessons.csv, data/coaches.csv, data/members.csv
"""

from pathlib import Path
import random
from datetime import date, timedelta

import numpy as np
import pandas as pd

SEED = 2026
rng = np.random.default_rng(SEED)
random.seed(SEED)

ROOT = Path(__file__).resolve().parents[1]
DATA = ROOT / "data"
DATA.mkdir(exist_ok=True)

SEASON_START = date(2026, 6, 8)
SEASON_END = date(2026, 8, 30)
HOURS = list(range(7, 20))  # first lesson 7:00, last start 19:00
COURTS = 6

# ---------------------------------------------------------------- coaches
coaches = pd.DataFrame(
    {
        "coach_id": [1, 2, 3, 4],
        "coach_name": ["Coach A", "Coach B", "Coach C", "Coach D"],
        "role": ["Head Pro", "Assistant Pro", "Assistant Pro", "Junior Instructor"],
        "weekly_hours_available": [40, 38, 38, 30],
    }
)

# ---------------------------------------------------------------- lesson types
lesson_types = pd.DataFrame(
    {
        "lesson_type": ["Private 60", "Private 30", "Semi-Private", "Adult Clinic", "Junior Clinic"],
        "minutes": [60, 30, 60, 90, 60],
        "price": [110, 60, 140, 45, 35],  # clinic prices are per player
        "max_players": [1, 1, 2, 8, 10],
    }
)

# ---------------------------------------------------------------- members
N_MEMBERS = 420
age_groups = ["Junior (5-12)", "Teen (13-17)", "Adult (18-49)", "Adult (50-69)", "Senior (70+)"]
age_weights = [0.22, 0.13, 0.25, 0.27, 0.13]
members = pd.DataFrame(
    {
        "member_id": np.arange(1001, 1001 + N_MEMBERS),
        "age_group": rng.choice(age_groups, size=N_MEMBERS, p=age_weights),
        "skill_level": rng.choice(["Beginner", "Intermediate", "Advanced"], size=N_MEMBERS, p=[0.35, 0.45, 0.20]),
    }
)
# how often each member books: a few heavy users, many light users
members["activity"] = rng.gamma(shape=1.2, scale=1.0, size=N_MEMBERS)


def hour_weight(day: date, hour: int, junior: bool) -> float:
    """Relative demand for a lesson start time."""
    weekend = day.weekday() >= 5
    if junior:
        # juniors: morning camp-style hours, plus late afternoon
        base = {8: 1.0, 9: 2.2, 10: 2.4, 11: 1.6, 16: 1.4, 17: 1.2}.get(hour, 0.15)
    else:
        if weekend:
            base = {7: 0.8, 8: 2.0, 9: 2.6, 10: 2.4, 11: 1.6, 12: 0.6, 16: 0.9, 17: 1.0}.get(hour, 0.35)
        else:
            base = {7: 1.6, 8: 1.8, 9: 1.5, 10: 1.1, 11: 0.8, 12: 0.4, 13: 0.3,
                    14: 0.3, 15: 0.5, 16: 1.1, 17: 1.8, 18: 1.6, 19: 0.7}.get(hour, 0.3)
    # July heat pushes people away from midday
    if day.month == 7 and 12 <= hour <= 15:
        base *= 0.6
    return base


# ---------------------------------------------------------------- bookings
rows = []
lesson_id = 1
day = SEASON_START
member_p = (members["activity"] / members["activity"].sum()).to_numpy()
junior_mask = members["age_group"].isin(["Junior (5-12)", "Teen (13-17)"]).to_numpy()

while day <= SEASON_END:
    # season ramps up in June, peaks in July, tails off late August
    season_factor = {6: 0.8, 7: 1.15, 8: 1.0}[day.month]
    if day >= date(2026, 8, 20):
        season_factor = 0.7
    rainy = rng.random() < 0.09  # roughly 1 day in 11 is a washout risk
    n_lessons = int(rng.poisson(23 * season_factor))

    for _ in range(n_lessons):
        lt = lesson_types.sample(1, weights=[0.36, 0.12, 0.12, 0.18, 0.22], random_state=int(rng.integers(1e9))).iloc[0]
        is_junior_lesson = lt["lesson_type"] == "Junior Clinic"

        weights = np.array([hour_weight(day, h, is_junior_lesson) for h in HOURS])
        hour = int(rng.choice(HOURS, p=weights / weights.sum()))
        minute = 30 if (lt["minutes"] == 30 and rng.random() < 0.5) else 0

        # who books: juniors book junior clinics, adults book the rest
        pool = junior_mask if is_junior_lesson else ~junior_mask
        p = member_p * pool
        member_id = int(rng.choice(members["member_id"], p=p / p.sum()))

        # coach assignment: head pro takes more privates, junior instructor more clinics
        if is_junior_lesson:
            coach_id = int(rng.choice([2, 3, 4], p=[0.2, 0.3, 0.5]))
        elif lt["lesson_type"].startswith("Private"):
            coach_id = int(rng.choice([1, 2, 3, 4], p=[0.42, 0.26, 0.24, 0.08]))
        else:
            coach_id = int(rng.choice([1, 2, 3, 4], p=[0.25, 0.30, 0.30, 0.15]))

        players = int(lt["max_players"]) if lt["max_players"] <= 2 else int(
            np.clip(rng.binomial(lt["max_players"], 0.6 if is_junior_lesson else 0.55), 2, lt["max_players"])
        )
        revenue = float(lt["price"] * (players if lt["lesson_type"].endswith("Clinic") else 1))

        lead_days = int(np.clip(rng.exponential(4.5), 0, 30))

        # status: short-notice bookings cancel more, rain cancels outdoor play
        cancel_p = 0.05 + (0.06 if lead_days <= 1 else 0) + (0.35 if rainy else 0)
        no_show_p = 0.02 + (0.03 if lead_days >= 14 else 0)
        r = rng.random()
        status = "Cancelled" if r < cancel_p else ("No-Show" if r < cancel_p + no_show_p else "Completed")

        rows.append(
            {
                "lesson_id": lesson_id,
                "lesson_date": day.isoformat(),
                "start_time": f"{hour:02d}:{minute:02d}",
                "court": int(rng.integers(1, COURTS + 1)),
                "coach_id": coach_id,
                "member_id": member_id,
                "lesson_type": lt["lesson_type"],
                "minutes": int(lt["minutes"]),
                "players": players,
                "price_per_unit": float(lt["price"]),
                "revenue": revenue,
                "booked_days_ahead": lead_days,
                "status": status,
                "rain_day": int(rainy),
            }
        )
        lesson_id += 1
    day += timedelta(days=1)

lessons = pd.DataFrame(rows)

lessons.to_csv(DATA / "lessons.csv", index=False)
coaches.to_csv(DATA / "coaches.csv", index=False)
members.drop(columns="activity").to_csv(DATA / "members.csv", index=False)
lesson_types.to_csv(DATA / "lesson_types.csv", index=False)

print(f"Wrote {len(lessons):,} lessons, {len(members)} members, {len(coaches)} coaches to {DATA}")
