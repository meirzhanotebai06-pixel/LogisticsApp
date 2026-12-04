"""Файлы из JSON-источников: финмодель .ods, story map, WBS, зависимости, RAID, слайд оценки.
  python3 scripts/pm.py all && python3 scripts/build_artifacts.py     (нужны matplotlib и python-pptx)
"""
import json, zipfile
from xml.sax.saxutils import escape
import glossary
import pmlib

ROOT = pmlib.ROOT
R = json.loads((ROOT / "docs/metrics/results.json").read_text())


def md(path, lines):
    (ROOT / path).write_text("\n".join(lines) + "\n")
    glossary.apply_file(path)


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
         ("Ставка сотрудника заказчика, ₸/ч", m["customer_staff_rate"]), ("Ошибок в месяц", m["error_incidents_per_month"]),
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
    deps = pmlib.load("docs/dependency-map/dependencies.json")
    for ru, suffix in ((True, ".md"), (False, ".kk.md")):
        t = lambda a, b: a if ru else b
        f = lambda obj, key: obj[key + "_ru"] if ru else obj[key]
        groups = w["groups_ru"] if ru else w["groups"]
        other = lambda name: [t(f"> Қазақша нұсқасы: [{name}.kk.md]({name}.kk.md).", f"> Орысша нұсқасы: [{name}.md]({name}.md)."), ""]
        lines = [t("# WBS, словарь, RACI, capacity (ЛЗ 5)", "# WBS, сөздік, RACI, capacity (ЗС 5)"), ""] + other("wbs") + [t("Формируется из [wbs.json](wbs.json).", "[wbs.json](wbs.json) файлынан жасалады."), "", "## WBS", ""]
        h = t("ч", "сағ")
        for gid in w["groups"]:
            kids = [x for x in w["packages"] if x["id"].rsplit(".", 1)[0] == gid]
            hours = sum(x["hours"] for x in w["packages"] if x["id"].startswith(gid + "."))
            lines.append("  " * gid.count(".") + f"- **{gid}** {groups[gid]} — {hours} {h}")
            lines += ["  " * (gid.count(".") + 1) + f"- {x['id']} {f(x, 'name')} — {x['hours']} {h} ({x['release']})" for x in kids]
        lines += ["", t("## Словарь", "## Сөздік"), ""] + table(["ID", t("Результат", "Нәтиже"), t("Вход", "Кіріс"), t("Критерий готовности", "Дайындық критерийі"), "A", t("Часы", "Сағат")],
            [[d["id"], f(d, "result"), f(d, "input"), f(d, "done"), pk["a"], pk["hours"]] for d in w["dictionary"] for pk in w["packages"] if pk["id"] == d["id"]])
        lines += ["", "## RACI", ""] + table([t("Пакет", "Пакет"), "R", "A", "C", "I"],
            [[x["id"], x["r"], x["a"], ", ".join(x["c"]), ", ".join(x["i"]).replace("Преподаватель", t("Преподаватель", "Оқытушы"))] for x in w["packages"]])
        lines += ["", t("## Релизы", "## Релиздер"), ""] + table(["ID", t("Версия", "Нұсқа"), t("Недели", "Апта"), t("Цель", "Мақсат"), t("Пакеты", "Пакеттер"), t("Критерий вехи", "Меже критерийі"), t("Часы", "Сағат"), t("Доля capacity", "Capacity үлесі")],
            [[x["id"], x["version"], x["weeks"], f(x, "goal"), ", ".join(k["id"] for k in w["packages"] if k["release"] == x["id"]), f(x, "milestone"), p["releases"][x["id"]], f"{round(100 * p['releases'][x['id']] / p['capacity'])} %"] for x in w["releases"]])
        lines += ["", t(f"Capacity: {p['gross']} − {p['exam']} (сессия) − {p['reserve']} (резерв) = **{p['capacity']} ч**; объём {p['scope']} ч.", f"Capacity: {p['gross']} − {p['exam']} (емтихан) − {p['reserve']} (резерв) = **{p['capacity']} сағ**; көлем {p['scope']} сағ."),
                  "", t("При отставании первым выбывает: ", "Артта қалса, бірінші алынатын: ") + f(w, "first_to_drop") + "."]
        md("docs/plan/wbs" + suffix, lines)
        md("docs/plan/dependencies" + suffix, [t("# Карта зависимостей (ЛЗ 5)", "# Тәуелділіктер картасы (ЗС 5)"), ""] + other("dependencies") + [t("Даты подтверждения — плановые (допущение).", "Растау күндері — жоспарлы (жорамал)."), "",
            "```mermaid", "graph LR", t("  D2[D-02 Supabase] --> T1[Схема БД] --> T3[RPC и RLS] --> T4[Проверка машины] --> T5[Рейс]", "  D2[D-02 Supabase] --> T1[ДҚ схемасы] --> T3[RPC және RLS] --> T4[Көлікті тексеру] --> T5[Рейс]"),
            t("  T5 --> T8[Тесты и CI] --> T10[UAT] --> T11[Миграция prod] --> T12[TestFlight]", "  T5 --> T8[Тест және CI] --> T10[UAT] --> T11[prod миграциясы] --> T12[TestFlight]"),
            t("  D1[D-01 2GIS] --> T6[Клиент RPC] & T7[Кабинеты UI]", "  D1[D-01 2GIS] --> T6[Клиент RPC] & T7[UI кабинеттері]"),
            t("  D4[D-04 Согласие на данные] --> T11", "  D4[D-04 Деректерге келісім] --> T11"), "  D3[D-03 Apple Developer] --> T12",
            t("  D5[D-05 Настоящие участники] --> T10", "  D5[D-05 Нақты қатысушылар] --> T10"), t("  D6[D-06 macOS-раннеры] --> T8", "  D6[D-06 macOS раннерлері] --> T8"), "```", ""]
            + table(["ID", t("Что", "Не"), t("Владелец", "Иесі"), t("Подтвердить до", "Растау мерзімі"), t("Статус", "Мәртебе"), t("Блокирует", "Бөгейді"), t("План при срыве", "Үзілсе жоспар")],
                    [[d["id"], f(d, "name"), f(d, "owner"), d["confirm_by"], {"confirmed": t("подтверждено", "расталды"), "overdue": t("просрочено", "мерзімі өтті"), "waiting": t("ожидание", "күтілуде")}[d["status"]], d["needed_by"].replace("Пилот өлшемі (ЗС 3)", t("Пилотный замер (ЛЗ 3)", "Пилот өлшемі (ЗС 3)")), f(d, "mitigation")] for d in deps])
            + ["", t("D-04: 5 декабря — срок решения спонсора; на 3 декабря согласование не получено, но срок ещё не наступил, поэтому статус «ожидание».", "D-04: 5 желтоқсан — демеушінің шешім мерзімі; 3 желтоқсанда келісім алынған жоқ, бірақ мерзім әлі келген жоқ, сондықтан мәртебесі «күтілуде».")])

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
        "Важно: темп взят из открытого репозитория supabase/supabase-swift. Своей истории у команды мало — это не обязательство.",
        "Что изменит прогноз: реальный темп, новые задачи, внешние согласования", "Пересмотр прогноза: 15 декабря 2026"])
    estimate.save(ROOT / "docs/portfolio/estimate-slide.pptx")


def money(v):
    return f"{v:,.0f}".replace(",", " ")


def status_report():
    f, d, fin, k = (R[x] for x in ("flow", "dora", "finance", "risks"))
    date = f"{pmlib.ts(pmlib.snapshot()['collected_at']):%d.%m.%Y}"
    testing = next(c for c in f["columns"] if c["name"] == "Testing")
    late = money(fin["annual_effect"] / 12)
    text = f"""# Статус-отчёт на одну страницу (ЛЗ 14): LogisticsApp, {date}, КРАСНЫЙ

Генерируется: `python3 scripts/build_artifacts.py`; числа — из снимка GitHub и JSON в `docs/`.

**Почему красный:** запуск 15 декабря в полном объёме под срывом: в Testing {testing['count']} карточек при лимите {testing['wip']}, приёмки с настоящими пользователями не было, согласование обработки данных (D-04) ещё не получено.

| | |
|---|---|
| **Сделано** | приложение с тремя ролями на Supabase; инцидент I-01 устранён (восстановление {d['mttr_min']:.0f} мин); `main` защищён; релиз 2.1.0 опубликован |
| **Идёт** | приёмка реализованных историй, меры по рискам, дефекты UAT |
| **Проблемы** | задачи: открыто {f['open']}, закрыто {f['closed']}; нарушен WIP-лимит: {', '.join(f['wip_violations']) or 'нет'}; EMV {k['emv_total']} ч при резерве {k['capacity_reserve']} ч; тариф за заявку не окупается при плановом объёме ({fin['planned_orders_month']} заявок в месяц против {fin['unit_breakeven_orders_month']}) |
| **Что делаем** | все изменения идут через PR с проверками; не берём новое в работу, пока очередь проверки переполнена; пересматриваем тариф и объём |

## Нужно решение спонсора до 5 декабря
Выбрать вариант: **A** — полный запуск 12 января (задержка ≈ {late} ₸); **B** — 15 декабря ограниченный пилот одного сквозного сценария на тестовых данных (0 ₸, рекомендуем); **C** — дополнительный тестировщик на 40–60 ч (96 000–144 000 ₸, срок не гарантирован).

**Если решения не будет:** выполняем B; реальные персональные данные не вносим.

*Учебный проект. Денежные значения — допущения. Черновик подготовлен с помощью ИИ; факты проверил: ________*
"""
    (ROOT / "docs/portfolio/status-report.md").write_text(text, encoding="utf-8")
    glossary.apply_file("docs/portfolio/status-report.md")


if __name__ == "__main__":
    for build in (finmodel, story_map, plans, slides, status_report):
        build()
    print("finmodel.ods, story-map.png, wbs.md, dependencies.md, raid.md, estimate-slide.pptx, status-report.md")
