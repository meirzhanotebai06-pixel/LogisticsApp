"""Файлы из JSON-источников: финмодель .ods, story map, WBS, зависимости, RAID, прогноз и факт, слайды.
  python3 scripts/pm.py all && python3 scripts/build_artifacts.py     (нужны matplotlib и python-pptx)
"""
import json, zipfile
from xml.sax.saxutils import escape
import pmlib

ROOT = pmlib.ROOT
R = json.loads((ROOT / "docs/metrics/results.json").read_text())


def md(path, lines):
    (ROOT / path).write_text("\n".join(lines) + "\n")


def table(head, rows):
    return ["| " + " | ".join(head) + " |", "|" + "---|" * len(head)] + \
           ["| " + " | ".join(str(c) for c in row) + " |" for row in rows]


# ---------- ЛЗ 3, 8: финансовая модель с формулами ----------
def cell(value=None, formula=None):
    attr = f' table:formula="of:={escape(formula)}"' if formula else ""
    if isinstance(value, str):
        return f'<table:table-cell{attr} office:value-type="string"><text:p>{escape(value)}</text:p></table:table-cell>'
    return f'<table:table-cell{attr} office:value-type="float" office:value="{value}"><text:p>{round(value, 2)}</text:p></table:table-cell>'


def sheet(name, rows):
    body = "".join("<table:table-row>" + "".join(c if c.startswith("<table:") else cell(c) for c in
                   [x if isinstance(x, str) else cell(x) for x in row]) + "</table:table-row>" for row in rows)
    return f'<table:table table:name="{name}">{body}</table:table>'


def finmodel():
    m, f = pmlib.load("docs/finance/model.json"), R["finance"]
    a = [("Ставка дисконтирования", m["discount_rate"]), ("Заявок в неделю", m["orders_per_week"]),
         ("Недель в году", m["weeks_per_year"]), ("Минут экономии", m["minutes_saved"]),
         ("Ставка оператора, ₸/ч", m["operator_rate"]), ("Ошибок в месяц", m["error_incidents_per_month"]),
         ("Часов на ошибку", m["error_hours"]), ("Снижение ошибок", m["error_reduction"]),
         ("Доля эффекта в 1-й год", m["year1_effect_share"])]
    assumptions = [["Параметр", "Значение (допущение)"]] + [[k, v] for k, v in a]
    p = lambda n: f"[$Assumptions.B{n}]"
    annual = f["annual_effect"]
    effect_formula = f"{p(3)}*{p(4)}*{p(5)}/60*{p(6)}+{p(7)}*12*{p(8)}*{p(6)}*{p(9)}"
    model = [["Показатель", "Год 1", "Год 2", "Год 3", "Итого"]]
    effects = [annual * m["year1_effect_share"], annual, annual]
    model.append(["TCO, ₸", *m["tco_by_year"], cell(sum(m["tco_by_year"]), "SUM([.B2:.D2])")])
    model.append(["Эффект, ₸", cell(effects[0], f"({effect_formula})*{p(10)}"), cell(annual, effect_formula),
                  cell(annual, effect_formula), cell(sum(effects), "SUM([.B3:.D3])")])
    flows = [e - c for e, c in zip(effects, m["tco_by_year"])]
    model.append(["Чистый поток", *[cell(v, f"[.{col}3]-[.{col}2]") for v, col in zip(flows, "BCD")],
                  cell(sum(flows), "SUM([.B4:.D4])")])
    model.append(["ROI, доля", cell((sum(effects) - sum(m["tco_by_year"])) / sum(m["tco_by_year"]), "([.E3]-[.E2])/[.E2]")])
    model.append(["NPV, ₸", cell(f["npv"], f"NPV({p(2)};[.B4:.D4])")])
    sens = [["Сценарий", "Множитель затрат", "Множитель эффекта", "ROI, доля"]]
    for i, (name, c, e) in enumerate((("База", 1, 1), ("Затраты +30 %", 1.3, 1), ("Эффект 50 %", 1, .5), ("Оба", 1.3, .5)), 2):
        sens.append([name, c, e, cell((e * sum(effects) - c * sum(m["tco_by_year"])) / (c * sum(m["tco_by_year"])),
                    f"([.C{i}]*[$Model.E3]-[.B{i}]*[$Model.E2])/([.B{i}]*[$Model.E2])")])
    budget = [["Статья, тыс. ₸", *[f"М{i}" for i in range(1, 13)], "Итого"]]
    for i, (name, values) in enumerate(m["budget_12m_thousand"].items(), 2):
        budget.append([name, *values, cell(sum(values), f"SUM([.B{i}:.M{i}])")])
    last = len(budget)
    budget.append(["Итого", *[cell(v, f"SUM([.{c}2:.{c}{last}])") for v, c in zip(f["budget_months"], "BCDEFGHIJKLM")],
                   cell(f["budget_total"], f"SUM([.N2:.N{last}])")])
    u = m["unit"]
    unit = [["Параметр", "Значение"], ["Постоянные расходы в месяц", u["fixed_monthly"]], ["Переменные на заявку", u["variable_per_order"]],
            ["Цена за заявку", u["price_per_order"]],
            ["Безубыточность, заявок в месяц", cell(u["fixed_monthly"] / (u["price_per_order"] - u["variable_per_order"]), "[.B2]/([.B4]-[.B3])")],
            ["Плановый объём в месяц", cell(m["orders_per_week"] * m["weeks_per_year"] / 12, f"{p(3)}*{p(4)}/12")],
            ["Результат в месяц", cell(f["unit_result_at_planned"], "[.B6]*([.B4]-[.B3])-[.B2]")]]
    hosting = [["Вариант, тыс. ₸", "CAPEX", "Год 1", "Год 2", "Год 3", "Итого"]] + \
              [[k, *v, cell(sum(v), f"SUM([.B{i}:.E{i}])")] for i, (k, v) in enumerate(m["hosting_tco_thousand"].items(), 2)]
    sheets = "".join(sheet(n, r) for n, r in (("Assumptions", assumptions), ("Model", model), ("Sensitivity", sens),
                     ("Budget12", budget), ("Unit", unit), ("Hosting", hosting)))
    ns = " ".join(f'xmlns:{k}="urn:oasis:names:tc:opendocument:xmlns:{v}:1.0"' for k, v in
                  (("office", "office"), ("table", "table"), ("text", "text")))
    content = (f'<?xml version="1.0" encoding="UTF-8"?><office:document-content {ns} xmlns:of="urn:oasis:names:tc:opendocument:xmlns:of:1.2" '
               f'office:version="1.2"><office:body><office:spreadsheet>{sheets}</office:spreadsheet></office:body></office:document-content>')
    kind = "application/vnd.oasis.opendocument.spreadsheet"
    manifest = ('<?xml version="1.0" encoding="UTF-8"?><manifest:manifest xmlns:manifest="urn:oasis:names:tc:opendocument:xmlns:manifest:1.0" manifest:version="1.2">'
                f'<manifest:file-entry manifest:full-path="/" manifest:media-type="{kind}"/>'
                '<manifest:file-entry manifest:full-path="content.xml" manifest:media-type="text/xml"/></manifest:manifest>')
    with zipfile.ZipFile(ROOT / "docs/finance/finmodel.ods", "w") as z:
        z.writestr("mimetype", kind, compress_type=zipfile.ZIP_STORED)
        z.writestr("content.xml", content, compress_type=zipfile.ZIP_DEFLATED)
        z.writestr("META-INF/manifest.xml", manifest, compress_type=zipfile.ZIP_DEFLATED)


# ---------- ЛЗ 4 ----------
def story_map():
    import matplotlib
    matplotlib.use("Agg")
    import matplotlib.pyplot as plt
    from matplotlib.patches import Rectangle
    m = pmlib.load("docs/requirements/story-map.json")
    titles = {i["title"].split()[1].rstrip("]"): i["number"] for i in pmlib.snapshot()["issues"] if i["title"].startswith("[LZ4 ")}
    fig, ax = plt.subplots(figsize=(11, 5.5))
    box = lambda x, y, text, color: (ax.add_patch(Rectangle((x, y), .92, .5, color=color)),
                                     ax.text(x + .46, y + .25, text, ha="center", va="center", fontsize=9))
    for x, step in enumerate(m["steps"]):
        box(x, 0, step, "#8fb8de")
    y = -.75
    for s in m["slices"]:
        depth = max(len(c) for c in s["cells"])
        ax.text(-.1, y + .25, s["name"], ha="right", va="center", fontsize=10, weight="bold")
        for x, column in enumerate(s["cells"]):
            for row, story in enumerate(column):
                box(x, y - row * .6, f"{story}  #{titles.get(story, '?')}", "#f6e3a1" if s["name"] == "MVP" else "#d9d9d9")
        y -= depth * .6 + .35
        ax.axhline(y + .7, color="gray", linestyle="--", linewidth=1)
    ax.set_xlim(-1.3, len(m["steps"])); ax.set_ylim(y + .6, .8); ax.axis("off"); ax.set_title("LogisticsApp — story map")
    fig.tight_layout(); fig.savefig(ROOT / "docs/requirements/story-map.png", dpi=150); plt.close(fig)


# ---------- ЛЗ 5, 7, 15 ----------
def plans():
    w, p = pmlib.load("docs/plan/wbs.json"), R["plan"]
    lines = ["# WBS, словарь, RACI, capacity (ЛЗ 5)", "", "Формируется из [wbs.json](wbs.json).", "", "## WBS", ""]
    for gid, name in w["groups"].items():
        kids = [x for x in w["packages"] if x["id"].rsplit(".", 1)[0] == gid]
        hours = sum(x["hours"] for x in w["packages"] if x["id"].startswith(gid + "."))
        lines.append("  " * gid.count(".") + f"- **{gid}** {name} — {hours} ч")
        lines += ["  " * (gid.count(".") + 1) + f"- {x['id']} {x['name']} — {x['hours']} ч ({x['release']})" for x in kids]
    lines += ["", "## Словарь", ""] + table(["ID", "Результат", "Вход", "Критерий готовности", "A", "Часы"],
        [[d["id"], d["result"], d["input"], d["done"], pk["a"], pk["hours"]] for d in w["dictionary"]
         for pk in w["packages"] if pk["id"] == d["id"]])
    lines += ["", "## RACI", ""] + table(["Пакет", "R", "A", "C", "I"],
        [[x["id"], x["r"], x["a"], ", ".join(x["c"]), ", ".join(x["i"])] for x in w["packages"]])
    lines += ["", "## Релизы", ""] + table(["ID", "Версия", "Недели", "Цель", "Критерий вехи", "Часы"],
        [[x["id"], x["version"], x["weeks"], x["goal"], x["milestone"], p["releases"][x["id"]]] for x in w["releases"]])
    lines += ["", f"Capacity: {p['gross']} − {p['exam']} (сессия) − {p['reserve']} (резерв) = **{p['capacity']} ч**; объём {p['scope']} ч."]
    md("docs/plan/wbs.md", lines)

    deps = pmlib.load("docs/dependency-map/dependencies.json")
    md("docs/plan/dependencies.md", ["# Карта зависимостей (ЛЗ 5)", "", "Даты подтверждения — плановые (допущение).", "",
        "```mermaid", "graph LR", "  D2[D-02 Supabase] --> T1[Схема БД] --> T3[RPC и RLS] --> T4[Проверка машины] --> T5[Рейс]",
        "  T5 --> T8[Тесты и CI] --> T10[UAT] --> T11[Миграция prod] --> T12[TestFlight]", "  D1[D-01 2GIS] --> T5",
        "  D4[D-04 Согласование ИБ] --> T11", "  D3[D-03 Apple Developer] --> T12", "  D5[D-05 Журнал заявок] --> P[Пилотный замер]", "```", ""]
        + table(["ID", "Что", "От кого / владелец", "Подтвердить до", "Статус", "Блокирует", "План при срыве"],
                [[d["id"], d["name"], d["owner"], d["confirm_by"], d["status"], d["needed_by"], d["mitigation"]] for d in deps]))

    raid, k = pmlib.load("docs/security/raid.json"), R["risks"]
    lines = ["# RAID-лог (ЛЗ 7)", "", "Формируется из [raid.json](raid.json).", "",
             f"Суммарный EMV {k['emv_total']} ч; риск-резерв (руководитель проекта) {k['capacity_reserve']} ч; "
             f"управленческий резерв (спонсор) {raid['management_reserve']['hours']} ч. Резервы не смешиваются.", "", "## Топ-5", ""]
    lines += table(["ID", "Риск", "EMV", "Владелец", "Триггер", "План реагирования"],
                   [[x["id"], x["text"], x["emv"], x["owner"], x["trigger"], x.get("response_plan", "—")] for x in k["top5"]])
    lines += ["", "## Все риски", ""] + table(["ID", "Риск", "P", "I", "EMV", "Владелец", "Стратегия", "Пересмотр"],
                   [[x["id"], x["text"], x["p"], x["i"], x["emv"], x["owner"], x["strategy"], x["review"]] for x in k["rows"]])
    lines += ["", "## Допущения", ""] + table(["ID", "Допущение", "Владелец", "Пересмотр"], [[a["id"], a["text"], a["owner"], a["review"]] for a in raid["assumptions"]])
    lines += ["", "## Проблемы", ""] + table(["ID", "Проблема", "Владелец", "Срок", "Статус"], [[a["id"], a["text"], a["owner"], a["due"], a["status"]] for a in raid["issues"]])
    lines += ["", "## Зависимости", "", "[Реестр](../plan/dependencies.md)."]
    md("docs/security/raid.md", lines)

    f, d, mc = R["flow"], R["dora"], R["monte_carlo"]
    md("docs/portfolio/forecast-vs-fact.md", ["# Прогноз и факт (ЛЗ 15)", "", f"Данные на {d['collected_at'][:10]}.", ""] + table(
        ["Показатель", "План / прогноз", "Факт", "Причина отклонения"], [
            ["Срок бэклога", f"P85 {mc['levels']['P85']['date']} (учебный ряд)", "ещё не наступил", "—"],
            ["Объём", f"{f['issues']} issues", f"закрыто {f['closed']}", "статусы не обновлялись"],
            ["Трудозатраты", f"{p['scope']} ч", "нет данных", "часы не учитывались"],
            ["Расход резерва", f"{p['reserve']} ч", "нет данных", "часы не учитывались"],
            ["Развёртывания", "≥ 1 в неделю", d["deployments"], "первое развёртывание 2026-12-01 после I-01"],
            ["UAT", "≥ 8 сценариев", "не проводился", "нужны внешние участники"]]))


# ---------- ЛЗ 6, 15: слайды ----------
def slides():
    from pptx import Presentation
    from pptx.util import Inches, Pt
    mc, f, d, fin, k = (R[x] for x in ("monte_carlo", "flow", "dora", "finance", "risks"))

    def deck():
        p = Presentation(); p.slide_width, p.slide_height = Inches(13.333), Inches(7.5)
        return p

    def slide(p, title, bullets, image=None):
        s = p.slides.add_slide(p.slide_layouts[6])
        def box(x, y, w, h, lines, size):
            frame = s.shapes.add_textbox(Inches(x), Inches(y), Inches(w), Inches(h)).text_frame
            frame.word_wrap = True
            for i, line in enumerate(lines):
                par = frame.paragraphs[0] if i == 0 else frame.add_paragraph()
                par.text, par.font.size, par.space_after = line, Pt(size), Pt(10)
        box(.6, .4, 12, 1, [title], 32)
        box(.6, 1.6, 6.0 if image else 12, 5.4, bullets, 20)
        if image:
            s.shapes.add_picture(str(ROOT / image), Inches(6.8), Inches(1.8), width=Inches(6))

    estimate = deck()
    slide(estimate, "Когда будет готово", [
        f"С вероятностью 50 % — к {mc['levels']['P50']['date']}", f"С вероятностью 85 % — к {mc['levels']['P85']['date']}",
        f"Объём: {mc['backlog']} открытых задач", "Предложение: сначала только задачи MVP",
        "Важно: темп взят из учебного примера. Своей истории у команды пока нет — это не обязательство.",
        "Что изменит прогноз: реальный темп, новые задачи, внешние согласования", "Пересмотр прогноза: 15 декабря 2026"])
    estimate.save(ROOT / "docs/portfolio/estimate-slide.pptx")

    p = deck()
    slide(p, "LogisticsApp", ["iOS-приложение грузоперевозок: клиент, перевозчик, администратор", "Команда: ________   Дата защиты: ________"])
    slide(p, "Проблема в цифрах", ["Обработка заявки 15 минут (допущение)", "40 заявок в неделю (допущение)", "Цель: 5 минут за 3 месяца пилота"])
    slide(p, "Живая демонстрация (4 минуты)", ["Заявка → подсказка категории → публикация", "Предложение перевозчика → выбор → этапы рейса", "Настройки: история релизов и надёжность", "Запасной вариант: записанное видео — ещё не записано"])
    slide(p, "Экономика", [f"ROI 3 года: {fin['roi_3y_pct']} %, NPV {fin['npv']} ₸", f"Затраты +30 %: ROI {fin['sensitivity']['Шығын +30 %']} %",
        f"Безубыточность тарифа: {fin['unit_breakeven_orders_month']} заявок в месяц против плановых {fin['planned_orders_month']}", "Все исходные числа — допущения"])
    slide(p, "Прогноз и факт", [f"Задач {f['issues']}, закрыто {f['closed']}", f"P85: {mc['levels']['P85']['date']} (учебный темп)", "Факт часов не учитывался"], "docs/metrics/monte-carlo.png")
    slide(p, "Поток и DORA", [f"Успешных развёртываний: {d['deployments']} из {d['main_runs']}", f"Lead time {d['lead_time_h_p85']} ч (выборка {d['lead_time_sample']}); восстановление {d['mttr_min']} мин", f"Открытые инциденты: {', '.join(d['open_incidents']) or 'нет'}"], "docs/metrics/cfd.png")
    slide(p, "Риски", [f"{x['id']}: {x['text']} ({x['emv']:g} ч)" for x in k["top5"][:3]] + [f"EMV {k['emv_total']} ч против резерва {k['capacity_reserve']} ч"])
    hold = R["evals"][1]
    slide(p, "Решение по ИИ-функции", ["Правила по ключевым словам, LLM не включаем", f"Свой набор: macro F1 {R['evals'][0]['macro_f1']:.2f}; трудные примеры: {hold['macro_f1']:.2f}", "Подсказка не меняет заявку и отключается флагом"])
    slide(p, "Уроки и передача", ["Без защиты ветки CI только сообщает об ошибке", "Число без источника нельзя защитить", "Статус задачи обновляется в день изменения", "Передача: runbook, релизный план, журнал инцидентов"])
    p.save(ROOT / "docs/portfolio/defense.pptx")


if __name__ == "__main__":
    for build in (finmodel, story_map, plans, slides):
        build()
    print("finmodel.ods, story-map.png, wbs.md, dependencies.md, raid.md, forecast-vs-fact.md, estimate-slide.pptx, defense.pptx")
