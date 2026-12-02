"""Общие расчёты практических работ. Источник данных — JSON в docs/, снимок GitHub и git."""
import csv, json, math, random, statistics, subprocess
from datetime import datetime, timedelta
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent


def load(path):
    return json.loads((ROOT / path).read_text(encoding="utf-8"))


def snapshot():
    return load("docs/metrics/data/github-snapshot.json")


def ts(value):
    return datetime.fromisoformat(value.replace("Z", "+00:00"))


def p85(values):
    return sorted(values)[math.ceil(len(values) * 0.85) - 1] if values else None


def is_ancestor(old, new):
    return subprocess.run(["git", "merge-base", "--is-ancestor", old, new], cwd=ROOT,
                          capture_output=True).returncode == 0


def dora():
    """Определения — docs/process/dora-definitions.md. None означает «нет данных»."""
    s = snapshot()
    runs = sorted((r for r in s["runs"] if r["head_branch"] == "main" and r["event"] == "push"
                   and r["name"] == "iOS Build" and r["status"] == "completed"), key=lambda r: r["updated_at"])
    deploys = [r for r in runs if r["conclusion"] == "success"]
    now = ts(s["collected_at"])
    first = min((ts(r["created_at"]) for r in runs), default=None)
    weeks = max((now - first).days / 7, 1) if first else None
    lead, delivered = [], set()
    baseline = runs[0]["head_sha"] if runs else None
    for r in deploys:
        for c in s["commits"]:
            if c["sha"] not in delivered and len(c["parents"].split()) < 2 and not is_ancestor(c["sha"], baseline) and ts(c["committed_at"]) <= ts(r["created_at"]) and is_ancestor(c["sha"], r["head_sha"]):
                delivered.add(c["sha"])
                lead.append((ts(r["updated_at"]) - ts(c["committed_at"])).total_seconds() / 3600)
    incidents = load("docs/ops/incidents.json")
    restored = [(ts(i["restored_at"]) - ts(i["started_at"])).total_seconds() / 60 for i in incidents if i["restored_at"]]
    caused = [i for i in incidents if i.get("deployment_run_id")]
    return {"collected_at": s["collected_at"], "main_runs": len(runs), "deployments": len(deploys),
            "deploys_per_week": round(len(deploys) / weeks, 2) if weeks else None,
            "lead_time_h_median": round(statistics.median(lead), 2) if lead else None,
            "lead_time_h_p85": round(p85(lead), 2) if lead else None,
            "lead_time_sample": len(lead),
            "change_failure_rate_pct": round(100 * len(caused) / len(deploys), 1) if deploys else None,
            "red_main_runs_pct": round(100 * sum(r["conclusion"] != "success" for r in runs) / len(runs), 1) if runs else None,
            "mttr_min": round(statistics.mean(restored), 1) if restored else None,
            "open_incidents": [i["id"] for i in incidents if not i["restored_at"]]}


def weekly(dates, start, end):
    n = max((end - start).days // 7 + 1, 1)
    counts = [0] * n
    for d in dates:
        counts[(d - start).days // 7] += 1
    return counts


def flow():
    s, k = snapshot(), load("docs/process/kanban.json")
    issues, now = s["issues"], ts(s["collected_at"])
    start = min(ts(i["createdAt"]) for i in issues)
    closed = [i for i in issues if i["closedAt"]]
    cycle = [(ts(i["closedAt"]) - ts(i["createdAt"])).total_seconds() / 86400 for i in closed]
    ages = [(now - ts(i["createdAt"])).days for i in issues if not i["closedAt"]]
    board = s["board"]
    columns = None if board is None else [
        {"name": c["name"], "count": sum(b["status"] == c["name"] for b in board), "wip": c["wip"]} for c in k["columns"]]
    on_board = None if board is None else {b["number"] for b in board}
    arrivals = weekly([ts(i["createdAt"]) for i in issues], start, now)
    done = weekly([ts(i["closedAt"]) for i in closed], start, now)
    history = ROOT / "docs/metrics/data/flow-history.csv"
    days = list(csv.DictReader(history.open())) if history.exists() else []
    in_flow = ("In Progress", "Review", "Testing")
    avg_wip = round(statistics.mean(sum(int(d[c]) for c in in_flow) for d in days), 2) if days else None
    slices = {name: [i for i in issues if f"slice:{name}" in i["labels"]] for name in ("mvp", "next")}
    return {"avg_wip": avg_wip, "avg_wip_days": len(days),
            "little_law_wip": round(len(closed) / max((now - start).days, 1) * statistics.mean(cycle), 2) if closed else None,
            "milestones": {k: {"closed": sum(bool(i["closedAt"]) for i in v), "total": len(v)} for k, v in slices.items()},
            "issues": len(issues), "open": len(issues) - len(closed), "closed": len(closed),
            "throughput_per_week": done, "arrivals_per_week": arrivals, "first_week": start.date().isoformat(),
            "lead_time_days_mean": round(statistics.mean(cycle), 1) if cycle else None,
            "lead_time_days_p85": round(p85(cycle), 1) if cycle else None,
            "cycle_time_days": None,  # нужна дата перехода в In Progress: накапливается через flow-history
            "open_age_days_median": statistics.median(ages) if ages else None,
            "open_age_days_max": max(ages, default=None), "columns": columns,
            "wip_violations": [c["name"] for c in columns or [] if c["wip"] is not None and c["count"] > c["wip"]],
            "not_on_board": None if on_board is None else
                [i["number"] for i in issues if not i["closedAt"] and i["number"] not in on_board]}


def reference_throughput():
    """Reference class для ЛЗ 6: закрытые issues открытого репозитория по неделям (docs/labs/data)."""
    with (ROOT / "docs/labs/data/throughput-open-repo.csv").open() as f:
        return [int(r["closed_issues"]) for r in csv.DictReader(f)]


def simulate(history, backlog, runs=10_000, seed=42):
    rng, out = random.Random(seed), []
    for _ in range(runs):
        done = weeks = 0
        while done < backlog:
            done += rng.choice(history)
            weeks += 1
        out.append(weeks)
    return sorted(out)


def monte_carlo():
    f, s = flow(), snapshot()
    start = ts(s["collected_at"]).date()
    history = reference_throughput()
    runs = simulate(history, f["open"])
    levels = {f"P{p}": runs[math.ceil(len(runs) * p / 100) - 1] for p in (50, 70, 85, 95)}
    mean = statistics.mean(history)
    return {"backlog": f["open"], "runs": len(runs), "seed": 42,
            "own_history": f["throughput_per_week"],
            "own_forecast_possible": sum(f["throughput_per_week"]) > 0 and len(f["throughput_per_week"]) >= 8,
            "series": "открытый репозиторий supabase/supabase-swift (не данные команды)", "mean_throughput": round(mean, 2),
            "deterministic_weeks": math.ceil(f["open"] / mean),
            "levels": {k: {"weeks": v, "date": (start + timedelta(weeks=v)).isoformat()} for k, v in levels.items()},
            "distribution": {w: runs.count(w) for w in sorted(set(runs))}}


def finance():
    m = load("docs/finance/model.json")
    time_saving = m["orders_per_week"] * m["weeks_per_year"] * m["minutes_saved"] / 60 * m["customer_staff_rate"]
    errors = m["error_incidents_per_month"] * 12 * m["error_hours"] * m["customer_staff_rate"] * m["error_reduction"]
    annual = time_saving + errors
    effects = [annual * m["year1_effect_share"], annual, annual]
    flows = [e - c for e, c in zip(effects, m["tco_by_year"])]
    tco = sum(m["tco_by_year"])
    roi = lambda cost, effect: round(100 * (effect * sum(effects) - cost * tco) / (cost * tco), 1)
    cumulative, payback = 0, None
    for year, value in enumerate(flows, 1):
        if cumulative < 0 <= cumulative + value:
            payback = round(year - 1 - cumulative / value, 2)
        cumulative += value
    effect_factor = m["year1_effect_share"] + 2
    breakeven_annual = tco / effect_factor
    u = m["unit"]
    volume = m["orders_per_week"] * m["weeks_per_year"] / 12
    budget = {k: sum(v) for k, v in m["budget_12m_thousand"].items()}
    return {"annual_effect": round(annual), "tco_3y": tco, "net_flows": [round(f) for f in flows],
            "roi_3y_pct": roi(1, 1), "payback_years": payback,
            "npv": round(sum(f / (1 + m["discount_rate"]) ** y for y, f in enumerate(flows, 1))),
            "sensitivity": {"Базалық": roi(1, 1), "Шығын +30 %": roi(1.3, 1), "Әсер 50 %": roi(1, .5), "Екеуі бірге": roi(1.3, .5)},
            "breakeven_annual_effect": round(breakeven_annual),
            "breakeven_orders_per_week": round((breakeven_annual - errors) / (time_saving / m["orders_per_week"]), 1),
            "alternatives": m["alternatives_tco"],
            "budget_rows": budget, "budget_total": sum(budget.values()),
            "budget_months": [sum(col) for col in zip(*m["budget_12m_thousand"].values())],
            "unit_breakeven_orders_month": math.ceil(u["fixed_monthly"] / (u["price_per_order"] - u["variable_per_order"])),
            "planned_orders_month": round(volume),
            "unit_result_at_planned": round(volume * (u["price_per_order"] - u["variable_per_order"]) - u["fixed_monthly"]),
            "hosting_3y": {k: sum(v) for k, v in m["hosting_tco_thousand"].items()}}


def slo():
    s = load("docs/ops/slo.json")
    hours = s["window_days"] * s["service_hours_per_day"]
    return {"window_hours": hours, "slos": [{**x, "error_budget_pct": round(100 - x["slo"], 2),
            "error_budget_hours": round(hours * (100 - x["slo"]) / 100, 2)} for x in s["slos"]]}


def plan():
    w = load("docs/plan/wbs.json")
    c = w["capacity"]
    gross = c["people"] * c["weeks"] * c["hours_per_week"]
    reserve = round((gross - c["exam_hours"]) * c["reserve_share"])
    capacity = gross - c["exam_hours"] - reserve
    scope = sum(p["hours"] for p in w["packages"])
    releases = {r["id"]: sum(p["hours"] for p in w["packages"] if p["release"] == r["id"]) for r in w["releases"]}
    forgotten = sum(p["hours"] for p in w["packages"] if p["id"].startswith("1.5."))
    return {"gross": gross, "exam": c["exam_hours"], "reserve": reserve, "capacity": capacity, "scope": scope,
            "slack": capacity - scope, "load_pct": round(100 * scope / capacity, 1), "releases": releases,
            "migration_training_handover_pct": round(100 * forgotten / scope, 1)}


def risks():
    r = load("docs/security/raid.json")
    rows = sorted(({**x, "emv": x["p"] / 5 * x["i"] * 2.5} for x in r["risks"]), key=lambda x: -x["emv"])
    total = round(sum(x["emv"] for x in rows), 1)
    reserve = plan()["reserve"]
    return {"rows": rows, "top5": rows[:5], "emv_total": total, "capacity_reserve": reserve, "gap": round(total - reserve, 1)}


def wsjf():
    p = load("docs/plan/portfolio_wsjf.json")
    rows = [{**x, "cod": x["value"] + x["urgency"] + x["risk"],
             "wsjf": round((x["value"] + x["urgency"] + x["risk"]) / x["size"], 2)} for x in p["initiatives"]]
    return {"wip_limit": p["wip_limit"], "rows": sorted(rows, key=lambda x: -x["wsjf"])}


def evals():
    return load("evals/results-baseline.json")


def nfr():
    rows = load("docs/requirements/nfr.json")
    return {"total": len(rows), "by_status": {s: sum(r["status"] == s for r in rows) for s in
                                              ("automated", "instrumented", "partial", "not_run")}}


def all_results():
    return {name: fn() for name, fn in (("flow", flow), ("dora", dora), ("monte_carlo", monte_carlo),
            ("finance", finance), ("slo", slo), ("plan", plan), ("risks", risks), ("wsjf", wsjf),
            ("evals", evals), ("nfr", nfr))}
