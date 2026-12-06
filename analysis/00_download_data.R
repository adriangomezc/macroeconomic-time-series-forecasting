# =============================================================================
# 00 - (Optional) refresh the data snapshot from the Eurostat API
#
# The repository ships a snapshot (data/raw/), so the analysis runs offline.
# Run this script only to update the data:
#     Rscript analysis/00_download_data.R
# Newer data will change every number in the README: re-run run_all.R and
# review the text afterwards. Eurostat also revises recent months.
#
# Dataset: Comext DS-045409 "EU trade since 1988 by HS2-4-6 and CN8"
#   reporter = ES (Spain), flow = 1 (imports), product = TOTAL, freq = M
#   partner  = INT_EU27_2020 (fixed EU27) and INT_EU (EU at each date)
#   indicators = QUANTITY_IN_100KG, VALUE_IN_EUROS
# =============================================================================

library(jsonlite)

api_url <- function(partner, indicator) {
  paste0("https://ec.europa.eu/eurostat/api/comext/dissemination/statistics/1.0/data/DS-045409",
         "?reporter=ES&product=TOTAL&flow=1&freq=M&lang=en",
         "&partner=", partner, "&indicators=", indicator)
}

#' Parse a JSON-stat 2.0 response that varies only along `time`.
parse_time_series <- function(js) {
  idx <- unlist(js$dimension$time$category$index)          # "2000-01" -> 0-based position
  val <- unlist(js$value)                                    # names are 0-based positions
  out <- data.frame(period = names(idx), value = NA_real_)
  pos <- match(as.character(idx), names(val))
  out$value <- unname(val[pos])
  out
}

fetch_series <- function(partner, indicator) {
  js <- jsonlite::fromJSON(api_url(partner, indicator), simplifyVector = FALSE)
  s <- parse_time_series(js)
  attr(s, "updated") <- js$updated
  s
}

if (sys.nframe() == 0L) {   # only when run as a script, not when sourced for tests
  q27 <- fetch_series("INT_EU27_2020", "QUANTITY_IN_100KG")
  qeu <- fetch_series("INT_EU", "QUANTITY_IN_100KG")
  v27 <- fetch_series("INT_EU27_2020", "VALUE_IN_EUROS")

  out <- data.frame(period = q27$period,
                    qty_100kg_intra_eu27_2020 = q27$value,
                    qty_100kg_intra_eu_current = qeu$value[match(q27$period, qeu$period)],
                    value_eur_intra_eu27_2020 = v27$value[match(q27$period, v27$period)])
  out <- out[out$period >= "2000-01" & !is.na(out$qty_100kg_intra_eu27_2020), ]

  write.csv(out, "data/raw/eurostat_ds045409_spain_intra_eu_imports.csv",
            row.names = FALSE, quote = FALSE)
  message("Saved ", nrow(out), " months (", out$period[1], " to ", tail(out$period, 1),
          "). Eurostat last update: ", attr(q27, "updated"),
          ". Update the snapshot date in analysis/01_explore.R and data/README.md.")
}
