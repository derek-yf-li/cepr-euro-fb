# Capital Efficiency & Performance Residuals in European Football (`cepr-euro-fb`)

An empirical and qualitative study isolating the **~10% performance residual ($\epsilon_{c,s}$)** left unexplained by Simon Kuper and Stefan Szymanski's *Soccernomics* wage-bill baseline across Europe's top 10 top-flight leagues (`2023-24` to `2025-26`).

## Project Overview

* **Universe:** Top 10 UEFA top-flight leagues by 2026 Association Coefficient:
  * **Tier 1 (Big Five):** Premier League (`ENG1`), Serie A (`ITA1`), LaLiga (`ESP1`), Bundesliga (`GER1`), Ligue 1 (`FRA1`).
  * **Tier 2 (Challenger Five):** Liga Portugal (`POR1`), Belgian Pro League (`BEL1`), Eredivisie (`NED1`), Süper Lig (`TUR1`), Greek Super League (`GRE1`).
* **Window:** 3 seasons (`2023-24`, `2024-25`, `2025-26`).
* **Case-Study Sample:** **60 clubs** — the top 3 overperformers and bottom 3 underperformers per league, selected objectively via a 3-year Composite Overperformance Index (COI).
* **Methodology:** Parallel panel regressions modelling all-competition $\text{xGD}/90$ and end-of-season ClubElo against log-normalised wage bills and Transfermarkt squad values (relative to league-season medians, with a quadratic ceiling term, league-season fixed effects, Ridge collinearity checks, and 10th/50th/90th quantile regression robustness checks). Full rules are locked in [`00_project_charter.md`](00_project_charter.md).

## Repository Structure

```text
cepr-euro-fb/
├── 00_project_charter.md          # Locked scope, econometric spec & data hygiene rules
├── LICENSE                        # MIT License (applies to code in scripts/)
├── data/
│   ├── clean/                     # Frozen CSV snapshots synced from Google Sheets
│   └── outputs/                   # Model outputs (Z-scores, COI, 60-club selection)
├── scripts/                       # R scripts for syncing, modelling & dossier generation
└── dossiers/                      # 60 4-pillar club case studies organised by league

## License & Data Attribution

* **Code (`scripts/`):** Licensed under the [MIT License](LICENSE).
* **Written Analysis & Dossiers (`dossiers/`, `00_project_charter.md`):** Licensed under [Creative Commons Attribution-NonCommercial 4.0 International (CC BY-NC 4.0)](https://creativecommons.org/licenses/by-nc/4.0/).
* **Third-Party Data (`data/`):** Underlying financial, valuation, and match statistics remain the property of their respective providers (UEFA, Transfermarkt, ClubElo, FotMob, Sofascore, Understat, and Opta/The Analyst). Compiled snapshots in this repository are provided strictly for non-commercial research, reproducibility, and educational purposes.
