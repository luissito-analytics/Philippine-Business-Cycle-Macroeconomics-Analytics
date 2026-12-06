# 2.0: Hodrick-Prescott (HP) Filter Benchmarking and Cyclical Decomposition

### Document Prepared by: Luis Rafael R. Javier

---

**Project:** Empirical Testing of Short-Run Business Cycle Models in the Philippines (2021 - 2026)

**Input:** `../sql/exports/vw_macro_cycles.csv` (exported from PostgreSQL `vw_macro_cycles`)

**Outputs:**
* `outputs/macro_hp_benchmark_series.csv` - Quarterly series enriched with HP trend, HP cyclical components, and MA(4) vs. HP spreads
* `outputs/macro_hp_benchmark_summary.csv` - Indicator-level scorecard (correlation, RMSE, and latest cycle readings)

---

### Objective
Benchmark the SQL-based trailing 4-quarter moving-average cycle (`sql_ma4_cycle`) against standard quarterly **Hodrick-Prescott ($\lambda = 1600$)** trend-cycle decomposition across all standardized Philippine macroeconomic series (PSA, BSP, and BTr).

### Methodological Rules
1. **Strictly Positive Level & Index Series (`PHP_M`, `USD_M` $> 0$, `INDEX_2018`, `PHP_USD`, `THOUSANDS`):**
    Filtered in natural logs ($\ln Y_t$) with $\lambda = 1600$; cyclical deviation is expressed in percentage terms as $(\exp(c_t) - 1) \times 100$ (`hp_cycle_pct`) to align directly with `sql_ma4_cycle`.
2. **Rate & Percentage Series (`PCT`, `PCT_PA`):**
    Filtered in levels with $\lambda = 1600$; cyclical deviation (`hp_cycle`) is measured in percentage points (`pp`) to match `sql_ma4_cycle`.
3. **Zero-Crossing / Signed External Balance Series (`BOP_CA`, `BOP_FA`, `BOP_OVERALL`):**
    Filtered in levels (`level_hp_only`) because $\ln(Y_t)$ is undefined for non-positive balances; excluded from percentage-cycle RMSE/correlation comparisons.
4. **Continuity & Endpoint Caveat:**
    Requires a contiguous quarterly span of at least 8 quarters (`n_quarters>= 8`) with no internal gaps. Because the HP filter is a two-sided symmetric smoother, observationsnear the end of the sample (`2026Q02`-`2026Q03`) are subject to endpoint sensitivity.

---

### Notebook Outline
* **2.1** Environment Setup & Repo-Relative Path Configuration
* **2.2** Data Ingestion & Quarterly `PeriodIndex` Validation
* **2.3** Unit-Aware Hodrick-Prescott ($lambda = 1600$) Decomposition
* **2.4** Benchmark Scorecard: Correlation & RMSE (`sql_ma4_cycle` vs. HP Cycle)
* **2.5** Visual Diagnostics (Real GDP, Policy Rate, Headline CPI, & Broad Money M3)
* **2.6** Export Benchmarked Datasets to `python/outputs/`


## 2.1: Environment Setup & Repo-Relative Path Configuration

* **Core Libraries:** Imports `pathlib.Path`, `numpy`, `pandas`, and `statsmodels.tsa.filters.hp_filter.hpfilter` for path handling, numerical operations, tabular time-series analysis, and Hodrick-Prescott filtering.

* **Repository Resolution:** Checks known Desktop and iCloud Drive locations for `PH Business Cycle Econometrics` (with a recursive fallback under `/Users/luisjavier`) so paths stay anchored even when the Jupyter kernel starts outside the repository folder [cite: 2, 3, 5].

* **Input & Output Paths:** Defines `INPUT_CSV` (`sql/exports/vw_macro_cycles.csv`) and `OUTPUT_DIR` (`python/outputs`) relative to `REPO_ROOT` and verifies path resolution before ingestion.


```python
# (2.1A) Environment Setup (Importing Libraries)
from pathlib import Path
import numpy as np
import pandas as pd
from statsmodels.tsa.filters.hp_filter import hpfilter

# (2.1B) Candidate Roots for Repository of CSV
CANDIDATE_ROOTS = [
    Path("/Users/luisjavier/Desktop/PH Business-Cycle-Econometrics"),
    Path("Users/luisjavier/Library/Mobile Documents/com~apple~CloudDocs/Desktop/PH Business Cycle Econometrics"),
    Path("/Users/luisjavier/Library/Mobile Documents/com~apple~CloudDocs/PH Business Cycle Econometrics"),
]
   
REPO_ROOT = next((p for p in CANDIDATE_ROOTS if p.exists()), None)

if REPO_ROOT is None:
    matches = list(Path("/Users/luisjavier").rglob("PH Business Cycle Econometrics"))
    if matches:
        REPO_ROOT = matches[0]
    else:
        raise FileNotFoundError("Could not locate 'PH Business Cycle Econometrics")

# (2.1C) Summary of Input CSV Path, Repo Root, and Output Directory
INPUT_CSV = REPO_ROOT / "sql" / "exports" / "vw_macro_cycles.csv"
OUTPUT_DIR = REPO_ROOT / "python" / "outputs"

print("Repo root:", REPO_ROOT)
print("Input CSV:", INPUT_CSV.exists(), "->", INPUT_CSV)
print("Output dir:", OUTPUT_DIR)
```

    Repo root: /Users/luisjavier/Desktop/PH Business Cycle Econometrics
    Input CSV: True -> /Users/luisjavier/Desktop/PH Business Cycle Econometrics/sql/exports/vw_macro_cycles.csv
    Output dir: /Users/luisjavier/Desktop/PH Business Cycle Econometrics/python/outputs


## 2.2: Data Ingestion & Quarterly PeriodIndex Validation

* **Input Existance Check and CSV Ingestion:** Asserts that `vw_macro_cycles.csv` exists before loading it via `pd.read_csv()` into `df`.

* **Period Code Normalization & PeriodIndex Creation:** Standardizes zero-padded quarter lables (e.g., `2020Q01` $\rightarrow$ `2020Q1`) and builds a quarterly `PeriodIndex` (`freq="Q-DEC"`) to support chronological ordering, gap detection, and alignment.

* **Type Coercion & Audit:** Coerces numeric series and cycle columns (`q_value`, `sql_ma4_trend`, `sql_ma4_cycle`, `roll_8q_vol`, etc.) with `pd.to_numeric(..., errors="coerce")` and prints row counts, indicator coverage, and sample span (`2020Q1 -> 2026Q3`), and non-null counts by `unit_code`.


```python
# (2.2A) Input Existence Check and CSV Ingestion
assert INPUT_CSV.exists(), f"Missing input CSV: {INPUT_CSV}"

df = pd.read_csv(INPUT_CSV)

# (2.2B) Period Code Normalization & PeriodIndex Creation
df["q_period_str"] = (
    df["q_period_code"]
    .astype(str)
    .str.strip()
    .str.replace(r"Q0(\d)$", r"Q\1", regex=True)
)
df["q_period"] = pd.PeriodIndex(df["q_period_str"], freq="Q-DEC")

# (2.2C) Numeric Coercion
numeric_cols = [
    "q_value",
    "n_months_in_q",
    "qoq_pct",
    "yoy_pct",
    "qoq_pp_diff",
    "yoy_pp_diff",
    "sql_ma4_trend",
    "sql_na4_cycle",
    "roll_q8_vol",
]
for col in numeric_cols:
    if col in df.columns:
        df[col] = pd.to_numeric(df[col], errors="coerce")

# (2.2D) Dataset Audit & Unit Summary
print(f"Loaded rows: {len(df):,}")
print(f"Unique indicators: {df['indicator_code'].nunique()}")
print(f"Period span: {df['q_period'].min()} -> {df['q_period'].max()}")
print("\nRows & non-noll q_value by unit_code:")
print(
    df.groupby("unit_code", dropna=False)
    .agg(
        rows=("q_value", "size"),
        non_null_q_val=("q_value", "count"),
        indicators=("indicator_code", "nunique"),
    )
    .to_string()
)   
```

    Loaded rows: 898
    Unique indicators: 34
    Period span: 2020Q1 -> 2026Q3
    
    Rows & non-noll q_value by unit_code:
                rows  non_null_q_val  indicators
    unit_code                                   
    INDEX_2018   135             135           5
    PCT           69              69           3
    PCT_PA        79              79           3
    PHP_M        405             405          15
    PHP_USD       54              54           2
    THOUSANDS     23              23           1
    USD_M        133             133           5


**KEY INSIGHTS:**

* 898 loaded rows across 34 unique indicators spanning Q1-2020 to Q3-2026 show 100% Non-Null quarterly values across the seven unit code groups.

## 2.3: Unit-Aware Hodrick-Prescott Decomposition

* **Continuity & Minimum Length Check:** Evaluates each `indicator_code` on a complete quarterly `pd.period_range` grid; indicators with fewer than 8 contiguous quarters or internal gaps are marked `insufficient_or_gapped_series` and excluded from HP filtering.

* **Three-Branch Unit-Aware Filtering (`statsmodels.tsa.filters.hp_filter.hpfilter`):**
    1. **Rate & Percentage Series (`PCT`, `PCT_PA`):** Filtered in levels ($\lambda = 1600$) to preserve percentage-points (`pp`) cyclical deviations (`hp_cycle`).
    2. **Strictly Positive Levels & Indices (`q_value > 0`):** Filtered in natural logs ($\ln Y_t$, $\lambda = 1600$), exponentiated back to level trends (`hp_trend`), and converted to percentage cycle deviations via $(\exp(c_t)-1\times 100$ (`hp_cycle_pct`).
    3. **Zero-Crossing/Signed Balances (e.g., BOP series):** Filtered in levels (`level_hp_only`) because natural logs are undefined for zero or nevative values; percentage-cycle spread metrics remain `NaN`.

* **Benchmark Comparison & Aggregation:** Computes `ma4_vs_hp_diff = sql_ma4_cycle - comp_hp_col`, aggregates indicator-level Pearson correlation (`corr_ma4_vs_hp`), RMSE (`rmse_ma4_vs_hp`), and latest cycle readings into `df_summary`, and stores all rows in `df_benchmarked`.


```python
# (2.3A) Smoothing Parameter & Rate Units Setup
HP_LAMBDA = 1600
RATE_UNITS = {"PCT", "PCT_PA"}

# (2.3B) Per-Indicator Grouping & Continuity Check
benchmarked_frames = []
summary_rows = []

for ind_code, grp in df.groupby("indicator_code", sort=True):
    grp = grp.sort_values("q_period").copy()

    valid = grp.dropna(subset=["q_value"]).set_index("q_period")
    if valid.empty:
        continue

    full_idx = pd.period_range(valid.index.min(), valid.index.max(), freq="Q-DEC")
    series_q = valid["q_value"].reindex(full_idx).astype(float)

    unit = valid["unit_code"].iloc[0]
    domain_group = valid["domain_group"].iloc[0] if "domain_group" in valid.columns else None
    source_agency = valid["source_agency"].iloc[0] if "source_agency" in valid.columns else None

    if series_q.isna().any() or len(series_q) < 8:
        grp["hp_method"] = "insufficient_or_gapped_series"
        grp["hp_trend"] = np.nan
        grp["hp_cycle"] = np.nan
        grp["hp_cycle_pct"] = np.nan
        grp["ma4_vs_hp_diff"] = np.nan
        benchmarked_frames.append(grp)
        continue
        
# (2.3C) Three-Branch Unit-Aware HP Filtering
    if unit in RATE_UNITS:
        hp_cycle_lvl, hp_trend_lvl = hpfilter(series_q, lamb=HP_LAMBDA)
        hp_trend_out = hp_trend_lvl
        hp_cycle_out = hp_cycle_lvl
        hp_cycle_pct_out = pd.Series(np.nan, index=full_idx)
        hp_method = "level_hp_pp"
        comp_hp_col = "hp_cycle"
    elif (series_q > 0).all():
        log_cycle, log_trend = hpfilter(np.log(series_q), lamb=HP_LAMBDA)
        hp_trend_out = np.exp(log_trend)
        hp_cycle_pct_out = (np.exp(log_cycle) - 1.0) * 100.0
        hp_cycle_out = series_q - hp_trend_out
        hp_method = "log_hp_pct"
        comp_hp_col = "hp_cycle_pct"
    else:
        hp_cycle_lvl, hp_trend_lvl = hpfilter(series_q, lamb=HP_LAMBDA)
        hp_trend_out = hp_trend_lvl
        hp_cycle_out = hp_cycle_lvl
        hp_cycle_pct_out = pd.Series(np.nan, index=full_idx)
        hp_method = "level_hp_only"
        comp_hp_col = None

    out_q = pd.DataFrame(
        {
            "hp_method": hp_method,
            "hp_trend": hp_trend_out,
            "hp_cycle": hp_cycle_out,
            "hp_cycle_pct": hp_cycle_pct_out,
        },
        index=full_idx,
    )

# (2.3D) Rejoining to the Indicator Frame & Benchmarking Against sql_ma4_cycle
    merged = grp.set_index("q_period").join(out_q, how="left")

    if comp_hp_col is not None and "sql_ma4_cycle" in merged.columns:
        merged["ma4_vs_hp_diff"] = merged["sql_ma4_cycle"] - merged[comp_hp_col]
        comp_hp = merged[comp_hp_col]
        both = merged[["sql_ma4_cycle", "ma4_vs_hp_diff"]].dropna()

        corr_val = (
            merged["sql_ma4_cycle"].corr(comp_hp)
            if comp_hp.notna().sum() >= 4 and merged["sql_ma4_cycle"].notna().sum() >= 4
            else np.nan
        )
        rmse_val = (
            float(np.sqrt(np.mean(both["ma4_vs_hp_diff"] ** 2)))
            if len(both) > 0
            else np.nan
        )
        latest_hp = (
            float(comp_hp.dropna().iloc[-1]) if comp_hp.dropna().shape[0] > 0 else np.nan
        )
        latest_ma4 = (
            float(merged["sql_ma4_cycle"].dropna().iloc[-1])
            if merged["sql_ma4_cycle"].dropna().shape[0] > 0
            else np.nan
        )
    else:
        merged["ma4_vs_hp_diff"] = np.nan
        corr_val = np.nan
        rmse_val = np.nan
        latest_hp = np.nan
        latest_ma4 = np.nan

# (2.3E) Assembling df_benchmarked and df_summary
    summary_rows.append(
        {
            "indicator_code": ind_code,
            "domain_group": domain_group,
            "source_agency": source_agency,
            "unit_code": unit,
            "hp_method": hp_method,
            "n_quarters": len(series_q),
            "first_q": valid["q_period_code"].iloc[0],
            "latest_q": valid["q_period_code"].iloc[-1],
            "corr_ma4_vs_hp": round(corr_val, 4) if pd.notna(corr_val) else np.nan,
            "rmse_ma4_vs_hp": round(rmse_val, 4) if pd.notna(rmse_val) else np.nan,
            "latest_hp_cycle": round(latest_hp, 4) if pd.notna(latest_hp) else np.nan,
            "latest_sql_ma4_cycle": round(latest_ma4, 4) if pd.notna(latest_ma4) else np.nan,
        }
    )

    benchmarked_frames.append(merged.reset_index(drop=True))

df_benchmarked = pd.concat(benchmarked_frames, ignore_index=True)
df_summary = (
    pd.DataFrame(summary_rows)
    .sort_values(["corr_ma4_vs_hp", "indicator_code"], ascending=[False, True], na_position="last")
    .reset_index(drop=True)
)

print(f"Benchmarked rows: {len(df_benchmarked):,} | Indicators in summary: {len(df_summary)}")
print("\nHP method breakdown:")
print(df_summary["hp_method"].value_counts(dropna=False).to_string())
```

    Benchmarked rows: 898 | Indicators in summary: 33
    
    HP method breakdown:
    hp_method
    log_hp_pct       25
    level_hp_pp       5
    level_hp_only     3


**KEY INSIGHTS:** 

* 25 indicators marked in `log_hp_pct` series: positive levels/indices decomposed in natural logs with percentage-point/ percentage deviations

* 5 indicators marked in `level_hp_pp` series: rate/percentage series decomposed in levels with percentage-point cyclical gaps

* 3 indicators marked in `level_hp_only` series: zero-crossing/negative external balance series decomposed in levels

* Only 33 indicators are reported in summary, one indicator has either insufficient or gapped series of quarterly periods. 

## 2.4: Benchmark Scorecard: Correlation & RMSE

* **Excluded Series Check:** Compares raw and benchmarked indicator sets (`skipped_inds`) so any series skipped due to length or continuity constraints are explicitly noted.

* **Alignment & Error Metrics:** Displays `corr_ma4_vs_hp` and `rmse_ma4_vs_hp`.

* **Latest Cycle Snapshot:** Compares `latest_hp_cycle` and `latest_sql_ma4_cycle` at each indicator's most recent observation (`latest_q`), sorted by descending correlation with `NaN` rows placed at the bottom.

**Two Main Benchmarking Metrics:**

* `corr_ma4_vs_hp` (Pearson Correlation): This measures co-movement between `sql_ma4_cycle` and the comparable HP cycle (`hp_cycle_pct` for log-filtered positive series or `hp_cycle` for rate series). High correlation means both cycles move together across expansions and contractions, near-zero correlation signals divergence in cyclical timing or structure.

* `rmse_ma4_vs_hp` (Root-Mean-Square Error): This summarizes the typical magnitude of `ma4_vs_hp_diff` (`sql_ma4_cycle - hp_cycle_metric`) across quarters in that indicator's native cycle units (`% for hp_cycle_pct` or `pp for hp_cycle`), penalizing larger quarter-by-quarter spreads more heavily than mean absolute error alone. 


```python
# (2.4A) Detecting Excluded/Skipped Indicators (skipped_inds)
skipped_inds = sorted(
    set(df["indicator_code"].unique()) - set(df_summary["indicator_code"].unique())
)
if skipped_inds:
    print(f"Indicators excluded from HP summary ({len(skipped_inds)}): {skipped_inds}\n")

# (2.4B) Selecting Key Scorecard Columns (display_cols & available_cols
display_cols = [
    "indicator_code",
    "unit_code",
    "n_quarters",
    "latest_q",
    "corr_ma4_vs_hp",
    "rmse_ma4_vs_hp",
    "latest_hp_cycle",
    "latest_sql_ma4_cycle",
]
available_cols = [c for c in display_cols if c in df_summary.columns]

# (2.4C) Console Display Formatting
pd.set_option("display.max_rows", 50)
pd.set_option("display.width", 140)
print(df_summary[available_cols].to_string(index=False))
```

    Indicators excluded from HP summary (1): ['RRP_TARGET']
    
       indicator_code  unit_code  n_quarters latest_q  corr_ma4_vs_hp  rmse_ma4_vs_hp  latest_hp_cycle  latest_sql_ma4_cycle
              GVA_AGR      PHP_M          27  2026Q03          0.9903          1.5703         -12.1639              -14.2620
             REM_CASH      USD_M          27  2026Q03          0.9809          1.4811           3.3798                4.6349
             GDP_HFCE      PHP_M          27  2026Q03          0.9705          2.1365          -5.3273               -4.0135
              GVA_IND      PHP_M          27  2026Q03          0.9692          2.4342         -13.9739              -12.5931
          GDP_EXP_TOT      PHP_M          27  2026Q03          0.9690          1.9996          -6.5172               -4.4567
          GDP_IND_TOT      PHP_M          27  2026Q03          0.9690          1.9996          -6.5172               -4.4567
             GDP_GFCE      PHP_M          27  2026Q03          0.9546          3.9763          -5.3794               -3.7082
              GVA_SRV      PHP_M          27  2026Q03          0.9511          2.3988          -2.7060                0.2003
                   M3      PHP_M          27  2026Q03          0.9191          2.5644          -0.0497                1.2612
              GDP_CAP      PHP_M          27  2026Q03          0.8984          5.0569         -12.8787               -6.7576
             GDP_GFCF      PHP_M          27  2026Q03          0.8806          6.1269         -11.8133               -4.7625
    LFS_UNDEREMP_RATE        PCT          23  2026Q03          0.8226          0.5733           0.5684                0.0213
             LFS_LFPR        PCT          23  2026Q03          0.7854          0.5785          -0.0008                0.2798
              GDP_EXP      PHP_M          27  2026Q03          0.7654          4.1348           4.2747                5.4222
              GDP_IMP      PHP_M          27  2026Q03          0.6952          4.7947           0.6599                3.8101
         LFS_EMPLOYED  THOUSANDS          23  2026Q03          0.6800          1.6839          -0.9573                0.8544
            CPI_TRANS INDEX_2018          27  2026Q03          0.6304          3.7055           3.3121                4.4181
               FX_EOP    PHP_USD          27  2026Q03          0.6234          2.7913           1.9548                2.7465
                  GIR      USD_M          27  2026Q03          0.6156          4.1246          -6.6897               -5.6275
                  NFA      PHP_M          27  2026Q03          0.5888          3.4523          -6.7416               -5.6335
           DC_GOV_NET      PHP_M          27  2026Q03          0.5554          6.9412          -3.6161                2.9817
             CPI_FOOD INDEX_2018          27  2026Q03          0.5399          2.1525          -0.8636                1.7807
               FX_AVG    PHP_USD          27  2026Q03          0.5304          2.7216           1.7103                2.8716
          CPI_HOUSING INDEX_2018          27  2026Q03          0.5099          1.9505           2.2574                3.3325
       LFS_UNEMP_RATE        PCT          23  2026Q03          0.5010          0.7370           1.5096                0.5004
             CPI_HEAD INDEX_2018          27  2026Q03          0.4922          1.8436           0.5418                2.4122
         BANK_LENDING     PCT_PA          26  2026Q02          0.4072          0.5231          -0.3514               -0.1134
             CPI_CORE INDEX_2018          27  2026Q03          0.3867          1.6182          -0.0229                1.8278
            TBILL_91D     PCT_PA          27  2026Q03          0.3550          1.0549          -0.7054                0.2672
           DC_PRIVATE      PHP_M          27  2026Q03         -0.0302          4.2907           1.3189                3.3694
               BOP_CA      USD_M          26  2026Q02             NaN             NaN              NaN                   NaN
               BOP_FA      USD_M          26  2026Q02             NaN             NaN              NaN                   NaN
          BOP_OVERALL      USD_M          27  2026Q03             NaN             NaN              NaN                   NaN


**KEY INSIGHTS:**

* `RRP_TARGET` was excluded from the HP summary due to missing quarterly values `len(q_series) < 8` in the macro cycles view.

* Where tightest alignemnt is `(corr > 0.90)`, real national accounts and cash remittances align closely between `SQL MA(4) Cycle` and `HP (λ=1600) Cycle`. Indicators include:
    1. Gross Value Added - Agriculture, Forestry & Fishing (0.9903)
    2. Overseas Filipino Cash Remittances (0.9809)
    3. GDP - Household Final Consumption Expenditure (0.9705)
    4. Gross Value Added - Industry (0.9692)
    5. GDP - Total Expenditure (0.9690)
    6. GDP by Industry Total (0.9690)
    7. GDP - Government Final Consumption Expenditure (0.9546)
    8. Gross Value Added - Service (0.9511)
    9. Broad Money - M3 (0.9191)
  
* Claims on Private Sector `DC_PRIVATE` shows near-zero correlation `(-0.0302; RMSE at 4.2907)` between the two cycle definitions, strongly reflecting how a trailing MA(4) deviation differs from a two-sided HP-trend cycle split.

* The following indicators show moderate-to-low correlations, reflecting persistent trend shifts and monetary policy cycles over 2020-2026:
    1. Consumer Price Index - Headline (0.4922)
    2. Consumer Price Index - Core (0.3867)
    3. Average Bank Lending Rate (0.4072)
    4. 91-Day Treasury Bills Rate (0.3550)


* Current and Financial Account Balances `(BOP_CA & BOP_FA)`, and Overall Balance of Payments Position `(BOP_OVERALL)` have `NaN` for percentage-cycle correlation/RMSE since they use `level_hp_only` which are signed balances that can cross zero or become negative.

## 2.5: Visual Diagnostics (Real GDP, Policy Rate, Headline CPI, & Broad Money M3)

* **2x2 Diagnostic Grid:** Plots `HP Cycle (λ=1600)` alongside `SQL MA(4) Cycle` acoss four core indicators (`GDP_EXP_TOT`, `CPI_HEAD`, `M3`, and `TBILL_91D`) with a zero reference line.

* **Unit-Matched Axes:** Labels rate series (`TBILL_91D`) in **Percentage Points (pp)** (`hp_cycle`) and positive level/index series (`GDP_EXP_TOT`, 'CPI_HEAD', 'M3') in **%Deviation from Trend** (`hp_cycle_pct`), illustrating the upward offset and lag dynamics of a trailing MA(4) cycle relative to a two-sided HP trend.


```python
import matplotlib.pyplot as plt

# (2.5A) Selecting Representative Macro Series (focus_indicators)
focus_indicators = ["GDP_EXP_TOT", "CPI_HEAD", "M3", "TBILL_91D"]

# (2.5B) Creating a 2x2 Subplot Grid
fig, axes = plt.subplots(2, 2, figsize=(13, 8), sharex=False)
axes = axes.flatten()

# (2.5C) Unit-Aware Metric Selection & Axis Labeling
for ax, ind in zip(axes, focus_indicators):
    sub = df_benchmarked[df_benchmarked["indicator_code"] == ind].sort_values("q_period")
    if sub.empty:
        ax.set_title(f"{ind} (no data)")
        continue

    unit = sub["unit_code"].iloc[0]
    hp_col = "hp_cycle" if unit in RATE_UNITS else "hp_cycle_pct"
    y_label = "Percentage Points (pp)" if unit in RATE_UNITS else "% Deviation from Trend"

# (2.5D) Plotting Both Cycle Definitions & Zero Reference Line
    ax.plot(sub["q_period_str"], sub[hp_col], marker="o", markersize=4, label="HP Cycle (λ=1600)")
    if "sql_ma4_cycle" in sub.columns:
        ax.plot(
            sub["q_period_str"],
            sub["sql_ma4_cycle"],
            marker="s",
            markersize=4,
            linestyle="--",
            label="SQL MA(4) Cycle",
        )
    ax.axhline(0, color="gray", linewidth=0.8, linestyle=":")
    ax.set_title(f"{ind} ({unit})")
    ax.set_ylabel(y_label)
    ax.tick_params(axis="x", rotation=90)
    ax.legend(fontsize=8, loc="best")

plt.suptitle("Philippine Business Cycle Benchmark: HP Filter (λ=1600) vs. SQL MA(4) Cycle", fontsize=13, y=1.02)
plt.tight_layout()
plt.show()
```


    
![png](05_Output_Python.png)
    


**KEY INSIGHTS:**

1. **In Total Gross Domestic Product (Expenditure Approach):** Both series capture the exact same sharp quarterly cyclical and turning points (as seen in the Q4 peaks and 2020 Q2 trough), with `SQL MA(4) Cycle` sitting systematically higher than `HP Cycle (λ=1600). This upward offset comes from a trailing 4-quarter moving average lagging behind a rising trend, so deviations around the trailing mean read higher than deviations from a smooth two-sided HP trend.

2. **In Consumer Price Index (Headline):** Both capture the 2022-2023 inflation surge and subsequent disinflation, though `SQL MA(4) Cycle` runs higher across most of the sample and diverges more noticeably near Q2-2026 to Q3-2026 endpoint.

3. **In Broad Money (M3):** The cyclical swings co-move closely over time, while `SQL MA(4) Cycle` stays shifted upward relative to the centered zero-mean HP cycle.

4. **In 91-Day Treasury Bills:** Interest rates show the sharpest timing and level divergence between the two methods, a trailing MA(4) reacts sluggishly to rapid tightening turns compared to HP decomposition in percentage points. 

## 2.6: Export Benchmarked Datasets

* **Directory Creation:** Ensures `python/outputs/` exists via `OUTPUT_DIR.mkdir(parents=True, exist_ok=True)`.

* **Schema Cleanup & CSV Export:** Drops internal helper columns (`q_period`, `q_period_str`) and writes `macro_hp_benchmark_series.csv` and `macro_hap_benchmark_summary.csv` with `index=False`.

* **Export Verification:** Prints the saved paths along with final row and column counts for both output files. 


```python
# (2.6A) Ensuring Existence of Output Directory
OUTPUT_DIR.mkdir(parents=True, exist_ok=True)

# (2.6B) Target Output Path Definitions
series_out_csv = OUTPUT_DIR / "macro_hp_benchmark_series.csv"
summary_out_csv = OUTPUT_DIR / "macro_hp_benchmark_summary.csv"

# (2.6C) Dropping Internal Notebook Helper Columns
export_series = df_benchmarked.drop(columns=["q_period"], errors="ignore").copy()
if "q_period_str" in export_series.columns:
    export_series = export_series.drop(columns=["q_period_str"])

# (2.6D) Writing CSVs Without Row Indices
export_series.to_csv(series_out_csv, index=False)
df_summary.to_csv(summary_out_csv, index=False)

print(f"Saved series output: {series_out_csv} ({len(export_series):,} rows, {export_series.shape[1]} cols)")
print(f"Saved summary output: {summary_out_csv} ({len(df_summary):,} rows, {df_summary.shape[1]} cols)")
```

    Saved series output: /Users/luisjavier/Desktop/PH Business Cycle Econometrics/python/outputs/macro_hp_benchmark_series.csv (898 rows, 29 cols)
    Saved summary output: /Users/luisjavier/Desktop/PH Business Cycle Econometrics/python/outputs/macro_hp_benchmark_summary.csv (33 rows, 12 cols)

