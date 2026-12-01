"""ЛЗ 11: обезличенные тестовые заявки с фиксированным зерном."""
import argparse, json, random

CITIES = ["Алматы", "Астана", "Шымкент", "Қарағанды", "Ақтөбе", "Тараз", "Павлодар"]
CARGO = ["паллет с бытовой техникой", "цемент", "замороженные продукты", "мебель"]

parser = argparse.ArgumentParser()
parser.add_argument("--seed", type=int, default=42)
parser.add_argument("--count", type=int, default=20)
a = parser.parse_args()
rng = random.Random(a.seed)
for n in range(1, a.count + 1):
    origin, destination = rng.sample(CITIES, 2)
    print(json.dumps({"id": f"TEST-{n:04d}", "from": origin, "to": destination, "title": rng.choice(CARGO),
                      "weight_kg": rng.randrange(100, 10000, 50)}, ensure_ascii=False))
