# =============================================================================
# 02 - Rolling-origin cross-validation on the development sample
#
# Expanding training window. At every monthly origin from 2014-12 to 2024-09
# each model is re-estimated (including automatic order selection) and
# forecasts 1-12 months ahead. Only data up to 2025-09 are used here; the last
# 12 months (2025-10 to 2026-09) stay untouched for the final test.
#
# Runtime: ~5-10 minutes. Results are cached in outputs/cache/; delete the
# cache file (or set FORCE_CV=true) to recompute.
# =============================================================================

source("R/setup.R"); source("R/data.R"); source("R/calendar.R")
source("R/models.R"); source("R/evaluation.R")

df <- load_imports()
y  <- build_model_series(df)$clean
y_dev <- window(y, end = dev_end)

cache_file <- file.path(dir_cache, "cv_forecasts.rds")
force <- tolower(Sys.getenv("FORCE_CV", "false")) == "true"

if (file.exists(cache_file) && !force) {
  message("Using cached cross-validation results: ", cache_file)
  cv <- readRDS(cache_file)
} else {
  origins <- seq(as.Date(sprintf("%d-%02d-01", cv_first_origin[1], cv_first_origin[2])),
                 by = "month",
                 to = seq(max(ts_dates(y_dev)), by = "-12 months", length.out = 2)[2])
  message("Rolling-origin CV: ", length(origins), " origins x ", horizon, " horizons")
  t0 <- Sys.time()
  cv <- lapply(seq_along(origins), function(i) {
    o <- origins[i]
    end_o <- as.numeric(format(o, c("%Y", "%m")))
    y_train <- window(y_dev, end = end_o)
    y_test  <- window(y_dev, start = c(end_o[1], end_o[2]) + c(0, 1), end = end_o + c(0, horizon))
    if (i %% 12 == 0) message("  origin ", format(o, "%Y-%m"), " (", i, "/", length(origins), ")")
    forecast_all_models(y_train, y_test, h = horizon, include_sensitivity = TRUE)
  }) |> bind_rows()
  message("CV finished in ", round(difftime(Sys.time(), t0, units = "mins"), 1), " min")
  saveRDS(cv, cache_file)
}

cv_main <- cv |> filter(model %in% model_levels) |>
  mutate(model = factor(model, levels = model_levels))

# ---- Tables ---------------------------------------------------------------------
acc_overall <- summarise_accuracy(cv_main) |> arrange(MASE)
save_tab(acc_overall, "cv_accuracy_overall")

acc_h <- summarise_accuracy(cv_main, h)
save_tab(acc_h, "cv_accuracy_by_horizon")

acc_sens <- summarise_accuracy(cv |> filter(model %in% c("Regression + SARIMA errors",
                                                         "Reg-SARIMA, d = 0 (sensitivity)")))
save_tab(acc_sens, "cv_sensitivity_differencing")

# Which regressor does the work? SARIMA without regressors -> + working days -> + COVID dummy.
decomp_models <- c("SARIMA", "Reg-SARIMA, working days only (sensitivity)",
                   "Regression + SARIMA errors")
acc_reg <- summarise_accuracy(cv |> filter(model %in% decomp_models)) |>
  mutate(model = factor(model, levels = decomp_models)) |>
  arrange(model) |>
  mutate(mae_reduction_vs_sarima_pct = 100 * (1 - MAE / MAE[model == "SARIMA"])) |>
  select(model, MAE, RMSE, MAPE, MASE, bias, mae_reduction_vs_sarima_pct)
save_tab(acc_reg, "cv_sensitivity_regressors")

# Win rate: share of origins where each model beats the seasonal naive (mean |error| over 12 h)
per_origin <- cv_main |>
  group_by(origin, model) |>
  summarise(mae = mean(abs(actual - point)), .groups = "drop")
win <- per_origin |>
  left_join(per_origin |> filter(model == "Seasonal naive") |> select(origin, mae_snaive = mae),
            by = "origin") |>
  filter(model != "Seasonal naive") |>
  group_by(model) |>
  summarise(origins = n(), beats_snaive_pct = mean(mae < mae_snaive) * 100, .groups = "drop")
save_tab(win, "cv_win_rate_vs_snaive", digits = 1)

# Diebold-Mariano tests: is the best model's advantage larger than noise?
# Absolute-error loss (power = 1); `h` accounts for overlapping multi-step errors.
best_model <- as.character(acc_overall$model[1])
dm_rows <- list()
for (rival in setdiff(model_levels, best_model)) {
  for (hh in c(1, 6, 12)) {
    e <- cv_main |> filter(h == hh, model %in% c(best_model, rival)) |>
      mutate(err = actual - point) |>
      select(origin, model, err) |>
      pivot_wider(names_from = model, values_from = err) |>
      arrange(origin)
    test <- forecast::dm.test(e[[rival]], e[[best_model]], alternative = "greater",
                              h = hh, power = 1)
    dm_rows[[length(dm_rows) + 1]] <- data.frame(
      best = best_model, rival = rival, h = hh,
      dm_statistic = unname(test$statistic), p_value = test$p.value)
  }
}
save_tab(bind_rows(dm_rows), "cv_diebold_mariano")

# Same test for the regressor decomposition: is each added regressor worth it?
dm_pair <- function(better, worse, hh) {
  e <- cv |> filter(h == hh, model %in% c(better, worse)) |>
    mutate(err = actual - point) |>
    select(origin, model, err) |>
    pivot_wider(names_from = model, values_from = err) |>
    arrange(origin)
  t <- forecast::dm.test(e[[worse]], e[[better]], alternative = "greater", h = hh, power = 1)
  data.frame(model = better, compared_with = worse, h = hh,
             dm_statistic = unname(t$statistic), p_value = t$p.value)
}
dm_reg <- bind_rows(lapply(c(1, 6, 12), function(hh) bind_rows(
  dm_pair("Reg-SARIMA, working days only (sensitivity)", "SARIMA", hh),
  dm_pair("Regression + SARIMA errors", "Reg-SARIMA, working days only (sensitivity)", hh))))
save_tab(dm_reg, "cv_diebold_mariano_regressors")

# ---- Figures ----------------------------------------------------------------------
p_h <- ggplot(acc_h, aes(h, MASE, colour = model)) +
  geom_line(linewidth = 0.8) +
  geom_point(size = 2) +
  scale_colour_manual(values = pal[model_levels]) +
  scale_x_continuous(breaks = 1:12) +
  guides(colour = guide_legend(nrow = 2)) +
  labs(title = "Forecast error by horizon (rolling-origin cross-validation)",
       subtitle = sprintf("%d forecast origins, 2014-12 to 2024-09. MASE < 1: better than the in-sample seasonal naive",
                          length(unique(cv_main$origin))),
       x = "Months ahead", y = "MASE (lower is better)", caption = source_caption)
save_fig(p_h, "fig07_cv_error_by_horizon")

# Centred 12-origin moving average of the per-origin MAE, to show when models struggle.
p_t <- per_origin |>
  group_by(model) |> arrange(origin) |>
  mutate(mae_roll = stats::filter(mae, rep(1 / 12, 12), sides = 2)) |>
  ungroup() |>
  filter(!is.na(mae_roll)) |>
  ggplot(aes(origin, mae_roll, colour = model)) +
  annotate("rect", xmin = as.Date("2019-04-01"), xmax = as.Date("2020-06-01"),
           ymin = -Inf, ymax = Inf, fill = "#f2a600", alpha = 0.15) +
  annotate("text", x = as.Date("2019-04-01"), y = Inf, vjust = 1.4, hjust = -0.05, size = 3.2,
           label = "Origins whose next 12 months include the lockdown", colour = "#555555") +
  geom_line(linewidth = 0.7) +
  scale_colour_manual(values = pal[model_levels]) +
  guides(colour = guide_legend(nrow = 2)) +
  labs(title = "Forecast error through time",
       subtitle = "Mean absolute error of the 1-12 month forecasts per origin, centred 12-origin moving average",
       x = "Forecast origin", y = "MAE (kt)", caption = source_caption)
save_fig(p_t, "fig08_cv_error_over_time")

cov <- acc_overall |>
  filter(!is.na(coverage80)) |>
  select(model, `80%` = coverage80, `95%` = coverage95) |>
  pivot_longer(-model, names_to = "nominal", values_to = "empirical") |>
  mutate(target = ifelse(nominal == "80%", 80, 95))
p_c <- ggplot(cov, aes(empirical, model)) +
  geom_vline(aes(xintercept = target), linetype = "dashed", colour = "#777777") +
  geom_segment(aes(x = target, xend = empirical, yend = model), colour = "#bbbbbb") +
  geom_point(aes(colour = model), size = 3.5, show.legend = FALSE) +
  scale_colour_manual(values = pal[model_levels]) +
  facet_wrap(~nominal, scales = "free_x") +
  labs(title = "Are the prediction intervals honest?",
       subtitle = "Share of actual values inside the interval (dashed line = nominal level), all horizons pooled",
       x = "Empirical coverage (%)", y = NULL, caption = source_caption)
save_fig(p_c, "fig09_interval_coverage", height = 4)

message("02_cross_validation.R done")
