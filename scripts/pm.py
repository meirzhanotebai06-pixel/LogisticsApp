"""Расчёты практических работ.
  python3 scripts/pm.py flow|dora|monte_carlo|finance|slo|plan|risks|wsjf|nfr|evals
  python3 scripts/pm.py all   -> docs/metrics/results.json, графики и docs/portfolio/dashboard.md
"""
import json, sys
import glossary
import pmlib

OUT = pmlib.ROOT / "docs/metrics"


def show(v, unit=""):
    return "нет данных" if v is None else f"{v}{unit}"


def charts(r):
    import matplotlib
    matplotlib.use("Agg")
    import matplotlib.pyplot as plt
    mc, flow = r["monte_carlo"], r["flow"]
    weeks, counts = zip(*((int(k), v) for k, v in mc["distribution"].items()))
    fig, (a, b) = plt.subplots(1, 2, figsize=(10, 3.6))
    a.bar(weeks, counts); a.set_xlabel("апта"); a.set_ylabel("прогон саны"); a.set_title("Монте-Карло: таралу (supabase-swift қатары)")
    total, cumulative = 0, []
    for c in counts:
        total += c; cumulative.append(100 * total / mc["runs"])
    b.plot(weeks, cumulative, marker="o"); b.set_xlabel("апта"); b.set_ylabel("%"); b.set_title("Жинақталған ықтималдық"); b.grid(alpha=.3)
    fig.tight_layout(); fig.savefig(OUT / "monte-carlo.png", dpi=150); plt.close(fig)
    arrived, done = [], []
    for x, y in zip(flow["arrivals_per_week"], flow["throughput_per_week"]):
        arrived.append((arrived[-1] if arrived else 0) + x); done.append((done[-1] if done else 0) + y)
    xs = range(1, len(arrived) + 1)
    fig, ax = plt.subplots(figsize=(8, 3.6))
    ax.fill_between(xs, arrived, done, step="mid", label="ашық", alpha=.6)
    ax.fill_between(xs, done, step="mid", label="жабылған", alpha=.8)
    ax.set_xlabel(f"апта ({flow['first_week']} бастап)"); ax.set_ylabel("issues"); ax.set_title("CFD (GitHub Issues)"); ax.legend(loc="upper left")
    fig.tight_layout(); fig.savefig(OUT / "cfd.png", dpi=150); plt.close(fig)


def dashboard(r):
    f, d, mc, fin, p, k = (r[x] for x in ("flow", "dora", "monte_carlo", "finance", "plan", "risks"))
    deps = pmlib.load("docs/dependency-map/dependencies.json")
    lines = ["# Дашборд проекта", "", f"Сформирован `python3 scripts/pm.py all`. Данные GitHub на {d['collected_at']}.", "",
             "## Спонсору", "", "| Панель | Значение |", "|---|---|",
             "| Вехи (закрыто историй) | " + ", ".join(f"{n}: {m['closed']}/{m['total']}" for n, m in f["milestones"].items()) + " |",
             "| Бюджет план / факт | план выше; факт расходов не учитывается — нет данных |",
             f"| Объём / capacity | {p['scope']} / {p['capacity']} ч ({p['load_pct']} %) — план, факт часов не учитывается |",
             f"| Бюджет 12 месяцев | {fin['budget_total']} тыс. ₸ (допущения) |",
             f"| ROI 3 года / NPV | {fin['roi_3y_pct']} % / {fin['npv']} ₸ |",
             f"| Юнит-экономика | нужно {fin['unit_breakeven_orders_month']} заявок/мес., допущение объёма {fin['planned_orders_month']} → {fin['unit_result_at_planned']} ₸/мес. |",
             f"| EMV / резерв | {k['emv_total']} ч против {k['capacity_reserve']} ч |",
             "| Топ-5 рисков | " + ", ".join(f"{x['id']} ({x['emv']:g} ч)" for x in k["top5"]) + " |",
             "| Зависимости | " + ", ".join(f"{x['id']}: {x['status']}" for x in deps) + " |",
             "", "## Команде", "", "| Метрика | Значение |", "|---|---|",
             f"| Issues открыто / закрыто | {f['open']} / {f['closed']} |",
             f"| Throughput по неделям | {f['throughput_per_week']} |",
             f"| Lead time p85 (issue) | {show(f['lead_time_days_p85'], ' дн.')} |",
             f"| Возраст открытых: медиана / макс. | {f['open_age_days_median']} / {f['open_age_days_max']} дн. |",
             f"| Средний WIP (дней наблюдения: {f['avg_wip_days']}) | {show(f['avg_wip'])} |",
             f"| Проверка законом Литтла (расчётный WIP) | {show(f['little_law_wip'])} |",
             f"| Нарушения WIP | {', '.join(f['wip_violations']) or 'нет'} |",
             f"| Открытые issues вне доски | {show(None if f['not_on_board'] is None else len(f['not_on_board']))} |",
             f"| Развёртывания (успешные / все запуски main) | {d['deployments']} / {d['main_runs']} |",
             f"| Частота развёртываний | {show(d['deploys_per_week'], ' /нед.')} |",
             f"| Lead time изменений p85 | {show(d['lead_time_h_p85'], ' ч')} |",
             f"| Change failure rate | {show(d['change_failure_rate_pct'], ' %')} (красные запуски main: {show(d['red_main_runs_pct'], ' %')}) |",
             f"| Восстановление | {show(d['mttr_min'], ' мин')}; открытые инциденты: {', '.join(d['open_incidents']) or 'нет'} |",
             "", "![CFD](../metrics/cfd.png)", "", "![Монте-Карло](../metrics/monte-carlo.png)",
             "", f"Прогноз построен на throughput открытого репозитория supabase/supabase-swift (reference class): своей истории команды пока мало (закрыто задач: {sum(f['throughput_per_week'])})."]
    (pmlib.ROOT / "docs/portfolio/dashboard.md").write_text("\n".join(lines) + "\n")
    glossary.apply_file("docs/portfolio/dashboard.md")


def main():
    command = sys.argv[1] if len(sys.argv) > 1 else "all"
    if command != "all":
        print(json.dumps(getattr(pmlib, command)(), ensure_ascii=False, indent=2))
        return
    results = pmlib.all_results()
    OUT.mkdir(parents=True, exist_ok=True)
    (OUT / "results.json").write_text(json.dumps(results, ensure_ascii=False, indent=1) + "\n")
    charts(results)
    dashboard(results)
    print("docs/metrics/results.json, docs/portfolio/dashboard.md")


if __name__ == "__main__":
    main()
