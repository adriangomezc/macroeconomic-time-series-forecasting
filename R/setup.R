# =============================================================================
# Project setup: packages, paths, key dates and the shared plotting style.
# Sourced at the top of every analysis script.
# =============================================================================

suppressPackageStartupMessages({
  library(forecast)
  library(ggplot2)
  library(dplyr)
  library(tidyr)
  library(readr)
  library(patchwork)
  library(scales)
})

set.seed(2026)

# ---- Paths ------------------------------------------------------------------
# All scripts are run from the project root (run_all.R checks this).
path_raw     <- "data/raw/eurostat_ds045409_spain_intra_eu_imports.csv"
path_anomaly <- "data/raw/anomaly_2008_hs2_check.csv"
dir_fig      <- "outputs/figures"
dir_tab      <- "outputs/tables"
dir_cache    <- "outputs/cache"
for (d in c(dir_fig, dir_tab, dir_cache)) dir.create(d, recursive = TRUE, showWarnings = FALSE)

# ---- Key dates ---------------------------------------------------------------
# Development sample: everything used to choose and tune models.
# Test sample: the last 12 months, untouched until the final evaluation.
dev_end     <- c(2025, 9)   # last month of the development sample
test_start  <- c(2025, 10)  # first month of the hold-out test year
cv_first_origin <- c(2014, 12) # first forecast origin in rolling-origin CV
horizon     <- 12           # forecast horizon (months)

# Months treated as a measurement anomaly in the net-mass data (see README).
anomaly_months <- seq(as.Date("2008-01-01"), as.Date("2008-07-01"), by = "month")
# COVID-19 lockdown months, modelled as a temporary level shift.
covid_months   <- seq(as.Date("2020-04-01"), as.Date("2020-06-01"), by = "month")

# ---- Plot style ----------------------------------------------------------------
pal <- c(
  observed       = "#191919",
  "Seasonal naive" = "#9a9a9a",
  ETS            = "#257de0",
  SARIMA         = "#00b894",
  "Regression + SARIMA errors" = "#f47230",
  "Combination (ETS + Reg-SARIMA)" = "#6a4ce2"
)
model_levels <- c("Seasonal naive", "ETS", "SARIMA",
                  "Regression + SARIMA errors", "Combination (ETS + Reg-SARIMA)")

source_caption <- "Source: Eurostat Comext (DS-045409), Spain, imports of all products, net mass."

theme_project <- function(base_size = 12) {
  theme_minimal(base_size = base_size) +
    theme(
      plot.title.position = "plot",
      plot.title    = element_text(face = "bold", size = rel(1.15)),
      plot.subtitle = element_text(colour = "#555555", margin = margin(b = 8)),
      plot.caption  = element_text(colour = "#777777", size = rel(0.75), hjust = 0),
      panel.grid.minor = element_blank(),
      panel.grid.major = element_line(colour = "#e6e6e6", linewidth = 0.3),
      axis.title    = element_text(colour = "#555555", size = rel(0.85)),
      axis.text     = element_text(colour = "#555555"),
      legend.position = "top",
      legend.justification = "left",
      legend.title  = element_blank(),
      strip.text    = element_text(face = "bold", hjust = 0)
    )
}
theme_set(theme_project())

save_fig <- function(plot, name, width = 10, height = 5.5) {
  ggsave(file.path(dir_fig, paste0(name, ".png")), plot,
         width = width, height = height, dpi = 200, bg = "white")
  invisible(plot)
}

save_tab <- function(df, name, digits = 3) {
  df <- dplyr::mutate(df, dplyr::across(where(is.numeric), ~ round(.x, digits)))
  readr::write_csv(df, file.path(dir_tab, paste0(name, ".csv")))
  invisible(df)
}

# Convert a ts time index to Date (first day of month).
ts_dates <- function(x) {
  tt <- time(x)
  as.Date(sprintf("%d-%02d-01", floor(tt + 1e-6), round((tt - floor(tt + 1e-6)) * 12) + 1))
}
