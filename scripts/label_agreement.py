"""ЛЗ 12: согласие двух независимых разметчиков (evals/labeling/sheet.csv)."""
import csv, json, sys
from collections import Counter
import pmlib

path = pmlib.ROOT / (sys.argv[1] if len(sys.argv) > 1 else "evals/labeling/sheet.csv")
rows = list(csv.DictReader(path.open(encoding="utf-8")))
done = [r for r in rows if r["label_A"].strip() and r["label_B"].strip()]
if len(done) < len(rows):
    sys.exit(f"Заполнено {len(done)} из {len(rows)} строк: оба разметчика должны разметить все примеры (неуверенные помечаются «?»).")
a = [r["label_A"].strip() for r in rows]; b = [r["label_B"].strip() for r in rows]
n = len(rows)
agree = sum(x == y for x, y in zip(a, b)) / n
ca, cb = Counter(a), Counter(b)
expected = sum(ca[k] * cb[k] for k in set(ca) | set(cb)) / n ** 2
kappa = (agree - expected) / (1 - expected) if expected < 1 else 1.0
print(f"Примеров: {n}; совпадение: {agree:.1%}; каппа Коэна: {kappa:.2f}")
print("Расхождения (решает заказчик или преподаватель):")
for r, x, y in zip(rows, a, b):
    if x != y:
        print(f"  id {r['id']}: A={x} B={y} | {r['text']}")
