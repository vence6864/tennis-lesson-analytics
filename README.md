# Tennis Club Lesson Operations Analysis

**Tools:** SQL (SQLite) · R (ggplot2, dplyr, DBI) · Python (pandas)

A private club runs a 12-week summer lesson program with four coaches, six courts and five lesson types. I asked one business question: **where is the program leaving money and court time on the table, and what should the club change next season?**

I built a relational database, answered the question with SQL, and turned the results into charts in R.

> **About the data:** the dataset is **simulated**. I work in racquets operations at a private club, and I modeled the schedule, lesson types and member mix on how a real seasonal program runs. No real members, coaches or prices are included. The workflow is the same one I would run on real booking exports.

---

## Key findings

| Metric | Result |
| --- | --- |
| Lessons booked | 1,782 |
| Revenue earned | $224,410 |
| Revenue lost to cancellations and no-shows | $29,360 (11.6% of booked value) |
| Coach utilization | 87% to 93% of available hours |
| Revenue from the top 20% of members | 48.6% |

### 1. Midday courts are nearly empty
Only **9%** of lessons start between noon and 3 pm. The five morning start hours carry **57%** of bookings.

![Demand heatmap](figures/01_demand_heatmap.png)

### 2. Clinics earn the most per coaching hour
A junior clinic earns **$206 per coach hour**. A one-hour private lesson earns **$110**.

![Revenue per coach hour](figures/02_revenue_per_coach_hour.png)

### 3. Last-minute bookings cancel more
Lessons booked the same day or the day before cancel **10.0%** of the time. Lessons booked two or more days ahead cancel **3.9%** of the time. Rain days are excluded.

![Cancellations by lead time](figures/03_cancellations_by_lead_time.png)

### 4. Rain is the single biggest loss
Six rain-risk days had a **44%** cancellation rate and cost **$8,810**, about 30% of all lost revenue.

![Weekly revenue](figures/04_weekly_revenue.png)

---
## Data and methods

The dataset is simulated with `scripts/generate_data.py` (random seed 2026), so anyone can rebuild the exact same data and results. The assumptions below are based on how a seasonal private-club lesson program typically runs.

| Assumption | Value used |
| --- | --- |
| Season | June 8 to August 30, 2026 (12 weeks), 6 courts |
| Coaches | 4, available 30 to 40 hours per week |
| Prices | Private 60 min $110, Private 30 min $60, Semi-private $140, Adult clinic $45 per player, Junior clinic $35 per player |
| Members | 420, from juniors to seniors aged 70+ |
| Demand | About 23 lessons a day; busiest in July, slower after August 20; morning and late-afternoon peaks; less midday play in July heat |
| Cancellations | 5% base rate, higher for same-day or next-day bookings, much higher on rain days (about 1 day in 11) |

### Limitations

- The patterns in the results come from these assumptions. The project shows that the SQL and R workflow can find and measure these patterns. It is not evidence about any real club.
- Prices and demand vary by club and region.
- Weather is a simple yes-or-no rain flag, not real forecast data.

The next step is to run the same pipeline on an anonymized export of real booking data.
## Recommendations

1. **Fill midday with lower-priced group formats.** Add a noon junior clinic block or a midday cardio-tennis clinic. Coaches are already at 87% to 93% utilization, so new demand should go to empty hours, not peak hours.
2. **Grow clinics before adding private lessons.** Each clinic hour earns up to 1.9 times more than a private hour.
3. **Add a 24-hour cancellation policy for short-notice bookings.** Same-day and next-day lessons cancel at 2.5 times the normal rate.
4. **Create a rain plan.** Offer automatic rescheduling or indoor ball-machine sessions so rain days are moved, not lost.
5. **Protect the regulars.** The top 20% of members bring in almost half of revenue. A season package or loyalty perk keeps them.

---

## Project structure

```
tennis-lesson-analytics/
├── data/            simulated CSVs and the SQLite database
├── sql/
│   ├── schema.sql   table design: lessons, coaches, members, lesson_types
│   └── analysis.sql 10 business queries (CTEs, window functions, CASE logic)
├── scripts/
│   ├── generate_data.py   builds the simulated season
│   └── run_analysis.py    loads the database and runs every query
├── R/visualize.R    queries the database from R and draws the charts
├── output/          one CSV per SQL query
└── figures/         charts used in this README
```

## SQL techniques used

- Relational schema with primary keys, foreign keys and a CHECK constraint
- Aggregations with `GROUP BY` and conditional sums (`SUM(status = 'Completed')`)
- Common table expressions (`WITH`) for multi-step logic
- Window functions: `RANK()` for coach revenue and `NTILE(5)` for member quintiles
- `CASE` expressions to bucket times of day and booking lead time
- Date functions to group by month, weekday and week

## How to run it

```bash
pip install -r requirements.txt
python scripts/generate_data.py      # creates data/*.csv
python scripts/run_analysis.py       # builds data/club_lessons.db and output/*.csv
Rscript R/visualize.R                # saves figures/*.png
```

R packages: `DBI`, `RSQLite`, `dplyr`, `ggplot2`, `scales`.

## Next steps

- Replace the simulated data with an anonymized export of a real season.
- Build an interactive dashboard in Tableau or Power BI.
- Forecast weekly lesson demand to plan coach schedules.

---

**Vence N'tcha** · MBA candidate, Data Analytics Specialization, Indiana Wesleyan University · [letsgovence.com](https://letsgovence.com)
