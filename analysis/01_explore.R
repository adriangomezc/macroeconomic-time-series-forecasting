# =============================================================================
# 01 - Exploratory analysis and data-quality checks
#
# Produces the descriptive figures and the evidence behind the two
# data decisions: (1) fixed EU27 composition, (2) the 2008 net-mass anomaly.
# =============================================================================

source("R/setup.R"); source("R/data.R"); source("R/calendar.R")

df <- load_imports()
s  <- build_model_series(df)
df$kt_clean <- as.numeric(s$clean)

shade <- function(from, to, label, fill = "#f2a600") {
  list(
    annotate("rect", xmin = as.Date(from), xmax = as.Date(to), ymin = -Inf, ymax = Inf,
             fill = fill, alpha = 0.15),
    annotate("text", x = as.Date(from), y = Inf, label = label, hjust = -0.05, vjust = 1.4,
             size = 3.2, colour = "#555555")
  )
}

# ---- Figure 1: the series, before and after cleaning --------------------------
p1 <- ggplot(df, aes(date)) +
  shade("2008-01-01", "2008-08-01", "2008 net-mass anomaly") +
  shade("2020-04-01", "2020-07-01", "COVID-19 lockdown") +
  geom_line(aes(y = kt_eu27_2020, colour = "Published data"), linewidth = 0.4) +
  geom_line(aes(y = kt_clean, colour = "Modelling series (anomaly interpolated)"), linewidth = 0.6) +
  scale_colour_manual(values = c("Published data" = "#b5b5b5",
                                 "Modelling series (anomaly interpolated)" = "#191919")) +
  scale_y_continuous(labels = label_comma()) +
  labs(title = "Spanish imports from the EU, 2000-2026",
       subtitle = "Monthly net mass, fixed EU27 (2020) partner composition",
       x = NULL, y = "Kilotonnes per month", caption = source_caption)
save_fig(p1, "fig01_series")

# ---- Figure 2: why a fixed partner composition --------------------------------
comp <- df |>
  filter(date >= as.Date("2016-01-01"), date <= as.Date("2022-12-01")) |>
  select(date, `EU as at each date (INT_EU)` = kt_eu_current,
         `Fixed EU27 2020 (INT_EU27_2020)` = kt_eu27_2020) |>
  pivot_longer(-date)
p2 <- ggplot(comp, aes(date, value, colour = name)) +
  annotate("segment", x = as.Date("2020-02-01"), xend = as.Date("2020-02-01"),
           y = -Inf, yend = Inf, linetype = "dashed", colour = "#777777") +
  annotate("text", x = as.Date("2020-02-01"), y = Inf, vjust = 1.4, hjust = -0.05, size = 3.2,
           label = "UK leaves the EU aggregate", colour = "#555555") +
  geom_line(linewidth = 0.6) +
  scale_colour_manual(values = c("#f47230", "#191919")) +
  scale_y_continuous(labels = label_comma()) +
  labs(title = "Brexit creates an artificial drop in the 'current EU' series",
       subtitle = "Before February 2020 the current-composition aggregate includes the United Kingdom",
       x = NULL, y = "Kilotonnes per month", caption = source_caption)
save_fig(p2, "fig02_partner_composition")
gap <- df |>
  filter(date >= as.Date("2019-02-01"), date <= as.Date("2020-01-01")) |>
  summarise(months = n(), mean_gap_kt = mean(kt_eu_current - kt_eu27_2020),
            mean_gap_pct = 100 * mean((kt_eu_current - kt_eu27_2020) / kt_eu27_2020))
save_tab(gap, "brexit_composition_gap_12m_before", digits = 1)

# Size of the anomaly: each 2008 month vs. the same month of 2007.
same_month_2007 <- match(as.Date(paste0("2007", format(anomaly_months, "-%m-01"))), df$date)
in_window <- match(anomaly_months, df$date)
anomaly_size <- data.frame(
  month = format(anomaly_months, "%Y-%m"),
  mass_vs_2007_pct  = 100 * (df$kt_eu27_2020[in_window] / df$kt_eu27_2020[same_month_2007] - 1),
  value_vs_2007_pct = 100 * (df$value_meur[in_window] / df$value_meur[same_month_2007] - 1))
save_tab(anomaly_size, "anomaly_2008_size_vs_2007", digits = 1)

# ---- Figure 3: the 2008 anomaly is in the kilos, not in the euros -------------
base07 <- df |> filter(format(date, "%Y") == "2007") |>
  summarise(m = mean(kt_eu27_2020), v = mean(value_meur))
idx <- df |>
  filter(date >= as.Date("2006-01-01"), date <= as.Date("2009-12-01")) |>
  transmute(date,
            `Net mass (kt)` = 100 * kt_eu27_2020 / base07$m,
            `Value (EUR)`   = 100 * value_meur / base07$v) |>
  pivot_longer(-date)
p3 <- ggplot(idx, aes(date, value, colour = name)) +
  shade("2008-01-01", "2008-08-01", "Anomaly window") +
  geom_hline(yintercept = 100, colour = "#9a9a9a", linewidth = 0.3) +
  geom_line(linewidth = 0.7) +
  scale_colour_manual(values = c("Net mass (kt)" = "#191919", "Value (EUR)" = "#257de0")) +
  labs(title = "In early 2008 the weight jumps while the value does not",
       subtitle = "Index, 2007 average = 100. A ~40% rise in tonnes with flat or falling euros points to a recording problem",
       x = NULL, y = "Index (2007 = 100)", caption = source_caption)
save_fig(p3, "fig03_anomaly_2008")

anom <- readr::read_csv(path_anomaly, show_col_types = FALSE)
anom_tab <- anom |>
  filter(period %in% c("2007-03", "2008-03", "2009-03")) |>
  mutate(eur_per_kg = value_meur / qty_kt) |>
  select(product, product_label, period, value_meur, qty_kt, eur_per_kg)
save_tab(anom_tab, "anomaly_2008_evidence", digits = 2)

# ---- Figure 4: seasonality ------------------------------------------------------
seas <- df |>
  filter(date >= as.Date("2010-01-01"), date <= as.Date("2025-09-01")) |>
  mutate(month = factor(month.abb[as.integer(format(date, "%m"))], levels = month.abb),
         year = format(date, "%Y")) |>
  group_by(year) |>
  mutate(rel = 100 * kt_clean / mean(kt_clean)) |>
  ungroup()
p4 <- ggplot(seas, aes(month, rel)) +
  geom_hline(yintercept = 100, colour = "#9a9a9a", linewidth = 0.3) +
  geom_boxplot(width = 0.55, outlier.size = 0.8, colour = "#191919", fill = "#e9f2fc") +
  labs(title = "August is the seasonal trough; March and October are the peaks",
       subtitle = "Each month relative to its year's average (2010-2025)",
       x = NULL, y = "% of the annual mean", caption = source_caption)
save_fig(p4, "fig04_seasonality", height = 5)

# ---- Figure 5: working days matter -----------------------------------------------
dec <- stl(window(s$clean, end = dev_end), s.window = "periodic", robust = TRUE)
wd <- data.frame(date = ts_dates(dec$time.series),
                 remainder = as.numeric(dec$time.series[, "remainder"])) |>
  mutate(wd = working_days(date), month = format(date, "%m")) |>
  group_by(month) |> mutate(wd_dev = wd - mean(wd)) |> ungroup() |>
  filter(!date %in% covid_months)
wd_fit <- lm(remainder ~ wd_dev, data = wd)
save_tab(data.frame(term = c("intercept", "extra working day (kt)"),
                    estimate = coef(wd_fit),
                    std_error = summary(wd_fit)$coefficients[, 2]),
         "working_days_stl_regression", digits = 1)
p5 <- ggplot(wd, aes(wd_dev, remainder)) +
  geom_hline(yintercept = 0, colour = "#9a9a9a", linewidth = 0.3) +
  geom_point(size = 1.6, alpha = 0.55, colour = "#257de0") +
  geom_smooth(method = "lm", formula = y ~ x, se = TRUE, colour = "#191919",
              fill = "#cccccc", linewidth = 0.8) +
  labs(title = sprintf("One extra working day adds roughly %d kt of imports",
                       round(coef(wd_fit)[2], -1)),
       subtitle = "STL remainder vs. working days relative to the average for that calendar month (COVID months excluded)",
       x = "Working days vs. the same calendar month on average",
       y = "STL remainder (kt)", caption = source_caption)
save_fig(p5, "fig05_working_days", height = 5)

# ---- Figure 6: STL decomposition ---------------------------------------------------
stl_df <- data.frame(date = ts_dates(dec$time.series),
                     Data = as.numeric(window(s$clean, end = dev_end)),
                     Trend = as.numeric(dec$time.series[, "trend"]),
                     Seasonal = as.numeric(dec$time.series[, "seasonal"]),
                     Remainder = as.numeric(dec$time.series[, "remainder"])) |>
  pivot_longer(-date) |>
  mutate(name = factor(name, levels = c("Data", "Trend", "Seasonal", "Remainder")))
p6 <- ggplot(stl_df, aes(date, value)) +
  geom_line(linewidth = 0.4, colour = "#191919") +
  facet_wrap(~name, ncol = 1, scales = "free_y") +
  labs(title = "STL decomposition of the modelling series",
       subtitle = "Robust STL, periodic seasonality, development sample (2000-01 to 2025-09)",
       x = NULL, y = "Kilotonnes", caption = source_caption)
save_fig(p6, "fig06_stl", height = 7)

# ---- Summary table -------------------------------------------------------------------
summ <- data.frame(
  item = c("First month", "Last month", "Months", "Mean (kt)", "SD (kt)", "Min (kt)", "Max (kt)",
           "Eurostat dataset", "Snapshot downloaded"),
  value = c(format(min(df$date), "%Y-%m"), format(max(df$date), "%Y-%m"), nrow(df),
            round(mean(df$kt_clean)), round(sd(df$kt_clean)),
            round(min(df$kt_clean)), round(max(df$kt_clean)),
            "DS-045409 (Comext)", "2026-12-06 (Eurostat update of 2026-11-13)")
)
readr::write_csv(summ, file.path(dir_tab, "data_summary.csv"))

message("01_explore.R done")
