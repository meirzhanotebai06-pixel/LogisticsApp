# ЛЗ 9. Два спринта: поток, метрики, ретроспектива

## 1. Рабочий процесс (действует на доске)

| Колонка | WIP | Вход | Выход |
|---|---|---|---|
| Backlog | — | Требование зарегистрировано | Приоритет и размер |
| Ready | 6 | DoR выполнен | Разработчик взял |
| In Progress | 3 | Назначен владелец, открыта ветка | Тесты прошли локально, открыт PR |
| Review | 2 | PR открыт, CI зелёный | Одобрил второй участник |
| Testing | 2 | Слито в main | Сценарий проверки пройден |
| Blocked | 3 | Внешнее препятствие с причиной | Препятствие снято |
| Done | — | DoD выполнен | — |

**DoR:** ценность описана; критерии «Дано–Когда–Тогда» с негативным сценарием; размер S/M; зависимости отмечены. **DoD:** [Definition of Done](../../../docs/wiki/Definition-of-Done.md)

## 2–4. Спринты

> ⚠️ **Синтетические данные (учебные).** Реальных клиентов у проекта нет, преподаватель разрешил синтетические данные. Подготовлены ИИ-моделью Bilbo. Это не настоящие интервью, подписи, приёмка или измерения; в метрики репозитория они не входят.

### Спринт 1 · 2026-11-02 — 2026-11-08

**Цель:** Заказчик публикует заявку и видит её в списке

| Задача | Взята (день) | Review | Testing | Done | Cycle |
|---|---|---|---|---|---|
| [#15](https://github.com/meirzhanotebai06-pixel/LogisticsApp/issues/15) | 1 | 2 | 4 | 5 | 5 |
| [#16](https://github.com/meirzhanotebai06-pixel/LogisticsApp/issues/16) | 1 | 3 | 5 | 6 | 6 |
| [#18](https://github.com/meirzhanotebai06-pixel/LogisticsApp/issues/18) | 1 | 4 | 6 | 7 | 7 |
| [#19](https://github.com/meirzhanotebai06-pixel/LogisticsApp/issues/19) | 2 | 4 | — | — | — |
| [#20](https://github.com/meirzhanotebai06-pixel/LogisticsApp/issues/20) | 2 | 3 | 6 | 7 | 6 |
| [#21](https://github.com/meirzhanotebai06-pixel/LogisticsApp/issues/21) | 3 | 5 | — | — | — |
| [#22](https://github.com/meirzhanotebai06-pixel/LogisticsApp/issues/22) | 3 | — | — | — | — |
| [#17](https://github.com/meirzhanotebai06-pixel/LogisticsApp/issues/17) | 4 | — | — | — | — |

**Обзор:** из 8 взятых завершено 4. **Ретроспектива:** карточки копились в Review и Testing: брали новое, не доводя начатое. **Одно действие:** не брать новую карточку, пока в Review больше 2 (владелец — Нұрсұлтан Т.; метрика — p85 cycle time ≤ 4 дней в спринте 2).

### Спринт 2 · 2026-11-09 — 2026-11-15

**Цель:** Рейс проходит от выбора перевозчика до закрытия

| Задача | Взята (день) | Review | Testing | Done | Cycle |
|---|---|---|---|---|---|
| [#19](https://github.com/meirzhanotebai06-pixel/LogisticsApp/issues/19) | 1 | 1 | 2 | 2 | 2 |
| [#21](https://github.com/meirzhanotebai06-pixel/LogisticsApp/issues/21) | 1 | 1 | 2 | 3 | 3 |
| [#22](https://github.com/meirzhanotebai06-pixel/LogisticsApp/issues/22) | 1 | 3 | 4 | 4 | 4 |
| [#23](https://github.com/meirzhanotebai06-pixel/LogisticsApp/issues/23) | 3 | 4 | 5 | 6 | 4 |
| [#24](https://github.com/meirzhanotebai06-pixel/LogisticsApp/issues/24) | 3 | 4 | 5 | 5 | 3 |
| [#25](https://github.com/meirzhanotebai06-pixel/LogisticsApp/issues/25) | 4 | 5 | 6 | 7 | 4 |
| [#26](https://github.com/meirzhanotebai06-pixel/LogisticsApp/issues/26) | 6 | 7 | — | — | — |

## 3 и 5. Сравнение метрик и узкое место

| Метрика | Спринт 1 | Спринт 2 |
|---|---|---|
| Throughput | 4 | 6 |
| Cycle time среднее, дн. | 6 | 3.3 |
| Cycle time p85 | 7 | 4 |
| Средний WIP: In Progress / Review / Testing | 2.9 / 2.3 / 0.6 | 0.9 / 1.0 / 0.4 |

![cfd](cfd_ru.png)

![cycle](cycle_ru.png)

**Что изменилось и почему:** после лимита p85 изменился с 7 до 4 дней, throughput — с 4 до 6. Узкое место спринта 1 — проверка (Review/Testing); лимит заставил заканчивать начатое. Цель действия (p85 ≤ 4) достигнута.

## Реальное состояние доски (GitHub)

| Колонка | Карточек | WIP |
|---|---|---|
| Backlog | 4 | — |
| Ready | 5 | 6 |
| In Progress | 4 | 3 |
| Review | 2 | 2 |
| Testing | 14 | 2 |
| Blocked | 0 | 3 |
| Done | 10 | — |

Снимок 2026-12-02. Нарушены WIP-лимиты: In Progress, Testing — реальное узкое место проверка/приёмка. [ретроспектива](../../../docs/process/retrospective.md) · [dashboard](../../../docs/portfolio/dashboard.md)

## Выполнение пунктов задания

| Пункт задания | Статус | Где и что |
|---|---|---|
| 1. Колонки, WIP, политики, DoR/DoD | ✅ сделано | на доске и в репозитории |
| 2. Спринт 1 с целью, обзор, ретро | 🧪 синтетические данные | реальных спринтов не было |
| 3. Throughput, cycle time, CFD, узкое место | 🧪 синтетические данные | по синтетическим датам; реальная доска показана отдельно |
| 4. Спринт 2 с изменением | 🧪 синтетические данные | одно действие с владельцем |
| 5. Отчёт об изменениях | 🧪 синтетические данные | выше |
