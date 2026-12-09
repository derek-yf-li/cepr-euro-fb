# 01_sync_sheets.R
# Pulls live tabs from football_capital_efficiency_db and freezes CSV snapshots in data/clean/

library(googlesheets4)
library(readr)

sheet_url <- "https://docs.google.com/spreadsheets/d/10t2DA20s2m8cdonUThEbM59E9vCrpTQ3HHsLZmYtN90/edit"

tabs <- c(
  "master_club_seasons",
  "club_id_lookup",
  "xg_cross_validation"
)

dir.create("data/clean", recursive = TRUE, showWarnings = FALSE)

for (tab in tabs) {
  df <- read_sheet(sheet_url, sheet = tab)
  out_path <- file.path("data/clean", paste0(tab, ".csv"))
  write_csv(df, out_path)
  message(sprintf("Synced %-22s -> %s (%d rows)", tab, out_path, nrow(df)))
}