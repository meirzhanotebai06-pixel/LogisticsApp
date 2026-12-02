> Орысша нұсқасы: [monitoring.md](monitoring.md). Аударманы ЖИ жасады, адам тексермеген.

# Стенд мониторингі (ЛЗ 11)

Uptime Kuma жергілікті іске қосылады ([staging мониторы](../qa/uptime-kuma-monitor.jpg), 2026-12-03). Қосымша `.github/workflows/uptime.yml` ішіндегі кесте бойынша `scripts/healthcheck.py` бар.

- staging-жобасының `GET /auth/v1/health` сұрауын тексереді: күйі мен жауап беру уақыты (шек 3 с).
- `STAGING_SUPABASE_URL`, `STAGING_SUPABASE_ANON_KEY` secrets қажет; оларсыз іске қосу хабарламамен өткізіп жіберіледі.
- Қызыл іске қосу = сигнал; одан әрі [runbook](runbook.md) бойынша және [incidents.json](incidents.json) ішіндегі жазбалар.
- Шектеу: GitHub кестесі кешігуі мүмкін, сондықтан бұл SLA үшін қолжетімділіктің дәлелі емес.
