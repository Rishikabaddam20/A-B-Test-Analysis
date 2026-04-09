# Power BI Dashboard — A/B Test Analysis
## Step-by-Step Setup Guide

---

## 1. Load the Data

1. Open Power BI Desktop → **Get Data → Text/CSV**
2. Select `data/ab_test_raw.csv`
3. In Power Query Editor:
   - Set `converted` and `is_anomaly` as **Whole Number**
   - Set `date` as **Date**
   - Set `revenue` as **Decimal Number**
   - Filter out anomalies: right-click `is_anomaly` → **Filter → Does Not Equal → 1**
4. Click **Close & Apply**

---

## 2. DAX Measures (copy-paste into Power BI)

Create a dedicated **Measures** table (Enter Data → empty table named `_Measures`).

### Core Metrics

```dax
Total Users = COUNTROWS(ab_test_raw)

Conversions = SUM(ab_test_raw[converted])

Conversion Rate =
DIVIDE([Conversions], [Total Users], 0)

Conversion Rate % =
FORMAT([Conversion Rate], "0.00%")

Revenue Per User =
DIVIDE(SUM(ab_test_raw[revenue]), [Total Users], 0)

Avg Order Value =
DIVIDE(
    SUM(ab_test_raw[revenue]),
    CALCULATE([Conversions], ab_test_raw[converted] = 1),
    0
)

Avg Session Duration (min) =
DIVIDE(AVERAGE(ab_test_raw[session_duration]), 60)
```

### Lift Calculations (Treatment vs Control)

```dax
CVR Control =
CALCULATE([Conversion Rate], ab_test_raw[experiment_group] = "Control")

CVR Treatment =
CALCULATE([Conversion Rate], ab_test_raw[experiment_group] = "Treatment")

Absolute Lift (pp) =
([CVR Treatment] - [CVR Control]) * 100

Relative Lift % =
DIVIDE([CVR Treatment] - [CVR Control], [CVR Control], 0) * 100

RPU Control =
CALCULATE([Revenue Per User], ab_test_raw[experiment_group] = "Control")

RPU Treatment =
CALCULATE([Revenue Per User], ab_test_raw[experiment_group] = "Treatment")

RPU Lift ($) =
[RPU Treatment] - [RPU Control]
```

### KPI Indicator (for conditional formatting)

```dax
CVR Significance =
-- Returns 1 if Treatment CVR > Control CVR, used for green/red KPI
IF([CVR Treatment] > [CVR Control], 1, -1)
```

---

## 3. Dashboard Pages & Visuals

### Page 1 — Executive Summary

| Visual | Type | Fields |
|--------|------|--------|
| Total Users | Card | `Total Users` |
| Conversion Rate | Card | `Conversion Rate %` |
| Absolute Lift | Card | `Absolute Lift (pp)` |
| Revenue per User | Card | `Revenue Per User` |
| CVR by Group | Clustered Bar | Axis: `experiment_group` · Value: `Conversion Rate` |
| RPU by Group | Clustered Bar | Axis: `experiment_group` · Value: `Revenue Per User` |
| Summary Table | Table | `experiment_group`, `Total Users`, `Conversions`, `Conversion Rate %`, `Revenue Per User` |

**Tip:** Use a slicer on `experiment_group` to toggle Control/Treatment views.

---

### Page 2 — Trend Analysis

| Visual | Type | Fields |
|--------|------|--------|
| Daily CVR Trend | Line Chart | X: `date` · Y: `Conversion Rate` · Legend: `experiment_group` |
| Daily Users | Area Chart | X: `date` · Y: `Total Users` · Legend: `experiment_group` |
| Weekly RPU Trend | Line Chart | X: `week` · Y: `Revenue Per User` · Legend: `experiment_group` |

---

### Page 3 — Segment Analysis

| Visual | Type | Fields |
|--------|------|--------|
| CVR by Device | Clustered Bar | Axis: `device` · Value: `Conversion Rate` · Legend: `experiment_group` |
| CVR by Traffic Source | Clustered Bar | Axis: `traffic_source` · Value: `Conversion Rate` · Legend: `experiment_group` |
| CVR by Country (Treatment) | Map / Filled Map | Location: `country` · Value: `Conversion Rate` |
| Revenue by Country | Treemap | Group: `country` · Value: `Revenue Per User` |

---

### Page 4 — Statistical Results

| Visual | Type | Content |
|--------|------|---------|
| Test Results Table | Table | Manual data entry from `statistical_report.txt` |
| P-value KPI | Card | Custom measure showing p-value & significance label |
| Power Analysis | Card | Achieved power, min sample, conclusion |
| Recommendation | Text Box | Paste the RECOMMENDATION section from the report |

---

## 4. Formatting Tips

- **Color Control group:** `#217346` (Excel green)
- **Color Treatment group:** `#0078D4` (Microsoft blue)
- **Highlight significant lift:** Use conditional formatting on `Absolute Lift` card — green if > 0
- **Page background:** `#F5F7F2` (light off-white)
- **Font:** Segoe UI throughout (native Power BI font)

---

## 5. Publishing

1. Save as `powerbi/AB_Test_Dashboard.pbix`
2. Publish to Power BI Service: **Home → Publish → Select workspace**
3. In the Service, pin charts to a Dashboard for a one-page executive view
