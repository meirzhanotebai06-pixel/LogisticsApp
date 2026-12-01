# LogisticsApp

iOS-приложение (SwiftUI) для заказа и выполнения коммерческих грузоперевозок: клиент публикует заявку, перевозчики дают закрытые предложения, клиент выбирает, рейс проходит по этапам с подтверждениями; администратор проверяет документы и машины. Backend — **Supabase** (PostgreSQL + RLS + RPC, Auth, Storage), карты — MapKit, 2GIS — внешняя ссылка. Раньше проект работал на Firebase; миграция описана в [SUPABASE_SETUP.md](SUPABASE_SETUP.md).

- Грузовой модуль, серверные гарантии и ограничения: [docs/FREIGHT_IMPLEMENTATION.md](docs/FREIGHT_IMPLEMENTATION.md)
- Архивный code review (до Supabase): [CODE_REVIEW.md](CODE_REVIEW.md) · Скриншоты: [Screenshots/](Screenshots)
- Runbook эксплуатации: [docs/ops/runbook.md](docs/ops/runbook.md)

## Локальный запуск

1. Открыть `LogisticsApp.xcodeproj` в Xcode, дождаться загрузки Swift Package Manager.
2. Скопировать `LogisticsApp/Secrets.example.plist` в `LogisticsApp/Secrets.plist` и указать `SUPABASE_URL` и `SUPABASE_ANON_KEY` (файл в `.gitignore`).
3. Подготовить базу по [SUPABASE_SETUP.md](SUPABASE_SETUP.md): `supabase/schema.sql`, затем миграции из `supabase/migrations` (сначала на staging).
4. Проверки: `swiftc LogisticsApp/Models/FreightCore.swift Tests/FreightCore/main.swift -o /tmp/fc && /tmp/fc`; `npm ci --prefix Tests/Database && node Tests/Database/freight.test.mjs`. То же выполняет CI: [.github/workflows/ios-build.yml](.github/workflows/ios-build.yml).

## Практические работы по дисциплине «Управление ИТ-проектами»

Проект LogisticsApp — сквозной проект практических работ (4 курс, АЖ-47). Отчёты написаны на казахском языке; 1 декабря 2026 года все отчёты приведены в соответствие с текущей версией проекта (Supabase вместо Firebase, реальный CI) — в конце каждого изменённого отчёта есть «Жаңарту ескертпесі». Папка с работами на Google Drive: https://drive.google.com/drive/folders/1cuQsFQlMgG4GJvJdVt5ENHnylFGv98vM

| № | Тема | Отчёт | Артефакты в репозитории |
|---|------|-------|-------------------------|
| 1 | — | в папке с лабораторными не найден | — |
| 2 | Выбор модели поставки, рабочее пространство GitHub | [lab-02](docs/practical-works/lab-02-delivery-model-and-workspace.docx) | [ADR-001](docs/adr/ADR-001-delivery-model.md), [сравнение кейсов](docs/LZ2-case-comparison.md), [материалы ЛЗ 2](docs/LZ2-SUBMISSION.md), [доска](docs/PROJECT-BOARD-SETUP.md), [бэклог](docs/INITIAL-BACKLOG.md), [workflow](docs/WORKFLOW.md), [wiki](docs/wiki/Home.md), [шаблоны issues/PR](.github) |
| 3 | Бизнес-кейс (3 года, ROI) и устав проекта | [бизнес-кейс](docs/practical-works/lab-03-business-case.docx), [устав](docs/practical-works/lab-03-project-charter.docx) | — |
| 4 | Story map и нефункциональные требования | [lab-04](docs/practical-works/lab-04-story-map-and-nfr.docx) | — |
| 5 | Карта зависимостей, критический путь | [lab-05](docs/practical-works/lab-05-dependency-map.docx) | [docs/dependency-map](docs/dependency-map) (реестр, задачи, диаграмма), [scripts/critical_path.py](scripts/critical_path.py) |
| 6 | Вероятностный прогноз сроков (Монте-Карло) + рефлексия | [lab-06](docs/practical-works/lab-06-monte-carlo-forecast.docx), [рефлексия](docs/practical-works/lab-06-reflection-sro.docx) | — |
| 7 | Риски, модель безопасности, соответствие | [lab-07](docs/practical-works/lab-07-risks-security-compliance.docx) | [SUPABASE_SETUP.md](SUPABASE_SETUP.md), [CODE_REVIEW.md](CODE_REVIEW.md) |
| 8 | SoW, SLA/SLO, FinOps и бюджет | [lab-08](docs/practical-works/lab-08-sow-sla-finops-budget.docx) | [docs/ops/runbook.md](docs/ops/runbook.md) |
| 9 | Симуляция двух спринтов: Kanban, WIP, CFD, ретроспектива | [lab-09](docs/practical-works/lab-09-kanban-two-sprints.docx) | — |
| 10 | CI/CD и дашборд DORA | [lab-10](docs/practical-works/lab-10-cicd-dora.docx) | [ios-build.yml](.github/workflows/ios-build.yml), [scripts/dora.py](scripts/dora.py), [старый ci.yml (архив)](docs/practical-works/artifacts/lab-10-ci.yml.example) |
| 11 | Тест-план, UAT, blameless-постмортем, runbook | [lab-11](docs/practical-works/lab-11-testing-uat-postmortem-runbook.docx) | [Tests/FreightCore](Tests/FreightCore), [Tests/Database](Tests/Database), [Tests/load/order_flow.js](Tests/load/order_flow.js), [runbook](docs/ops/runbook.md) |
| 12 | AI-функция: evals, стоимость, риски, ADR | [lab-12](docs/practical-works/lab-12-ai-evals-finops-adr.docx) | [scripts/eval_ai.py](scripts/eval_ai.py), [evals/dataset.jsonl](evals/dataset.jsonl) |
| 13 | Личный AI-ассистент PM: статус-отчёт | [lab-13](docs/practical-works/lab-13-pm-ai-assistant.docx) | [scripts/weekly_status.py](scripts/weekly_status.py), [workflow (пример)](docs/practical-works/artifacts/lab-13-weekly-status.yml.example) |
| 14 | WSJF, дашборд, статус-отчёт, управление изменениями | [lab-14](docs/practical-works/lab-14-wsjf-dashboard-status-report.docx) | [scripts/dashboard.py](scripts/dashboard.py) (Streamlit, 6 панелей) |
| доп. | СРО: эволюция треугольника талантов PMI | [extra](docs/practical-works/extra-pmi-talent-triangle.docx) | — |

### Компоненты лабораторных внутри проекта (обновление 2026-12-01)

Карта «ЛЗ → артефакт → расчёт → что ещё требует людей»: [docs/portfolio/README.md](docs/portfolio/README.md). Пересчитанные отчёты: [docs/practical-works/2026-12-recalculated](docs/practical-works/2026-12-recalculated).

| Компонент | Где |
|---|---|
| ADR | [docs/adr](docs/adr/README.md) |
| Kanban: колонки, WIP, DoR, классы обслуживания | [kanban.json](docs/process/kanban.json) |
| DORA и метрики потока | [dashboard.md](docs/portfolio/dashboard.md), `scripts/dora.py` |
| Релизы | [CHANGELOG](CHANGELOG.md), [релизный план](docs/ops/release-plan.md), `release.yml` |
| Feature flags, SLO, подсказка категории | `LogisticsApp/Platform`, `LogisticsApp/Models` |
| Quality gates | `.github/workflows`, `scripts/pm_check.py` |

### Запуск артефактов лабораторных

```bash
pip install -r scripts/requirements.txt
python3 scripts/collect_github.py        # снимок issues, доски, CI (нужен gh)
python3 scripts/pm.py all                # расчёты, графики, дашборд
python3 scripts/build_artifacts.py       # финмодель .ods, story map, WBS, RAID, слайды
scripts/coverage.sh                      # покрытие доменных моделей
python3 scripts/pm_check.py              # проверка артефактов
python3 scripts/weekly_status.py         # статус (модель — по желанию: --ollama qwen2.5:3b)
python3 scripts/build_reports.py         # Word-отчёты
streamlit run scripts/dashboard.py
python3 scripts/critical_path.py --plot
k6 run -e SUPABASE_URL=... -e SUPABASE_ANON_KEY=... -e TEST_JWT=... Tests/load/order_flow.js   # только staging
```

### Важно знать

- Метрики считаются только по данным репозитория; если данных нет, выводится «нет данных».
- Отчёты в `docs/practical-works/*.docx` — прежние; часть их цифр (DORA, спринты, число тестов) учебные и репозиторием не подтверждаются.
- `*.yml.example` — примеры из отчётов; рабочие workflows лежат в `.github/workflows`.
- Контактные данные из runbook (телефоны, Telegram) в репозиторий не включены.
