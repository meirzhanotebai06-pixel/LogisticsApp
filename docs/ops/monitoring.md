# Мониторинг стенда (ЛЗ 11)

Вместо Uptime Kuma (допускается методичкой): `scripts/healthcheck.py` по расписанию в `.github/workflows/uptime.yml`.

- Проверяет `GET /auth/v1/health` staging-проекта: статус и время ответа (порог 3 с).
- Нужны secrets `STAGING_SUPABASE_URL`, `STAGING_SUPABASE_ANON_KEY`; без них запуск пропускается с сообщением.
- Красный запуск = сигнал; дальше по [runbook](runbook.md) и записи в [incidents.json](incidents.json).
- Ограничение: расписание GitHub может запаздывать, поэтому это не доказательство доступности для SLA.
