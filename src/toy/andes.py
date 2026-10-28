"""
Stylised 3-node Andean toy model (CO–EC–PE), shared by the toy notebooks (11_*, 12_*, ...).

Why a module: every experiment (E1, E2, ...) changes ONE parameter on top of an identical base.
Keeping the model here guarantees the base is the same everywhere and that notebook 10 is
reproduced exactly with the default parameters.

Every parameter is an illustrative round value (see docs/toy_model.md). They are NOT data.

Usage
-----
    from toy import andes as toy
    p = toy.params(fuel={"PE": 40, "EC": 130, "CO": 80})       # override only what changes
    n = toy.solve(toy.build("anti", p))
    toy.summarize(n, "anti", p)

Cases
-----
    "anti"      EC and PE inflows in anti-phase (rho = -1), 3 nodes
    "corr"      EC and PE inflows in phase      (rho = +1), 3 nodes
    "agg_anti"  as "anti" but EC and PE merged into one node "ECPE"
    "agg_corr"  as "corr" but EC and PE merged into one node "ECPE"
"""
import logging
from copy import deepcopy

import numpy as np
import pandas as pd
import pypsa

DAYS = np.arange(365)
CASES = ["anti", "corr", "agg_anti", "agg_corr"]

BASE = {
    # --- economics
    "wacc": 0.08,
    "line_capex_total": 277.7e6,   # USD, order of magnitude of the reported EC–PE licence
    "line_mw_ref": 1500,           # MW, assumed only to get a cost per MW
    "line_life": 40,               # years
    "gas_overnight": 900_000,      # USD/MW, new CCGT
    "gas_life": 25,                # years
    "shed_cost": 3000.0,           # USD/MWh, value of lost load
    "fuel": {"CO": 70.0, "EC": 70.0, "PE": 70.0},   # USD/MWh, marginal cost of gas by country
    # --- physical system
    "system": {
        "CO": dict(load=8000, hydro_p=11000, hydro_e=16.5e6, inflow=5600, gas=5000),
        "EC": dict(load=3500, hydro_p=5100,  hydro_e=1.02e6, inflow=2800, gas=1500),
        "PE": dict(load=7500, hydro_p=6500,  hydro_e=1.95e6, inflow=5600, gas=5000),
    },
    "co_link_mw": 500,
    # --- stylised hydrology
    "ec_peak_day": 170,
    "pe_peak_day": {"anti": 352, "corr": 170},
}

# Approximate node locations (lon, lat) for schematic maps. Not the real buses.
COORDS = {"CO": (-74.1, 4.6), "EC": (-78.5, -0.2), "PE": (-75.5, -11.5), "ECPE": (-77.0, -5.8)}


# ----------------------------------------------------------------------------- parameters
def _merge(base, new):
    for k, v in new.items():
        if isinstance(v, dict) and isinstance(base.get(k), dict):
            _merge(base[k], v)
        else:
            base[k] = v


def params(**overrides):
    """Copy of BASE with nested overrides, e.g. params(system={"PE": {"hydro_p": 9000}})."""
    unknown = set(overrides) - set(BASE)
    if unknown:
        raise KeyError(f"Unknown parameter(s): {unknown}")
    p = deepcopy(BASE)
    _merge(p, deepcopy(overrides))
    return p


def annuity(r, n_years):
    """Capital recovery factor a(r, n) = r / (1 - (1 + r)^-n)."""
    return r / (1 - (1 + r) ** -n_years)


def line_capital_cost(p):
    return p["line_capex_total"] / p["line_mw_ref"] * annuity(p["wacc"], p["line_life"])


def gas_capital_cost(p):
    return p["gas_overnight"] * annuity(p["wacc"], p["gas_life"])


# ----------------------------------------------------------------------------- hydrology
def seasonal(mean, amplitude, peak_day, cycles=1):
    return mean * (1 + amplitude * np.cos(2 * np.pi * cycles * (DAYS - peak_day) / 365))


def inflows(phase, p):
    """phase: "anti", "corr", or an integer = Peru's peak day (for continuous sweeps, E4)."""
    s = p["system"]
    pe_peak = p["pe_peak_day"][phase] if isinstance(phase, str) else int(phase)
    return {
        "CO": seasonal(s["CO"]["inflow"], 0.4, 120, cycles=2),
        "EC": seasonal(s["EC"]["inflow"], 0.6, p["ec_peak_day"]),
        "PE": seasonal(s["PE"]["inflow"], 0.6, pe_peak),
    }


def _parse(case):
    aggregated = case.startswith("agg_")
    phase = case[4:] if aggregated else case
    return aggregated, phase


# ----------------------------------------------------------------------------- model
def build(case, p):
    aggregated, phase = _parse(case)
    s = p["system"]
    f = inflows(phase, p)

    n = pypsa.Network()
    n.set_snapshots(pd.date_range("2025-01-01", periods=365, freq="D"))
    n.snapshot_weightings.loc[:, :] = 24.0          # each daily snapshot = 24 h
    n.add("Carrier", ["AC", "DC", "hydro", "gas", "shed"])

    # Which bus each country belongs to. Aggregation = EC and PE share one bus.
    bus_of = {"CO": "CO", "EC": "ECPE", "PE": "ECPE"} if aggregated else {c: c for c in s}
    buses = list(dict.fromkeys(bus_of.values()))

    for bus in buses:
        members = [c for c in s if bus_of[c] == bus]
        hydro_p = sum(s[c]["hydro_p"] for c in members)     # aggregation pools turbines...
        hydro_e = sum(s[c]["hydro_e"] for c in members)     # ...and reservoirs...
        q = sum(f[c] for c in members)                      # ...and inflows
        n.add("Bus", bus, carrier="AC")
        n.add("Load", f"{bus} load", bus=bus, p_set=sum(s[c]["load"] for c in members))
        n.add("StorageUnit", f"{bus} hydro", bus=bus, carrier="hydro",
              p_nom=hydro_p, max_hours=hydro_e / hydro_p,
              inflow=pd.Series(q, index=n.snapshots),
              p_min_pu=0.0, cyclic_state_of_charge=True)
        n.add("Generator", f"{bus} shed", bus=bus, carrier="shed",
              p_nom=1e5, marginal_cost=p["shed_cost"])

    # Gas plants keep their country identity and fuel cost, even inside a merged node.
    for c in s:
        n.add("Generator", f"{c} gas existing", bus=bus_of[c], carrier="gas",
              p_nom=s[c]["gas"], marginal_cost=p["fuel"][c])
        n.add("Generator", f"{c} gas new", bus=bus_of[c], carrier="gas",
              p_nom_extendable=True, capital_cost=gas_capital_cost(p),
              marginal_cost=p["fuel"][c])

    # Links: efficiency = 1 on purpose (a bidirectional link with efficiency < 1 creates energy
    # when flowing backwards).
    if aggregated:
        n.add("Link", "CO-ECPE", bus0="CO", bus1="ECPE", carrier="DC",
              p_nom=p["co_link_mw"], p_min_pu=-1, efficiency=1.0)
    else:
        n.add("Link", "CO-EC", bus0="CO", bus1="EC", carrier="DC",
              p_nom=p["co_link_mw"], p_min_pu=-1, efficiency=1.0)
        n.add("Link", "EC-PE", bus0="EC", bus1="PE", carrier="DC",
              p_nom_extendable=True, capital_cost=line_capital_cost(p),
              p_min_pu=-1, efficiency=1.0)
    return n


def quiet():
    """Reduce PyPSA / linopy console output to warnings."""
    for name in ("pypsa", "linopy"):
        logging.getLogger(name).setLevel(logging.WARNING)


def solve(n, extra_functionality=None):
    """Solve with HiGHS. extra_functionality(n, snapshots) adds custom constraints (e.g. n1_ecuador)."""
    status, condition = n.optimize(solver_name="highs", solver_options={"log_to_console": False},
                                   include_objective_constant=False,
                                   extra_functionality=extra_functionality)
    if status != "ok":
        raise RuntimeError(f"Solver returned {status} / {condition}")
    return n


def run_cases(p, cases=CASES, extra_functionality=None):
    """Build and solve several cases with the same parameters. Returns {case: network}."""
    return {case: solve(build(case, p), extra_functionality) for case in cases}


# ----------------------------------------------------------------------------- custom constraints
def n1_ecuador(p):
    """N-1 security for Ecuador: if the EC–PE line trips, Ecuador must still cover its demand.

    For every snapshot t:
        G_EC_existing + G_EC_new + h_EC,t + L_CO  >=  D_EC

    G_EC_new is a decision variable (new gas capacity), h_EC,t is Ecuador's hydro dispatch at t
    (a decision variable), L_CO is the Colombia–Ecuador link. Counting only the hydro actually
    dispatched (not the idle turbine) is conservative: idle turbines may have no water behind them.

    Only applies to the disaggregated cases (there is no EC–PE line to lose when EC and PE are merged).
    """
    s = p["system"]
    rhs = s["EC"]["load"] - s["EC"]["gas"] - p["co_link_mw"]

    def constraint(n, snapshots):
        if "EC-PE" not in n.links.index:
            return
        m = n.model
        # drop=True removes the 'name' label; otherwise linopy would try to align
        # 'EC gas new' with 'EC hydro' and warn that the labels do not match.
        g_new = m["Generator-p_nom"].sel(name="EC gas new", drop=True)
        h = m["StorageUnit-p_dispatch"].sel(name="EC hydro", drop=True)
        m.add_constraints(g_new + h >= rhs, name="EC-N-1")

    return constraint


def hydro_floor(inflow, reservoir_mwh, w=24.0, tol=0.1):
    """Highest constant hydro output X that a reservoir can sustain through the year:
    the largest X such that sum_t w * max(0, X - inflow_t) <= reservoir energy. Bisection."""
    lo, hi = 0.0, float(np.max(inflow))
    while hi - lo > tol:
        mid = (lo + hi) / 2
        need = w * np.clip(mid - inflow, 0, None).sum()
        lo, hi = (mid, hi) if need <= reservoir_mwh else (lo, mid)
    return lo


# ----------------------------------------------------------------------------- outputs
def cost_parts(n):
    """Split the objective into fuel (incl. load shedding), new gas capex and line capex (USD/yr)."""
    w = n.snapshot_weightings.objective
    g = n.generators
    fuel = (n.generators_t.p.mul(w, axis=0) * g.marginal_cost).sum().sum()
    ext_g = g.p_nom_extendable
    capex_gas = (g.p_nom_opt[ext_g] * g.capital_cost[ext_g]).sum()
    ext_l = n.links.p_nom_extendable
    capex_line = (n.links.p_nom_opt[ext_l] * n.links.capital_cost[ext_l]).sum()
    return {"fuel": fuel, "capex_gas": capex_gas, "capex_line": capex_line,
            "total": fuel + capex_gas + capex_line}


def congestion_rent(n, link="EC-PE"):
    """Daily congestion rent w_t (lambda_bus1 - lambda_bus0) f_t, in USD."""
    l = n.links.loc[link]
    lam = n.buses_t.marginal_price
    return n.snapshot_weightings.objective * (lam[l.bus1] - lam[l.bus0]) * n.links_t.p0[link]


def summarize(n, case, p):
    aggregated, phase = _parse(case)
    w = n.snapshot_weightings.objective
    gen, spill = n.generators_t.p, n.storage_units_t.spill
    f = inflows(phase, p)
    out = {
        "corr(EC,PE)": float(np.corrcoef(f["EC"], f["PE"])[0, 1]),
        "EC-PE line [MW]": float(n.links.p_nom_opt["EC-PE"]) if "EC-PE" in n.links.index else np.nan,
        "new gas [MW]": float(n.generators.p_nom_opt.filter(like="gas new").sum()),
    }
    for c in p["system"]:
        out[f"new gas {c} [MW]"] = float(n.generators.p_nom_opt[f"{c} gas new"])
    for c in p["system"]:
        cols = [f"{c} gas existing", f"{c} gas new"]
        out[f"gas {c} [TWh]"] = float(gen[cols].mul(w, axis=0).sum().sum() / 1e6)
    out["spilled water [TWh]"] = float(spill.mul(w, axis=0).sum().sum() / 1e6) if not spill.empty else 0.0
    out["load shed [TWh]"] = float(gen.filter(like="shed").mul(w, axis=0).sum().sum() / 1e6)
    if "EC-PE" in n.links.index:
        flow = n.links_t.p0["EC-PE"]
        out["EC→PE [TWh]"] = float((flow.clip(lower=0) * w).sum() / 1e6)
        out["PE→EC [TWh]"] = float((-flow.clip(upper=0) * w).sum() / 1e6)
    else:
        out["EC→PE [TWh]"] = out["PE→EC [TWh]"] = np.nan
    out["system cost [MUSD/yr]"] = n.objective / 1e6
    return out


def results_table(networks, p):
    return pd.DataFrame({case: summarize(n, case, p) for case, n in networks.items()})
