"""
Per-basin ERA5-ONI correlation table, for the ENSO dipole map (notebook 15).

METHOD CAVEAT (carried over from 08b): integrating ERA5 runoff over a
HydroBASINS macro-basin and correlating with ONI was validated against
observed inflow for Colombia (Magdalena-Cauca) and did NOT fully pass --
sign agreed, but peak lag and correlation strength both missed the
declared thresholds. This continent-wide table uses the same method, so
treat it as provisional (sign is probably informative; exact lag/magnitude
per basin is not) until that method is actually validated.

Two very large macro-basins (Amazon, ~5.9M km^2; Parana/Rio de la Plata,
~2.6M km^2) lump climatically heterogeneous sub-regions into one number --
a single correlation for either is likely averaging over an internal
dipole, not reporting one. Confirmed against 08b: Magdalena-Cauca (same
MAIN_BAS) gives rho=-0.26 at lag 0 here vs -0.27 at lag 0 in 08b's
independent implementation.

Runtime: ~14 minutes (130 ERA5 region-year files, 82 basins >= 20,000 km^2).
Run with: python pypsa_sa/notebooks/14b_enso_basin_correlations.py
"""
import time
import numpy as np
import pandas as pd
import geopandas as gpd
import xarray as xr
from pathlib import Path
from scipy.stats import spearmanr
from shapely.geometry import Point

BASE = Path.cwd()
while BASE.name and not (BASE / "pypsa_sa").exists():
    BASE = BASE.parent

BASINS_SHP = BASE / "pypsa_sa" / "data" / "raw" / "basins" / "hybas_sa_lev01-12_v1c" / "hybas_sa_lev06_v1c.shp"
ERA5_DIR = BASE / "pypsa_sa" / "data" / "raw" / "era5"
ONI_CSV = BASE / "pypsa_sa" / "data" / "processed" / "oni_monthly.csv"
OUT_CSV = BASE / "pypsa_sa" / "output" / "tables" / "enso_basin_correlations.csv"

AREA_THRESHOLD_KM2 = 20000
REGIONS = ["colombia", "brasil", "andes_sur", "cono_sur", "venezuela_guayanas"]

t0 = time.time()

print("1. Loading basins and dissolving by MAIN_BAS...")
hb = gpd.read_file(BASINS_SHP)
by_area = hb.groupby("MAIN_BAS")["SUB_AREA"].sum()
keep_ids = by_area[by_area >= AREA_THRESHOLD_KM2].index
hb_keep = hb[hb["MAIN_BAS"].isin(keep_ids)]
macro = hb_keep.dissolve(by="MAIN_BAS")[["geometry"]].reset_index()
macro["area_km2"] = by_area.loc[macro["MAIN_BAS"]].values
print(f"   {len(macro)} macro-basins >= {AREA_THRESHOLD_KM2:,} km^2 (of {len(by_area)} total)")

print("\n2. Building pixel -> basin lookup per ERA5 region (spatial join, done once per region)...")

def region_files(region):
    return sorted(ERA5_DIR.glob(f"{region}_[0-9][0-9][0-9][0-9].nc"))

region_lookup = {}   # region -> DataFrame(y_idx, x_idx, MAIN_BAS)
region_grid = {}      # region -> (var, xname, yname, lons, lats)

for region in REGIONS:
    files = region_files(region)
    if not files:
        print(f"   [{region}] no files found, skipping")
        continue
    ds = xr.open_dataset(files[0])
    var = "runoff" if "runoff" in ds else list(ds.data_vars)[0]
    xname = "x" if "x" in ds[var].dims else "longitude"
    yname = "y" if "y" in ds[var].dims else "latitude"
    lons = ds[xname].values
    lats = ds[yname].values
    ds.close()

    lon_grid, lat_grid = np.meshgrid(lons, lats)   # shape (n_lat, n_lon)
    pts = gpd.GeoDataFrame(
        {"y_idx": np.repeat(np.arange(len(lats)), len(lons)),
         "x_idx": np.tile(np.arange(len(lons)), len(lats))},
        geometry=[Point(lo, la) for lo, la in zip(lon_grid.ravel(), lat_grid.ravel())],
        crs="EPSG:4326",
    )
    joined = gpd.sjoin(pts, macro[["MAIN_BAS", "geometry"]], how="inner", predicate="within")
    region_lookup[region] = joined[["y_idx", "x_idx", "MAIN_BAS"]].reset_index(drop=True)
    region_grid[region] = (var, xname, yname, len(lats), len(lons))
    print(f"   [{region}] grid {len(lats)}x{len(lons)}, {len(joined)} pixels matched to a basin, {len(files)} files")

print(f"\n   done ({time.time()-t0:.1f}s elapsed)")

print("\n3. Integrating runoff per basin, monthly, for every region-year file...")
monthly_parts = []   # list of pd.Series indexed by (MAIN_BAS, month)

for region in REGIONS:
    if region not in region_lookup:
        continue
    lut = region_lookup[region]
    var, xname, yname, n_lat, n_lon = region_grid[region]
    files = region_files(region)
    for f in files:
        ds = xr.open_dataset(f)
        da = ds[var].transpose("time", yname, xname)
        arr = da.values   # (time, n_lat, n_lon)
        flat = arr.reshape(arr.shape[0], -1)   # (time, n_lat*n_lon)
        flat_idx = lut["y_idx"].values * n_lon + lut["x_idx"].values
        sub = flat[:, flat_idx]   # (time, n_pixels_matched)
        df = pd.DataFrame(sub, columns=lut["MAIN_BAS"].values, index=pd.to_datetime(ds["time"].values))
        by_basin = df.T.groupby(level=0).sum().T   # sum pixels within the same basin
        monthly = by_basin.resample("MS").sum()
        monthly["region"] = region
        monthly_parts.append(monthly)
        ds.close()
    print(f"   [{region}] {len(files)} files integrated ({time.time()-t0:.1f}s elapsed)")

print("\n4. Combining regions (summing where a basin spans more than one)...")
all_monthly = pd.concat(monthly_parts)
all_monthly = all_monthly.drop(columns="region")
basin_monthly = all_monthly.groupby(all_monthly.index).sum()   # sum across regions, same month
basin_monthly.index = pd.PeriodIndex(basin_monthly.index, freq="M")
print(f"   combined series: {basin_monthly.index.min()} -> {basin_monthly.index.max()}, {basin_monthly.shape[1]} basins")

print("\n5. Correlating each basin's series with ONI (lag 0-9, Spearman, best |rho|)...")
oni = pd.read_csv(ONI_CSV)
oni["ym"] = pd.to_datetime(oni["date"]).dt.to_period("M")
oni = oni.set_index("ym")["oni"].sort_index()

results = []
for basin_id in basin_monthly.columns:
    series = basin_monthly[basin_id]
    df = pd.concat([oni, series.rename("runoff")], axis=1).dropna()
    if len(df) < 24:
        continue
    best_rho, best_lag, best_p = np.nan, np.nan, np.nan
    for lag in range(0, 10):
        a = df["oni"].iloc[:len(df) - lag] if lag else df["oni"]
        b = df["runoff"].shift(-lag).iloc[:len(df) - lag] if lag else df["runoff"]
        pair = pd.concat([a.reset_index(drop=True), b.reset_index(drop=True)], axis=1).dropna()
        if len(pair) < 24:
            continue
        rho, p = spearmanr(pair.iloc[:, 0], pair.iloc[:, 1])
        if np.isnan(best_rho) or abs(rho) > abs(best_rho):
            best_rho, best_lag, best_p = rho, lag, p
    results.append({"basin_id": basin_id, "corr": best_rho, "lag": best_lag, "p": best_p, "n_months": len(df)})

out = pd.DataFrame(results).merge(
    macro[["MAIN_BAS", "area_km2"]], left_on="basin_id", right_on="MAIN_BAS", how="left"
).drop(columns="MAIN_BAS")
out = out.sort_values("area_km2", ascending=False)

OUT_CSV.parent.mkdir(parents=True, exist_ok=True)
out.to_csv(OUT_CSV, index=False)
print(f"\nWrote {len(out)} basins -> {OUT_CSV}")
print(out.head(15).to_string(index=False))
print(f"\nTotal time: {time.time()-t0:.1f}s")
