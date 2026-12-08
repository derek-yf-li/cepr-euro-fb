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
```

## License & Data Attribution

* **Code (`scripts/`):** Licensed under the [MIT License](LICENSE).
* **Written Analysis & Dossiers (`dossiers/`, `00_project_charter.md`):** Licensed under [Creative Commons Attribution-NonCommercial 4.0 International (CC BY-NC 4.0)](https://creativecommons.org/licenses/by-nc/4.0/). You may share, quote, and adapt the written analysis for non-commercial purposes with appropriate credit, but commercial use or republication without explicit permission is prohibited.
* **Third-Party Data (`data/`):** Underlying financial, valuation, and match statistics remain the property of their respective providers (UEFA, Transfermarkt, ClubElo, FotMob, Sofascore, Understat, and Opta/The Analyst). Compiled snapshots in this repository are provided strictly for non-commercial research, reproducibility, and educational purposes.