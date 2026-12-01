"""Quality gate артефактов (запускается в CI). Код возврата 1 при нарушении."""
import json, re, sys
import pmlib

ROOT = pmlib.ROOT
errors = []


def check(condition, message):
    if not condition:
        errors.append(message)


for swift in (ROOT / "LogisticsApp").rglob("*.swift"):
    check(not re.search(r"^import Firebase", swift.read_text(), re.M), f"I-01: import Firebase в {swift.relative_to(ROOT)}")

secret = re.compile(r"eyJ[\w-]{20,}\.eyJ[\w-]{20,}\.[\w-]{20,}|ghp_\w{30,}|github_pat_\w{30,}|sb_secret_\w{20,}")
for path in ROOT.rglob("*"):
    skip = {".git", "node_modules", ".gstack", ".claude", ".spm-cache"} & set(path.parts)
    if path.is_file() and not skip and path.name != "Secrets.plist" and path.suffix in {".swift", ".py", ".json", ".md", ".yml", ".sql", ".js", ".plist"}:
        check(not secret.search(path.read_text(errors="ignore")), f"возможный секрет: {path.relative_to(ROOT)}")

check(len(list((ROOT / "docs/adr").glob("*[0-9]*.md"))) >= 3, "нужно не менее 3 ADR")
nfr = pmlib.load("docs/requirements/nfr.json")
check(len(nfr) >= 12, "НФТ меньше 12")
for r in nfr:
    check(re.search(r"\d", r["requirement"]) and r["verification"], f"{r['id']}: нужно число и способ проверки")
    check(not r["evidence"] or (ROOT / r["evidence"]).exists(), f"{r['id']}: нет файла {r['evidence']}")
raid = pmlib.load("docs/security/raid.json")
check(len(raid["risks"]) >= 20, "рисков меньше 20")
for r in raid["risks"]:
    check(r["owner"] and r["trigger"] and r["review"], f"{r['id']}: владелец, триггер, дата пересмотра")
threats = pmlib.load("docs/security/threat-model.json")["threats"]
check(len({t["stride"] for t in threats}) == 6, "STRIDE: нужны все шесть категорий")
wbs = pmlib.load("docs/plan/wbs.json")
for p in wbs["packages"]:
    check(p["a"] and "," not in p["a"] and p["r"], f"RACI {p['id']}: ровно один A и ответственный R")
check(pmlib.plan()["slack"] >= 0, "объём превышает capacity")
check(len(pmlib.load("docs/qa/uat.json")["scenarios"]) >= 8, "UAT меньше 8 сценариев")

slo = pmlib.load("docs/ops/slo.json")
for s in slo["slos"]:
    check(s["sla"] < s["slo"], f"{s['id']}: SLA должен быть мягче SLO")
swift = (ROOT / "LogisticsApp/Models/ServiceLevel.swift").read_text()
check(f"successTarget = {slo['app_constants']['success_target']}" in swift, "SLO в коде и slo.json расходятся (success)")
check(f"latencyTargetSeconds = {slo['app_constants']['latency_target_seconds']}" in swift, "SLO в коде и slo.json расходятся (latency)")

versions = set(re.findall(r"MARKETING_VERSION = ([\d.]+);", (ROOT / "LogisticsApp.xcodeproj/project.pbxproj").read_text()))
check(len(versions) == 1, f"разные MARKETING_VERSION: {versions}")
version = next(iter(versions))
check(f"## [{version}]" in (ROOT / "CHANGELOG.md").read_text(), f"в CHANGELOG нет версии {version}")
notes = pmlib.load("LogisticsApp/Resources/release-notes.json")
check(notes[0]["version"] == version, "release-notes.json не совпадает с версией приложения")
flags = pmlib.load("LogisticsApp/Resources/feature-flags.json")
declared = set(re.findall(r'case \w+ = "(\w+)"', (ROOT / "LogisticsApp/Platform/FeatureFlags.swift").read_text()))
check(set(flags) == declared, f"флаги в JSON и коде расходятся: {set(flags) ^ declared}")

limit = int(float(re.search(r"≤ ([\d,]+) с", nfr[0]["requirement"]).group(1).replace(",", ".")) * 1000)
check(f"'p(95)<{limit}'" in (ROOT / "Tests/load/order_flow.js").read_text(), f"порог k6 не равен NFR-01 ({limit} мс)")
for path in ("docs/initiation/charter.md", "docs/initiation/business-case.md", "docs/initiation/sow.md",
             "docs/requirements/stakeholders.md", "docs/requirements/communication-plan.md", "docs/requirements/story-map.png",
             "docs/finance/finmodel.ods", "docs/plan/wbs.md", "docs/plan/dependencies.md", "docs/plan/team-topology.md",
             "docs/security/raid.md", "docs/plan/escalation-options.md", "docs/portfolio/estimate-slide.pptx"):
    check((ROOT / path).exists(), f"нет артефакта {path}")
for d in pmlib.load("docs/dependency-map/dependencies.json"):
    check(d["owner"] and re.fullmatch(r"\d{4}-\d{2}-\d{2}", d.get("confirm_by", "")), f"{d['id']}: владелец и дата подтверждения")
for r in pmlib.risks()["top5"]:
    check(r.get("response_plan"), f"{r['id']}: топ-5 без плана реагирования")
for p in wbs["packages"]:
    check(p["c"] and p["i"] and p["a"] not in p["c"] + p["i"], f"RACI {p['id']}: заполнить C и I")

for item in pmlib.load("docs/finance/tariffs.json")["items"]:
    check(item["source"].startswith("https://") and pmlib.load("docs/finance/tariffs.json")["accessed"], f"тариф {item['id']}: нужны источник и дата")

for sim in (ROOT / "docs/simulations").rglob("*.md"):
    check("Учебная интерпретация" in sim.read_text().split("\n", 1)[0], f"{sim.relative_to(ROOT)}: первая строка должна содержать пометку «Учебная интерпретация»")

board = None
try:
    board = pmlib.flow()
except FileNotFoundError:
    pass
for name in (board or {}).get("wip_violations", []):
    print(f"WARNING: превышен WIP-лимит в колонке {name}")

if errors:
    print("\n".join(f"FAIL {e}" for e in errors))
    sys.exit(1)
print("pm checks passed")
