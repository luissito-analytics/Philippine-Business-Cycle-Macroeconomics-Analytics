# Philippine Business Cycle Macroeconomic Diagnostics (Q1 2021 – Q3 2026)

[![Excel](https://img.shields.io/badge/MS_Excel-Data_Prep_%26_Checks-217346?logo=microsoftexcel&logoColor=white)](./data)
[![PostgreSQL](https://img.shields.io/badge/PostgreSQL-Data_Pipeline-336791?logo=postgresql&logoColor=white)](./sql)
[![Python](https://img.shields.io/badge/Python_Jupyter_Notebook-HP_Filter_%26_Validation-3776AB?logo=python&logoColor=white)](./python/HP%20Benchmarking.md)
[![Tableau Public](https://img.shields.io/badge/Tableau_Public-Interactive_Dashboard-E97627?logo=tableau&logoColor=white)](./tableau)

[![Scope](https://img.shields.io/badge/Sample-23_Quarters_%7C_34_Series-1B4965)](#)

> **📊 Interactive Dashboard:** [**Launch the Live Philippine Business Cycle Diagnostics Suite on Tableau Public →**](https://public.tableau.com/app/profile/luis.rafael.javier/viz/RevisedPHBusinessCycleEconometrics/0-Homepage)  
> *Explore the Homepage hub, HP-filter validation, stylized facts & Price–Output Cyclical Quadrant, theoretical model diagnostics, and the Q1 2021 – Q3 2026 synthesis & verdict.*

An end-to-end macroeconomic data pipeline and interactive visual diagnostic suite evaluating four foundational business cycle frameworks against Philippine empirical data from **Q1 2021 to Q3 2026**, paired with multi-filter robustness checks across five detrending methods:
- **IS–LM**
- **Aggregate Demand–Aggregate Supply (AD–AS)**
- **Real Business Cycle (RBC)**
- **Small Open Economy (SOE) under a Managed Float**

---

## Theoretical Frameworks & Scorecard Expectations

To evaluate the models systematically across **Q1 2021 – Q3 2026**, each framework is tested against four core empirical mechanisms on the Diagnostic Scorecard (`3 = Confirmed`, `2 = Regime-Dependent`, `1 = Divergent / Masked`):

### 1. Small Open Economy — Managed Float (`SOE`)
- **Core Premise:** Models a small economy integrated into global capital and remittance flows where the central bank manages exchange rate volatility (`PHP/USD`) via foreign reserve intervention (`GIR`) and policy rate adjustments (`RRP`).
- **Scorecard Expectations:**
  - *FX–Reserve Defense:* Inverse cyclical co-movement between `PHP/USD` depreciation pressure and `GIR` drawdowns during external stress episodes.
  - *Remittance Buffer:* Counter-cyclical or stabilizing Overseas Filipino (`OF`) cash remittance inflows supporting domestic demand.
  - *Trade Expenditure-Switching:* Depreciation compresses import volumes (`Imports`) and boosts net trade competitiveness over time.
  - *Interest Rate Parity / External Spillover:* Domestic yields (`91-Day T-Bill`, `BSP RRP`) respond to external rate and currency pressures.

### 2. Aggregate Demand – Aggregate Supply (`AD–AS`)
- **Core Premise:** Explains short- to medium-run fluctuations through shifts in economy-wide spending (`AD`) versus production costs and supply shocks (`AS`), linked to labor market slack via the Phillips Curve.
- **Scorecard Expectations:**
  - *Supply-Shock Stagflation (`AS` Shifts):* Inverse movement between cyclical output (`Real GDP`) and price spikes (`Food CPI`, `Headline CPI`) during cost-push shocks.
  - *Demand-Pull Expansion (`AD` Shifts):* Positive co-movement between cyclical output and core inflation during demand-led booms.
  - *Phillips Curve Trade-Off:* Inverse relationship between the `Unemployment Rate` cycle and inflation cycles.
  - *Disinflationary Normalization:* Coordinated cooling of price cycles following supply stabilization and monetary tightening.

### 3. Real Business Cycle (`RBC`)
- **Core Premise:** Attributes business cycles primarily to real productivity and supply-side impulses rather than monetary policy, emphasizing intertemporal optimization and capital accumulation.
- **Scorecard Expectations:**
  - *Investment Volatility:* Gross Fixed Capital Formation (`GFCF`) exhibits substantially higher cyclical amplitude than headline `Real GDP` (`σ_GFCF / σ_GDP > 1`).
  - *Consumption Smoothing:* Household Final Consumption Expenditure (`HFCE`) is smoother than output (`σ_HFCE / σ_GDP < 1) as households smooth utility across quarters.
  - *Broad Sectoral Co-Movement:* Major production sectors (`Agriculture`, `Industry`, `Services` GVA) move synchronously with aggregate output.
  - *Procyclical Labor / Productivity:* Employment/labor utilization expands alongside real output without relying on nominal monetary shocks.

### 4. IS–LM (Static Closed-Economy)
- **Core Premise:** Captures short-run equilibrium between the goods market (`IS`: investment–saving) and money market (`LM`: liquidity preference–money supply) under sticky prices.
- **Scorecard Expectations:**
  - *Consumption–Output Multiplier (`IS` Core):* Strong positive contemporaneous co-movement between `HFCE` and `Real GDP`.
  - *Interest-Sensitive Investment (`IS` Slope):* Inverse relationship between interest rates (`91-Day T-Bill`, `Bank Lending Rate`) and `GFCF`.
  - *Liquidity–Rate Mechanism (`LM` Curve):* Broad money expansion (`M3`) lowers short-term interest rates, or policy rate hikes tighten liquidity.
  - *Fiscal–Output Impulse:* Government spending (`GFCE`) positively stimulates aggregate cyclical output.

---

## Executive Diagnostic Verdict

> **No single static textbook model governs every quarter.** Recurring **Q4 consumption seasonality** (HFCE and Overseas Filipino remittances), **Q2 investment/fiscal peaks**, and active **Bangko Sentral ng Pilipinas (BSP)** policy and FX interventions override static theoretical slopes, making **SOE (Managed Float)** and **AD–AS** the strongest regime-level diagnostic lenses across baseline HP ($\lambda = 1600$) and alternative cycle filters.

| Rank | Macroeconomic Framework | Scorecard Fit | Core Empirical Verdict |
| :--- | :--- | :---: | :--- |
| **1** | **SOE (Managed Float)** | **10 / 12** | **Strongest Overall Fit:** Captures inverse `PHP/USD` & `GIR` defense episodes (`2022–2023` & `Q3 2026`) and Q4 remittance buffers; trade import compression lags depreciation, and late-2026 boundary readings are cross-checked against real-time/alternative filters. |
| **2** | **AD–AS (Regime Model)** | **10 / 12** | **Strong Shock-Regime Fit:** Models `2022–2023` food/supply inflation and opposite-sign price–output quarters alongside labor tightness, while Q4 demand surges reflect holiday seasonality rather than pure overheating. |
| **3** | **Real Business Cycle (RBC)** | **9 / 12** | **Partial Fit:** Gross Capital Formation volatility roughly doubles Real GDP amplitude and sectoral GVA co-moves in Q4, but Q4 HFCE surges override strict consumption smoothing. |
| **4** | **IS–LM (Static Closed-Economy)** | **6 / 12** | **Weakest Static Fit:** Endogenous BSP rate hikes (`2023–2024`) and 1–3 quarter monetary transmission lags shift curves dynamically rather than tracing a downward-sloping IS curve. |

---

## Methodology, Robustness & Caveats

1. **Staging & Frequency Alignment (`Excel` & `data/`):**
   - Standardizes heterogeneous PSA OpenSTAT, BSP, and BTr releases into tidy 4-column staging files (`period_id`, `indicator_code`, `raw_value`, `revision_flag`) with strict grain controls.
   - Aligns mixed-frequency monthly and quarterly series onto a unified quarterly calendar (`Q1 2021 – Q3 2026`, with broader `2020–2026` series history where staged) using explicit aggregation rules (`SUM_TO_Q`, `AVG_TO_Q`, `EOP_TO_Q`).

2. **PostgreSQL Warehouse & Moving-Average Benchmark (`sql/`):**
   - Enforces star-schema integrity (`dim_period`, `dim_indicator`, `fact_macro_series`) to prevent fan-out duplication and verify row-level consistency across indicators.
   - Computes YoY/QoQ growth, trailing 4-quarter trend-cycle estimates (`sql_ma4_trend`, `sql_ma4_cycle`), rolling volatility (`roll_8q_vol`), and lead/lag cross-correlations, exported to `sql/exports/vw_macro_cycles.csv` (`898` rows across `34` indicators and `7` `unit_code` groups).

3. **Python Multi-Filter Decomposition & Validation (`python/`):**
   - Resolves the repository root cleanly across local and iCloud Drive paths on macOS, normalizes quarterly period codes (e.g., `2020Q01` → `2020Q1`) into a `PeriodIndex(freq="Q-DEC")`, and validates series continuity on a complete quarterly grid.
   - Extracts primary cyclical deviations via two-sided Hodrick–Prescott filtering ($\lambda = 1600$) using `statsmodels.tsa.filters.hp_filter.hpfilter`, alongside robustness filters (`MA(4)`, `One-Sided HP`, `Post-2021 HP` from `2022Q1+`, and `Hamilton (2018)`).
   - **Read the Full Python Benchmark Report:** [View `HP_Benchmarking.md` →](./python/HP%20Benchmarking.md)

4. **Tableau Visual Diagnostics & Regime Synthesis (`tableau/`):**
   - Combines a baseline stylized-facts matrix with a parameter-driven **Price–Output Cyclical Quadrant** (`GDP_EXP_TOT` vs. `CPI_HEAD`) and interactive framework diagnostics across all five cycle methods.
   - **2026 Endpoint Sensitivity:** Because two-sided HP filtering uses future observations to anchor trend estimates, late-sample cycles (`Q1–Q3 2026`) carry boundary revision risk and are cross-checked against `One-Sided HP`, `Hamilton (2018)`, `MA(4)`, and `Post-2021 HP` filters.
   - **Descriptive Regime Scope:** Co-movement metrics, framework scorecards, and price–output quadrant signs (`same-sign` demand-led vs. `opposite-sign` supply/cost-shock quarters) provide regime-level context, whereas formal structural identification (such as SVAR or sign restrictions) lies outside this descriptive diagnostic suite.

---

## Dashboard Architecture (Hub-and-Spoke Suite)

### **Homepage Hub** 
> Executive thesis, scope badges (`23 Quarters`, `34 Series`), official data provenance, and direct view launchers.

![Homepage Overview](./assets/00_homepage.png)

### **Methodological Validation** 
> Hodrick-Prescott ($\lambda = 1600$) trend-cycle decomposition and moving-average benchmark validation checks across national accounts, price indices, labor, monetary, and external series.

![Methodological Validation](./assets/01_Methodological_Validation.png)

### **Empirical Stylized Facts** 
> Baseline contemporaneous correlations ($r$), relative volatility ratios (`σ_x / σ_GDP`), 1-quarter timing, and Q4/Q2 seasonality, paired with a dynamic **Price–Output Cyclical Quadrant** across five cycle methods.

![Empirical Stylized Facts](./assets/02_Empirical_Stylized_Facts.png)

### **Theoretical Diagnostics** 
> Interactive model-by-model and cycle-filter cyclical diagnostics testing theoretical predictions against actual Philippine fluctuations.

![Theoretical Diagnostics](./assets/03_Theoretical_Diagnostics.png)

### **Model Fit Synthesis & Verdict** 
> `4 × 4` Diagnostic Scorecard Matrix, `2021–2026` Macro Regime Timeline, and structured model verdicts.

![Model Fit Synthesis & Verdict](./assets/04_Model_Fit_Synthesis_Verdict.png)

---

## Official Data Provenance

- **Philippine Statistics Authority (PSA — OpenSTAT):** Quarterly National Accounts (`2018=100` constant prices: Real GDP, HFCE, GFCE, GFCF, Sectoral GVA, Imports, Exports), Consumer Price Index (`2018=100`), and Labor Force Survey (Unemployment Rate).
- **Bangko Sentral ng Pilipinas (BSP — Statistical Database):** Monetary & Financial Statistics (BSP Overnight RRP Rate, Average Bank Lending Rate, Broad Money `M3`) and External Accounts (`PHP/USD` Reference Rate, Gross International Reserves, Overseas Filipinos' Cash Remittances).
- **Bureau of the Treasury (BTr):** Government Securities Statistics (`91-Day` Treasury Bill Yield).

---

## Author

**Luis Rafael Javier**  
[GitHub (@luissito-analytics)](https://github.com/luissito-analytics) · [Tableau Public](https://public.tableau.com/app/profile/luis.rafael.javier/vizzes) · [LinkedIn Profile](https://www.linkedin.com/in/luis-rafael-javier-a41ba6328/)

---

## Repository Structure

```text
Philippine-Macro-Business-Cycle-Diagnostics/
│
├── README.md                                         # Executive summary, Tableau Public link, methodology & findings
│
├── data/
│   ├── raw/                                          # Original PSA, BSP, and BTr source extracts
│   │   ├── bsp/                                      # Bangko Sentral ng Pilipinas raw exports (monetary & external)
│   │   ├── btr/                                      # Bureau of the Treasury raw exports (government securities)
│   │   └── psa/                                      # Philippine Statistics Authority raw exports (national accounts, CPI, LFS)
│   ├── staging/                                      # Tidy 4-column staging files (period_id, indicator_code, raw_value, revision_flag)
│   └── warehouse/                                    # Star-schema dimension & fact tables loaded for SQL modeling
│       ├── dim_indicators.csv                        # Indicator metadata, units, source & aggregation rules
│       ├── dim_period.csv                            # Calendar & quarterly period lookup table
│       └── fact_macro_series.csv                     # Standardized macroeconomic observations across periods & indicators
│
├── docs/
│   └── methodology_notes.md                          # Detailed econometric notes, frequency rules & detrending conventions
│
├── sql/
│   ├── 01_schema_and_standardization.sql             # Table definitions, indicator dimension & grain controls
│   └── exports/                                      # Query & view outputs exported for downstream Python/Tableau use
│       ├── master_summary.csv                        # Consolidated indicator summary metrics across sample window
│       ├── vw_macro_cycles.csv                       # Cyclical series, moving-average benchmarks & cross-correlations
│       └── vw_macro_quarterly.csv                    # Quarterly rolled-up macro series across staged indicators
│
├── python/                                           # Econometric filtering & benchmark validation scripts
│   ├── outputs/                                      # Notebook, report & generated benchmark CSV outputs
│   ├── HP_Benchmarking.md                            # Narrative summary & findings from HP-filter benchmark runs
│   └── HP_Benchmarking.ipynb                         # Hodrick-Prescott (λ = 1600) trend-cycle extraction & validation
│   
├── tableau/
│   ├── PH_Macro_Business_Cycle_Macroeconomics.twbx   # Packaged Tableau Public workbook (Hub-and-Spoke suite)
│   ├── docs/
│   │   └── indicator_aliases.md                      # Field alias & display-name mapping for Tableau views
│   ├── extracts/                                     # Cached extracts supporting packaged workbook performance
│   └── notes/                                        # Analytical reference tables used in synthesis & scoring
│       ├── macro_regimes.csv                         # 2021–2026 Philippine macro shock & policy regime timeline
│       └── model_fit_scorecard.csv                   # 4 × 4 empirical diagnostic scorecard across theoretical models
│
└── assets/
    ├── 00_homepage.png                               # Landing Hub & Data Provenance (1366 × 768)
    ├── 01_Methodological_Validation.png              # HP trend-cycle decomposition & validation view
    ├── 02_Empirical_Stylized_Facts.png               # Co-movement (r), relative volatility & seasonality matrix
    ├── 03_Theoretical_Diagnostics.png                # IS–LM, AD–AS, RBC & SOE cyclical overlays
    └── 04_Model_Fit_Synthesis_Verdict.png            # Scorecard Matrix, 2021–2026 Regime Timeline & Verdicts
