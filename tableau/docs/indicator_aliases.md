# Indicator Aliases Reference (`2021-2026` Business Cycle Dashboard)

This reference standardizes `indicator_code` values into readable labels for Tableau filters, titles, tooltips, and scorecards while keeping underlying SQL/Python codes intact.

## How to Apply in Tableau
1. In the **Data** pane, right-click **`Indicator Code`** $\rightarrow$ select **Aliases...**.
2. Enter the **Recommend Alias** next to each matching code and click **OK**.
3. Confirm all **34 raw series** in the data source are accounted for (with **33 HP-benchmarked indicators** in the summary scorecard and `RRP_TARGET` excluded due to insufficient/gapped quarterly series).

---

## 1. National Accounts & Production (PSA OpenSTAT)
| `indicator_code` | Recommended Alias | Primary Model Relevance | Notes |
| :--- | :--- | :--- | :--- |
| `GDP_EXP_TOT` | Real GDP (Expenditure) | RBC / Keynesian / SOE | Benchmark output series |
| `GDP_IND_TOT` | Real GDP (Production / Industry) | RBC / Keynesian | Output cross-check |
| `GDP_HFCE` | Household Final Consumption (HFCE) | RBC / Keynesian / SOE | Private consumption demand |
| `GDP_CAP` | Gross Capital Formation | RBC / Keynesian | Investment / capital spending |
| `GDP_GFCF` | Gross Fixed Capital Formation (GFCF) | RBC / Keynesian | Fixed investment component |
| `GDP_GFCE` | Government Final Consumption (GFCE) | Keynesian / NK | Fiscal / public consumption |
| `GDP_EXP` | Exports of Goods & Services | SOE | External trade inflow |
| `GDP_IMP` | Imports of Goods & Services | SOE | External trade outflow |
| `GVA_AGR` | Gross Value Added: Agriculture | RBC / SOE | High HP vs. MA(4) alignment |
| `GVA_IND` | Gross Value Added: Industry | RBC / Keynesian | Industrial cycle |
| `GVA_SRV` | Gross Value Added: Services | RBC / Keynesian | Services cycle |

## 2. Prices & Inflation (PSA OpenSTAT)
| `indicator_code` | Recommended Alias | Primary Model Relevance | Notes |
| :--- | :--- | :--- | :--- |
| `CPI_HEAD` | Headline CPI | Keynesian / NK / RBC | Watch end-of-sample / lag sensitivity |
| `CPI_CORE` | Core CPI | Keynesian / NK | Underlying inflation gauge |
| `CPI_FOOD` | Food CPI | RBC / Supply / NK | Supply-driven price pressure |
| `CPI_HOUSING` | Housing & Utilities CPI | Keynesian / NK | Shelter & utility prices |
| `CPI_TRANS` | Transport CPI | RBC / SOE / NK | Fuel / transport price sensitivity |

## 3. Labor Market (PSA OpenSTAT)
| `indicator_code` | Recommended Alias | Primary Model Relevance | Notes |
| :--- | :--- | :--- | :--- |
| `LFS_EMPLOYED` | Total Employed Persons | Keynesian / RBC | Employment level/cycle |
| `LFS_UNEMP_RATE` | Unemployment Rate | Keynesian / NK | Rate series (`level_hp_pp`, in `pp`) |
| `LFS_UNDEREMP_RATE` | Underemployment Rate | Keynesian / NK | Rate series (`level_hp_pp`, in `pp`) |
| `LFS_LFPR` | Labor Force Participation Rate | RBC / Keynesian | Rate series (`level_hp_pp`, in `pp`) |

## 4. Interest Rates & Depository Corporations Survey (BSP / BTr)
| `indicator_code` | Recommended Alias | Primary Model Relevance | Notes |
| :--- | :--- | :--- | :--- |
| `RRP_TARGET` | BSP Overnight RRP Policy Rate | Keynesian / NK | Excluded from HP benchmark (short/gapped series) |
| `TBILL_91D` | 91-Day Treasury Bill Rate | Keynesian / NK | Rate series (`level_hp_pp`, in `pp`) |
| `BANK_LENDING` | Average Bank Lending Rate | Keynesian / NK | Rate series (`level_hp_pp`, in `pp`) |
| `M3` | Broad Money (M3) | RBC / Keynesian | Monetary liquidity |
| `DC_GOV_NET` | Net Claims on Central Government | Keynesian / Fiscal | Public-sector credit claims |
| `DC_PRIVATE` | Claims on Private Sector | Keynesian / NK | Private credit cycle; check lag structure |
| `NFA` | Net Foreign Assets | SOE | External reserve / asset position |

## 5. External Sector (BSP)
| `indicator_code` | Recommended Alias | Primary Model Relevance | Notes |
| :--- | :--- | :--- | :--- |
| `GIR` | Gross International Reserves (GIR) | SOE / Keynesian (External Stability) | External reserve buffer (`log_hp_pct`); verify exact code (`GIR` vs. `GROSS_INT_RES`) |
| `REM_CASH` | OF Cash Remittances | SOE | Strong HP vs. MA(4) co-movement |
| `FX_AVG` | PHP/USD Exchange Rate (Period Average) | SOE | Quarterly average exchange rate |
| `FX_EOP` | PHP/USD Exchange Rate (End of Period) | SOE | Quarter-end exchange rate |
| `BOP_OVERALL` | Balance of Payments: Overall Position | SOE | `level_hp_only` (zero-crossing/signed balance) |
| `BOP_CA` | Balance of Payments: Current Account | SOE | `level_hp_only` (zero-crossing/signed balance) |
| `BOP_FA` | Balance of Payments: Financial Account | SOE | `level_hp_only` (zero-crossing/signed balance) |

## Verification Checklist
- [ ] Cross-check every `indicator_code` in `macro_hp_benchmark_summary.csv` and `macro_hp_benchmark_series.csv` so there are no typos or missing/extra codes (such as a net exports series if present in your 34-indicator export).
- [ ] Keep this file saved in `docs/indicator_aliases.md` so you can re-apply aliases easily if you ever recreate a data source.


```python

```
