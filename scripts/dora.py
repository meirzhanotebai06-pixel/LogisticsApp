"""ЛЗ 10: четыре метрики DORA по данным этого репозитория (без симуляций).
Сначала обновите снимок: python3 scripts/collect_github.py
Определения: docs/process/dora-definitions.md
"""
import json
import pmlib

if __name__ == "__main__":
    print(json.dumps(pmlib.dora(), ensure_ascii=False, indent=2))
