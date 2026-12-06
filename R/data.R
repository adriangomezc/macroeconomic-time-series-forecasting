# =============================================================================
# Data loading and cleaning
# =============================================================================

#' Read the Eurostat snapshot and return a tidy monthly data frame.
#' Quantities are converted from 100 kg to kilotonnes (1 kt = 10,000 x 100 kg).
load_imports <- function(path = path_raw) {
  readr::read_csv(path, show_col_types = FALSE) |>
    dplyr::transmute(
      date         = as.Date(paste0(period, "-01")),
      kt_eu27_2020 = qty_100kg_intra_eu27_2020 / 1e4,   # fixed EU27 (2020) composition
      kt_eu_current = qty_100kg_intra_eu_current / 1e4,  # EU as it was at each date
      value_meur   = value_eur_intra_eu27_2020 / 1e6,
      eur_per_kg   = value_meur / kt_eu27_2020           # MEUR / kt = EUR / kg
    )
}

#' Monthly ts object starting in the first month of `df`.
as_monthly_ts <- function(values, df) {
  start <- as.numeric(format(min(df$date), c("%Y", "%m")))
  ts(values, start = start, frequency = 12)
}

#' Build the modelling series.
#'
#' * Uses the fixed-composition EU27 (2020) partner aggregate, so that Brexit
#'   (February 2020) does not create an artificial level shift.
#' * Replaces the January-July 2008 net-mass anomaly by NA and fills it with
#'   forecast::na.interp(), which interpolates on the seasonally adjusted
#'   series (STL) and adds the seasonal component back.
build_model_series <- function(df) {
  y_raw <- as_monthly_ts(df$kt_eu27_2020, df)
  y_na  <- y_raw
  y_na[df$date %in% anomaly_months] <- NA
  y_clean <- forecast::na.interp(y_na)
  list(raw = y_raw, clean = y_clean)
}
