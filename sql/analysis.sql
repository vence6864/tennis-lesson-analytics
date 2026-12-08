-- Business questions answered with SQL.
-- Each query starts with a "-- name:" line; scripts/run_analysis.py runs them
-- one by one and saves each result to output/<name>.csv.

-- name: 01_season_kpis
-- Headline numbers for the season.
SELECT
    COUNT(*)                                                         AS lessons_booked,
    SUM(status = 'Completed')                                        AS lessons_completed,
    ROUND(100.0 * SUM(status = 'Cancelled') / COUNT(*), 1)           AS cancel_rate_pct,
    ROUND(100.0 * SUM(status = 'No-Show')   / COUNT(*), 1)           AS no_show_rate_pct,
    ROUND(SUM(CASE WHEN status = 'Completed' THEN revenue END), 0)   AS revenue_earned,
    ROUND(SUM(CASE WHEN status <> 'Completed' THEN revenue END), 0)  AS revenue_lost,
    COUNT(DISTINCT member_id)                                        AS active_members
FROM lessons;

-- name: 02_revenue_by_month
SELECT
    strftime('%Y-%m', lesson_date)                                   AS month,
    COUNT(*)                                                         AS lessons_booked,
    ROUND(SUM(CASE WHEN status = 'Completed' THEN revenue END), 0)   AS revenue_earned
FROM lessons
GROUP BY month
ORDER BY month;

-- name: 03_revenue_by_lesson_type
-- Which products earn the most, per lesson and per coaching hour?
SELECT
    l.lesson_type,
    COUNT(*)                                                              AS completed_lessons,
    ROUND(SUM(l.revenue), 0)                                              AS revenue,
    ROUND(AVG(l.revenue), 0)                                              AS avg_revenue_per_lesson,
    ROUND(SUM(l.revenue) / (SUM(l.minutes) / 60.0), 0)                    AS revenue_per_coach_hour,
    ROUND(100.0 * SUM(l.revenue) / (SELECT SUM(revenue) FROM lessons WHERE status = 'Completed'), 1)
                                                                          AS share_of_revenue_pct
FROM lessons l
WHERE l.status = 'Completed'
GROUP BY l.lesson_type
ORDER BY revenue DESC;

-- name: 04_coach_utilization
-- Booked hours vs. hours available over the 12-week season.
WITH season AS (
    SELECT (julianday(MAX(lesson_date)) - julianday(MIN(lesson_date)) + 1) / 7.0 AS weeks
    FROM lessons
),
taught AS (
    SELECT coach_id,
           SUM(minutes) / 60.0                                     AS hours_taught,
           SUM(revenue)                                            AS revenue
    FROM lessons
    WHERE status = 'Completed'
    GROUP BY coach_id
)
SELECT
    c.coach_name,
    c.role,
    ROUND(t.hours_taught, 0)                                                   AS hours_taught,
    ROUND(c.weekly_hours_available * s.weeks, 0)                               AS hours_available,
    ROUND(100.0 * t.hours_taught / (c.weekly_hours_available * s.weeks), 1)    AS utilization_pct,
    ROUND(t.revenue, 0)                                                        AS revenue,
    RANK() OVER (ORDER BY t.revenue DESC)                                      AS revenue_rank
FROM coaches c
JOIN taught t USING (coach_id)
CROSS JOIN season s
ORDER BY utilization_pct DESC;

-- name: 05_demand_by_day_and_hour
-- Booked lessons by weekday and start hour (feeds the heatmap).
SELECT
    CASE CAST(strftime('%w', lesson_date) AS INTEGER)
        WHEN 0 THEN 'Sun' WHEN 1 THEN 'Mon' WHEN 2 THEN 'Tue' WHEN 3 THEN 'Wed'
        WHEN 4 THEN 'Thu' WHEN 5 THEN 'Fri' ELSE 'Sat' END           AS weekday,
    CAST(substr(start_time, 1, 2) AS INTEGER)                        AS start_hour,
    COUNT(*)                                                         AS lessons_booked
FROM lessons
GROUP BY weekday, start_hour
ORDER BY weekday, start_hour;

-- name: 06_peak_vs_offpeak
-- How concentrated is demand? Share of bookings in the busiest windows.
SELECT
    CASE
        WHEN CAST(substr(start_time, 1, 2) AS INTEGER) BETWEEN 12 AND 15 THEN 'Midday (12-3 pm)'
        WHEN CAST(substr(start_time, 1, 2) AS INTEGER) < 12 THEN 'Morning (7-11 am)'
        ELSE 'Evening (4-7 pm)'
    END                                                              AS time_block,
    COUNT(*)                                                         AS lessons_booked,
    ROUND(100.0 * COUNT(*) / (SELECT COUNT(*) FROM lessons), 1)      AS share_pct,
    -- start hours in each block, used to compare bookings per available hour
    CASE
        WHEN CAST(substr(start_time, 1, 2) AS INTEGER) BETWEEN 12 AND 15 THEN 4
        WHEN CAST(substr(start_time, 1, 2) AS INTEGER) < 12 THEN 5
        ELSE 4
    END                                                              AS start_hours_in_block
FROM lessons
GROUP BY time_block
ORDER BY lessons_booked DESC;

-- name: 07_cancellations_by_lead_time
-- Do last-minute bookings cancel more? (rain days removed)
SELECT
    CASE
        WHEN booked_days_ahead <= 1  THEN '0-1 days'
        WHEN booked_days_ahead <= 3  THEN '2-3 days'
        WHEN booked_days_ahead <= 7  THEN '4-7 days'
        WHEN booked_days_ahead <= 13 THEN '8-13 days'
        ELSE '14+ days'
    END                                                              AS booked_ahead,
    MIN(booked_days_ahead)                                           AS sort_key,
    COUNT(*)                                                         AS lessons_booked,
    ROUND(100.0 * SUM(status = 'Cancelled') / COUNT(*), 1)           AS cancel_rate_pct,
    ROUND(100.0 * SUM(status = 'No-Show')   / COUNT(*), 1)           AS no_show_rate_pct
FROM lessons
WHERE rain_day = 0
GROUP BY booked_ahead
ORDER BY sort_key;

-- name: 08_rain_impact
SELECT
    CASE rain_day WHEN 1 THEN 'Rain-risk day' ELSE 'Normal day' END   AS day_type,
    COUNT(DISTINCT lesson_date)                                      AS days,
    COUNT(*)                                                         AS lessons_booked,
    ROUND(100.0 * SUM(status = 'Cancelled') / COUNT(*), 1)           AS cancel_rate_pct,
    ROUND(SUM(CASE WHEN status = 'Cancelled' THEN revenue END), 0)   AS revenue_cancelled
FROM lessons
GROUP BY rain_day;

-- name: 09_member_frequency
-- How many members are regulars? Revenue share of the top 20% of members.
WITH per_member AS (
    SELECT member_id,
           COUNT(*)      AS lessons,
           SUM(revenue)  AS revenue
    FROM lessons
    WHERE status = 'Completed'
    GROUP BY member_id
),
ranked AS (
    SELECT *, NTILE(5) OVER (ORDER BY revenue DESC) AS quintile
    FROM per_member
)
SELECT
    quintile                                                        AS member_quintile,
    COUNT(*)                                                        AS members,
    ROUND(AVG(lessons), 1)                                          AS avg_lessons,
    ROUND(SUM(revenue), 0)                                          AS revenue,
    ROUND(100.0 * SUM(revenue) / (SELECT SUM(revenue) FROM per_member), 1) AS share_of_revenue_pct
FROM ranked
GROUP BY quintile
ORDER BY quintile;

-- name: 10_age_group_mix
SELECT
    m.age_group,
    COUNT(*)                                                        AS completed_lessons,
    ROUND(SUM(l.revenue), 0)                                        AS revenue,
    ROUND(100.0 * SUM(l.revenue) / (SELECT SUM(revenue) FROM lessons WHERE status = 'Completed'), 1)
                                                                    AS share_of_revenue_pct
FROM lessons l
JOIN members m USING (member_id)
WHERE l.status = 'Completed'
GROUP BY m.age_group
ORDER BY revenue DESC;
