-- ============================================================
-- A/B Test Analysis — Schema Setup
-- Compatible with: MySQL 8+, PostgreSQL 13+, SQLite 3
-- ============================================================

CREATE TABLE IF NOT EXISTS ab_test_events (
    user_id          INTEGER       PRIMARY KEY,
    experiment_group VARCHAR(20)   NOT NULL,          -- 'Control' | 'Treatment'
    converted        SMALLINT      NOT NULL DEFAULT 0, -- 1 = converted, 0 = not
    revenue          DECIMAL(10,2) NOT NULL DEFAULT 0,
    session_duration INTEGER       NOT NULL,           -- seconds
    device           VARCHAR(20),
    country          VARCHAR(5),
    traffic_source   VARCHAR(30),
    timestamp        DATETIME,
    date             DATE,
    week             VARCHAR(10),
    month            VARCHAR(7),
    is_anomaly       SMALLINT      NOT NULL DEFAULT 0
);

-- Indexes for fast group-level aggregations
CREATE INDEX IF NOT EXISTS idx_group     ON ab_test_events (experiment_group);
CREATE INDEX IF NOT EXISTS idx_date      ON ab_test_events (date);
CREATE INDEX IF NOT EXISTS idx_device    ON ab_test_events (device);
CREATE INDEX IF NOT EXISTS idx_source    ON ab_test_events (traffic_source);

-- ── Load data (SQLite syntax) ────────────────────────────────
-- .mode csv
-- .import data/ab_test_raw.csv ab_test_events
