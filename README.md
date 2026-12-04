## correspondence-paper-ps403
Final assignment for Northwestern University PS 403, Probability and Statistics.

## Redemption through Rebellion: Replication and Extension

## What this repository contains

| File or folder | Contents |
|---|---|
| `REPLICATION.R` | Replicates the article's Tables 1, 2, 3, and 5 and Figures 7 and 8, with corrected versions where the code and article disagree |
| `EXTENSION.R` | Extension: transhumant pastoralism and the effect of territorial fractionalization in Africa |
| `Cederman, Ruegger, Schvitz Replication/` | Data from the article's replication package |
| `McGuirk and Nunn Replication/` | Data from the McGuirk and Nunn (2025) replication package |
| `Final Stuff/` | Every table and figure in the paper, as produced by the scripts |

## How to reproduce the results

1. Download or clone this repository, keeping the folder structure as it is. The scripts find the data by these folder names.
2. Open RStudio and set the working directory to the repository folder (Session > Set Working Directory > Choose Directory).
3. Install the packages once:
   ```r
   install.packages(c("haven", "sandwich", "lmtest", "modelsummary", "tinytable", "webshot2", "mediation"))
   ```
4. Run `REPLICATION.R`, then `EXTENSION.R`, from top to bottom. Each script saves its tables and figures to `Final Stuff/`.

The mediation analysis (the article's Figure 8) uses simulation; the script sets a seed so the results are the same on every run.

## Where each exhibit in the paper comes from

| Paper | Article | Script | Output file |
|---|---|---|---|
| Table 1: Summary of replication results | — | `REPLICATION.R` | `replication_summary_table.png` |
| Table 2 | Table 1 | `REPLICATION.R` | `replication_table_1.png` |
| Table 3 | Table 2 | `REPLICATION.R` | `replication_table_2.png` |
| Figure 1 | Figure 7 | `REPLICATION.R` | `replication_figure_7.png` |
| Figure 2 | Figure 8 | `REPLICATION.R` | `replication_figure_8.png` |
| Table 4 | Table 3 | `REPLICATION.R` | `replication_table_3.png` |
| Table 5 | Table 5 | `REPLICATION.R` | `replication_table_5.png` |
| Table 6: Summary of extension results | — | `EXTENSION.R` | `extension_table_6.png` |
| Table 7 | — | `EXTENSION.R` | `extension_table_7.png` |
| Figure 3 | — | `EXTENSION.R` | `extension_figure_3.png` |

## Data sources

- Cederman, Lars-Erik, Seraina Rüegger, and Guy Schvitz. 2022. Replication data for "Redemption through Rebellion." Harvard Dataverse. https://dataverse.harvard.edu/dataset.xhtml?persistentId=doi:10.7910/DVN/SLWCLZ
- McGuirk, Eoin, and Nathan Nunn. 2025. Replication package for "Transhumant Pastoralism, Climate Change, and Conflict in Africa." *Review of Economic Studies*. https://zenodo.org/records/20767114

## Use of AI

Anthropic's Claude was used to translate the Stata code into R and to help write / debug code where needed.
