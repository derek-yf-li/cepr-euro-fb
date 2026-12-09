# 01b_pull_beyondelo.R
# Pulls historical start/end beyondELO snapshots via public-api.beyondelo.com
# Attribution: beyondELO (https://beyondelo.com), licensed CC BY 4.0

library(googlesheets4)
library(dplyr)
library(readr)
library(purrr)
library(curl)
library(jsonlite)

if (file.exists(".Renviron")) readRenviron(".Renviron")
api_key <- Sys.getenv("BEYONDELO_API_KEY")
if (!nzchar(api_key)) stop("BEYONDELO_API_KEY not found. Check your .Renviron file.")

sheet_url <- "https://docs.google.com/spreadsheets/d/10t2DA20s2m8cdonUThEbM59E9vCrpTQ3HHsLZmYtN90/edit"

season_dates <- tibble(
  season     = c("2023-24", "2024-25", "2025-26"),
  start_date = c("2023-08-01", "2024-08-01", "2025-08-01"),
  end_date   = c("2024-06-05", "2025-06-05", "2026-06-05")
)

dir.create("data/raw/beyondelo", recursive = TRUE, showWarnings = FALSE)

# Generic GET helper with 429/503 retries
beyondelo_get <- function(url) {
  for (attempt in 1:6) {
    h <- new_handle()
    handle_setheaders(h, "X-API-Key" = api_key, "Accept" = "application/json")
    handle_setopt(h, connecttimeout = 30L, timeout = 60L)
    resp <- curl_fetch_memory(url, handle = h)

    if (resp$status_code == 200L) {
      return(fromJSON(rawToChar(resp$content), flatten = TRUE))
    }
    if (resp$status_code %in% c(429L, 503L)) {
      wait_s <- 5L * attempt
      message(sprintf("  HTTP %d (attempt %d/6) - waiting %ds...", resp$status_code, attempt, wait_s))
      Sys.sleep(wait_s)
    } else {
      stop(sprintf("API error %d for %s: %s", resp$status_code, url, rawToChar(resp$content)))
    }
  }
  stop("Failed after retries: ", url)
}

# 1. Fetch & cache daily ranked board
fetch_beyondelo <- function(date_str) {
  cache_file <- file.path("data/raw/beyondelo", paste0("beyondelo_", date_str, ".csv"))
  if (file.exists(cache_file)) return(read_csv(cache_file, show_col_types = FALSE))

  all_pages <- list()
  page <- 1L
  repeat {
    url <- sprintf("https://public-api.beyondelo.com/v1/rankings/clubs?date=%s&per_page=1000&page=%d", date_str, page)
    message("Fetching ", url, " ...")
    parsed <- beyondelo_get(url)
    chunk  <- as_tibble(parsed$data)
    if (nrow(chunk) == 0L) break
    all_pages[[page]] <- chunk
    total    <- parsed$meta$total %||% nrow(chunk)
    per_page <- parsed$meta$per_page %||% 1000L
    if (page * per_page >= total) break
    page <- page + 1L
    Sys.sleep(0.5)
  }

  df <- bind_rows(all_pages)
  name_col   <- intersect(c("name", "club_name", "club.name", "club"), names(df))[1]
  rating_col <- intersect(c("rating", "elo", "beyond_elo"), names(df))[1]

  out <- df |>
    transmute(
      beyondelo_name = as.character(.data[[name_col]]),
      elo_val        = round(as.numeric(.data[[rating_col]]), 2)
    ) |>
    distinct(beyondelo_name, .keep_all = TRUE)

  write_csv(out, cache_file)
  Sys.sleep(0.5)
  out
}

# 2. Fetch & cache club directory (for slug lookup on unranked/promoted clubs)
fetch_club_directory <- function() {
  cache_file <- file.path("data/raw/beyondelo", "clubs_directory.csv")
  if (file.exists(cache_file)) return(read_csv(cache_file, show_col_types = FALSE))

  all_pages <- list()
  page <- 1L
  repeat {
    url <- sprintf("https://public-api.beyondelo.com/v1/clubs?per_page=1000&page=%d", page)
    message("Fetching club directory page ", page, " ...")
    parsed <- beyondelo_get(url)
    chunk  <- as_tibble(parsed$data)
    if (nrow(chunk) == 0L) break
    all_pages[[page]] <- chunk
    total    <- parsed$meta$total %||% nrow(chunk)
    per_page <- parsed$meta$per_page %||% 1000L
    if (page * per_page >= total) break
    page <- page + 1L
    Sys.sleep(0.5)
  }

  out <- bind_rows(all_pages) |>
    transmute(slug = as.character(slug), name = as.character(name)) |>
    distinct(name, .keep_all = TRUE)
  write_csv(out, cache_file)
  out
}

# 3. Fallback: pull a club's rating on/before target_date from /v1/clubs/{slug}/history
fetch_club_history_elo <- function(slug, target_date) {
  if (is.na(slug) || !nzchar(slug)) return(NA_real_)
  cache_file <- file.path("data/raw/beyondelo", paste0("history_", slug, ".csv"))

  if (file.exists(cache_file)) {
    hist_df <- read_csv(cache_file, show_col_types = FALSE)
  } else {
    url <- sprintf("https://public-api.beyondelo.com/v1/clubs/%s/history", slug)
    message("Fetching club history for ", slug, " ...")
    parsed <- beyondelo_get(url)
    raw_df <- as_tibble(parsed$data)
    if (nrow(raw_df) == 0L) return(NA_real_)

    date_col   <- intersect(c("date", "match_date", "played_at", "timestamp"), names(raw_df))[1]
    rating_col <- intersect(c("elo", "rating", "elo_after", "rating_after"), names(raw_df))[1]
    before_col <- intersect(c("elo_before", "rating_before", "pre_elo"), names(raw_df))[1]

    hist_df <- tibble(
      match_date = as.Date(substr(as.character(raw_df[[date_col]]), 1, 10)),
      elo_after  = round(as.numeric(raw_df[[rating_col]]), 2),
      elo_before = if (!is.na(before_col)) round(as.numeric(raw_df[[before_col]]), 2) else NA_real_
    ) |>
      arrange(match_date)

    write_csv(hist_df, cache_file)
    Sys.sleep(0.5)
  }

  target <- as.Date(target_date)
  prior  <- hist_df |> filter(match_date <= target)
  if (nrow(prior) > 0L) {
    return(tail(prior$elo_after, 1))
  }

  # If promoted club has no rated match before Aug 1, use pre-matchday-1 (or first rated match)
  after <- hist_df |> filter(match_date > target, match_date <= target + 60)
  if (nrow(after) > 0L) {
    val <- if (!is.na(after$elo_before[1])) after$elo_before[1] else after$elo_after[1]
    message(sprintf("  Note: %s had no pre-%s match; using first season rating (%.2f on %s)",
                    slug, target_date, val, after$match_date[1]))
    return(val)
  }
  NA_real_
}

# 4. Pull all 6 snapshots
elo_start_tbl <- map2_dfr(season_dates$season, season_dates$start_date, function(s, d) {
  fetch_beyondelo(d) |> transmute(season = s, beyondelo_name, elo_start_new = elo_val)
})

elo_end_tbl <- map2_dfr(season_dates$season, season_dates$end_date, function(s, d) {
  fetch_beyondelo(d) |> transmute(season = s, beyondelo_name, elo_end_new = elo_val)
})

# 5. Read live tabs from Google Sheets
master <- read_sheet(sheet_url, sheet = "master_club_seasons")
lookup <- read_sheet(sheet_url, sheet = "club_id_lookup") |>
  select(club_id, uefa_name, fotmob_name, clubelo_name)

# 6. Join across fotmob_name, uefa_name, club_name, and clubelo_name
joined <- master |>
  left_join(lookup, by = "club_id") |>
  left_join(season_dates, by = "season") |>
  left_join(elo_start_tbl, by = c("season", "fotmob_name"  = "beyondelo_name")) |>
  left_join(elo_start_tbl |> rename(s_fb1 = elo_start_new), by = c("season", "uefa_name"    = "beyondelo_name")) |>
  left_join(elo_start_tbl |> rename(s_fb2 = elo_start_new), by = c("season", "club_name"    = "beyondelo_name")) |>
  left_join(elo_start_tbl |> rename(s_fb3 = elo_start_new), by = c("season", "clubelo_name" = "beyondelo_name")) |>
  left_join(elo_end_tbl,   by = c("season", "fotmob_name"  = "beyondelo_name")) |>
  left_join(elo_end_tbl   |> rename(e_fb1 = elo_end_new),   by = c("season", "uefa_name"    = "beyondelo_name")) |>
  left_join(elo_end_tbl   |> rename(e_fb2 = elo_end_new),   by = c("season", "club_name"    = "beyondelo_name")) |>
  left_join(elo_end_tbl   |> rename(e_fb3 = elo_end_new),   by = c("season", "clubelo_name" = "beyondelo_name")) |>
  mutate(
    elo_start_final = coalesce(elo_start_new, s_fb1, s_fb2, s_fb3),
    elo_end_final   = coalesce(elo_end_new,   e_fb1, e_fb2, e_fb3)
  )

# 7. Backfill any remaining NAs (e.g. promoted clubs on Aug 1) via /v1/clubs/{slug}/history
if (any(is.na(joined$elo_start_final) | is.na(joined$elo_end_final))) {
  dir_tbl <- fetch_club_directory()
  joined <- joined |>
    left_join(dir_tbl |> rename(slug1 = slug), by = c("fotmob_name"  = "name")) |>
    left_join(dir_tbl |> rename(slug2 = slug), by = c("uefa_name"    = "name")) |>
    left_join(dir_tbl |> rename(slug3 = slug), by = c("club_name"    = "name")) |>
    left_join(dir_tbl |> rename(slug4 = slug), by = c("clubelo_name" = "name")) |>
    mutate(slug = coalesce(slug1, slug2, slug3, slug4))

  for (i in seq_len(nrow(joined))) {
    if (is.na(joined$elo_start_final[i])) {
      joined$elo_start_final[i] <- fetch_club_history_elo(joined$slug[i], joined$start_date[i])
    }
    if (is.na(joined$elo_end_final[i])) {
      joined$elo_end_final[i] <- fetch_club_history_elo(joined$slug[i], joined$end_date[i])
    }
  }
}

# 8. Final check & write ONLY columns W:X
unmatched <- joined |>
  filter(is.na(elo_start_final) | is.na(elo_end_final)) |>
  select(club_id, club_name, season, elo_start_final, elo_end_final)

if (nrow(unmatched) > 0) {
  message("\nWARNING: ", nrow(unmatched), " rows still unmatched:")
  print(unmatched, n = Inf)
} else {
  message("\nAll ", nrow(joined), " rows matched cleanly (60/60) against beyondELO!")
}

elo_write_df <- joined |>
  transmute(elo_start = elo_start_final, elo_end = elo_end_final)

range_write(
  ss        = sheet_url,
  data      = elo_write_df,
  sheet     = "master_club_seasons",
  range     = "W2",
  col_names = FALSE,
  reformat  = FALSE
)

message("Updated columns W:X in master_club_seasons. Column Y (elo_delta) will auto-calculate.")