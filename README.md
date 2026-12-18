# PyPSA-SA: basin-resolved capacity expansion of the Andean power system

This repository contains the code, data and analysis of the doctoral thesis

> **Capacity expansion planning of the Andean power system under climate uncertainty: cross-border hydrological complementarity at basin scale**

Lina Marcela León Gasca, PhD in Engineering (Doctorado en Ingeniería), Universidad de los Andes, Bogotá, Colombia. ORCID [0009-0001-7082-8036](https://orcid.org/0009-0001-7082-8036).

- Advisor: Prof. Mauricio Sánchez-Silva (Universidad de los Andes)
- Co-advisor: Dr. Edgar Virgüez
- Co-supervision in France: Prof. Emilio Bastidas-Arteaga (LaSIE, La Rochelle Université)

**Status (December 2026): work in progress.** The candidacy examination was passed in August 2026. The data base and the exploratory analyses are in place. The full expansion model is under construction.

## What the thesis asks

Colombia, Ecuador and Peru generate a large share of their electricity from hydropower, and their reservoirs respond to the same climate driver, the El Niño–Southern Oscillation (ENSO). The thesis asks under which conditions hydrological complementarity between Andean basins creates real value for cross-border interconnection and for generation and storage investments, once transmission limits and climate uncertainty are taken into account.

PyPSA-SA is an open capacity expansion model built on [PyPSA](https://pypsa.org). It represents hydropower at basin scale, with Colombia, Ecuador and Peru as the core and interconnections with Chile and Bolivia as candidate investments.

## What is in the repository so far

- **Transmission network.** Ingestion and cleaning of the South American network published by OLADE (served through UPME's ArcGIS portal): 6,873 lines (about 361,000 km) and 4,109 substations in nine countries, of which 3,373 lines are at 220 kV or more. Cross-border links were checked against OpenStreetMap (9,540 lines retrieved across 23 country pairs). The Brazilian network was validated against official ONS records.
- **Power plants.** A first inventory from the WRI Global Power Plant Database (3,141 plants, 271 GW, twelve countries).
- **Hydrology and ENSO.** Daily inflow series for Colombia (XM) and Brazil (ONS, energia natural afluente), 2000–2025, and the monthly Oceanic Niño Index (NOAA). ERA5 runoff integrated over HydroBASINS macro-basins: the ENSO correlation is significant in 49 of 82 macro-basins and takes both signs (34 negative, 15 positive). For Colombia, observed inflows correlate with ENSO at about −0.58 at a two-month lag, while basin-integrated ERA5 runoff reaches only about −0.27. ERA5-based results are therefore treated as provisional.
- **Toy model.** A three-node Colombia–Ecuador–Peru model used to understand the mechanisms before building the full model. Each experiment has its predictions written down before it is run. The full documentation (in Spanish) is in [`docs/toy_model.md`](docs/toy_model.md). Its parameters are round, illustrative values: they are not data and its numbers should not be cited.

## Repository structure

```
pypsa_sa_thesis/
├── data/
│   ├── raw/          # source data, one folder per source
│   ├── interim/      # intermediate files (e.g. OSM queries by country pair)
│   └── processed/    # cleaned series used by the analyses
├── docs/
│   └── toy_model.md  # documentation of the toy model
├── notebooks/        # analyses, numbered in the order they were developed
├── output/
│   ├── figures/
│   └── tables/
└── src/
    ├── confi.py            # shared project paths
    ├── pypsa_sa_style.py   # figure style
    └── toy/andes.py        # toy model
```

## Notebooks

Some notebooks are documented in Spanish.

| Topic | Notebooks |
|---|---|
| Hydrology and ENSO | `01_enso_hydro_eda`, `02_colombia_ingestion`, `03_eda`, `06_era5_ingestion`, `08_era5_validation`, `08b_era5_basin_validation`, `14b_enso_basin_correlations.py`, `15_plot_ENSO_dipole`, `16_figura3.3_enso_basin_maps`, `17_figura3.3_correlogram`, `21_fig_enso_deficit_aggregation` |
| Transmission network | `04_grid_ingestion`, `09_osm_crossborder`, `11_figura3.2_grid_map`, `13_ons_validation`, `14_tabla3.3`, `19_fig_grid_terrain_restyled` |
| Power plants | `12_plantas` |
| Demand | `05_demand_ingestion` |
| Regional context | `07_hydro_share`, `10_figura3.1_linaje`, `18_fig_hydro_gap_restyled`, `20_fig_resource_demand_heatmap`, `22_fig_irena_lcoe_matrix`, `Figura1.R` |
| Toy model | `10_toy_andes`, `11_toy_E1_fuel_costs`, `12_toy_E2_security` |
| Scratch | `00_Tests` |

## Running the code

The analyses use Python with `pypsa`, `pandas`, `numpy`, `scipy`, `xarray`, `rioxarray`, `rasterio`, `geopandas`, `shapely`, `atlite`, `cdsapi`, `pydataxm`, `matplotlib`, `seaborn`, `contextily`, `openpyxl` and `requests`. The toy model is solved with HiGHS (`highspy`).

Notes:

- Some notebooks locate the data by looking for a folder named `pypsa_sa`. Clone the repository into a folder with that name:
  ```
  git clone https://github.com/LmLeonGc/pypsa_sa_thesis.git pypsa_sa
  ```
- ERA5 files (`.nc`, `.grib`) are not versioned because of their size. They are downloaded again from the Copernicus Climate Data Store with `cdsapi`, which requires a personal CDS account and API key. The key is never stored in the repository.
- Outputs of the toy model (`output/toy/`) are regenerated by `notebooks/10_toy_andes.ipynb`.

## Data sources

| Data | Source |
|---|---|
| Transmission network and substations | OLADE, through UPME's ArcGIS portal |
| Cross-border lines (validation) | OpenStreetMap, Overpass API |
| Brazilian network (validation) | ONS Dados Abertos |
| Power plants | WRI Global Power Plant Database |
| Inflows, Colombia | XM |
| Inflows, Brazil (ENA by subsystem) | ONS |
| Cross-border exchanges, Colombia | XM |
| Oceanic Niño Index | NOAA |
| Runoff | ERA5 (Copernicus Climate Data Store) |
| Basins | HydroBASINS (Lehner and Grill, 2013) |
| Electricity generation by source | Ember, via Our World in Data |
| Boundaries and places | Natural Earth |

Each dataset keeps the license and terms of use of its original source.

## Related publications

- Leon, L., Busch, P., Davis, S.J., Azevedo, I.M.L., Sánchez-Silva, M. & Virgüez, E. (2026). Leveraging South America's natural resources for sustainable development. *Nature Reviews Earth & Environment*, 7, 851–853. https://doi.org/10.1038/s43017-026-00851-6
- Leon, L., Sánchez-Silva, M. & Virgüez, E. (2026). The green resource trap: economic instability and the subordination of decarbonization in South America. *Environmental Research: Energy*. https://doi.org/10.1088/2753-3751/aeada6
- Virgüez, E., Leon, L. & Freese, L.M. (2024). The climate sciences need representation from the Global South. *One Earth*, 7(3), 370–373.

## Contact

Lina Marcela León Gasca · lm.leon@uniandes.edu.co
