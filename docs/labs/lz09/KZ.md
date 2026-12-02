# ЗС 9. Екі спринт: ағын, метрикалар, ретроспектива

## 1. Жұмыс процесі (тақтада қолданылады)

| Баған | WIP | Кіру | Шығу |
|---|---|---|---|
| Backlog | — | Талап тіркелген | Басымдық пен өлшем қойылған |
| Ready | 6 | DoR толық | Әзірлеуші алды |
| In Progress | 3 | Иесі тағайындалған, тармақ ашылған | Тесттер жергілікті өтті, PR ашылды |
| Review | 2 | PR ашық, CI жасыл | Екінші адам мақұлдады |
| Testing | 2 | main-ге біріктірілді | Тексеру сценарийі өтті |
| Blocked | 3 | Сыртқы кедергі, себебі жазылған | Кедергі жойылды |
| Done | — | DoD орындалған | — |

**DoR:** құндылық жазылған; теріс сценарийі бар «Берілген–Қашан–Онда»; өлшем S/M; тәуелділік белгіленген. **DoD:** [Definition of Done](../../../docs/wiki/Definition-of-Done.md)

## 2–4. Спринттер

> ⚠️ **Синтетикалық деректер (оқу үшін).** Жобада нақты клиенттер жоқ, оқытушы синтетикалық деректерге рұқсат берді. Bilbo ЖИ-моделі дайындаған. Бұл нақты сұхбат, қол қою, қабылдау немесе өлшем емес; репозиторий метрикаларына кірмейді.

### Спринт 1 · 2026-11-02 — 2026-11-08

**Мақсат:** Тапсырыс беруші өтінім жариялап, оны тізімнен көреді

| Тапсырма | Алынды (күн) | Review | Testing | Done | Cycle |
|---|---|---|---|---|---|
| [#15](https://github.com/meirzhanotebai06-pixel/LogisticsApp/issues/15) | 1 | 2 | 4 | 5 | 5 |
| [#16](https://github.com/meirzhanotebai06-pixel/LogisticsApp/issues/16) | 1 | 3 | 5 | 6 | 6 |
| [#18](https://github.com/meirzhanotebai06-pixel/LogisticsApp/issues/18) | 1 | 4 | 6 | 7 | 7 |
| [#19](https://github.com/meirzhanotebai06-pixel/LogisticsApp/issues/19) | 2 | 4 | — | — | — |
| [#20](https://github.com/meirzhanotebai06-pixel/LogisticsApp/issues/20) | 2 | 3 | 6 | 7 | 6 |
| [#21](https://github.com/meirzhanotebai06-pixel/LogisticsApp/issues/21) | 3 | 5 | — | — | — |
| [#22](https://github.com/meirzhanotebai06-pixel/LogisticsApp/issues/22) | 3 | — | — | — | — |
| [#17](https://github.com/meirzhanotebai06-pixel/LogisticsApp/issues/17) | 4 | — | — | — | — |

**Шолу:** алынған 8-ден 4 аяқталды. **Ретроспектива:** карточкалар Review мен Testing-те жиналды: басталғанды бітірмей жаңасы алынды. **Бір әрекет:** Review-де 2-ден көп болса жаңа карточка алмау (иесі — Нұрсұлтан Т.; метрика — 2-спринтте p85 cycle time ≤ 4 күн).

### Спринт 2 · 2026-11-09 — 2026-11-15

**Мақсат:** Рейс тасымалдаушыны таңдаудан жабуға дейін өтеді

| Тапсырма | Алынды (күн) | Review | Testing | Done | Cycle |
|---|---|---|---|---|---|
| [#19](https://github.com/meirzhanotebai06-pixel/LogisticsApp/issues/19) | 1 | 1 | 2 | 2 | 2 |
| [#21](https://github.com/meirzhanotebai06-pixel/LogisticsApp/issues/21) | 1 | 1 | 2 | 3 | 3 |
| [#22](https://github.com/meirzhanotebai06-pixel/LogisticsApp/issues/22) | 1 | 3 | 4 | 4 | 4 |
| [#23](https://github.com/meirzhanotebai06-pixel/LogisticsApp/issues/23) | 3 | 4 | 5 | 6 | 4 |
| [#24](https://github.com/meirzhanotebai06-pixel/LogisticsApp/issues/24) | 3 | 4 | 5 | 5 | 3 |
| [#25](https://github.com/meirzhanotebai06-pixel/LogisticsApp/issues/25) | 4 | 5 | 6 | 7 | 4 |
| [#26](https://github.com/meirzhanotebai06-pixel/LogisticsApp/issues/26) | 6 | 7 | — | — | — |

## 3 және 5. Метрикаларды салыстыру және тар жер

| Метрика | 1-спринт | 2-спринт |
|---|---|---|
| Throughput | 4 | 6 |
| Орташа cycle time, күн | 6 | 3.3 |
| Cycle time p85 | 7 | 4 |
| Орташа WIP: In Progress / Review / Testing | 2.9 / 2.3 / 0.6 | 0.9 / 1.0 / 0.4 |

![cfd](cfd_kk.png)

![cycle](cycle_kk.png)

**Не өзгерді және неге:** лимиттен кейін p85 7-тен 4 күнге, throughput 4-тен 6-ге өзгерді. 1-спринттің тар жері — тексеру (Review/Testing); лимит басталғанды аяқтауға мәжбүр етті. Әрекет мақсаты (p85 ≤ 4) орындалды.

## Тақтаның нақты күйі (GitHub)

| Баған | Карточка | WIP |
|---|---|---|
| Backlog | 4 | — |
| Ready | 5 | 6 |
| In Progress | 4 | 3 |
| Review | 2 | 2 |
| Testing | 14 | 2 |
| Blocked | 0 | 3 |
| Done | 10 | — |

2026-12-02 күнгі түсірілім. WIP лимиті бұзылған: In Progress, Testing — нақты тар жер тексеру/қабылдау. [ретроспектива](../../../docs/process/retrospective.md) · [dashboard](../../../docs/portfolio/dashboard.md)

## Тапсырма тармақтарының орындалуы

| Тапсырма тармағы | Мәртебе | Қайда және не |
|---|---|---|
| 1. Бағандар, WIP, саясат, DoR/DoD | ✅ орындалды | тақта мен репозиторийде |
| 2. Мақсатты 1-спринт, шолу, ретро | 🧪 синтетикалық деректер | нақты спринт болмаған |
| 3. Throughput, cycle time, CFD, тар жер | 🧪 синтетикалық деректер | синтетикалық күндер; нақты тақта бөлек |
| 4. Өзгерісі бар 2-спринт | 🧪 синтетикалық деректер | иесі бар бір әрекет |
| 5. Өзгеріс есебі | 🧪 синтетикалық деректер | жоғарыда |
