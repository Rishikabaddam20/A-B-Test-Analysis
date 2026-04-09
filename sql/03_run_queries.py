"""
Run all SQL analysis queries against the dataset using SQLite.
Saves results to outputs/sql_results.xlsx (one sheet per query).

Run: python sql/03_run_queries.py
"""

import sqlite3
import pandas as pd
import os

DATA_PATH   = os.path.join(os.path.dirname(__file__), "../data/ab_test_raw.csv")
OUT_PATH    = os.path.join(os.path.dirname(__file__), "../outputs/sql_results.xlsx")

# ── Load CSV into in-memory SQLite ─────────────────────────────────────────
conn = sqlite3.connect(":memory:")
df   = pd.read_csv(DATA_PATH)
df.to_sql("ab_test_events", conn, if_exists="replace", index=False)
print(f"✅  Loaded {len(df):,} rows into SQLite")

# ── Define queries ─────────────────────────────────────────────────────────
queries = {
    "0_data_quality": """
        SELECT experiment_group,
               COUNT(*) AS total_users,
               SUM(is_anomaly) AS anomaly_users,
               ROUND(100.0*SUM(is_anomaly)/COUNT(*),2) AS anomaly_pct
        FROM ab_test_events GROUP BY experiment_group
    """,
    "1_conversion_rate": """
        SELECT experiment_group,
               COUNT(*) AS total_users,
               SUM(converted) AS conversions,
               ROUND(100.0*SUM(converted)/COUNT(*),2) AS conversion_rate_pct
        FROM ab_test_events WHERE is_anomaly=0 GROUP BY experiment_group
    """,
    "2_revenue_metrics": """
        SELECT experiment_group,
               COUNT(*) AS total_users,
               ROUND(SUM(revenue),2) AS total_revenue,
               ROUND(SUM(revenue)/COUNT(*),2) AS revenue_per_user,
               ROUND(SUM(revenue)/NULLIF(SUM(converted),0),2) AS avg_order_value
        FROM ab_test_events WHERE is_anomaly=0 GROUP BY experiment_group
    """,
    "3_session_duration": """
        SELECT experiment_group,
               ROUND(AVG(session_duration),1) AS avg_session_sec,
               ROUND(AVG(session_duration)/60.0,2) AS avg_session_min
        FROM ab_test_events WHERE is_anomaly=0 GROUP BY experiment_group
    """,
    "4_by_device": """
        SELECT device, experiment_group, COUNT(*) AS users,
               ROUND(100.0*SUM(converted)/COUNT(*),2) AS cvr_pct
        FROM ab_test_events WHERE is_anomaly=0
        GROUP BY device, experiment_group ORDER BY device
    """,
    "5_by_traffic_source": """
        SELECT traffic_source, experiment_group, COUNT(*) AS users,
               ROUND(100.0*SUM(converted)/COUNT(*),2) AS cvr_pct,
               ROUND(SUM(revenue)/COUNT(*),2) AS revenue_per_user
        FROM ab_test_events WHERE is_anomaly=0
        GROUP BY traffic_source, experiment_group ORDER BY traffic_source
    """,
    "6_daily_trend": """
        SELECT date, experiment_group, COUNT(*) AS daily_users,
               ROUND(100.0*SUM(converted)/COUNT(*),2) AS daily_cvr_pct
        FROM ab_test_events WHERE is_anomaly=0
        GROUP BY date, experiment_group ORDER BY date
    """,
    "9_top_countries": """
        SELECT country, COUNT(*) AS users,
               ROUND(100.0*SUM(converted)/COUNT(*),2) AS cvr_pct,
               ROUND(SUM(revenue)/COUNT(*),2) AS revenue_per_user
        FROM ab_test_events WHERE experiment_group='Treatment' AND is_anomaly=0
        GROUP BY country ORDER BY revenue_per_user DESC
    """,
    "10_summary_table": """
        SELECT experiment_group AS "Group",
               COUNT(*) AS "Users",
               SUM(converted) AS "Conversions",
               ROUND(100.0*SUM(converted)/COUNT(*),2) AS "CVR %",
               ROUND(SUM(revenue)/COUNT(*),2) AS "Rev/User ($)",
               ROUND(AVG(session_duration)/60.0,2) AS "Avg Session (min)"
        FROM ab_test_events WHERE is_anomaly=0 GROUP BY experiment_group
    """,
}

# ── Run and export ─────────────────────────────────────────────────────────
os.makedirs(os.path.dirname(OUT_PATH), exist_ok=True)
with pd.ExcelWriter(OUT_PATH, engine="openpyxl") as writer:
    for name, sql in queries.items():
        result = pd.read_sql_query(sql, conn)
        result.to_excel(writer, sheet_name=name[:31], index=False)
        print(f"  ✓  {name}: {len(result)} rows")

conn.close()
print(f"\n📊  Results saved → {OUT_PATH}")
