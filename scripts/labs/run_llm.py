"""Реальные прогоны локальной модели (Ollama) для ЛЗ 12 и ЛЗ 13. Сырые ответы сохраняются.
  python3 scripts/labs/run_llm.py evals | zeroshot | pm
"""
import json, re, statistics, sys, time, urllib.request
from common import ROOT, SYN, pmlib
from part2 import sprint_metrics

MODEL = "qwen2.5:3b"


def ask(prompt, **extra):
    body = {"model": MODEL, "prompt": prompt, "stream": False, "options": {"temperature": 0, "seed": 42}, **extra}
    req = urllib.request.Request("http://127.0.0.1:11434/api/generate", json.dumps(body).encode(), {"Content-Type": "application/json"})
    t0 = time.time()
    with urllib.request.urlopen(req, timeout=600) as r:
        out = json.load(r)["response"].strip()
    return out, round(time.time() - t0, 2)


def f1(pairs):
    scores = {}
    for c in range(1, 6):
        tp = sum(y == c and p == c for y, p in pairs); fp = sum(y != c and p == c for y, p in pairs); fn = sum(y == c and p != c for y, p in pairs)
        scores[c] = 2 * tp / (2 * tp + fp + fn) if tp else 0.0
    return round(statistics.mean(scores.values()), 3)


def evals(zero_shot=False):
    source = (ROOT / "scripts/eval_ai.py").read_text(encoding="utf-8")
    template = source.split('PROMPT_FEWSHOT = """')[1].split('"""')[0]
    if zero_shot:  # тот же промпт без блока примеров
        head, tail = template.split("Мысалдар:")
        template = head + tail[tail.index("Тек қана санаттың"):]
    target = "evals/results-llm-zeroshot.json" if zero_shot else "evals/results-llm.json"
    result = {"model": MODEL, "run_at": time.strftime("%Y-%m-%d"), "options": {"temperature": 0, "seed": 42}, "prompt": template, "sets": []}
    for name in ("evals/dataset.jsonl", "evals/holdout.jsonl"):
        rows = [json.loads(x) for x in (ROOT / name).read_text(encoding="utf-8").splitlines() if x.strip()]
        out = []
        for row in rows:
            raw, sec = ask(template.replace("{text}", row["text"]), format="json")
            try:
                pred = int(json.loads(raw)["category"])
            except (ValueError, KeyError, TypeError):
                pred = 0
            out.append({"id": row["id"], "label": row["label"], "pred": pred, "seconds": sec, "raw": raw})
        pairs = [(o["label"], o["pred"]) for o in out]
        result["sets"].append({"name": name, "examples": len(out), "correct": sum(y == p for y, p in pairs),
                               "accuracy": round(sum(y == p for y, p in pairs) / len(out), 3), "macro_f1": f1(pairs),
                               "latency_median_s": round(statistics.median(o["seconds"] for o in out), 2), "answers": out})
        print(name, result["sets"][-1]["accuracy"], result["sets"][-1]["macro_f1"], result["sets"][-1]["latency_median_s"], flush=True)
    (ROOT / target).write_text(json.dumps(result, ensure_ascii=False, indent=1), encoding="utf-8")


def pm():
    import weekly_status
    cases = []
    for s in SYN["sprints"]:
        m = sprint_metrics(s)
        cases.append((f"sprint{s['id']} (синтетический)", {"период": f"{s['start']} — {s['end']}", "цель": s["goal_ru"], "взято_задач": m["started"], "завершено_задач": m["throughput"],
                      "cycle_time_средний_дней": m["mean"], "cycle_time_p85_дней": m["p85"], "не_завершено": m["started"] - m["throughput"]}))
    cases.append(("текущее состояние репозитория (реальные данные)", weekly_status.facts()))
    template = (ROOT / "docs/pm-assistant/prompt.txt").read_text(encoding="utf-8")
    out = []
    for name, facts in cases:
        text, sec = ask(template.replace("{facts}", json.dumps(facts, ensure_ascii=False)))
        out.append({"case": name, "facts": facts, "answer": text, "seconds": sec, "numbers_not_in_facts": weekly_status.unknown_numbers(text, facts)})
        print("==", name, sec, "s\n", text, "\n bad:", out[-1]["numbers_not_in_facts"], flush=True)
    (ROOT / "docs/labs/data/pm-llm-runs.json").write_text(json.dumps({"model": MODEL, "run_at": time.strftime("%Y-%m-%d"), "runs": out}, ensure_ascii=False, indent=1), encoding="utf-8")


if __name__ == "__main__":
    {"evals": evals, "zeroshot": lambda: evals(zero_shot=True), "pm": pm}[sys.argv[1]]()
