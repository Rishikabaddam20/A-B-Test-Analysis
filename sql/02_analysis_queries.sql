-- ============================================================
-- A/B Test Analysis Queries
-- Run these in order; each query answers a specific business
-- question. Comments explain the DA thinking behind each one.
-- ============================================================

-- ── 0. Data quality check ─────────────────────────────────────────────────
-- Always validate before analysis: check for duplicates, nulls, anomalies.

-- 0a. Row counts and anomaly flag check
SELECT
    experiment_group,
    COUNT(*)                                    AS total_users,
    SUM(is_anomaly)                             AS anomaly_users,
    ROUND(100.0 * SUM(is_anomaly) / COUNT(*), 2) AS anomaly_pct
FROM ab_test_events
GROUP BY experiment_group;

-- 0b. Check for group imbalance (should be ~50/50)
SELECT
    experiment_group,
    COUNT(*)                                              AS users,
    ROUND(100.0 * COUNT(*) / SUM(COUNT(*)) OVER (), 2)   AS pct_of_total
FROM ab_test_events
WHERE is_anomaly = 0
GROUP BY experiment_group;

-- 0c. Date range of experiment
SELECT
    MIN(date) AS experiment_start,
    MAX(date) AS experiment_end,
    COUNT(DISTINCT date) AS days_running
FROM ab_test_events;


-- ── 1. Primary Metric: Conversion Rate ────────────────────────────────────
-- The single most important metric for this experiment.

SELECT
    experiment_group,
    COUNT(*)                                              AS total_users,
    SUM(converted)                                        AS conversions,
    ROUND(100.0 * SUM(converted) / COUNT(*), 2)          AS conversion_rate_pct,
    -- Absolute lift vs Control (using window function)
    ROUND(
        100.0 * SUM(converted) / COUNT(*) -
        FIRST_VALUE(100.0 * SUM(converted) / COUNT(*))
            OVER (ORDER BY experiment_group ROWS BETWEEN UNBOUNDED PRECEDING AND UNBOUNDED FOLLOWING),
        2
    )                                                     AS absolute_lift_pp
FROM ab_test_events
WHERE is_anomaly = 0
GROUP BY experiment_group;


-- ── 2. Revenue Metrics ────────────────────────────────────────────────────
-- Revenue per user (RPU) = total revenue / all users (not just converters).
-- This is the correct DA metric — averages over converters only inflate the number.

SELECT
    experiment_group,
    COUNT(*)                                              AS total_users,
    SUM(converted)                                        AS converters,
    ROUND(SUM(revenue), 2)                                AS total_revenue,
    ROUND(SUM(revenue) / COUNT(*), 2)                     AS revenue_per_user,
    ROUND(SUM(revenue) / NULLIF(SUM(converted), 0), 2)    AS avg_order_value
FROM ab_test_events
WHERE is_anomaly = 0
GROUP BY experiment_group;


-- ── 3. Session Duration ───────────────────────────────────────────────────
-- Lower session duration in Treatment = simplified checkout working as intended.

SELECT
    experiment_group,
    ROUND(AVG(session_duration), 1)              AS avg_session_sec,
    ROUND(AVG(session_duration) / 60.0, 2)       AS avg_session_min,
    MIN(session_duration)                        AS min_sec,
    MAX(session_duration)                        AS max_sec
FROM ab_test_events
WHERE is_anomaly = 0
GROUP BY experiment_group;


-- ── 4. Conversion Rate by Device ─────────────────────────────────────────
-- Segment analysis: did the treatment work equally well across devices?
-- Key interview topic — shows you think beyond the headline number.

SELECT
    device,
    experiment_group,
    COUNT(*)                                              AS users,
    SUM(converted)                                        AS conversions,
    ROUND(100.0 * SUM(converted) / COUNT(*), 2)          AS conversion_rate_pct
FROM ab_test_events
WHERE is_anomaly = 0
GROUP BY device, experiment_group
ORDER BY device, experiment_group;


-- ── 5. Conversion Rate by Traffic Source ─────────────────────────────────
-- Which acquisition channels benefit most from the new checkout?

SELECT
    traffic_source,
    experiment_group,
    COUNT(*)                                              AS users,
    ROUND(100.0 * SUM(converted) / COUNT(*), 2)          AS conversion_rate_pct,
    ROUND(SUM(revenue) / COUNT(*), 2)                     AS revenue_per_user
FROM ab_test_events
WHERE is_anomaly = 0
GROUP BY traffic_source, experiment_group
ORDER BY traffic_source, experiment_group;


-- ── 6. Daily Trend — Conversion Rate Over Time ───────────────────────────
-- Check for novelty effect: if Treatment CVR drops over time,
-- the initial lift may not be sustainable.

SELECT
    date,
    experiment_group,
    COUNT(*)                                     AS daily_users,
    SUM(converted)                               AS daily_conversions,
    ROUND(100.0 * SUM(converted) / COUNT(*), 2) AS daily_cvr_pct
FROM ab_test_events
WHERE is_anomaly = 0
GROUP BY date, experiment_group
ORDER BY date, experiment_group;


-- ── 7. Weekly Cumulative Conversion Rate (SRM check) ─────────────────────
-- Sample Ratio Mismatch: each week's group sizes should remain ~50/50.
-- A widening imbalance suggests a bug in the assignment mechanism.

SELECT
    week,
    experiment_group,
    COUNT(*)                                              AS weekly_users,
    ROUND(100.0 * COUNT(*) / SUM(COUNT(*)) OVER (PARTITION BY week), 2) AS group_share_pct,
    ROUND(100.0 * SUM(converted) / COUNT(*), 2)          AS weekly_cvr_pct,
    ROUND(SUM(revenue) / COUNT(*), 2)                     AS weekly_rpu
FROM ab_test_events
WHERE is_anomaly = 0
GROUP BY week, experiment_group
ORDER BY week, experiment_group;


-- ── 8. Cohort Conversion Funnel (CTE example) ────────────────────────────
-- Uses CTEs to compute summary stats cleanly — good SQL interview pattern.

WITH group_stats AS (
    SELECT
        experiment_group,
        COUNT(*)                                 AS total_users,
        SUM(converted)                           AS converters,
        SUM(CASE WHEN revenue > 0 THEN 1 END)    AS revenue_users,
        SUM(revenue)                             AS total_revenue
    FROM ab_test_events
    WHERE is_anomaly = 0
    GROUP BY experiment_group
),
enriched AS (
    SELECT
        *,
        ROUND(100.0 * converters / total_users, 2)       AS cvr_pct,
        ROUND(total_revenue / total_users, 2)            AS rpu,
        ROUND(total_revenue / NULLIF(converters, 0), 2)  AS aov
    FROM group_stats
)
SELECT
    experiment_group,
    total_users,
    converters,
    cvr_pct,
    total_revenue,
    rpu,
    aov
FROM enriched;


-- ── 9. Top Countries by Revenue per User (Treatment only) ────────────────
-- Helps prioritize which markets to roll out the new checkout to first.

SELECT
    country,
    COUNT(*)                              AS users,
    ROUND(100.0 * SUM(converted) / COUNT(*), 2) AS cvr_pct,
    ROUND(SUM(revenue) / COUNT(*), 2)     AS revenue_per_user,
    ROUND(SUM(revenue), 2)                AS total_revenue
FROM ab_test_events
WHERE experiment_group = 'Treatment'
  AND is_anomaly = 0
GROUP BY country
ORDER BY revenue_per_user DESC;


-- ── 10. Statistical Summary Table (for business memo) ─────────────────────
-- Clean output that maps directly to the Power BI summary card.

SELECT
    experiment_group                                       AS "Group",
    COUNT(*)                                               AS "Users",
    SUM(converted)                                         AS "Conversions",
    ROUND(100.0 * SUM(converted) / COUNT(*), 2)           AS "CVR %",
    ROUND(SUM(revenue) / COUNT(*), 2)                      AS "Rev/User ($)",
    ROUND(AVG(session_duration) / 60.0, 2)                AS "Avg Session (min)"
FROM ab_test_events
WHERE is_anomaly = 0
GROUP BY experiment_group;
