# =============================================================================
# Run the whole analysis from the project root:
#     Rscript run_all.R
# or open the project in RStudio and source this file.
#
# Steps: exploratory analysis -> rolling-origin cross-validation (cached)
#        -> hold-out test and final forecast -> HTML report (if Quarto exists).
# To refresh the data from Eurostat first, run analysis/00_download_data.R.
# =============================================================================

if (!file.exists("run_all.R")) {
  stop("Run this script from the project root (the folder that contains run_all.R).")
}

needed <- c("forecast", "ggplot2", "dplyr", "tidyr", "readr", "patchwork", "scales",
            "jsonlite", "knitr", "rmarkdown")
missing <- needed[!vapply(needed, requireNamespace, logical(1), quietly = TRUE)]
if (length(missing) > 0) {
  stop("Missing packages: ", paste(missing, collapse = ", "),
       "\nInstall them with: install.packages(c(",
       paste0('"', missing, '"', collapse = ", "), "))")
}

steps <- c("analysis/01_explore.R",
           "analysis/02_cross_validation.R",
           "analysis/03_test_and_forecast.R")
for (s in steps) {
  message("\n==> ", s)
  source(s, local = new.env())
}

writeLines(capture.output(sessionInfo()), "outputs/session_info.txt")

if (nzchar(Sys.which("quarto"))) {
  message("\n==> Rendering report/report.qmd -> docs/index.html")
  system2("quarto", c("render", "report/report.qmd"))
} else {
  message("\nQuarto not found: skipping the HTML report (figures and tables are in outputs/).")
}
message("\nDone.")
