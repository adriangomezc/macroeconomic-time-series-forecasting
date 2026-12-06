[![es](https://img.shields.io/badge/lang-es-yellow.svg)](README.es.md)
![R](https://img.shields.io/badge/R-forecast-276DC3?logo=r&logoColor=white)
[![Report](https://img.shields.io/badge/full%20report-HTML-4c1)](https://adriangomezc.github.io/macroeconomic-time-series-forecasting/)
![License: MIT](https://img.shields.io/badge/license-MIT-lightgrey.svg)

# Forecasting Spanish imports from the EU

How accurately can monthly imports into Spain from the rest of the EU (in tonnes) be forecast a year ahead, and which method should be used? This project answers that with official Eurostat data from 2000 to 2026. It covers data-quality checks, a fair comparison of five forecasting methods and a final test on a year of data that no model saw during development.

![Forecasts made in September 2025 compared with the actual imports of the following 12 months](outputs/figures/fig10_test_year.png)

## Key results

| | Rolling-origin CV<br>(118 origins × 12 months) | Hold-out test year<br>(Oct 2025 – Sep 2026) |
|---|---:|---:|
| **Regression on working days + SARIMA errors** | **MAPE 5.50%** · MASE 0.775 | **MAPE 4.2%** |
| Combination (ETS + regression) | MAPE 5.51% · MASE 0.780 | MAPE 4.3% |
| ETS | MAPE 6.03% · MASE 0.856 | MAPE 4.5% |
| SARIMA | MAPE 6.81% · MASE 0.965 | MAPE 5.5% |
| Seasonal naive (benchmark) | MAPE 7.13% · MASE 1.012 | MAPE 5.6% |

- **Working days do most of the work.** Adding the number of working days to a seasonal ARIMA cuts its mean absolute error by 15% (431 → 368 kt), a gain that is significant at 1, 6 and 12 months ahead (Diebold-Mariano, p < 0.01). Adding a COVID-19 dummy as well brings the reduction to 20% (346 kt), but that second step is not statistically significant. Against the seasonal naive benchmark (452 kt), the final model's error is 23% lower.
- **ETS is a close second.** Its gap to the regression model is consistent but not statistically significant, and averaging the two forecasts works just as well.
- **The prediction intervals are honest.** 84% of actual values fall inside the 80% intervals, and 96% inside the 95% intervals.
- **All models under-forecast 2026.** Imports grew faster than the recent history suggested.

## Two problems in the data, found before modelling

**1. The 2008 peak is a recording error, not an import boom.** From January to July 2008 the reported weight is on average 39% higher than a year earlier, while the value in euros is only 1% higher. In the product detail, optical and measuring instruments go from 6 kt to 457 kt a month at the same price. Those months are treated as missing and filled by seasonal interpolation.

![Net mass vs value, 2006-2009](outputs/figures/fig03_anomaly_2008.png)

**2. Brexit changes the definition of "EU".** The standard intra-EU aggregate drops the United Kingdom in February 2020, about 613 kt a month (−9.6%). That is only six weeks before the first COVID-19 lockdown in mid-March, so in monthly data the two breaks fall in consecutive months and would be hard to tell apart. The analysis uses the fixed EU27 (2020) aggregate so that the two effects are not mixed up ([figure](outputs/figures/fig02_partner_composition.png)).

## Approach

1. **Data:** Eurostat Comext `DS-045409`. Spain, imports of all products from the EU27 (2020), net mass, monthly, 2000-01 to 2026-09. Details in [`data/README.md`](data/README.md).
2. **Exploration:** strong seasonality (August −10%, peaks in March and October) and a clear working-day effect, about +150 kt per extra working day ([seasonality](outputs/figures/fig04_seasonality.png), [working days](outputs/figures/fig05_working_days.png), [STL](outputs/figures/fig06_stl.png)).
3. **Models:** seasonal naive, ETS, SARIMA, a regression on working days and a COVID-19 dummy with SARIMA errors, and an equal-weight combination. Working days are known in advance, so the regression uses no future information. The COVID dummy is always 0 in the forecast period.
4. **Rolling-origin cross-validation:** at every month from Dec 2014 to Sep 2024 each model is re-estimated, including automatic order selection, and forecasts 1 to 12 months ahead. Metrics: MAE, RMSE, MAPE, MASE, bias and prediction interval coverage.
5. **Hold-out test:** models frozen in September 2025 forecast the next 12 months, which were never used to make any decision.
6. **Diagnostics and forecast:** residual checks and a sensitivity analysis (is the differencing needed?), then a 12-month forecast from October 2026.

![Error by forecast horizon](outputs/figures/fig07_cv_error_by_horizon.png)

<details>
<summary><b>More results</b></summary>

- [Forecast error through time](outputs/figures/fig08_cv_error_over_time.png): every model breaks down when the 2020 lockdown falls inside the forecast window. The regression model recovers fastest.
- [Interval coverage](outputs/figures/fig09_interval_coverage.png) and [residual diagnostics](outputs/figures/fig11_residual_diagnostics.png). The Ljung-Box test still detects some autocorrelation (p ≈ 0.03), but no single autocorrelation exceeds 0.13.
- Differencing check: the selected model has a regular MA(1) coefficient of −0.98. A value that close to −1 usually suggests the differencing is not needed. However, the same model forced to `d = 0` is worse (MASE 0.86 vs 0.78) and under-forecasts by 237 kt on average. The series has a slowly moving level, so the differencing is kept.
- Regressor check: the same model with working days only reaches MASE 0.82, between plain SARIMA (0.97) and the full model (0.78) ([table](outputs/tables/cv_sensitivity_regressors.csv)).
- All tables are in [`outputs/tables/`](outputs/tables/).

</details>

## Forecast for October 2026 – September 2027

![12-month forecast](outputs/figures/fig12_final_forecast.png)

Monthly values and intervals: [`outputs/tables/final_forecast.csv`](outputs/tables/final_forecast.csv).

## Limitations

- The model only uses the series itself and the calendar. A leading indicator such as industrial production could anticipate turning points, but it would also have to be forecast 12 months ahead.
- Only national holidays are counted, Good Friday included. Holy Thursday, regional holidays and any Easter effect beyond the holiday itself are not modelled.
- Weights are dominated by bulk goods. A value series deflated by prices would tell a different economic story.
- Eurostat revises the latest months, so a new download will not match this snapshot exactly.

## Repository structure

```text
├── run_all.R                     # runs everything, in order
├── R/                            # reusable functions
│   ├── setup.R                   #   packages, key dates, plot theme
│   ├── data.R                    #   loading and cleaning
│   ├── calendar.R                #   Spanish working days
│   ├── models.R                  #   the five forecasting methods
│   └── evaluation.R              #   accuracy and coverage metrics
├── analysis/
│   ├── 00_download_data.R        #   optional: refresh data from the Eurostat API
│   ├── 01_explore.R              #   data checks and exploratory figures
│   ├── 02_cross_validation.R     #   rolling-origin CV (cached)
│   └── 03_test_and_forecast.R    #   hold-out test, diagnostics, forecast
├── data/raw/                     # Eurostat snapshot + 2008 evidence
├── outputs/figures/ · outputs/tables/
├── report/report.qmd             # Quarto source of the full report
└── docs/index.html               # rendered report (GitHub Pages)
```

## How to reproduce

Requires R (≥ 4.1) and the packages `forecast`, `ggplot2`, `dplyr`, `tidyr`, `readr`, `patchwork`, `scales`, `jsonlite`, `knitr` and `rmarkdown`. [Quarto](https://quarto.org) is optional and only needed for the HTML report.

```bash
git clone https://github.com/adriangomezc/macroeconomic-time-series-forecasting.git
cd macroeconomic-time-series-forecasting
Rscript run_all.R
```

Cross-validation results are cached in `outputs/cache/`. Delete that folder (or set `FORCE_CV=true`) to recompute them, which takes about 10 minutes. Package versions are in [`outputs/session_info.txt`](outputs/session_info.txt).

## Author

**Adrián Gómez Conde**: statistical modelling, forecasting and applied data analysis in R.
