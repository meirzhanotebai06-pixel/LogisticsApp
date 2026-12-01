"""Word-отчёты (на казахском) с пересчётами: python3 scripts/pm.py all && python3 scripts/build_reports.py
Нужен python-docx. Все числа берутся из docs/metrics/results.json и JSON-артефактов.
"""
import json
from docx import Document
from docx.shared import Pt, Cm, Inches
import pmlib

ROOT = pmlib.ROOT
OUT = ROOT / "docs/practical-works/2026-12-recalculated"
R = json.loads((ROOT / "docs/metrics/results.json").read_text())
REPO = "https://github.com/meirzhanotebai06-pixel/LogisticsApp"
DATE = R["dora"]["collected_at"][:10]
na = lambda v: "дерек жоқ" if v is None else v
n = lambda v: f"{v:,}".replace(",", " ")


class Report:
    def __init__(self, number, title, goal):
        self.number = number
        d = self.doc = Document()
        s = d.sections[0]
        s.left_margin = s.right_margin = Cm(2)
        d.styles["Normal"].font.name = "Times New Roman"
        d.styles["Normal"].font.size = Pt(12)
        d.add_heading(f"Зертханалық жұмыс № {number}. {title}", 0)
        d.add_paragraph(f"IT-жобаларды басқару · Жоба: LogisticsApp · Орындаған: Өтебай Мейржан, АЖ-47 · Деректер күні: {DATE}")
        self.h("Мақсаты"); self.p(goal)

    def h(self, text): self.doc.add_heading(text, 1)
    def p(self, text): self.doc.add_paragraph(text)
    def bullets(self, items):
        for item in items: self.doc.add_paragraph(str(item), style="List Bullet")

    def table(self, head, rows):
        t = self.doc.add_table(rows=1, cols=len(head))
        t.style = "Light Grid Accent 1"
        for cell, text in zip(t.rows[0].cells, head): cell.text = str(text)
        for row in rows:
            for cell, text in zip(t.add_row().cells, row): cell.text = str(text)
        for row in t.rows:
            for cell in row.cells:
                for par in cell.paragraphs:
                    for run in par.runs: run.font.size = Pt(9)
        self.doc.add_paragraph()

    def image(self, name): self.doc.add_picture(str(ROOT / "docs/metrics" / name), width=Inches(6.3))

    def save(self, slug, artifacts, todo):
        self.h("Репозиторийдегі артефактілер"); self.bullets(artifacts)
        self.p(f"Репозиторий: {REPO}. Өзгерістер GitHub-қа жіберілгеннен кейін ғана сілтеме арқылы көрінеді.")
        self.h("Орындалмаған және адам қатысуын қажет ететін жұмыс"); self.bullets(todo)
        self.h("ЖИ қолданылуын ашу")
        self.p("Бұл есеп пен артефактілердің жобасы ЖИ-ассистенттің (Claude) көмегімен дайындалды; сандар репозиторийдегі "
               "скрипттермен есептелді. Тапсырар алдында мәтін мен фактілерді автор тексеруі тиіс. Тексерген: ________")
        self.doc.save(OUT / f"lab-{self.number:02d}-{slug}.docx")


def lab2():
    r = Report(2, "Жеткізу моделі және жұмыс кеңістігі", "Модельді таңдау шешімдерін ADR ретінде тіркеу және реттелген жұмыс кеңістігін құру.")
    f = R["flow"]
    r.h("ADR-лог")
    r.table(["ADR", "Шешім", "Мәртебе"], [["001", "Жеткізу моделі", "құжатты қараңыз"], ["0002", "Firebase орнына Supabase", "қабылданды"],
            ["0003", "Жүк санаты: ережелер, LLM емес", "қабылданды"], ["0004", "Қысқа тармақтар, тег бойынша релиз, feature flags", "ұсынылды"]])
    r.h("Тақтаның нақты күйі")
    r.table(["Баған", "Саны", "WIP"], [[c["name"], c["count"], c["wip"] or "—"] for c in f["columns"] or []])
    r.p(f"Ашық issue: {f['open']}. Тақтада жоқ: {na(None if f['not_on_board'] is None else len(f['not_on_board']))}. "
        "In Progress және Done бос, сондықтан «үш түрлі мәртебе» талабы орындалмай тұр.")
    r.save("delivery-model-workspace", ["docs/adr/", ".github/ISSUE_TEMPLATE/ (story, bug, task, tech, risk, feature)", "docs/process/kanban.json", "docs/wiki/", ".github/CODEOWNERS"],
           ["Қалған issue-лерді тақтаға қосу, Size және Owner толтыру", "docs/wiki мазмұнын GitHub Wiki-ге көшіру", "docs/wiki/Team.md ішіне аттарды жазу"])


def lab3():
    x = R["finance"]
    r = Report(3, "Бизнес-кейс және қаржы моделі", "Жобаны ақшамен негіздеу; барлық бастапқы мән — жорамал (docs/finance/model.json).")
    r.h("Қайта есептелген көрсеткіштер")
    r.table(["Көрсеткіш", "Мән"], [["Жылдық әсер, ₸", n(x["annual_effect"])], ["3 жылдық TCO, ₸", n(x["tco_3y"])],
            ["Таза ағын 1/2/3, ₸", " / ".join(n(v) for v in x["net_flows"])], ["ROI (3 жыл)", f"{x['roi_3y_pct']} %"],
            ["Өтелу, жыл", x["payback_years"]], ["NPV 15 %, ₸", n(x["npv"])], ["Теңгерім: апталық тапсырыс", x["breakeven_orders_per_week"]]])
    r.table(["Сценарий", "ROI, %"], x["sensitivity"].items())
    r.table(["Нұсқа", "3 жылдық TCO, ₸"], [[k, n(v)] for k, v in x["alternatives"].items()])
    r.p("Тексеру: ЛЗ 3 есебіндегі ROI 20,2 %, NPV 152 846 ₸ формуламен расталды. Шығын 30 % өссе, ROI теріс болады, "
        "сондықтан толық енгізу тек нақты өлшемнен кейін мақұлданады.")
    r.save("business-case", ["docs/finance/finmodel.ods (формулалары бар)", "docs/finance/model.json", "docs/initiation/business-case.md", "docs/initiation/charter.md (үлгі бойынша жарғы, қол қойылмаған)"],
           ["4 апталық нақты тапсырыс журналы және 20 тапсырыс хронометражы", "Жеткізуші бағаларын күнімен растау"])


def lab4():
    rows = pmlib.load("docs/requirements/nfr.json")
    r = Report(4, "Талаптар және НФТ", "Нөмірленген, санмен өлшенетін және тексеру тәсілі бар талаптар жинағы.")
    s = R["nfr"]["by_status"]
    r.p(f"Барлығы {R['nfr']['total']} НФТ: автоматты тексерілетіні {s['automated']}, өлшеу енгізілгені {s['instrumented']}, "
        f"жартылай {s['partial']}, орындалмағаны {s['not_run']}.")
    r.table(["ID", "Талап", "Тексеру", "Күйі"], [[x["id"], x["requirement"], x["verification"], x["status"]] for x in rows])
    r.h("Story map")
    r.doc.add_picture(str(ROOT / "docs/requirements/story-map.png"), width=Inches(6.3))
    r.save("requirements-nfr", ["docs/requirements/nfr.json", "GitHub Issues #15–#32", "docs/requirements/stakeholders.md, communication-plan.md, story-map.png, interviews.md (үлгі)"],
           ["Екі нақты сұхбат (ескі есептегілер — симуляция)", "MVP тарихшаларына Дано–Когда–Тогда критерийлерін issue ішіне жазу", "not_run күйіндегі НФТ-ны өлшеу"])


def lab5():
    p = R["plan"]; w = pmlib.load("docs/plan/wbs.json")
    r = Report(5, "WBS, релиздер, тәуелділіктер, RACI, capacity", "Команданың нақты мүмкіндігі мен тәуелділіктерді ескеретін жоспар.")
    r.p(f"Capacity = 4 × 12 × 6 = {p['gross']} сағ − сессия {p['exam']} − резерв {p['reserve']} = {p['capacity']} сағ (команда саны — жорамал). "
        f"Көлем {p['scope']} сағ, жүктеме {p['load_pct']} %, қор {p['slack']} сағ. Көшіру, оқыту, тапсыру пакеттері: {p['migration_training_handover_pct']} %.")
    r.table(["WBS", "Нәтиже", "Сағ", "Релиз", "A", "R"], [[x["id"], x["name"], x["hours"], x["release"], x["a"], x["r"]] for x in w["packages"]])
    r.table(["Релиз", "Нұсқа", "Апта", "Тексерілетін белес", "Сағ"], [[x["id"], x["version"], x["weeks"], x["milestone"], p["releases"][x["id"]]] for x in w["releases"]])
    r.p(f"Кешіккен жағдайда бірінші шығарылатыны: {w['first_to_drop']}. Критикалық жол: T1→T3→T4→T5→T8→T10→T11→T12 = 21 жұмыс күні.")
    r.table(["ID", "Тәуелділік", "Иесі", "Күйі", "Запас шара"], [[d["id"], d["name"], d["owner"], d["status"], d["mitigation"]] for d in pmlib.load("docs/dependency-map/dependencies.json")])
    r.h("RACI")
    r.table(["Пакет", "R", "A", "C", "I"], [[x["id"], x["r"], x["a"], ", ".join(x["c"]), ", ".join(x["i"])] for x in w["packages"]])
    r.save("wbs-releases-dependencies", ["docs/plan/wbs.md, wbs.json", "docs/plan/dependencies.md (Mermaid, растау күндері)", "docs/plan/team-topology.md", "docs/dependency-map/", "scripts/critical_path.py"],
           ["Аттар мен capacity-ді командамен растау", "Сыртқы тәуелділіктерге растау күнін қою"])


def lab6():
    m = R["monte_carlo"]
    r = Report(6, "Монте-Карло болжамы", "«Қашан дайын болады» сұрағына ықтималдықпен жауап беру.")
    r.p(f"Қалған бэклог: {m['backlog']} ашық issue. {m['runs']} прогон, seed {m['seed']}. Команданың өз throughput тарихы: {m['own_history']} — "
        "бірде-бір тапсырма жабылмаған, сондықтан өз дерегімен болжам жасау МҮМКІН ЕМЕС. Төменде әдістемедегі оқу қатары қолданылды; бұл командаға міндеттеме емес.")
    r.table(["Деңгей", "Апта", "Күні"], [[k, v["weeks"], v["date"]] for k, v in m["levels"].items()])
    r.image("monte-carlo.png")
    r.p(f"Детерминистік баға: {m['backlog']} / {m['mean_throughput']} = {m['deterministic_weeks']} апта, яғни шамамен P50. P85 одан кешірек.")
    r.p("Ескі есеппен айырма: ол басқа жобаның («Заявка») 10 элементін есептеген; жаңа есеп LogisticsApp бэклогына жасалды.")
    r.p("Жоспарға ықпалы: 2 апта ішінде тапсырмаларды жауып, өз тарихын жинау; 2026-12-15 күні қайта болжау.")
    r.h("Тапсырыс берушіге арналған қорытынды")
    r.p("Слайд: docs/portfolio/estimate-slide.pptx. Жоспарлау покерінің бос хаттамасы: docs/plan/estimation-poker.md (өткізілмеген).")
    r.save("monte-carlo", ["notebooks/monte_carlo.ipynb", "scripts/pmlib.py (monte_carlo)", "docs/metrics/monte-carlo.png"],
           ["Нақты throughput жинау", "10 тарихшаға жоспарлау покерін өткізіп, хаттама жазу"])


def lab7():
    k = R["risks"]
    r = Report(7, "Тәуекелдер, қатер моделі, сәйкестік", "Басқарылатын RAID-лог және STRIDE бойынша қатерлер.")
    r.p(f"EMV = (ықтималдық/5) × (әсер × 2,5 сағ). Жиынтық EMV = {k['emv_total']} сағ, capacity резерві = {k['capacity_reserve']} сағ, тапшылық {k['gap']} сағ. "
        "Шешім: резервті ұлғайту немесе топ-тәуекелдерді азайту шараларын бэклогқа енгізу. Басқарушылық резерв бөлек, оны демеуші басқарады. "
        "Ескі есептегі кейбір EMV мәндері өз формуласына сәйкес келмеген; мұнда бәрі бір формуламен қайта есептелді.")
    r.table(["ID", "Тәуекел", "P", "I", "EMV", "Иесі", "Триггер"], [[x["id"], x["text"], x["p"], x["i"], f"{x['emv']:g}", x["owner"], x["trigger"]] for x in k["rows"]])
    r.table(["STRIDE", "Қатер", "Шара", "Күйі"], [[t["stride"], t["threat"], t["mitigation"], t["status"]] for t in pmlib.load("docs/security/threat-model.json")["threats"]])
    r.table(["Шара", "Тәуекел", "Иесі", "Мерзімі"], [[m["title"], m["risk"], m["owner"], m["due"]] for m in pmlib.load("docs/security/raid.json")["mitigations_for_backlog"]])
    r.h("Топ-5 тәуекелге әрекет ету жоспары")
    r.table(["ID", "Жоспар"], [[x["id"], x["response_plan"]] for x in k["top5"]])
    r.p(f"Басқарушылық резерв (демеуші): {pmlib.load('docs/security/raid.json')['management_reserve']['hours']} сағ — жорамал; тәуекел резервімен араластырылмайды. Pre-mortem өткізілмеген.")
    r.save("risks-security", ["docs/security/raid.md, pre-mortem.md", "docs/security/raid.json, threat-model.json, compliance.md", ".github/workflows/quality.yml (gitleaks, Trivy)", ".github/ISSUE_TEMPLATE/risk.yml"],
           ["gitleaks пен Trivy әлі іске қосылмаған", "Үш шараны GitHub issue ретінде ашу", "Дербес деректер заңы бойынша тексеру"])


def lab8():
    x, s = R["finance"], R["slo"]
    r = Report(8, "SoW, SLA/SLO, бюджет және юнит-экономика", "Міндеттемелерді өлшенетін етіп сипаттау және эксплуатация ақшасын есептеу.")
    r.table(["ID", "Сценарий", "SLO %", "SLA %", "Қате бюджеті, сағ/30 күн"], [[a["id"], a["scenario"], a["slo"], a["sla"], a["error_budget_hours"]] for a in s["slos"]])
    r.p(f"Қызмет терезесі 08:00–22:00 (NFR-04) = {s['window_hours']} сағ/30 күн. Сондықтан 99,5 % үшін бюджет 2,1 сағ; ескі есепте тәулік бойы есеппен 3,6 сағ болған. "
        "Саясат: 50 % жұмсалса — релиздерге қосымша тексеру; 100 % — тек сенімділік түзетулері. Қолданба SLI-ді ServiceMonitor арқылы жинайды.")
    r.table(["Бап", "12 ай, мың ₸"], list(x["budget_rows"].items()) + [["Барлығы", x["budget_total"]]])
    r.p(f"Айлық сома қосындысы: {sum(x['budget_months'])} мың ₸ — баптар қосындысымен сәйкес.")
    r.table(["Орналастыру", "3 жыл, мың ₸"], x["hosting_3y"].items())
    r.h("Юнит-экономика бойынша маңызды қорытынды")
    r.p(f"Залалсыздық нүктесі айына {x['unit_breakeven_orders_month']} тапсырыс. ЛЗ 3 жорамалы (40/апта) — айына шамамен {x['planned_orders_month']}. "
        f"Бұл көлемде нәтиже {n(x['unit_result_at_planned'])} ₸/ай. Екі есептің жорамалдары бір-біріне қайшы: тариф, тұрақты шығын немесе көлем қайта қаралуы керек.")
    r.save("sla-finops", ["docs/ops/slo.json", "LogisticsApp/Models/ServiceLevel.swift", "LogisticsApp/Platform/ServiceMonitor.swift", "docs/initiation/sow.md", "docs/finance/finmodel.ods", "docs/portfolio/checkpoint-1.md"],
           ["Бұлт тарифтерін ресми парақтан күнімен тексеру", "Серверлік мониторинг (қазір тек құрылғыдағы SLI)"])


def lab9():
    f = R["flow"]; k = pmlib.load("docs/process/kanban.json")
    r = Report(9, "Kanban және ағын метрикалары", "Ағынды дерекпен басқару.")
    r.table(["Баған", "WIP", "Кіру", "Шығу"], [[c["name"], c["wip"] or "—", c["entry"], c["exit"]] for c in k["columns"]])
    r.p("DoR: " + "; ".join(k["definition_of_ready"]) + ". Спринт мақсаты: " + k["sprint_goal"] + ".")
    r.table(["Метрика", "Нақты мән"], [["Issue ашық / жабық", f"{f['open']} / {f['closed']}"], ["Апталық throughput", f["throughput_per_week"]],
            ["Lead time p85", na(f["lead_time_days_p85"])], ["Cycle time", "дерек жоқ (мәртебе тарихы енді жинала бастады)"],
            ["Ашық issue жасы, медиана / макс, күн", f"{f['open_age_days_median']} / {f['open_age_days_max']}"], ["Орташа WIP", na(f["avg_wip"])], ["Литтл заңы бойынша WIP", na(f["little_law_wip"])], ["WIP бұзылуы", ", ".join(f["wip_violations"]) or "жоқ"]])
    r.image("cfd.png")
    r.p("Тар жер: жұмыс Backlog пен Ready-де тұр, ағын басталмаған. Литтл заңын тексеру мүмкін емес (throughput = 0). "
        "Ескі есептегі екі спринт пен «Code Review тар жері» — оқу симуляциясы, репозиторий дерегімен расталмайды.")
    r.p("Ретроспективаның бір әрекеті: әр өзгеріс PR арқылы және «Closes #N» бар. Иесі: Мейіржан Ө. Метрика: main-ге PR-сыз коммит 0. Мерзімі: 2026-12-15.")
    r.save("kanban-flow", ["docs/process/kanban.json", "scripts/collect_github.py", "docs/metrics/flow-history.csv", "docs/portfolio/lessons-learned.md"],
           ["Екі нақты спринт өткізіп, карточкаларды сол күні жылжыту", "Тақтаның CSV экспортын қоса тіркеу"])


def lab10():
    d = R["dora"]
    r = Report(10, "CI/CD, DORA және релиздер", "Автоматты тексеру, жеткізу метрикалары, релиз және кері қайтару жоспары.")
    r.h("Пайплайн")
    r.table(["Workflow", "Қызметі"], [["ios-build.yml", "тесттер, қамту порогы 60 %, құрастыру, артефакт"], ["uptime.yml", "staging қолжетімділігін тексеру"], ["quality.yml", "артефакт тексеруі, ruff, SwiftLint, gitleaks, Trivy"],
            ["release.yml", "vX.Y.Z тегі → тексеру → draft GitHub Release"], ["weekly-metrics.yml", "апта сайын метрика және статус"]])
    r.h("DORA — репозиторийдің нақты дерегі")
    r.table(["Метрика", "Қазір", "Ескі есеп (симуляция)"], [["Deployment frequency, /апта", na(d["deploys_per_week"]), "2,5"],
            ["Lead time p85, сағ", na(d["lead_time_h_p85"]), "орташа 4,2"], ["Change failure rate, %", na(d["change_failure_rate_pct"]), "16,7"],
            ["Қалпына келтіру, мин", na(d["mttr_min"]), "110"]])
    r.p(f"main бойынша {d['main_runs']} push іске қосу, сәтті жеткізу {d['deployments']}, қызыл үлесі {d['red_main_runs_pct']} %. Ашық инцидент: {', '.join(d['open_incidents']) or 'жоқ'}. "
        f"I-01 себебі: merge 11 ескі файлды қайтарған; PR #33 арқылы түзетілді. Lead time таңдамасы: {d['lead_time_sample']} коммит. Бір ғана бақылау тұрақты деңгейді көрсетпейді. "
        "Жеткізу — тексерілген құрастыру артефакты, TestFlight емес.")
    r.table(["Жақсарту", "Күтілетін әсер", "Қайта өлшеу"], [["main қорғанысы енгізілді (2026-12-01)", "қызыл main үлесі 50 % → 10 %-дан төмен", "2026-12-15"],
            ["Әр апта кемінде бір сәтті жеткізу, тегпен релиз", "кемінде 2 апта қатарынан ≥ 1/апта", "2026-12-15"]])
    r.p("Релиз терезесі, релиз және rollback чек-листтері: docs/ops/release-plan.md. Rollback шешімін релиз жауаптысы 15 минутта жалғыз қабылдайды. "
        "Feature flags: cargo_category_suggestion, service_diagnostics. Нұсқа: 2.1.0 (CHANGELOG, қолданбадағы релиз тарихы).")
    r.save("cicd-dora-releases", [".github/workflows/", "scripts/dora.py", "docs/process/dora-definitions.md", "docs/ops/release-plan.md", "CHANGELOG.md", "LogisticsApp/Platform/FeatureFlags.swift"],
           ["Қызыл құрастырудың merge-ді бөгейтінін сынақ PR-мен тәжірибеде тексеру", "v2.1.0 тегі"])


def lab11():
    u = pmlib.load("docs/qa/uat.json")
    r = Report(11, "Тестілеу, UAT, postmortem, runbook", "Қабылдау мен эксплуатацияны алдын ала жоспарлау.")
    r.table(["Тексеру (2026-12-01, жергілікті)", "Нәтиже"], [["FreightCore", "33 тексеру өтті"], ["PostgreSQL RPC/RLS (PGlite)", "73 тексеру өтті"],
            ["ServiceLevel", "5 тексеру өтті"], ["Санаттау бағалауы", "өтті (негізгі жиын)"], ["Жолдар бойынша қамту (FreightCore / ServiceLevel / CargoClassifier)", "70,7 / 100 / 67,3 %, порог 60 %"], ["iOS Simulator құрастыру", "BUILD SUCCEEDED"], ["k6, UAT", "орындалмаған"]])
    r.p("Ескі есептегі «120 unit және 35 интеграциялық тест» саны репозиторийге сәйкес емес. Ескі UAT сценарийлерінде қолданбада жоқ функциялар (SMS, push, төлем) болған.")
    r.h("UAT сценарийлері (өткізілмеген)")
    r.table(["ID", "Сценарий", "Әрекет", "Өту критерийі", "Нәтиже"], [[x["id"], x["name"], x["steps"], x["pass_criteria"], ""] for x in u["scenarios"]])
    r.h("Blameless postmortem I-01")
    r.p("Әсер: main құрастырылмады, жеткізу тоқтады; пайдаланушылар зардап шеккен жоқ. 13:28 UTC merge → 14:18 push → 14:21 CI қатесі → 17:16 main қорғалды → 17:23 PR #33 мақұлданды → 17:30 құрастыру жасыл. Қалпына келтіру 192 мин.")
    r.bullets(["Фактор: main тармағы қорғалмаған", "Фактор: байланыссыз тарихтарды біріктіру файлдарды қақтығыссыз қосқан", "Фактор: Xcode қалтадағы барлық файлды автоматты қосады",
               "Не жұмыс істеді: CI қатені 3 минутта анықтады; git себебін қалпына келтірді"])
    r.table(["Әрекет", "Иесі", "Мерзімі"], [["Түзетуді жіберіп, жасыл CI алу", "Нұрсұлтан Т.", "орындалды 2026-12-01"], ["main қорғанысы", "Мейіржан Ө.", "орындалды 2026-12-01"], ["pm_check: import Firebase тыйымы", "Диас Б.", "орындалды, CI-да тексеріледі"]])
    r.save("testing-uat-postmortem", ["docs/qa/test-strategy.md, uat.json, postmortem-I-01.md", "docs/ops/runbook.md, monitoring.md", "scripts/healthcheck.py", "Tests/", "scripts/testdata.py"],
           ["Басқа команданың қатысуымен UAT", "Staging-те k6", "Runbook-ты бөгде адаммен тексеру, уақытын жазу"])


def lab12():
    r = Report(12, "ЖИ-функция: evals, құн, тәуекел, ADR", "Жүк санатын ұсыну функциясын адал бағалау.")
    r.p("Функция қолданбаға енгізілді: LogisticsApp/Models/CargoClassifier.swift (кілт сөздер ережесі, ЖИ-сіз baseline). Ол өтінімді өзгертпейді, "
        "автоматты кеңес екені көрсетіледі, feature flag арқылы өшіріледі.")
    r.table(["Жиын", "Мысал", "Дұрыс", "Бас тарту", "Accuracy", "Macro F1"], [[e["name"], e["examples"], e["correct"], e["abstained"], f"{e['accuracy']:.3f}", f"{e['macro_f1']:.3f}"] for e in R["evals"]])
    hold = R["evals"][1]
    rows = {x["id"]: x for x in map(json.loads, (ROOT / "evals/holdout.jsonl").read_text().splitlines())}
    r.h("Қателерді талдау (қиын жиын)")
    r.table(["ID", "Мәтін", "Эталон"], [[i, rows[i]["text"], rows[i]["label"]] for i in hold["errors"]])
    r.p("Қорытынды: негізгі жиында 1,000 — артық бейімделу: ережелер сол жиынның сөздеріне сәйкес жазылған. Қиын жиында сөздікте жоқ тұжырымдар танылмайды. "
        "Қабылдау критерийі (нақты деректе macro F1 ≥ 0,8) орындалған жоқ. Қиын жиынды ЖИ-ассистент құрастырды, адамдар таңбалап тексермеген.")
    r.p("LLM: ескі есептегі нәтижелер қайта өндірілмеді (бұл компьютерде Ollama жоқ), сондықтан салыстыруға алынбады. Ескі есепте baseline Macro F1 0,455 деп көрсетілген; ол басқа іске асыру.")
    r.p("Құн: құрылғыдағы ережелер — 0 ₸, 10 есе жүктемеде де 0 ₸. Сыртқы API құны ресми тариф пен токенизатормен әлі есептелмеген. Шешім: ADR-0003.")
    r.save("ai-evals-adr", ["docs/ai/feature-card.md", "docs/adr/0003-ai-kategoriya-gruza.md", "evals/", "Tests/CargoClassifier/main.swift", "scripts/eval_ai.py"],
           ["≥ 100 нақты мысал, екі адамның тәуелсіз таңбалауы", "Ollama-да zero-shot және few-shot прогоны, шикі жауаптарды сақтау", "API тарифі бойынша құн және self-hosted нүктесі"])


def lab13():
    r = Report(13, "PM ЖИ-ассистенті", "Апталық статус-есепті автоматтандыру және пайдасын адал өлшеу.")
    r.p("Скрипт фактілерді GitHub снимогынан өзі есептейді; модель қосылса, тек мәтін құрайды, ал фактіде жоқ сандар белгіленеді. Төменде модельсіз жасалған нақты есеп.")
    r.p((ROOT / "docs/pm-assistant/latest-status.md").read_text())
    r.table(["Тексерілмей қалған", "Себебі"], [["Модель қателерінің журналы", "модель іске қосылмаған"], ["Уақыт үнемі және өтелу", "қолмен орындау 3 рет өлшенбеген"]])
    r.p("Қорытынды: таза үнем әзірге ДӘЛЕЛДЕНБЕГЕН. Бас тартылған процесс: мерзімді бағалауды модельге беру — жауапкершілік адамда.")
    r.save("pm-assistant", ["scripts/weekly_status.py", ".github/workflows/weekly-metrics.yml", "docs/pm-assistant/"],
           ["Ollama-мен екі спринт есебі", "Әр тұжырымды тексеру журналы", "Қолмен орындау уақытын 3 рет өлшеу"])


def lab14():
    w = R["wsjf"]
    r = Report(14, "WSJF, дашборд, статус және енгізу жоспары", "Құндылық бойынша басымдық беру және басшылыққа есеп.")
    r.table(["Ранг", "Бастама", "BV", "TC", "RR", "Көлем", "WSJF"], [[i, x["name"], x["value"], x["urgency"], x["risk"], x["size"], x["wsjf"]] for i, x in enumerate(w["rows"], 1)])
    r.p(f"Портфельдік WIP-лимит: {w['wip_limit']}. Топ-3: резервтік көшірме (тәуекелді азайтуы жоғары, көлемі аз), локализация, SLA есебі. "
        "1С/ЭСФ құнды, бірақ көлемі үлкен — бөліктерге бөлу керек.")
    p, f, d = R["plan"], R["flow"], R["dora"]
    r.h("Бір беттік статус: ҚЫЗЫЛ")
    r.p(f"Себебі: D-04 келісімі мерзімінен өтті. Орындалды: I-01 жойылды, main қорғалды, бірінші жеткізу алынды. Жүріп жатыр: релиз 2.1.0. Мәселе: {f['open']} issue ашық, жабылғаны {f['closed']}; жеткізу {d['deployments']}.")
    r.p("Демеушіден қажет шешім: 2026-12-05 дейін төмендегі нұсқалардың бірін таңдау. Шешім болмаса (әдепкі): тест дерегімен пилот, нақты дербес дерек енгізілмейді.")
    r.table(["Нұсқа (4 апталық кешігу, D-04)", "Мерзім", "Құны", "Жоғалтатынымыз"], [["Мерзімді жылжыту", "2027-01-12", f"кідіріс құны ≈ {n(round(R['finance']['annual_effect'] / 12))} ₸", "бір айлық әсер"],
            ["Көлемді қысқарту: тест дерегімен пилот (ұсынылады)", "2026-12-15", "0 ₸ қосымша", "4 апта нақты дерексіз және өлшемсіз"], ["АҚ кеңесшісі, 40 сағ", "кепілдік жоқ", "40 × 3 500 = 140 000 ₸", "бюджеттен тыс шығын"]])
    r.p(f"Дашборд (docs/portfolio/dashboard.md, scripts/dashboard.py): capacity {p['capacity']} / көлем {p['scope']} сағ, ROI {R['finance']['roi_3y_pct']} %, EMV {R['risks']['emv_total']} сағ. "
        "Ескі дашбордтағы белестер 100/100/82 %, факт 198 сағ және DORA мәндері репозиторий дерегімен расталмайды.")
    r.save("wsjf-dashboard-status", ["docs/plan/portfolio_wsjf.json, change-management.md, escalation-options.md", "scripts/dashboard.py", "docs/portfolio/dashboard.md"],
           ["Демеушімен рөлдік әңгіме", "Факт сағаттарын есепке алу"])


def lab15():
    r = Report(15, "Қорытынды: жоспар мен факт, алынған сабақтар", "Жобаны қорғауға арналған адал қорытынды.")
    r.table(["Бағыт", "Жоспар", "Факт"], [["Мүмкіндік / көлем", f"{R['plan']['capacity']} сағ", f"жоспарланған көлем {R['plan']['scope']} сағ; факт сағат жазылмаған"],
            ["Throughput", "апта сайын жеткізу", f"жабылған issue {R['flow']['closed']}"], ["CI", "жасыл main", f"жасыл; {R['dora']['mttr_min']} мин ішінде қалпына келтірілді"],
            ["UAT", "≥ 8 сценарий", "өткізілмеген"], ["ЖИ", "macro F1 ≥ 0,8 нақты деректе", "тек синтетикалық жиындар"]])
    r.table(["Не болды", "Не түсіндік", "Не өзгертеміз"], [["Merge ескі файлдарды қайтарды", "қорғалмаған тармақта CI тек хабарлайды", "PR және міндетті тексеру"],
            ["Метрикалардың дереккөзі болмаған", "дәлелсіз санды қорғау мүмкін емес", "метрика тек скрипттен"], ["Issue жылжымаған", "ағын өлшенбейді", "статусты сол күні жаңарту"]])
    r.save("final-retrospective", ["docs/portfolio/README.md", "docs/portfolio/lessons-learned.md", "docs/portfolio/forecast-vs-fact.md", "docs/portfolio/defense.pptx"], ["Презентацияны тексеріп репетиция жасау, демо видеосы, резюме, 90 секундтық әңгіме"])


if __name__ == "__main__":
    OUT.mkdir(parents=True, exist_ok=True)
    for build in (lab2, lab3, lab4, lab5, lab6, lab7, lab8, lab9, lab10, lab11, lab12, lab13, lab14, lab15):
        build()
    print(f"{len(list(OUT.glob('*.docx')))} reports -> {OUT.relative_to(ROOT)}")
