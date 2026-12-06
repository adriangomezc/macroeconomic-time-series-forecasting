# =============================================================================
# 03 - Final test on the hold-out year, diagnostics and the forecast
#
# 1. Models are estimated once on the full development sample (to 2025-09)
#    and forecast the untouched test year 2025-10 to 2026-09.
# 2. Residual diagnostics and coefficients of the regression + SARIMA model.
# 3. That model is re-estimated on all data and forecasts 2026-10 to 2027-09.
# =============================================================================

source("R/setup.R"); source("R/data.R"); source("R/calendar.R")
source("R/models.R"); source("R/evaluation.R")

df <- load_imports()
y  <- build_model_series(df)$clean
y_dev  <- window(y, end = dev_end)
y_test <- window(y, start = test_start)
stopifnot(length(y_test) == horizon)

# The model carried forward is the one with the lowest cross-validated MASE
# among models that produce prediction intervals.
cv_rank <- readr::read_csv(file.path(dir_tab, "cv_accuracy_overall.csv"), show_col_types = FALSE)
cv_best <- cv_rank$model[!is.na(cv_rank$coverage80)][1]
if (cv_best != "Regression + SARIMA errors") {
  warning("Cross-validation now favours '", cv_best,
          "'. Update this script and the README before trusting the text.")
}

# ---- 1. Hold-out test year ------------------------------------------------------
test_fc <- forecast_all_models(y_dev, y_test, h = horizon) |>
  mutate(model = factor(model, levels = model_levels))
test_acc <- summarise_accuracy(test_fc) |> arrange(MASE)
save_tab(test_acc, "test_accuracy")
save_tab(test_fc |> select(date, model, actual, point, lo80, hi80, lo95, hi95),
         "test_forecasts", digits = 1)

shown <- c("Seasonal naive", "ETS", "Regression + SARIMA errors")
p_test <- ggplot() +
  geom_ribbon(data = filter(test_fc, model == "Regression + SARIMA errors"),
              aes(date, ymin = lo95, ymax = hi95), fill = pal[["Regression + SARIMA errors"]],
              alpha = 0.12) +
  geom_line(data = data.frame(date = ts_dates(window(y, start = c(2023, 1))),
                              v = as.numeric(window(y, start = c(2023, 1)))),
            aes(date, v), colour = pal[["observed"]], linewidth = 0.7) +
  geom_line(data = filter(test_fc, model %in% shown), aes(date, point, colour = model),
            linewidth = 0.8) +
  annotate("segment", x = as.Date("2025-09-15"), xend = as.Date("2025-09-15"),
           y = -Inf, yend = Inf, linetype = "dashed", colour = "#777777") +
  annotate("text", x = as.Date("2025-09-15"), y = Inf, vjust = 1.4, hjust = 1.05, size = 3.2,
           label = "Models frozen here", colour = "#555555") +
  scale_colour_manual(values = pal[shown], breaks = shown) +
  scale_y_continuous(labels = label_comma()) +
  labs(title = "Hold-out test: forecasts made in September 2025 vs. what happened",
       subtitle = "Black = actual imports. Band = 95% interval of the regression + SARIMA errors model. All five models are in test_accuracy.csv",
       x = NULL, y = "Kilotonnes per month", caption = source_caption)
save_fig(p_test, "fig10_test_year")

# ---- 2. Diagnostics of the regression + SARIMA errors model (development sample) --
fit_dev <- fit_regarima(y_dev)
co <- coef(fit_dev)
se <- sqrt(diag(fit_dev$var.coef))
coef_tab <- data.frame(term = names(co), estimate = co, std_error = se,
                       z = co / se, p_value = 2 * pnorm(-abs(co / se)))
save_tab(coef_tab, "regarima_coefficients")

spec <- data.frame(item = c("Model", "AICc", "Residual SD (kt)"),
                   value = c(paste(model_string(fit_dev)),
                             round(fit_dev$aicc, 1), round(sqrt(fit_dev$sigma2), 1)))
readr::write_csv(spec, file.path(dir_tab, "regarima_specification.csv"))

res <- residuals(fit_dev)
n_par <- length(co) - ncol(fit_dev$xreg)   # ARMA parameters only
lb <- do.call(rbind, lapply(c(12, 24), function(L) {
  t <- Box.test(res, lag = L, type = "Ljung-Box", fitdf = n_par)
  data.frame(test = "Ljung-Box", lag = L, statistic = unname(t$statistic), p_value = t$p.value)
}))
save_tab(lb, "regarima_ljung_box")

res_df <- data.frame(date = ts_dates(res), res = as.numeric(res))
acf_v <- acf(res, lag.max = 36, plot = FALSE)
acf_df <- data.frame(lag = acf_v$lag[-1] * 12, acf = acf_v$acf[-1])
ci <- qnorm(0.975) / sqrt(length(res))
save_tab(data.frame(max_abs_acf_lag1_36 = max(abs(acf_df$acf))), "regarima_max_abs_acf")

r1 <- ggplot(res_df, aes(date, res)) +
  geom_hline(yintercept = 0, colour = "#9a9a9a", linewidth = 0.3) +
  geom_line(linewidth = 0.4, colour = "#191919") +
  labs(title = "Residuals over time", x = NULL, y = "kt")
r2 <- ggplot(acf_df, aes(lag, acf)) +
  geom_hline(yintercept = c(-ci, ci), linetype = "dashed", colour = "#257de0") +
  geom_segment(aes(xend = lag, yend = 0), colour = "#191919") +
  scale_x_continuous(breaks = c(12, 24, 36)) +
  labs(title = "Autocorrelation", x = "Lag (months)", y = "ACF")
r3 <- ggplot(res_df, aes(res)) +
  geom_histogram(bins = 30, fill = "#e9f2fc", colour = "#191919", linewidth = 0.3) +
  labs(title = "Distribution", x = "kt", y = "Count")
p_res <- r1 / (r2 | r3) +
  plot_annotation(
    title = paste("Residual diagnostics:", model_string(fit_dev)),
    subtitle = sprintf("Ljung-Box p-value: %.2f at lag 12, %.2f at lag 24",
                       lb$p_value[1], lb$p_value[2]),
    caption = source_caption, theme = theme_project())
save_fig(p_res, "fig11_residual_diagnostics", height = 6.5)

# ---- 3. Final forecast with all data ----------------------------------------------
fc_final <- fc_regarima(y, horizon)
fit_full <- fit_regarima(y)
final_tab <- data.frame(date = ts_dates(fc_final$mean),
                        forecast = as.numeric(fc_final$mean),
                        lo80 = as.numeric(fc_final$lower[, "80%"]),
                        hi80 = as.numeric(fc_final$upper[, "80%"]),
                        lo95 = as.numeric(fc_final$lower[, "95%"]),
                        hi95 = as.numeric(fc_final$upper[, "95%"]),
                        working_days = working_days(ts_dates(fc_final$mean)))
save_tab(final_tab, "final_forecast", digits = 0)
readr::write_csv(data.frame(item = "Model re-estimated on all data",
                            value = model_string(fit_full)),
                 file.path(dir_tab, "final_model.csv"))

hist_df <- data.frame(date = ts_dates(window(y, start = c(2019, 1))),
                      v = as.numeric(window(y, start = c(2019, 1))))
p_final <- ggplot(final_tab, aes(date)) +
  geom_ribbon(aes(ymin = lo95, ymax = hi95), fill = pal[["Regression + SARIMA errors"]], alpha = 0.12) +
  geom_ribbon(aes(ymin = lo80, ymax = hi80), fill = pal[["Regression + SARIMA errors"]], alpha = 0.22) +
  geom_line(data = hist_df, aes(date, v), colour = pal[["observed"]], linewidth = 0.6) +
  geom_line(aes(y = forecast), colour = pal[["Regression + SARIMA errors"]], linewidth = 0.9) +
  scale_y_continuous(labels = label_comma()) +
  labs(title = "12-month forecast of Spanish imports from the EU",
       subtitle = sprintf("Regression on working days with SARIMA errors, data to %s. Bands: 80%% and 95%% prediction intervals",
                          format(max(df$date), "%B %Y")),
       x = NULL, y = "Kilotonnes per month", caption = source_caption)
save_fig(p_final, "fig12_final_forecast")

message("03_test_and_forecast.R done")
