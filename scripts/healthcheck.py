"""ЛЗ 11: проверка доступности staging (docs/ops/monitoring.md)."""
import os, sys, time
import requests

url, key = os.getenv("STAGING_SUPABASE_URL"), os.getenv("STAGING_SUPABASE_ANON_KEY")
if not url or not key:
    print("::notice::STAGING_SUPABASE_URL / STAGING_SUPABASE_ANON_KEY не заданы — проверка пропущена")
    sys.exit(0)
started = time.monotonic()
try:
    status = requests.get(f"{url.rstrip('/')}/auth/v1/health", headers={"apikey": key}, timeout=10).status_code
except requests.RequestException as error:
    print(f"DOWN: {type(error).__name__}")
    sys.exit(1)
seconds = time.monotonic() - started
print(f"status={status} time={seconds:.2f}s")
sys.exit(0 if status == 200 and seconds <= 3 else 1)
