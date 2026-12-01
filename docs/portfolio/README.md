# Портфолио проекта (ЛЗ 15)

**РК 2:** [дашборд](dashboard.html) · [статус](rk2-status.md) · [текст защиты](rk2-defense.md) · [Word](RK2.docx)

**За 5 минут:** [дашборд](dashboard.md) → [postmortem I-01](../qa/postmortem-I-01.md) → [ADR](../adr/README.md) → [отчёты с пересчётами](../practical-works/2026-12-recalculated).

| ЛЗ | Артефакт в репозитории | Расчёт / проверка | Что ещё требует людей |
|---|---|---|---|
| 1 | — | — | 10 вакансий, карта компетенций, разбор кейса, карточка проекта |
| 2 | [ADR](../adr/README.md), [wiki](../wiki/Home.md), `.github/ISSUE_TEMPLATE` | `pm_check.py` | задачи на доску, публикация GitHub Wiki |
| 3 | [устав](../initiation/charter.md), [бизнес-кейс](../initiation/business-case.md), [finmodel.ods](../finance/finmodel.ods) | `pm.py finance` | замеры вместо допущений, подписи |
| 4 | [стейкхолдеры](../requirements/stakeholders.md), [коммуникации](../requirements/communication-plan.md), [story map](../requirements/story-map.png), [НФТ](../requirements/nfr.json) | `pm.py nfr` | [два интервью](../requirements/interviews.md) |
| 5 | [WBS и RACI](../plan/wbs.md), [зависимости](../plan/dependencies.md), [топология](../plan/team-topology.md) | `pm.py plan`, `critical_path.py` | подтвердить роли, часы, даты |
| 6 | [notebook](../../notebooks/monte_carlo.ipynb), [слайд](estimate-slide.pptx) | `pm.py monte_carlo` | свой throughput, [покер](../plan/estimation-poker.md) |
| 7 | [RAID](../security/raid.md), [STRIDE](../security/threat-model.json), [соответствие](../security/compliance.md) | `pm.py risks`, `quality.yml` | [pre-mortem](../security/pre-mortem.md), юрист, задачи в трекере |
| 8 | [SoW](../initiation/sow.md), [SLO](../ops/slo.json), [пакет недель 1–8](checkpoint-1.md) | `pm.py slo`, `pm.py finance` | тарифы с датой, подписи |
| 9 | [Kanban](../process/kanban.json), [процесс](../wiki/Process.md) | `collect_github.py`, `pm.py flow` | два спринта, ретроспектива |
| 10 | `.github/workflows`, [релизный план](../ops/release-plan.md), [DORA](../process/dora-definitions.md) | `dora.py`, `coverage.sh` | пробный PR с красной сборкой, первый тег |
| 11 | [стратегия](../qa/test-strategy.md), [UAT](../qa/uat.json), [postmortem](../qa/postmortem-I-01.md), [мониторинг](../ops/monitoring.md) | тесты в CI, `healthcheck.py` | UAT, k6, проверка runbook; UI и API тестов нет |
| 12 | [карточка](../ai/feature-card.md), [ADR-0003](../adr/0003-ai-kategoriya-gruza.md), `evals/` | `Tests/CargoClassifier` | разметка людьми, прогоны LLM, расчёт стоимости токенов |
| 13 | [ассистент](../pm-assistant/README.md) | `weekly_status.py` | два отчёта по спринтам, журнал проверки, замеры времени |
| 14 | [WSJF](../plan/portfolio_wsjf.json), [эскалация](../plan/escalation-options.md), [внедрение](../plan/change-management.md), [дашборд](dashboard.md) | `pm.py wsjf`, `dashboard.py` | разговор со спонсором |
| 15 | [презентация](defense.pptx), [прогноз и факт](forecast-vs-fact.md), [уроки](lessons-learned.md) | `build_artifacts.py` | репетиция, видео демо, резюме |
