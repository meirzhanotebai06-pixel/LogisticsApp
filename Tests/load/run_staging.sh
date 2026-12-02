#!/bin/bash
# ЛЗ 11: нагрузочный тест на тестовом проекте Supabase (staging). Ключ и пароль вводятся с клавиатуры и никуда не записываются.
set -euo pipefail
cd "$(dirname "$0")/../.."
URL="${SUPABASE_URL:-https://yypjpekjwlgldqmbehmi.supabase.co}"
read -rsp "anon (publishable) key: " KEY; echo
read -rp "email тестового пользователя: " EMAIL
read -rsp "пароль тестового пользователя: " PASS; echo
JWT=$(EMAIL="$EMAIL" PASS="$PASS" python3 -c 'import json,os;print(json.dumps({"email":os.environ["EMAIL"],"password":os.environ["PASS"]}))' \
  | curl -sS -m 30 "$URL/auth/v1/token?grant_type=password" -H "apikey: $KEY" -H "Content-Type: application/json" -d @- \
  | python3 -c 'import json,sys;r=json.load(sys.stdin);t=r.get("access_token");sys.exit("Вход не удался: "+str(r.get("msg") or r.get("error_description") or r)) if not t else print(t)')
mkdir -p docs/qa
SUPABASE_URL="$URL" SUPABASE_ANON_KEY="$KEY" TEST_JWT="$JWT" k6 run Tests/load/order_flow.js 2>&1 | tee docs/qa/k6-staging-result.txt
