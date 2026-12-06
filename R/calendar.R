# =============================================================================
# Calendar regressors
# =============================================================================

#' Easter Sunday (Gregorian calendar, anonymous algorithm / Meeus).
easter_sunday <- function(year) {
  a <- year %% 19; b <- year %/% 100; c <- year %% 100
  d <- b %/% 4; e <- b %% 4; f <- (b + 8) %/% 25; g <- (b - f + 1) %/% 3
  h <- (19 * a + b - d - g + 15) %% 30
  i <- c %/% 4; k <- c %% 4
  l <- (32 + 2 * e + 2 * i - h - k) %% 7
  m <- (a + 11 * h + 22 * l) %/% 451
  month <- (h + l - 7 * m + 114) %/% 31
  day <- ((h + l - 7 * m + 114) %% 31) + 1
  as.Date(sprintf("%d-%02d-%02d", year, month, day))
}

#' Spanish national public holidays (common to all regions).
#' Regional and local holidays are not included.
spain_national_holidays <- function(years) {
  fixed <- c("01-01", "01-06", "05-01", "08-15", "10-12", "11-01", "12-06", "12-08", "12-25")
  out <- lapply(years, function(y) {
    c(as.Date(paste0(y, "-", fixed)), easter_sunday(y) - 2)   # + Good Friday
  })
  sort(do.call(c, out))
}

#' Number of working days (Monday-Friday, excluding national holidays)
#' in each month starting at `month_starts` (vector of Dates, day 1).
working_days <- function(month_starts) {
  years <- unique(as.numeric(format(month_starts, "%Y")))
  hol <- spain_national_holidays(years)
  vapply(seq_along(month_starts), function(i) {
    s <- month_starts[i]
    e <- seq(s, by = "month", length.out = 2)[2] - 1
    days <- seq(s, e, by = "day")
    wk <- as.integer(format(days, "%u")) <= 5          # Monday = 1 ... Friday = 5
    sum(wk & !(days %in% hol))
  }, numeric(1))
}

#' Regressor matrix for the regression model with SARIMA errors.
#' `dates` are the first day of each month.
make_xreg <- function(dates) {
  cbind(
    working_days = working_days(dates),
    covid        = as.numeric(dates %in% covid_months)
  )
}
