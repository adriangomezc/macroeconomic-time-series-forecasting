# =============================================================================
# Forecast evaluation helpers
# =============================================================================

#' Collect the forecasts of every model for one origin into a long data frame.
#' `y_train` ends at the forecast origin; `y_test` holds the next `h` actuals.
forecast_all_models <- function(y_train, y_test, h = length(y_test),
                                include_sensitivity = FALSE) {
  fcs <- list(
    "Seasonal naive"             = fc_snaive(y_train, h),
    "ETS"                        = fc_ets(y_train, h),
    "SARIMA"                     = fc_sarima(y_train, h),
    "Regression + SARIMA errors" = fc_regarima(y_train, h)
  )
  if (include_sensitivity) {
    fcs[["Reg-SARIMA, d = 0 (sensitivity)"]] <- fc_regarima(y_train, h, d = 0)
    fcs[["Reg-SARIMA, working days only (sensitivity)"]] <-
      fc_regarima(y_train, h, regressors = "working_days")
  }

  # Scale for MASE: in-sample MAE of the seasonal naive method on the training set.
  scale_mase <- mean(abs(diff(y_train, lag = 12)), na.rm = TRUE)
  origin <- max(ts_dates(y_train))
  target_dates <- ts_dates(y_test)

  rows <- lapply(names(fcs), function(m) {
    f <- fcs[[m]]
    data.frame(
      origin = origin, model = m, h = seq_len(h), date = target_dates,
      actual = as.numeric(y_test), point = as.numeric(f$mean),
      lo80 = as.numeric(f$lower[, "80%"]), hi80 = as.numeric(f$upper[, "80%"]),
      lo95 = as.numeric(f$lower[, "95%"]), hi95 = as.numeric(f$upper[, "95%"]),
      scale_mase = scale_mase
    )
  })
  comb <- rows[[2]]                                   # ETS row as template
  comb$model <- "Combination (ETS + Reg-SARIMA)"
  comb$point <- as.numeric(combine_mean(fcs[["ETS"]], fcs[["Regression + SARIMA errors"]]))
  comb[, c("lo80", "hi80", "lo95", "hi95")] <- NA_real_
  dplyr::bind_rows(c(rows, list(comb)))
}

#' Accuracy summary from a long forecast table.
summarise_accuracy <- function(fc, ...) {
  fc |>
    dplyr::mutate(err = actual - point) |>
    dplyr::group_by(model, ...) |>
    dplyr::summarise(
      n_forecasts = dplyr::n(),
      MAE  = mean(abs(err)),
      RMSE = sqrt(mean(err^2)),
      MAPE = mean(abs(err) / actual) * 100,
      MASE = mean(abs(err) / scale_mase),
      bias = mean(err),                      # actual - forecast: > 0 means under-forecasting
      coverage80 = mean(actual >= lo80 & actual <= hi80) * 100,
      coverage95 = mean(actual >= lo95 & actual <= hi95) * 100,
      .groups = "drop"
    )
}
