"""ЛЗ 13: черновик еженедельного статуса. Числа считает скрипт; модель (по желанию) только формулирует.
  python3 scripts/weekly_status.py [--ollama qwen2.5:3b]
"""
import argparse, json, re
from datetime import timedelta
import requests
import glossary
import pmlib


def facts():
    s, f, d = pmlib.snapshot(), pmlib.flow(), pmlib.dora()
    since = pmlib.ts(s["collected_at"]) - timedelta(days=7)
    in_status = lambda name: sum(b["status"] == name for b in s["board"] or [])
    return {"период_до": s["collected_at"][:10],
            "создано_за_7_дней": sum(pmlib.ts(i["createdAt"]) >= since for i in s["issues"]),
            "закрыто_за_7_дней": sum(bool(i["closedAt"]) and pmlib.ts(i["closedAt"]) >= since for i in s["issues"]),
            "открыто_всего": f["open"], "в_работе": in_status("In Progress"), "заблокировано": in_status("Blocked"),
            "вне_доски": None if f["not_on_board"] is None else len(f["not_on_board"]),
            "развёртываний_всего": d["deployments"], "запусков_main": d["main_runs"], "открытые_инциденты": d["open_incidents"],
            "нарушены_WIP": f["wip_violations"], "красных_запусков_main_%": d["red_main_runs_pct"]}


def template(x):
    na = lambda v: "нет данных" if v is None else v
    reasons = []
    if x["открытые_инциденты"]: reasons.append(f"открыты инциденты: {', '.join(x['открытые_инциденты'])}")
    if x["закрыто_за_7_дней"] == 0: reasons.append("за 7 дней не закрыто ни одной задачи")
    if x["нарушены_WIP"]: reasons.append(f"нарушен WIP-лимит: {', '.join(x['нарушены_WIP'])}")
    if (x["красных_запусков_main_%"] or 0) > 50: reasons.append(f"красных запусков main: {x['красных_запусков_main_%']} %")
    color = "КРАСНЫЙ" if x["открытые_инциденты"] else ("ЖЁЛТЫЙ" if reasons else "ЗЕЛЁНЫЙ")
    why = "; ".join(reasons) or "задачи закрываются, инцидентов и нарушений WIP нет"
    return "\n".join([
        f"# Статус на {x['период_до']}: {color}", "", f"Причина цвета: {why}.", "",
        f"- За 7 дней создано: {x['создано_за_7_дней']}, закрыто: {x['закрыто_за_7_дней']}; открыто всего: {x['открыто_всего']}.",
        f"- В работе: {x['в_работе']}; заблокировано: {x['заблокировано']}; вне доски: {na(x['вне_доски'])}.",
        f"- Успешных развёртываний: {x['развёртываний_всего']} из {x['запусков_main']} запусков main.", "",
        "**Нужно решение:** заполняет человек (что, от кого, к какой дате, что будет по умолчанию)."])


def unknown_numbers(text, x):
    allowed = set(re.findall(r"\d+", json.dumps(x, ensure_ascii=False)))
    return sorted(set(re.findall(r"\d+", text)) - allowed)


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--ollama")
    args = parser.parse_args()
    x = facts()
    if args.ollama:
        prompt = (pmlib.ROOT / "docs/pm-assistant/prompt.txt").read_text().replace("{facts}", json.dumps(x, ensure_ascii=False))
        r = requests.post("http://localhost:11434/api/generate", json={"model": args.ollama, "prompt": prompt,
                          "stream": False, "options": {"temperature": 0.2, "seed": 42}}, timeout=300)
        r.raise_for_status()
        text = r.json()["response"].strip()
        bad = unknown_numbers(text, x)
        footer = f"Текст: модель {args.ollama}. Числа вне фактов: {', '.join(bad) or 'не найдены'}."
    else:
        text, footer = template(x), "Текст собран скриптом по шаблону, языковая модель не использовалась."
    report = f"{text}\n\n---\n{footer} Факты проверил: ________\n"
    out = pmlib.ROOT / "docs/pm-assistant/latest-status.md"
    out.write_text(report)
    glossary.apply_file("docs/pm-assistant/latest-status.md")
    print(report)


if __name__ == "__main__":
    main()
