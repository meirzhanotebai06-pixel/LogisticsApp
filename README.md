# LogisticsApp

iOS-приложение (SwiftUI) для грузоперевозок: связывает клиента, водителя и администратора (заявки на перевозку, тарифы, документы, карта). Backend — Supabase.

- Настройка Supabase: [SUPABASE_SETUP.md](SUPABASE_SETUP.md)
- Реализация грузового ядра: [docs/FREIGHT_IMPLEMENTATION.md](docs/FREIGHT_IMPLEMENTATION.md)
- Code review: [CODE_REVIEW.md](CODE_REVIEW.md)
- Скриншоты: [Screenshots/](Screenshots)

## Практические работы по дисциплине «Управление ИТ-проектами»

Проект LogisticsApp — сквозной проект практических работ (4 курс, АЖ-47). Отчёты написаны на казахском языке. Ссылки ведут на отчёт (docx) и на связанные артефакты в репозитории.
Папка с лабораторными на Google Drive: https://drive.google.com/drive/folders/1cuQsFQlMgG4GJvJdVt5ENHnylFGv98vM

| № | Тема | Отчёт | Артефакты в репозитории |
|---|------|-------|-------------------------|
| 1 | — | не найден в папке с лабораторными | — |
| 2 | Выбор модели поставки, подготовка рабочего пространства GitHub | [lab-02](docs/practical-works/lab-02-delivery-model-and-workspace.docx) | [.github/workflows/ios-build.yml](.github/workflows/ios-build.yml) |
| 3 | Бизнес-кейс (3 года, ROI) и устав проекта | [бизнес-кейс](docs/practical-works/lab-03-business-case.docx), [устав](docs/practical-works/lab-03-project-charter.docx) | — |
| 4 | Story map и нефункциональные требования | [lab-04](docs/practical-works/lab-04-story-map-and-nfr.docx) | — |
| 5 | Карта зависимостей (по ссылке из ЛЗ 14) | не найден в папке с лабораторными | — |
| 6 | Вероятностный прогноз сроков методом Монте-Карло (проект «Заявка») + рефлексия | [lab-06](docs/practical-works/lab-06-monte-carlo-forecast.docx), [рефлексия](docs/practical-works/lab-06-reflection-sro.docx) | — |
| 7 | Риски, модель безопасности, соответствие требованиям | [lab-07](docs/practical-works/lab-07-risks-security-compliance.docx) | — |
| 8 | SoW, SLA/SLO, FinOps и бюджет | [lab-08](docs/practical-works/lab-08-sow-sla-finops-budget.docx) | [docs/ops/runbook.md](docs/ops/runbook.md) |
| 9 | Симуляция двух спринтов: Kanban, WIP, CFD, ретроспектива | [lab-09](docs/practical-works/lab-09-kanban-two-sprints.docx) | — |
| 10 | CI/CD и дашборд DORA | [lab-10](docs/practical-works/lab-10-cicd-dora.docx) | [scripts/dora.py](scripts/dora.py), [ci.yml (пример)](docs/practical-works/artifacts/lab-10-ci.yml.example), [ios-build.yml](.github/workflows/ios-build.yml) |
| 11 | Тест-план, UAT, blameless-постмортем, runbook | [lab-11](docs/practical-works/lab-11-testing-uat-postmortem-runbook.docx) | [Tests/load/order_flow.js](Tests/load/order_flow.js) (k6), [docs/ops/runbook.md](docs/ops/runbook.md) |
| 12 | AI-функция: evals, стоимость эксплуатации, риски, ADR | [lab-12](docs/practical-works/lab-12-ai-evals-finops-adr.docx) | [scripts/eval_ai.py](scripts/eval_ai.py), [evals/dataset.jsonl](evals/dataset.jsonl) (30 заявок) |
| 13 | Личный AI-ассистент PM: автоматизация статус-отчёта | [lab-13](docs/practical-works/lab-13-pm-ai-assistant.docx) | [scripts/weekly_status.py](scripts/weekly_status.py), [workflow (пример)](docs/practical-works/artifacts/lab-13-weekly-status.yml.example) |
| 14 | Приоритизация WSJF, дашборд, статус-отчёт, управление изменениями | [lab-14](docs/practical-works/lab-14-wsjf-dashboard-status-report.docx) | [scripts/dashboard.py](scripts/dashboard.py) (Streamlit, 6 панелей) |
| доп. | СРО: эволюция треугольника талантов PMI | [extra](docs/practical-works/extra-pmi-talent-triangle.docx) | — |

### Запуск артефактов

```bash
pip install -r scripts/requirements.txt
python scripts/dora.py                 # метрики DORA (GH_TOKEN, GH_REPO, GH_WORKFLOW — по желанию)
streamlit run scripts/dashboard.py     # дашборд
python scripts/eval_ai.py              # нужен локальный Ollama (qwen2.5:3b)
python scripts/weekly_status.py        # нужны GH_TOKEN и Ollama (qwen2.5:7b)
k6 run Tests/load/order_flow.js        # нагрузочный тест (стенд из отчёта)
```

### Важно знать

- `dora.py` без `GH_TOKEN` использует симуляционные данные из отчёта ЛЗ 10 и прямо предупреждает об этом; `dashboard.py` показывает зафиксированные в отчёте ЛЗ 14 значения (статический снимок).
- Файлы `*.yml.example` — примеры из отчётов (backend на Python, нужен GitHub-секрет и Ollama). Реальный CI проекта — `.github/workflows/ios-build.yml`.
- В `weekly_status.py` вспомогательные функции, которых не было в сокращённом коде из ЛЗ 13, дописаны через GitHub REST API (метки issues `in progress`, `blocked`, `risk`).
- Контактные данные из runbook (телефоны, Telegram) в репозиторий не включены.
