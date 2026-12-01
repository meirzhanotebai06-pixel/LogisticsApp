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

Проект LogisticsApp — сквозной проект практических работ (4 курс, АЖ-47). Для каждой работы ниже: что сделано, где это смотреть **в репозитории**, и что ещё не сделано. Цифры в документах считаются скриптами из данных GitHub и JSON-файлов в `docs/`; где измерений нет, написано «нет данных», а денежные значения помечены как допущения. Задание: [папка курса на Google Drive](https://drive.google.com/drive/folders/1cuQsFQlMgG4GJvJdVt5ENHnylFGv98vM).

| ЛЗ | Что сделано | Смотреть | Не сделано |
|---|---|---|---|
| 1 | — | — | вакансии, карта компетенций, разбор кейса, карточка проекта |
| 2 | Выбор модели поставки (гибридная, два отвергнутых варианта); сравнение трёх кейсов; доска GitHub Projects, шаблоны задач и PR, ветки и коммиты | [ADR](docs/adr/README.md), [сравнение кейсов](docs/LZ2-case-comparison.md), [workflow](docs/WORKFLOW.md), [wiki](docs/wiki/Home.md), [шаблоны](.github/ISSUE_TEMPLATE) | GitHub Wiki не опубликована; Risk у новых задач не заполнен |
| 3 | Бизнес-кейс (4 варианта, ROI 20,2 %, NPV, чувствительность, безубыточность), устав, финмодель с формулами | [бизнес-кейс](docs/initiation/business-case.md), [устав](docs/initiation/charter.md), [finmodel.ods](docs/finance/finmodel.ods) | реальные замеры заказчика, подписи |
| 4 | Story map, 18 историй с критериями Дано–Когда–Тогда (#15–#32), срез MVP и следующий релиз, 14 НФТ с числами, стейкхолдеры, план коммуникаций | [story map](docs/requirements/story-map.png), [НФТ](docs/requirements/nfr.json), [стейкхолдеры](docs/requirements/stakeholders.md), [коммуникации](docs/requirements/communication-plan.md), [issues с меткой lab:4](https://github.com/meirzhanotebai06-pixel/LogisticsApp/issues?q=label%3Alab%3A4) | реальные интервью |
| 5 | WBS, словарь, RACI, capacity 204 ч, релизы R1–R3, зависимости, критический путь, топология | [WBS и RACI](docs/plan/wbs.md), [зависимости](docs/plan/dependencies.md), [топология](docs/plan/team-topology.md), [critical_path.py](scripts/critical_path.py) | подтвердить роли и даты |
| 6 | Монте-Карло, 10 000 прогонов, слайд оценки | [расчёт](scripts/pmlib.py), [notebook](notebooks/monte_carlo.ipynb), [слайд](docs/portfolio/estimate-slide.pptx) | свой throughput (закрытых задач 0), покер планирования |
| 7 | 20 рисков с EMV, STRIDE, соответствие, секреты и уязвимости проверяются в CI | [RAID](docs/security/raid.md), [STRIDE](docs/security/threat-model.json), [соответствие](docs/security/compliance.md), [quality.yml](.github/workflows/quality.yml) | pre-mortem, 3 меры в трекере, юридическая проверка |
| 8 | SoW, SLO/SLA и error budget, бюджет 12 месяцев, юнит-экономика, 3 варианта размещения | [SoW](docs/initiation/sow.md), [SLO](docs/ops/slo.json), [пакет недель 1–8](docs/portfolio/checkpoint-1.md), [ServiceLevel.swift](LogisticsApp/Models/ServiceLevel.swift) | подписи; план Supabase Pro дороже допущения, см. [тарифы](docs/finance/tariffs.md) |
| 9 | Колонки, WIP-лимиты, DoR/DoD, классы обслуживания, сбор метрик потока, ретроспектива | [Kanban](docs/process/kanban.json), [процесс](docs/wiki/Process.md), [ретроспектива](docs/process/retrospective.md), [collect_github.py](scripts/collect_github.py) | два реальных спринта |
| 10 | CI на каждый PR, защита `main` (PR, одно одобрение, 4 проверки), DORA, релизный план и откат, feature flags, CHANGELOG, версия 2.1.0 | [workflows](.github/workflows), [DORA](docs/process/dora-definitions.md), [релизный план](docs/ops/release-plan.md), [CHANGELOG](CHANGELOG.md), [дашборд](docs/portfolio/dashboard.md) | тег `v2.1.0`, пробный PR с красной сборкой |
| 11 | Стратегия тестов, postmortem реального инцидента I-01, runbook, 10 сценариев UAT, нагрузочный сценарий, проверка доступности | [стратегия](docs/qa/test-strategy.md), [postmortem](docs/qa/postmortem-I-01.md), [UAT](docs/qa/uat.json), [runbook](docs/ops/runbook.md), [Tests](Tests) | UAT с другой командой, запуск k6, UI- и API-тесты |
| 12 | Карточка ИИ-функции, baseline без ИИ (в приложении), 30 + 12 примеров, замер, ADR | [карточка](docs/ai/feature-card.md), [ADR-0003](docs/adr/0003-ai-kategoriya-gruza.md), [evals](evals), [CargoClassifier.swift](LogisticsApp/Models/CargoClassifier.swift) | прогоны LLM, разметка людьми. Стоимость и точка перелома: [cost.md](docs/ai/cost.md) |
| 13 | Скрипт статуса (числа считает скрипт), расписание, инструкция и список запрещённых данных | [ассистент](docs/pm-assistant/README.md), [weekly_status.py](scripts/weekly_status.py), [workflow](.github/workflows/weekly-metrics.yml) | отчёты по двум спринтам, журнал проверки, замеры времени |
| 14 | WSJF (10 инициатив), дашборд, статус-отчёт, три варианта эскалации, план внедрения | [WSJF](docs/plan/portfolio_wsjf.json), [дашборд](docs/portfolio/dashboard.md), [статус](docs/portfolio/status-report.md), [эскалация](docs/plan/escalation-options.md), [внедрение](docs/plan/change-management.md) | разговор со спонсором |
| 15 | не проходили | — | — |

Word-отчёты с пересчётами (казахский): [docs/practical-works/2026-12-recalculated](docs/practical-works/2026-12-recalculated). Прежние отчёты: [docs/practical-works](docs/practical-works); часть их цифр (DORA, спринты, число тестов) учебные и репозиторием не подтверждаются.

ИИ-симуляции сценариев (участники — боты, не реальные люди, в метриках и артефактах не учитываются): [docs/simulations](docs/simulations/README.md).

**Релизы:** срез MVP (#15–#26) и «следующий релиз» (#27–#32) в story map, план R1–R3 в [WBS](docs/plan/wbs.md), версия приложения 2.1.0 в [CHANGELOG](CHANGELOG.md). Git-теги и GitHub Releases пока не создавались.

### Запуск артефактов лабораторных

```bash
pip install -r scripts/requirements.txt
python3 scripts/collect_github.py        # снимок issues, доски, CI (нужен gh)
python3 scripts/pm.py all                # расчёты, графики, docs/portfolio/dashboard.md
python3 scripts/build_artifacts.py       # финмодель .ods, story map, WBS, RAID, слайд оценки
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
