# =============================================================================
# Forecasting models
#
# Every function takes a training series `y` (monthly ts) and a horizon `h`
# and returns a forecast object with 80% and 95% prediction intervals.
# =============================================================================

levels_pi <- c(80, 95)

fc_snaive <- function(y, h) {
  forecast::snaive(y, h = h, level = levels_pi)
}

fc_ets <- function(y, h) {
  forecast::forecast(forecast::ets(y), h = h, level = levels_pi)
}

fc_sarima <- function(y, h) {
  forecast::forecast(forecast::auto.arima(y), h = h, level = levels_pi)
}

#' Regression on calendar/intervention variables with SARIMA errors.
#'
#' * Working days are known in advance, so they are a legitimate ex-ante regressor.
#' * The COVID dummy is set to 0 in the future: a forecaster cannot know about a
#'   future lockdown. It is dropped when the training data contain no COVID month.
#' * `d` = NA lets auto.arima choose the differencing order (KPSS); `d = 0`
#'   is used as a sensitivity check.
#' * `regressors` selects the columns of make_xreg(); "working_days" alone is
#'   used as a sensitivity check to separate the calendar from the COVID dummy.
fit_regarima <- function(y, d = NA, regressors = c("working_days", "covid")) {
  X <- make_xreg(ts_dates(y))[, regressors, drop = FALSE]
  X <- X[, apply(X, 2, function(col) length(unique(col)) > 1), drop = FALSE]
  fit <- forecast::auto.arima(y, xreg = X, d = d)
  fit$xreg_cols <- colnames(X)   # remember which regressors were used
  fit
}

future_xreg <- function(y, h, fit) {
  last <- max(ts_dates(y))
  dates <- seq(last, by = "month", length.out = h + 1)[-1]
  Xf <- make_xreg(dates)
  Xf[, "covid"] <- 0
  Xf[, fit$xreg_cols, drop = FALSE]
}

fc_regarima <- function(y, h, d = NA, regressors = c("working_days", "covid")) {
  fit <- fit_regarima(y, d = d, regressors = regressors)
  forecast::forecast(fit, h = h, xreg = future_xreg(y, h, fit), level = levels_pi)
}

#' Simple equal-weight combination of two point forecasts.
#' (No prediction interval: combining intervals needs the joint error
#'  distribution, which is out of scope here.)
combine_mean <- function(fc_a, fc_b) {
  (fc_a$mean + fc_b$mean) / 2
}

#' Readable label such as "Regression with ARIMA(3,1,1)(2,0,0)[12] errors".
model_string <- function(fit) {
  o <- forecast::arimaorder(fit)
  core <- sprintf("ARIMA(%d,%d,%d)", o[1], o[2], o[3])
  if (length(o) > 3 && any(o[4:6] > 0)) core <- sprintf("%s(%d,%d,%d)[%d]", core, o[4], o[5], o[6], o[7])
  if (!is.null(fit$xreg)) sprintf("Regression with %s errors", core) else core
}
