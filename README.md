# LogisticsApp

**Қазақша нұсқасы: [README.kk.md](README.kk.md)**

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

Проект LogisticsApp — сквозной проект практических работ (4 курс, АЖ-47). Для каждой работы ниже: отчёт на двух языках, что сделано и где это смотреть **в репозитории**. Цифры в документах считаются скриптами из данных GitHub и JSON-файлов в `docs/`; где измерений нет, написано «нет данных», а денежные значения помечены как допущения. Задание: [папка курса на Google Drive](https://drive.google.com/drive/folders/1cuQsFQlMgG4GJvJdVt5ENHnylFGv98vM).

| ЛЗ | Отчёт (RU · KZ) | Что сделано | Смотреть |
|---|---|---|---|
| 2 | [RU](docs/labs/lz02/RU.md) · [KZ](docs/labs/lz02/KZ.md) | Выбор модели поставки (гибридная, два отвергнутых варианта); сравнение трёх кейсов; доска GitHub Projects (все задачи репозитория), шаблоны задач и PR, ветки и коммиты; GitHub Wiki опубликована | [ADR](docs/adr/README.md), [сравнение кейсов](docs/LZ2-case-comparison.md), [workflow](docs/WORKFLOW.md), [Wiki на GitHub](https://github.com/meirzhanotebai06-pixel/LogisticsApp/wiki), [шаблоны](.github/ISSUE_TEMPLATE) |
| 3 | [RU](docs/labs/lz03/RU.md) · [KZ](docs/labs/lz03/KZ.md) | Бизнес-кейс (4 варианта, ROI 20,2 %, NPV, чувствительность, безубыточность), устав, финмодель с формулами, официальные тарифы с датой; **Учебная интерпретация**: сценарии окупаемости, план замера, вопросы спонсора | [бизнес-кейс](docs/initiation/business-case.md), [устав](docs/initiation/charter.md), [finmodel.ods](docs/finance/finmodel.ods), [тарифы](docs/finance/tariffs.md), [шаблон замера](docs/finance/measurement-template.md), [план замера](docs/finance/measurement-plan.md), [окупаемость](docs/finance/payback-scenarios.md), [вопросы спонсора](docs/plan/sponsor-questions.md) |
| 4 | [RU](docs/labs/lz04/RU.md) · [KZ](docs/labs/lz04/KZ.md) | Story map, 18 историй с критериями Дано–Когда–Тогда (#15–#32), срез MVP и следующий релиз, 14 НФТ с числами, стейкхолдеры, план коммуникаций, **Учебная интерпретация**: интервью заказчика и перевозчика | [story map](docs/requirements/story-map.png), [НФТ](docs/requirements/nfr.json), [стейкхолдеры](docs/requirements/stakeholders.md), [коммуникации](docs/requirements/communication-plan.md), [интервью заказчика](docs/requirements/interview-customer.md), [интервью перевозчика](docs/requirements/interview-carrier.md), [issues с меткой lab:4](https://github.com/meirzhanotebai06-pixel/LogisticsApp/issues?q=label%3Alab%3A4) |
| 5 | [RU](docs/labs/lz05/RU.md) · [KZ](docs/labs/lz05/KZ.md) | WBS, словарь, RACI, capacity 204 ч, релизы R1–R3, зависимости (диаграмма исправлена), критический путь, топология | [WBS и RACI](docs/plan/wbs.md), [зависимости](docs/plan/dependencies.md), [топология](docs/plan/team-topology.md), [critical_path.py](scripts/critical_path.py), [проверка плана](docs/plan/plan-review.md) |
| 6 | [RU](docs/labs/lz06/RU.md) · [KZ](docs/labs/lz06/KZ.md) | Монте-Карло, 10 000 прогонов, слайд оценки, **Учебная интерпретация**: покер планирования; Прогноз пересчитан на **реальном** throughput открытого репозитория | [расчёт](scripts/pmlib.py), [notebook](notebooks/monte_carlo.ipynb), [слайд](docs/portfolio/estimate-slide.pptx), [покер](docs/plan/estimation-poker.md) |
| 7 | [RU](docs/labs/lz07/RU.md) · [KZ](docs/labs/lz07/KZ.md) | 20 рисков с EMV, STRIDE, соответствие, инвентаризация персональных данных по коду, секреты и уязвимости проверяются в CI, **Учебная интерпретация**: pre-mortem и меры; Реальные прогоны gitleaks и Trivy, файл Threat Dragon, 3 меры задачами #54–#56 | [RAID](docs/security/raid.md), [STRIDE](docs/security/threat-model.json), [соответствие](docs/security/compliance.md), [quality.yml](.github/workflows/quality.yml), [pre-mortem](docs/security/pre-mortem.md) |
| 8 | [RU](docs/labs/lz08/RU.md) · [KZ](docs/labs/lz08/KZ.md) | SoW, SLO/SLA и error budget, бюджет 12 месяцев, юнит-экономика, 3 варианта размещения | [SoW](docs/initiation/sow.md), [SLO](docs/ops/slo.json), [пакет недель 1–8](docs/portfolio/checkpoint-1.md), [ServiceLevel.swift](LogisticsApp/Models/ServiceLevel.swift) |
| 9 | [RU](docs/labs/lz09/RU.md) · [KZ](docs/labs/lz09/KZ.md) | Колонки, WIP-лимиты, DoR/DoD, классы обслуживания, сбор метрик потока, ретроспектива, **Учебная интерпретация**: план спринта 1 и ретроспектива; Два спринта с CFD и cycle time на синтетических данных | [Kanban](docs/process/kanban.json), [процесс](docs/wiki/Process.md), [ретроспектива](docs/process/retrospective.md), [collect_github.py](scripts/collect_github.py), [план спринта](docs/process/sprint-1-plan.md) |
| 10 | [RU](docs/labs/lz10/RU.md) · [KZ](docs/labs/lz10/KZ.md) | CI на каждый PR, DORA, релизный план и откат, feature flags, CHANGELOG, версия 2.1.0, тег `v2.1.0` и черновик релиза, пробные PR с красной сборкой (закрыты); Доказательство блокировки красного PR (#61) | [workflows](.github/workflows), [DORA](docs/process/dora-definitions.md), [релизный план](docs/ops/release-plan.md), [CHANGELOG](CHANGELOG.md), [дашборд](docs/portfolio/dashboard.md), [релиз v2.1.0](https://github.com/meirzhanotebai06-pixel/LogisticsApp/releases) |
| 11 | [RU](docs/labs/lz11/RU.md) · [KZ](docs/labs/lz11/KZ.md) | Стратегия тестов, postmortem реального инцидента I-01, runbook (обновлён по мониторингу), 10 сценариев UAT; **Учебная интерпретация**: сверка UAT с кодом и проверка runbook, нагрузочный сценарий, проверка доступности; Задачи по postmortem и 2 дефекта в трекере, UAT-прогон на синтетических данных, Uptime Kuma | [стратегия](docs/qa/test-strategy.md), [postmortem](docs/qa/postmortem-I-01.md), [UAT](docs/qa/uat.json), [runbook](docs/ops/runbook.md), [UAT по коду](docs/qa/uat-code-check.md), [проверка runbook](docs/ops/runbook-review.md), [Tests](Tests) |
| 12 | [RU](docs/labs/lz12/RU.md) · [KZ](docs/labs/lz12/KZ.md) | Карточка ИИ-функции, baseline без ИИ (в приложении), 30 + 12 примеров, замер, ADR, стоимость по тарифам, **Учебная интерпретация**: разметка 42 примеров; Реальный замер локальной модели qwen2.5:3b | [карточка](docs/ai/feature-card.md), [ADR-0003](docs/adr/0003-ai-kategoriya-gruza.md), [evals](evals), [cost.md](docs/ai/cost.md), [ai-labels](evals/labeling/ai-labels.csv), [CargoClassifier.swift](LogisticsApp/Models/CargoClassifier.swift) |
| 13 | [RU](docs/labs/lz13/RU.md) · [KZ](docs/labs/lz13/KZ.md) | Скрипт статуса (числа считает скрипт), расписание, инструкция и список запрещённых данных; Реальные ответы модели и журнал неточностей | [ассистент](docs/pm-assistant/README.md), [weekly_status.py](scripts/weekly_status.py), [workflow](.github/workflows/weekly-metrics.yml) |
| 14 | [RU](docs/labs/lz14/RU.md) · [KZ](docs/labs/lz14/KZ.md) | WSJF (10 инициатив), дашборд, статус-отчёт, три варианта эскалации, план внедрения; Дашборд и разговор со спонсором (синтетический) | [WSJF](docs/plan/portfolio_wsjf.json), [дашборд](docs/portfolio/dashboard.md), [статус](docs/portfolio/status-report.md), [эскалация](docs/plan/escalation-options.md), [внедрение](docs/plan/change-management.md) |
| 15 | — | не проходили | — |

**Отчёты по лабораторным 2–14** на русском и казахском с графиками, диаграммами и Word-версиями: [docs/labs](docs/labs/README.md). В конце каждого отчёта — таблица по пунктам задания: что сделано по-настоящему, что на **синтетических данных** (разрешены преподавателем, так как реальных клиентов нет), что частично. Синтетические данные не входят в метрики репозитория. Защита `main` включена (PR и обязательные проверки), релиз v2.1.0 опубликован.

Word-отчёты с пересчётами (казахский): [docs/practical-works/2026-12-recalculated](docs/practical-works/2026-12-recalculated). Прежние отчёты: [docs/practical-works](docs/practical-works); часть их цифр (DORA, спринты, число тестов) учебные и репозиторием не подтверждаются.

Материалы с пометкой «Учебная интерпретация» подготовила ИИ-модель Bilbo, реальные участники не привлекались, и в метриках они не используются: [docs/simulations](docs/simulations/README.md).

**Релизы:** срез MVP (#15–#26) и «следующий релиз» (#27–#32) в story map, план R1–R3 в [WBS](docs/plan/wbs.md), версия приложения 2.1.0 в [CHANGELOG](CHANGELOG.md). Тег `v2.1.0` и [релиз](https://github.com/meirzhanotebai06-pixel/LogisticsApp/releases/tag/v2.1.0) опубликованы.

### Запуск артефактов лабораторных

```bash
pip install -r scripts/requirements.txt
python3 scripts/collect_github.py        # снимок issues, доски, CI (нужен gh)
python3 scripts/pm.py all                # расчёты, графики, docs/portfolio/dashboard.md
python3 scripts/build_artifacts.py       # финмодель .ods, story map, WBS, RAID, слайд оценки
scripts/coverage.sh                      # покрытие доменных моделей
python3 scripts/pm_check.py              # проверка артефактов
python3 scripts/weekly_status.py         # статус (модель — по желанию: --ollama qwen2.5:3b)
python3 scripts/build_reports.py         # прежние Word-отчёты
python3 scripts/labs/run_llm.py evals    # ЛЗ 12: реальный прогон локальной модели (нужен Ollama)
python3 scripts/labs/build.py            # отчёты ЛЗ 2–14: Markdown RU/KZ, графики, Word
streamlit run scripts/dashboard.py
python3 scripts/critical_path.py --plot
k6 run -e SUPABASE_URL=... -e SUPABASE_ANON_KEY=... -e TEST_JWT=... Tests/load/order_flow.js   # только staging
```

### Важно знать

- Метрики считаются только по данным репозитория; если данных нет, выводится «нет данных».
- Отчёты в `docs/practical-works/*.docx` — прежние; часть их цифр (DORA, спринты, число тестов) учебные и репозиторием не подтверждаются.
- `*.yml.example` — примеры из отчётов; рабочие workflows лежат в `.github/workflows`.
- Контактные данные из runbook (телефоны, Telegram) в репозиторий не включены.
