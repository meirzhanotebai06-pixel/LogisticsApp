"""ЛЗ 14: дашборд руководителя. Значения берутся из docs/metrics/results.json (python3 scripts/pm.py all).
  streamlit run scripts/dashboard.py
"""
import json
from pathlib import Path
import pandas as pd
import streamlit as st

ROOT = Path(__file__).resolve().parent.parent
R = json.loads((ROOT / "docs/metrics/results.json").read_text())
DEPS = json.loads((ROOT / "docs/dependency-map/dependencies.json").read_text())
show = lambda v, unit="": "нет данных" if v is None else f"{v}{unit}"

st.set_page_config(page_title="LogisticsApp", layout="wide")
st.title("LogisticsApp — дашборд проекта")
st.caption(f"Данные GitHub на {R['dora']['collected_at']}")
view = st.sidebar.radio("Аудитория", ["Спонсор", "Команда"])
if view == "Спонсор":
    p, f, k = R["plan"], R["finance"], R["risks"]
    a, b, c = st.columns(3)
    a.metric("Объём / capacity, ч", f"{p['scope']} / {p['capacity']}")
    b.metric("ROI 3 года", f"{f['roi_3y_pct']} %")
    c.metric("EMV / резерв, ч", f"{k['emv_total']} / {k['capacity_reserve']}")
    st.subheader("Вехи: закрыто историй")
    for name, m in R["flow"]["milestones"].items():
        st.progress(m["closed"] / m["total"] if m["total"] else 0.0, text=f"{name}: {m['closed']} из {m['total']}")
    st.caption(f"Бюджет: план {f['budget_total']} тыс. ₸; факт расходов — нет данных.")
    st.subheader("Релизы, часы"); st.bar_chart(pd.Series(p["releases"]))
    st.subheader("Топ-5 рисков"); st.table(pd.DataFrame(k["top5"])[["id", "text", "emv", "owner"]])
    st.subheader("Внешние зависимости"); st.table(pd.DataFrame(DEPS)[["id", "name", "status"]])
else:
    f, d = R["flow"], R["dora"]
    a, b, c = st.columns(3)
    a.metric("Открыто / закрыто", f"{f['open']} / {f['closed']}")
    b.metric("Lead time p85", show(f["lead_time_days_p85"], " дн."))
    c.metric("Нарушения WIP", ", ".join(f["wip_violations"]) or "нет")
    if f["columns"]:
        st.dataframe(pd.DataFrame(f["columns"]))
    st.subheader("DORA")
    for col, (name, value) in zip(st.columns(4), [
            ("Развёртываний в неделю", show(d["deploys_per_week"])), ("Lead time p85", show(d["lead_time_h_p85"], " ч")),
            ("Change failure rate", show(d["change_failure_rate_pct"], " %")), ("Восстановление", show(d["mttr_min"], " мин"))]):
        col.metric(name, value)
    st.image(str(ROOT / "docs/metrics/cfd.png"))
