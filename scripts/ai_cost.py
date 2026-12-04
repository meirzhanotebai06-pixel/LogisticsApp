"""ЛЗ 12: стоимость эксплуатации ИИ-функции и точка окупаемости собственного сервера.
Токены считает tiktoken (открытый токенизатор): для моделей Claude это оценка, у них свой токенизатор.
  pip install tiktoken && python3 scripts/ai_cost.py     -> docs/ai/cost.json, docs/ai/cost.md
Тарифы: docs/finance/tariffs.json (источник и дата у каждой цены).
"""
import json, re
import tiktoken
import glossary
import pmlib

ROOT = pmlib.ROOT
tariffs = pmlib.load("docs/finance/tariffs.json")
price = {i["id"]: i for i in tariffs["items"]}
fx = tariffs["assumptions"]
source = (ROOT / "scripts/eval_ai.py").read_text()
prompt = re.search(r'PROMPT_FEWSHOT = """(.*?)"""', source, re.S).group(1)
texts = [json.loads(line)["text"] for name in ("dataset", "holdout") for line in (ROOT / f"evals/{name}.jsonl").read_text().splitlines()]
answer = '{"category": 1, "confidence": 0.90}'

result = {"accessed": tariffs["accessed"], "examples": len(texts), "tokenizers": {}}
for name in ("o200k_base", "cl100k_base"):
    enc = tiktoken.get_encoding(name)
    tokens = [len(enc.encode(prompt.replace("{text}", t))) for t in texts]
    result["tokenizers"][name] = {"input_mean": round(sum(tokens) / len(tokens), 1), "input_max": max(tokens), "output": len(enc.encode(answer))}
worst = max(result["tokenizers"].values(), key=lambda t: t["input_mean"])  # консервативная оценка
m = pmlib.load("docs/finance/model.json")
base = m["orders_per_week"] * m["weeks_per_year"] / 12
usd = lambda model, t_in, t_out: (t_in * price[f"{model}-in"]["price"] + t_out * price[f"{model}-out"]["price"]) / 1e6
rows = []
for model in ("claude-haiku-5-5", "claude-sonnet-5-5"):
    per_request = usd(model, worst["input_mean"], worst["output"])
    for label, volume in (("план", base), ("рост ×10", base * 10)):
        monthly = per_request * volume
        rows.append({"model": model, "scenario": label, "requests_month": round(volume), "usd_per_request": round(per_request, 6),
                     "usd_month": round(monthly, 4), "kzt_month": round(monthly * fx["usd_to_kzt"], 1)})
gpu = price["hetzner-gex45"]
gpu_usd = (gpu["price"] + gpu["setup_fee"] / 36) * fx["eur_to_usd"]
result.update({"rows": rows, "self_hosted": {"usd_month": round(gpu_usd, 2), "kzt_month": round(gpu_usd * fx["usd_to_kzt"]), "amortized_setup_months": 36,
    "breakeven_requests_month": {m_: round(gpu_usd / usd(m_, worst["input_mean"], worst["output"])) for m_ in ("claude-haiku-5-5", "claude-sonnet-5-5")}}})
(ROOT / "docs/ai/cost.json").write_text(json.dumps(result, ensure_ascii=False, indent=2) + "\n")

fmt = lambda v: f"{v:,.2f}".replace(",", " ").replace(".", ",")
int_ = lambda v: f"{v:,}".replace(",", " ")
lines = ["# Стоимость ИИ-функции (ЛЗ 12)", "", f"Тарифы сняты {tariffs['accessed']} с официальных страниц, ссылки в [tariffs.json](../finance/tariffs.json). "
         "Расчёт: `python3 scripts/ai_cost.py`. Сейчас функция работает на устройстве по правилам и **ничего не стоит**; ниже — стоимость, если заменить правила моделью по API.", "",
         "## Токены (замер по реальному запросу)", "", f"Запрос = few-shot подсказка + название груза, {result['examples']} примеров из `evals/`. Токенизатор открытый (tiktoken), для Claude это оценка.", "",
         "| Токенизатор | Вход, среднее | Вход, максимум | Выход |", "|---|---|---|---|"]
lines += [f"| {k} | {v['input_mean']} | {v['input_max']} | {v['output']} |" for k, v in result["tokenizers"].items()]
lines += ["", "Для расчёта взято большее среднее (консервативно).", "", f"## Стоимость по тарифу (курс {fx['usd_to_kzt']} ₸ за $1 — допущение)", "",
          "| Модель | Сценарий | Запросов в месяц | $ за запрос | $ в месяц | ₸ в месяц |", "|---|---|---|---|---|---|"]
lines += [f"| {r['model']} | {r['scenario']} | {r['requests_month']} | {r['usd_per_request']:.6f} | {fmt(r['usd_month'])} | {fmt(r['kzt_month'])} |" for r in rows]
sh = result["self_hosted"]
lines += ["", "## Свой сервер и точка перелома", "",
          f"GPU-сервер Hetzner GEX45: €{gpu['price']:g} в месяц без НДС плюс €{gpu['setup_fee']:g} за подключение (на 36 месяцев); "
          f"курс EUR/USD {fx['eur_to_usd']} — допущение. Итого ≈ ${fmt(sh['usd_month'])} (≈ {int_(sh['kzt_month'])} ₸) в месяц.", "",
          "Своя модель становится дешевле API при числе запросов в месяц:", ""]
lines += [f"- {k}: больше {int_(v)}" for k, v in sh["breakeven_requests_month"].items()]
lines += ["", f"Плановый объём — около {round(base)} запросов в месяц, при росте ×10 — около {round(base * 10)}. Точка перелома недостижима, поэтому вывод «свой сервер дешевле» неверен. "
          "Ограничения: качество измерено только локально на qwen2.5:3b ([results-llm.json](../../evals/results-llm.json)), не на сервере; тариф меняется, его надо перепроверять перед решением.", ""]
(ROOT / "docs/ai/cost.md").write_text("\n".join(lines))
glossary.apply_file("docs/ai/cost.md")
print("\n".join(lines))
