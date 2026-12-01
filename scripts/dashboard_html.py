"""ЛЗ 14: автономный дашборд в один HTML-файл (открывается без Streamlit и интернета).
  python3 scripts/pm.py all && python3 scripts/dashboard_html.py
"""
import base64, html, json
import pmlib

ROOT = pmlib.ROOT
R = json.loads((ROOT / "docs/metrics/results.json").read_text())
f, d, p, fin, k = (R[x] for x in ("flow", "dora", "plan", "finance", "risks"))
deps = pmlib.load("docs/dependency-map/dependencies.json")
e = lambda v: html.escape(str(v))
na = lambda v, unit="": "нет данных" if v is None else f"{v}{unit}"
num = lambda v: f"{v:,}".replace(",", " ")


def table(head, rows):
    return "<table><tr>" + "".join(f"<th>{e(h)}</th>" for h in head) + "</tr>" + "".join(
        "<tr>" + "".join(f"<td>{e(c)}</td>" for c in r) + "</tr>" for r in rows) + "</table>"


def panel(title, body):
    return f"<section><h3>{e(title)}</h3>{body}</section>"


def image(name):
    data = base64.b64encode((ROOT / "docs/metrics" / name).read_bytes()).decode()
    return f'<img src="data:image/png;base64,{data}" alt="{e(name)}">'


sponsor = [
    panel("1. Вехи", "".join(f"<p>{e(n)}: {m['closed']} из {m['total']} историй</p><progress value='{m['closed']}' max='{m['total'] or 1}'></progress>"
                             for n, m in f["milestones"].items())),
    panel("2. Бюджет план / факт", table(["Показатель", "Значение"], [
        ["Бюджет 12 месяцев (допущения)", f"{num(fin['budget_total'])} тыс. ₸"], ["Факт расходов", "нет данных"],
        ["Объём / capacity", f"{p['scope']} / {p['capacity']} ч"], ["ROI 3 года", f"{fin['roi_3y_pct']} %"],
        ["Заявок в месяц: нужно / план", f"{fin['unit_breakeven_orders_month']} / {fin['planned_orders_month']}"]])),
    panel("3. Топ-5 рисков", f"<p>EMV {k['emv_total']} ч против резерва {k['capacity_reserve']} ч</p>" +
          table(["ID", "Риск", "EMV, ч", "Владелец"], [[x["id"], x["text"], x["emv"], x["owner"]] for x in k["top5"]])),
    panel("6. Зависимости", table(["ID", "Что", "Статус", "Подтвердить до"], [[x["id"], x["name"], x["status"], x["confirm_by"]] for x in deps]))]
team = [
    panel("4. Поток", table(["Метрика", "Значение"], [["Открыто / закрыто", f"{f['open']} / {f['closed']}"],
        ["Lead time p85", na(f["lead_time_days_p85"], " дн.")], ["Средний WIP", na(f["avg_wip"])],
        ["Возраст открытых, медиана", f"{f['open_age_days_median']} дн."], ["Нарушения WIP", ", ".join(f["wip_violations"]) or "нет"]]) + image("cfd.png")),
    panel("5. DORA", table(["Метрика", "Значение"], [["Развёртывания / запуски main", f"{d['deployments']} / {d['main_runs']}"],
        ["Частота, в неделю", na(d["deploys_per_week"])], ["Lead time p85", na(d["lead_time_h_p85"], " ч")],
        ["Change failure rate", na(d["change_failure_rate_pct"], " %")], ["Восстановление", na(d["mttr_min"], " мин")],
        ["Открытые инциденты", ", ".join(d["open_incidents"]) or "нет"]]))]

page = f"""<!doctype html><html lang="ru"><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">
<title>LogisticsApp — дашборд</title><style>
body{{font:15px system-ui,sans-serif;margin:24px;background:#fff;color:#1b1f24}}
div{{display:grid;grid-template-columns:repeat(auto-fit,minmax(420px,1fr));gap:16px}}
section{{border:1px solid #d6dbe1;border-radius:8px;padding:12px;overflow-x:auto}}h3{{margin:0 0 8px}}
table{{border-collapse:collapse;width:100%}}td,th{{border-bottom:1px solid #e5e8ec;padding:4px 6px;text-align:left}}
img{{max-width:100%}}progress{{width:100%}}</style>
<h1>LogisticsApp — дашборд проекта</h1><p>Данные GitHub на {e(d['collected_at'])}. «Нет данных» означает, что измерений ещё нет.</p>
<h2>Спонсору</h2><div>{''.join(sponsor)}</div><h2>Команде</h2><div>{''.join(team)}</div></html>"""
(ROOT / "docs/portfolio/dashboard.html").write_text(page)
print("docs/portfolio/dashboard.html")
