#!/bin/bash
# ЛЗ 10: покрытие строк доменных моделей тестами, порог 60 %. Запуск из корня репозитория (нужен Xcode).
set -euo pipefail
THRESHOLD="${COVERAGE_THRESHOLD:-60}"
OUT="$(mktemp -d)"
trap 'rm -rf "$OUT"' EXIT
status=0
for name in FreightCore ServiceLevel CargoClassifier; do
  source_file="LogisticsApp/Models/$name.swift"
  swiftc -profile-generate -profile-coverage-mapping "$source_file" "Tests/$name/main.swift" -o "$OUT/$name"
  LLVM_PROFILE_FILE="$OUT/$name.profraw" "$OUT/$name" >/dev/null
  xcrun llvm-profdata merge -sparse "$OUT/$name.profraw" -o "$OUT/$name.profdata"
  percent=$(xcrun llvm-cov export "$OUT/$name" -instr-profile="$OUT/$name.profdata" -summary-only "$source_file" |
    python3 -c 'import json,sys; print(round(json.load(sys.stdin)["data"][0]["totals"]["lines"]["percent"], 1))')
  echo "$name: $percent % строк (порог $THRESHOLD %)"
  python3 -c "import sys; sys.exit(0 if $percent >= $THRESHOLD else 1)" || status=1
done
exit $status
