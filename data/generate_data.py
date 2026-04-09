"""
A/B Test Dataset Generator
===========================
Simulates a real e-commerce checkout flow experiment.

Scenario:
  An e-commerce company tests a new simplified checkout page (Treatment)
  against the existing checkout page (Control) to see if it improves
  conversion rate, revenue per user, and session duration.

Run: python data/generate_data.py
Output: data/ab_test_raw.csv
"""

import pandas as pd
import numpy as np
from datetime import datetime, timedelta
import random
import os

np.random.seed(42)
random.seed(42)

N = 10_000          # total users
START_DATE = datetime(2024, 6, 1)
END_DATE   = datetime(2024, 8, 31)

# ── True population parameters ─────────────────────────────────────────────
# Control: 12% conversion, Treatment: 14.5% conversion (realistic +2.5pp lift)
CONTROL_CONV   = 0.120
TREATMENT_CONV = 0.145

CONTROL_REVENUE_MEAN   = 68.0
TREATMENT_REVENUE_MEAN = 74.0   # Treatment users spend slightly more

CONTROL_SESSION_SEC   = 210     # avg session ~3.5 min
TREATMENT_SESSION_SEC = 185     # simplified checkout → faster

DEVICES   = ["Desktop", "Mobile", "Tablet"]
DEV_DIST  = [0.52, 0.38, 0.10]
COUNTRIES = ["US", "CA", "UK", "AU", "DE", "IN", "BR"]
COU_DIST  = [0.45, 0.12, 0.10, 0.07, 0.06, 0.12, 0.08]
SOURCES   = ["organic", "paid_search", "email", "social", "direct", "referral"]
SRC_DIST  = [0.25, 0.22, 0.18, 0.15, 0.12, 0.08]

rows = []
for user_id in range(1, N + 1):
    group = "Control" if user_id <= N // 2 else "Treatment"

    conv_rate = CONTROL_CONV if group == "Control" else TREATMENT_CONV
    converted = int(np.random.rand() < conv_rate)

    # Revenue only if converted
    if converted:
        rev_mean = CONTROL_REVENUE_MEAN if group == "Control" else TREATMENT_REVENUE_MEAN
        revenue = round(max(5.0, np.random.lognormal(mean=np.log(rev_mean), sigma=0.5)), 2)
    else:
        revenue = 0.0

    # Session duration (seconds) — Treatment slightly shorter
    sess_mean = CONTROL_SESSION_SEC if group == "Control" else TREATMENT_SESSION_SEC
    session_duration = max(10, int(np.random.normal(sess_mean, 60)))

    # Random timestamp within experiment window
    delta_seconds = int((END_DATE - START_DATE).total_seconds())
    ts = START_DATE + timedelta(seconds=random.randint(0, delta_seconds))

    device  = np.random.choice(DEVICES,   p=DEV_DIST)
    country = np.random.choice(COUNTRIES, p=COU_DIST)
    source  = np.random.choice(SOURCES,   p=SRC_DIST)

    # Add noise: ~2% bot / bad sessions (session_duration < 5s, no conversion)
    is_anomaly = np.random.rand() < 0.02
    if is_anomaly:
        session_duration = random.randint(1, 4)
        converted = 0
        revenue   = 0.0

    rows.append({
        "user_id":          user_id,
        "experiment_group": group,
        "converted":        converted,
        "revenue":          revenue,
        "session_duration": session_duration,
        "device":           device,
        "country":          country,
        "traffic_source":   source,
        "timestamp":        ts.strftime("%Y-%m-%d %H:%M:%S"),
        "date":             ts.strftime("%Y-%m-%d"),
        "week":             ts.strftime("%Y-W%U"),
        "month":            ts.strftime("%Y-%m"),
        "is_anomaly":       int(is_anomaly),
    })

df = pd.DataFrame(rows)

out_path = os.path.join(os.path.dirname(__file__), "ab_test_raw.csv")
df.to_csv(out_path, index=False)

print(f"✅  Dataset generated: {len(df):,} rows → {out_path}")
print(f"\nQuick stats:")
print(df.groupby("experiment_group")[["converted", "revenue", "session_duration"]].mean().round(3))
