# Methodology Notes: Philippine Business Cycle Benchmarking (2020–2026)
---

## 1. Overview & Objective
This repository benchmarks quarterly cyclical deviations derived from SQL trailing moving averages (`sql_ma4_cycle`) against two-sided Hodrick-Prescott (HP) filter cycles ($\lambda = 1600$) across Philippine macroeconomic series. While the **ETL ingestion and benchmarking window spans **2020Q1 to 2026Q3**(providing a 2020 lookback baseline for YoY growth rates, trailing MA(4) initialization, and lagged indicator checks), the **target analytical window for model evaluation in Tableau is 2021-2026**[cite: 3]. 

**Diagnostic Role (Not a Direct Model-Fit Test):** Comparing HP ($\lambda = 1600$) against `sql_ma4_cycle` serves as a **detrending and measurement-robustness check** prior to evaluating which short-run business cycle framework best fits the Philippine economy:**Keynesian / New Keynesian**, **Real Business Cycle (RBC)**, **Small Open Economy (SOE)** [cite: 3]. Specifically, it identifies which indicators exhibit filter-invariant cyclical signals versus where trailing MA(4) lag/offset artifacts or HP end-point sensitivity affect stylized business cycle facts (cyclical volatility, procyclicality/countercyclicality, and lead/lag correlations relative to Real GDP) [cite: 2, 3]. 

---

## 2. Pipline Architecture & Data Flow

1. **Excel Staging (`data/`):** Standardizes heterogeneous PSA OpenSTAT and BSP/BTr releases into tidy 4-column staging files (`period_id`, `indicator_code`, `raw_value`, `revision_flag`)[cite: 4].

2. **PostgreSQL Warehouse & SQL Views (`sql/`):** Enforces star-schema integrity (`dim_period`, `dim_indicator`, `fact_macro_series`), rolls up mixed-frequency series (`SUM_TO_Q`, `AVG_TO_Q`, `EOP_TO_Q`), and computes YoY/QoQ growth, trailing 4-quarter trend-cycle estimates (`sql_ma4_trend`, `sql_ma4_cycle`), rolling volatility (`roll_8q_vol`), and lead/lag cross-correlations, exported to `sql/exports/vw_macro_cycles.csv` (898 rows across 34 indicators and 7 `unit_code` groups)[cite: 4].

3. **Python Econometric Benchmarking (`python/HP benchmarking.ipynb`):**
   - Resolves the repository root cleanly across local and iCloud Drive paths on macOS[cite: 2, 3, 5].
   - Normalizes quarterly period codes (e.g., `2020Q01` $\rightarrow$ `2020Q1`) into a `PeriodIndex(freq="Q-DEC")` and validates series continuity on a complete quarterly grid.
   - Applies unit-aware HP decomposition ($\lambda = 1600$) via `statsmodels.tsa.filters.hp_filter.hpfilter`.
   - Exports `python/outputs/macro_hp_benchmark_series.csv` and `python/outputs/macro_hp_benchmark_summary.csv`.

4. **Tableau Visual Diagnostics (`tableau/`):** Consumes PostgreSQL views and Python benchmark CSVs to display cyclical turning points, detrending sensitivity diagnostics, volatility ratios, and lead/lag cross-correlations matrices filtered to 2021-2026[cite: 3, 4].

---

## 3. Unit-Aware ($\lambda = 1600$) Specification
Each indicator is evaluated on a contiguous quarterly `pd.period_range` grid (`freq="Q-DEC"`). Series with fewer than 8 contiguous quarters or internal gaps are flagged as `insufficient_or_gapped_series` and excluded from HP filtering.

For eligible series, decomposition follows three unit-aware branches:
* **Rate & Percentage Series (`unit_code` in `{"PCT", "PCT_PA"}`, `level_hp_pp`):** Filtered directly in levels ($\lambda = 1600$). Both `hp_trend` and `hp_cycle` remain in native percentage/rate units, with `hp_cycle` expressed in **percentage points (`pp`)**. `hp_cycle_pct` is set to `NaN`.

* **Strictly Positive Levels & Indices (`q_value > 0` for all quarters, `log_hp_pct`):** Filtered in natural logs ($\ln Y_t$, $\lambda = 1600$). The trend is transformed back to levels via `hp_trend = np.exp(log_trend)`, level cycle via `hp_cycle = q_value - hp_trend`, and percentage cyclical deviation via `hp_cycle_pct = (np.exp(log_cycle) - 1.0) * 100.0`.

* **Zero-Crossing or Negative Signed Balances (`level_hp_only`):** Filtered in levels ($\lambda = 1600$) because logarithms are undefined for zero or negative values (e.g., Balance of Payments series such as `BOP_CA`, `BOP_FA`, and `BOP_OVERALL`)[cite: 1]. Percentage-cycle spread metrics (`ma4_vs_hp_diff`, correlation, and RMSE) are left as `NaN` for these series[cite: 1].

---

## 4. Benchmarking Metrics & Key Empirical Findings
For series with comparable percentage (`hp_cycle_pct`) or percentage-point (`hp_cycle`) cyclical measures, `ma4_vs_hp_diff = sql_ma4_cycle - comp_hp_col` is evaluated using:
* **Pearson Correlation (`corr_ma4_vs_hp`):** Measures cyclical co-movement over the sample.

* **Root-Mean-Square Error (`rmse_ma4_vs_hp`):** Summarizes typical magnitude of quarter-by-quarter differences in native cycle units (`%` or `pp`).

### Key Takeaways from the 2020Q1–2026Q3 Run (33 Benchmarked Indicators)
* **High Co-Movement in Real Activity & Remittances:** Real national accounts and cash remittances show strong correlation between `sql_ma4_cycle` and the HP cycle, led by `GVA_AGR` (`0.9903`), `REM_CASH` (`0.9809`), `GDP_HFCE` (`0.9705`), `GVA_IND` (`0.9692`), `GDP_EXP_TOT` / `GDP_IND_TOT` (`0.9690`), `GDP_GFCE` (`0.9546`), `GVA_SRV` (`0.9511`), and `M3` (`0.9191`)[cite: 5].

* **Upward Offset & Lag of Trailing MA(4):** Across visual diagnostics (`GDP_EXP_TOT`, `CPI_HEAD`, `M3`, `TBILL_91D`), `sql_ma4_cycle` frequently sits higher than the centered HP cycle and reacts with a lag around turning points or monetary policy shifts[cite: 6].

* **Divergence in Credit, Prices, and Rates:** `DC_PRIVATE` exhibits near-zero correlation (`-0.0302`, RMSE `4.2907`), while price indices (`CPI_HEAD` at `0.4922`, `CPI_CORE` at `0.3867`) and interest rates (`BANK_LENDING` at `0.4072`, `TBILL_91D` at `0.3550`) show moderate-to-low alignment[cite: 5].

### Implications for the Three Models
* **Real Business Cycle (RBC) Diagnostics:** Real national accounts and liquidity series exhibit high co-movement across both filters—led by `GVA_AGR` (`0.9903`), `GDP_HFCE` (`0.9705`), `GVA_IND` (`0.9692`), `GDP_EXP_TOT` / `GDP_IND_TOT` (`0.9690`), `GDP_GFCE` (`0.9546`), `GVA_SRV` (`0.9511`), and `M3` (`0.9191`)[cite: 1]. Cyclical volatility and output comovement checks for RBC are therefore robust to detrending choice, though `sql_ma4_cycle` carries a systematic upward level offset relative to the centered HP cycle[cite: 2].
* **Keynesian / New Keynesian Diagnostics:** Price indices (`CPI_HEAD` at `0.4922`, `CPI_CORE` at `0.3867`), domestic interest rates (`BANK_LENDING` at `0.4072`, `TBILL_91D` at `0.3550`), and private credit (`DC_PRIVATE` at `-0.0302`) show substantial divergence and lag sensitivity between trailing MA(4) and two-sided HP cycles[cite: 1, 2]. When testing Phillips-curve trade-offs and monetary transmission lags, HP-filtered gaps and YoY/QoQ rates should be inspected alongside MA(4) cycles so trailing-average lag artifacts are not mistaken for policy transmission delays. Additionally, `RRP_TARGET` was excluded from HP filtering (`skipped_inds`) due to insufficient contiguous quarterly observations or gaps in the input extract[cite: 1].
* **Small Open Economy (SOE) Diagnostics:** Overseas Filipino cash remittances (`REM_CASH`, `0.9809`) track virtually identically across both filters, confirming strong measurement robustness when testing whether remittances cushion domestic demand[cite: 1, 4]. Conversely, signed Balance of Payments series (`BOP_CA`, `BOP_FA`, `BOP_OVERALL`) require `level_hp_only` cycles or GDP-scaled ratios rather than log-percentage deviations[cite: 1].

* **Excluded Series Note:** `RRP_TARGET` was excluded from the HP summary (`skipped_inds`) due to insufficient contiguous quarterly observations or missing quarters in the input extract[cite: 5].

---

## 5. Known Limitations & End-of-Sample Caveats
* **HP End-Point Sensitivity:** Two-sided HP filters exhibit heightened sensitivity near sample boundaries (`2020Q1` and `2026Q2–2026Q3`), which contributes to late-sample divergence in series such as `CPI_HEAD`[cite: 2].

* **Trailing vs. Centered Timing:** A trailing MA(4) reflects backward-looking 4-quarter averages rather than a symmetric trend-cycle split, producing an upward shift during sustained trend growth and delayed turning points relative to HP ($\lambda = 1600$)[cite: 2].
