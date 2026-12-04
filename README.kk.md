> Орысша нұсқасы: [README.md](README.md). Аударманы ЖИ жасады, адам тексермеген.

# LogisticsApp

Коммерциялық жүк тасымалдарына тапсырыс беруге және оларды орындауға арналған iOS-қосымша (SwiftUI): клиент өтінім жариялайды, тасымалдаушылар жабық ұсыныстар береді, клиент таңдау жасайды, рейс растаулармен кезең-кезеңімен өтеді; әкімші құжаттар мен көліктерді тексереді. Backend — **Supabase** (PostgreSQL + RLS + RPC, Auth, Storage), карталар — MapKit, 2GIS — сыртқы сілтеме. Бұрын жоба Firebase платформасында жұмыс істеген; көшіру [SUPABASE_SETUP.md](SUPABASE_SETUP.kk.md) құжатында сипатталған.

- Жүк тасымалы модулі, серверлік кепілдіктер мен шектеулер: [docs/FREIGHT_IMPLEMENTATION.md](docs/FREIGHT_IMPLEMENTATION.kk.md)
- Мұрағаттық code review (Supabase-ке дейін): [CODE_REVIEW.md](CODE_REVIEW.kk.md) · Скриншоттар: [Screenshots/](Screenshots)
- Пайдалану runbook: [docs/ops/runbook.md](docs/ops/runbook.md)

## Жергілікті іске қосу

1. `LogisticsApp.xcodeproj` файлын Xcode бағдарламасында ашып, Swift Package Manager жүктелуін күту.
2. `LogisticsApp/Secrets.example.plist` файлын `LogisticsApp/Secrets.plist` файлына көшіріп, `SUPABASE_URL` және `SUPABASE_ANON_KEY` мәндерін көрсету (файл `.gitignore` ішінде).
3. Дерекқорды [SUPABASE_SETUP.md](SUPABASE_SETUP.kk.md) бойынша дайындау: `supabase/schema.sql`, содан кейін `supabase/migrations` ішіндегі миграциялар (алдымен staging ортасында).
4. Тексерулер: `swiftc LogisticsApp/Models/FreightCore.swift Tests/FreightCore/main.swift -o /tmp/fc && /tmp/fc`; `npm ci --prefix Tests/Database && node Tests/Database/freight.test.mjs`. Осыны CI де орындайды: [.github/workflows/ios-build.yml](.github/workflows/ios-build.yml).

## «АТ-жобаларын басқару» пәні бойынша практикалық жұмыстар

LogisticsApp жобасы — практикалық жұмыстардың ортақ жобасы (4 курс, АЖ-47). Төмендегі әр жұмыс үшін: екі тілдегі есеп, не жасалғаны және оны **репозиторийде** қайдан көруге болатыны. Құжаттардағы сандар GitHub деректері мен `docs/` ішіндегі JSON-файлдардан скрипттер арқылы есептеледі; өлшеулер жоқ жерде «деректер жоқ» деп жазылған, ал ақшалай мәндер болжам ретінде белгіленген. Тапсырма: [Google Drive ішіндегі курс қалтасы](https://drive.google.com/drive/folders/1cuQsFQlMgG4GJvJdVt5ENHnylFGv98vM).

| ЗЖ | Есеп (RU · KZ) | Не жасалды | Қарау |
|---|---|---|---|
| 2 | [RU](docs/labs/lz02/RU.md) · [KZ](docs/labs/lz02/KZ.md) | Жеткізу моделін таңдау (гибридті, қабылданбаған екі нұсқа); үш кейсті салыстыру; GitHub Projects тақтасы (репозиторийдің барлық тапсырмалары), тапсырма және PR үлгілері, тармақтар мен коммиттер; GitHub Wiki жарияланған | [ADR](docs/adr/README.kk.md), [кейстерді салыстыру](docs/LZ2-case-comparison.kk.md), [workflow](docs/WORKFLOW.kk.md), [GitHub-тағы Wiki](https://github.com/meirzhanotebai06-pixel/LogisticsApp/wiki), [үлгілер](.github/ISSUE_TEMPLATE) |
| 3 | [RU](docs/labs/lz03/RU.md) · [KZ](docs/labs/lz03/KZ.md) | Бизнес-кейс (4 нұсқа, ROI 66 %, NPV, сезімталдық, шығынсыздық), жарғы, формулалары бар қаржы моделі, күні көрсетілген ресми тарифтер; **Оқу интерпретациясы**: өтелу сценарийлері, өлшеу жоспары, демеушінің сұрақтары | [бизнес-кейс](docs/initiation/business-case.kk.md), [жарғы](docs/initiation/charter.kk.md), [finmodel.ods](docs/finance/finmodel.ods), [тарифтер](docs/finance/tariffs.kk.md), [өлшеу үлгісі](docs/finance/measurement-template.kk.md), [өлшеу жоспары](docs/finance/measurement-plan.kk.md), [өтелу](docs/finance/payback-scenarios.kk.md), [демеушінің сұрақтары](docs/plan/sponsor-questions.kk.md) |
| 4 | [RU](docs/labs/lz04/RU.md) · [KZ](docs/labs/lz04/KZ.md) | Story map, Берілген–Қашан–Онда критерийлері бар 18 тарих (#15–#32), MVP кесіндісі және келесі релиз, сандармен берілген 14 функционалдық емес талап, мүдделі тараптар, коммуникация жоспары, **Оқу интерпретациясы**: тапсырыс беруші мен тасымалдаушының сұхбаты | [story map](docs/requirements/story-map.png), [функционалдық емес талаптар](docs/requirements/nfr.json), [мүдделі тараптар](docs/requirements/stakeholders.kk.md), [коммуникациялар](docs/requirements/communication-plan.kk.md), [тапсырыс берушінің сұхбаты](docs/requirements/interview-customer.kk.md), [тасымалдаушының сұхбаты](docs/requirements/interview-carrier.kk.md), [lab:4 белгісі бар issues](https://github.com/meirzhanotebai06-pixel/LogisticsApp/issues?q=label%3Alab%3A4) |
| 5 | [RU](docs/labs/lz05/RU.md) · [KZ](docs/labs/lz05/KZ.md) | WBS, сөздік, RACI, capacity 177 сағат, R1–R3 релиздері, тәуелділіктер (диаграмма түзетілген), критикалық жол, топология | [WBS және RACI](docs/plan/wbs.kk.md), [тәуелділіктер](docs/plan/dependencies.kk.md), [топология](docs/plan/team-topology.kk.md), [critical_path.py](scripts/critical_path.py), [жоспарды тексеру](docs/plan/plan-review.kk.md) |
| 6 | [RU](docs/labs/lz06/RU.md) · [KZ](docs/labs/lz06/KZ.md) | Монте-Карло, 10 000 іске қосу, бағалау слайды, **Оқу интерпретациясы**: жоспарлау покері; Болжам ашық репозиторийдің **нақты** throughput көрсеткіші бойынша қайта есептелген | [есептеу](scripts/pmlib.py), [notebook](notebooks/monte_carlo.ipynb), [слайд](docs/portfolio/estimate-slide.pptx), [покер](docs/plan/estimation-poker.kk.md) |
| 7 | [RU](docs/labs/lz07/RU.md) · [KZ](docs/labs/lz07/KZ.md) | EMV көрсеткіші бар 20 тәуекел, STRIDE, сәйкестік, код бойынша дербес деректерді түгендеу, құпиялар мен осалдықтар CI жүйесінде тексеріледі, **Оқу интерпретациясы**: pre-mortem және шаралар; gitleaks және Trivy құралдарының нақты іске қосылуы, Threat Dragon файлы, #54–#56 тапсырмалары түріндегі 3 шара | [RAID](docs/security/raid.kk.md), [STRIDE](docs/security/threat-model.json), [сәйкестік](docs/security/compliance.kk.md), [quality.yml](.github/workflows/quality.yml), [pre-mortem](docs/security/pre-mortem.kk.md) |
| 8 | [RU](docs/labs/lz08/RU.md) · [KZ](docs/labs/lz08/KZ.md) | SoW, SLO/SLA және error budget, 12 айлық бюджет, юнит-экономика, орналастырудың 3 нұсқасы | [SoW](docs/initiation/sow.kk.md), [SLO](docs/ops/slo.json), [1–8 апталар пакеті](docs/portfolio/checkpoint-1.kk.md), [ServiceLevel.swift](LogisticsApp/Models/ServiceLevel.swift) |
| 9 | [RU](docs/labs/lz09/RU.md) · [KZ](docs/labs/lz09/KZ.md) | Бағандар, WIP шектеулері, DoR/DoD, қызмет көрсету сыныптары, ағын метрикаларын жинау, ретроспектива, **Оқу интерпретациясы**: 1 спринт жоспары және ретроспектива; Синтетикалық деректердегі CFD және cycle time көрсеткіштері бар екі спринт | [Kanban](docs/process/kanban.json), [процесс](docs/wiki/Process.kk.md), [ретроспектива](docs/process/retrospective.kk.md), [collect_github.py](scripts/collect_github.py), [спринт жоспары](docs/process/sprint-1-plan.kk.md) |
| 10 | [RU](docs/labs/lz10/RU.md) · [KZ](docs/labs/lz10/KZ.md) | Әр PR үшін CI, DORA, релиз жоспары және кері қайтару, feature flags, CHANGELOG, 2.1.0 нұсқасы, `v2.1.0` тегі және релиздің нобайы, қызыл құрастыруы бар сынақ PR-лар (жабылған); Қызыл PR-дың бұғатталғанын дәлелдеу (#61) | [workflows](.github/workflows), [DORA](docs/process/dora-definitions.kk.md), [релиз жоспары](docs/ops/release-plan.kk.md), [CHANGELOG](CHANGELOG.kk.md), [дашборд](docs/portfolio/dashboard.kk.md), [v2.1.0 релизі](https://github.com/meirzhanotebai06-pixel/LogisticsApp/releases) |
| 11 | [RU](docs/labs/lz11/RU.md) · [KZ](docs/labs/lz11/KZ.md) | Тесттер стратегиясы, нақты I-01 инцидентінің postmortem талдауы, runbook (мониторинг бойынша жаңартылған), 10 UAT сценарийі; **Оқу интерпретациясы**: UAT-ты кодпен салыстыру және runbook тексеруі, жүктеме сценарийі, қолжетімділікті тексеру; postmortem бойынша тапсырмалар және трекердегі 2 ақау, синтетикалық деректердегі UAT іске қосылуы, Uptime Kuma | [стратегия](docs/qa/test-strategy.kk.md), [postmortem](docs/qa/postmortem-I-01.kk.md), [UAT](docs/qa/uat.json), [runbook](docs/ops/runbook.md), [код бойынша UAT](docs/qa/uat-code-check.kk.md), [runbook тексеруі](docs/ops/runbook-review.kk.md), [Tests](Tests) |
| 12 | [RU](docs/labs/lz12/RU.md) · [KZ](docs/labs/lz12/KZ.md) | ЖИ-функция карточкасы, ЖИ-сіз baseline (қосымшада), 30 + 12 мысал, өлшеу, ADR, тарифтер бойынша құн, **Оқу интерпретациясы**: 42 мысалды белгілеу; Жергілікті qwen2.5:3b моделін нақты өлшеу | [карточка](docs/ai/feature-card.kk.md), [ADR-0003](docs/adr/0003-ai-kategoriya-gruza.kk.md), [evals](evals), [cost.md](docs/ai/cost.kk.md), [ai-labels](evals/labeling/ai-labels.csv), [CargoClassifier.swift](LogisticsApp/Models/CargoClassifier.swift) |
| 13 | [RU](docs/labs/lz13/RU.md) · [KZ](docs/labs/lz13/KZ.md) | Мәртебе скрипті (сандарды скрипт есептейді), кесте, нұсқаулық және тыйым салынған деректер тізімі; Модельдің нақты жауаптары және дәлсіздіктер журналы | [ассистент](docs/pm-assistant/README.kk.md), [weekly_status.py](scripts/weekly_status.py), [workflow](.github/workflows/weekly-metrics.yml) |
| 14 | [RU](docs/labs/lz14/RU.md) · [KZ](docs/labs/lz14/KZ.md) | WSJF (10 бастама), дашборд, мәртебе есебі, эскалацияның үш нұсқасы, енгізу жоспары; Дашборд және демеушімен әңгіме (синтетикалық) | [WSJF](docs/plan/portfolio_wsjf.json), [дашборд](docs/portfolio/dashboard.kk.md), [мәртебе](docs/portfolio/status-report.kk.md), [эскалация](docs/plan/escalation-options.kk.md), [енгізу](docs/plan/change-management.kk.md) |
| 15 | — | өтпеген | — |

**2–14 зертханалық жұмыстар бойынша есептер** орыс және қазақ тілдерінде графиктермен, диаграммалармен және Word нұсқаларымен: [docs/labs](docs/labs/README.md). Әр есептің соңында тапсырма тармақтары бойынша кесте берілген: не шын мәнінде жасалған, не **синтетикалық деректерде** орындалған (нақты клиенттер болмағандықтан, оқытушы рұқсат еткен), не ішінара орындалған. Синтетикалық деректер репозиторий метрикаларына кірмейді. `main` тармағын қорғау қосылған (PR және міндетті тексерулер), v2.1.0 релизі жарияланған.

Қайта есептеулері бар Word-есептер (қазақша): [docs/practical-works/2026-12-recalculated](docs/practical-works/2026-12-recalculated). Бұрынғы есептер: [docs/practical-works](docs/practical-works); олардың кейбір сандары (DORA, спринттер, тесттер саны) оқу мақсатында берілген және репозиториймен расталмайды.

«Оқу интерпретациясы» белгісі бар материалдарды Bilbo ЖИ-моделі дайындаған, нақты қатысушылар тартылмаған және олар метрикаларда пайдаланылмайды: [docs/simulations](docs/simulations/README.kk.md).

**Релиздер:** story map ішіндегі MVP кесіндісі (#15–#26) және «келесі релиз» (#27–#32), [WBS](docs/plan/wbs.kk.md) ішіндегі R1–R3 жоспары, [CHANGELOG](CHANGELOG.kk.md) ішіндегі қосымшаның 2.1.0 нұсқасы. `v2.1.0` тегі және [релиз](https://github.com/meirzhanotebai06-pixel/LogisticsApp/releases/tag/v2.1.0) жарияланған.

### Зертханалық жұмыстардың артефактілерін іске қосу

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

### Білу маңызды

- Метрикалар тек репозиторий деректері бойынша есептеледі; егер деректер жоқ болса, «деректер жоқ» деп көрсетіледі.
- `docs/practical-works/*.docx` ішіндегі есептер — бұрынғы есептер; олардың кейбір сандары (DORA, спринттер, тесттер саны) оқу мақсатында берілген және репозиториймен расталмайды.
- `*.yml.example` — есептердегі мысалдар; жұмыс істейтін workflows `.github/workflows` ішінде орналасқан.
- runbook ішіндегі байланыс деректері (телефондар, Telegram) репозиторийге енгізілмеген.

<!-- terms:start -->

## Терминдер

| Термин | Түсіндірмесі |
|---|---|
| **2GIS** | карта және ұйымдар анықтамалығы қызметі |
| **ADR (Architecture Decision Record)** | архитектуралық шешім жазбасы: контекст, нұсқалар, таңдау, салдар |
| **Auth (Supabase Auth)** | пайдаланушыларды тіркеу және кіргізу |
| **Baseline (базалық жоспар)** | нақты нәтиже салыстырылатын бекітілген бастапқы жоспар немесе өлшем |
| **Bilbo / Harry** | оқу сценарийлері мен өлшемдеріндегі ЖИ-қатысушылардың шартты аттары; нақты адамдар емес (docs/simulations/README қараңыз) |
| **Capacity** | емтихан мен резервті шегергенде команда жобаға нақты бөле алатын сағат |
| **CFD (Cumulative Flow Diagram)** | жинақталған ағын диаграммасы: күндер бойынша әр мәртебедегі тапсырма саны |
| **CHANGELOG** | нұсқалар бойынша өзгерістер журналы |
| **CI (Continuous Integration)** | үздіксіз интеграция: әр өзгеріс автоматты түрде жиналып тексеріледі |
| **Code review (ревью)** | біріктіруге дейін өзгерісті басқа адамның тексеруі |
| **Cycle time** | тапсырмамен жұмыс басталғаннан аяқталғанға дейінгі уақыт |
| **DoD (Definition of Done)** | тапсырма аяқталды деп есептелетін критерийлер |
| **DoR (Definition of Ready)** | тапсырманы жұмысқа алуға болатын критерийлер |
| **DORA** | DevOps Research and Assessment — зерттеу және жеткізудің төрт метрикасы: жайғастыру жиілігі, өзгерістердің lead time-ы, сәтсіз өзгерістер үлесі, қалпына келтіру уақыты |
| **EMV (Expected Monetary Value)** | тәуекелдің күтілетін шамасы: ықтималдық × залал; мұнда жұмыс сағатымен |
| **Error budget** | кезеңде рұқсат етілген ақау көлемі: 100 % минус SLO |
| **Evals (модельді бағалау)** | ЖИ сапасын тексеруге арналған дұрыс жауаптары бар мысалдар жиыны |
| **Feature flag** | функцияны жаңа жинақсыз қосатын не өшіретін ауыстырғыш |
| **Firebase** | Google бұлттық платформасы; жобада Supabase-ке өткенге дейін қолданылған |
| **Git / GitHub** | Git — нұсқаларды басқару жүйесі; GitHub — репозиторийлерді сақтау және бірлесіп жұмыс істеу сайты |
| **gitleaks** | репозиторийден құпияларды (кілт, құпиясөз) іздейтін сканер |
| **I-01** | инцидент нөмірі (docs/ops/incidents.json) |
| **iOS** | iPhone-ның операциялық жүйесі |
| **JSON** | құрылымдалған деректердің мәтіндік пішімі |
| **JWT (JSON Web Token)** | сұрауды кім жасап жатқанын растайтын қол қойылған токен |
| **k6** | жүктемелік тестілеу құралы |
| **Kanban** | аяқталмаған жұмысты шектей отырып, тақтадағы тапсырмалар ағынын басқару әдісі |
| **MapKit** | карта мен маршрутқа арналған Apple фреймворкі |
| **Markdown** | мәтіндік құжаттарды белгілеудің қарапайым тілі (.md) |
| **MVP (Minimum Viable Product)** | пайдаланушыға беріп, идеяны тексеруге болатын өнімнің ең шағын нұсқасы |
| **NPV (Net Present Value)** | таза келтірілген құн: болашақ ақшаны бүгінгі құнға келтіріп, шығынды шегеру |
| **Ollama / qwen** | Ollama — ЖИ-модельдерін өз компьютерінде іске қосу; qwen — сондай ашық модельдердің бірі |
| **Planning poker (жоспарлау покері)** | тапсырмаларды картамен командалық бағалау: бағалар бір уақытта ашылып, айырмашылық талқыланады |
| **PostgreSQL** | реляциялық дерекқор |
| **Postmortem (blameless)** | болған инцидентті кінәлі іздемей талдау: хронология, себептер, әрекеттер |
| **PR (Pull Request)** | тармақтағы өзгерісті қосу ұсынысы; тексеру мен ревьюден өтеді |
| **Pre-mortem** | тәуекелдерді алдын ала табу үшін басталмай тұрып «жоба сәтсіз болды — неге?» деп талдау |
| **R1, R2, R3** | WBS жоспарындағы релиздердің (шығарылым кезеңдерінің) нөмірлері |
| **RACI** | жауапкершілік матрицасы: R — орындайды, A — нәтижеге жауапты (біреу ғана), C — кеңес береді, I — хабардар болады |
| **RAID** | жобаның ортақ журналы: тәуекелдер (Risks), жорамалдар (Assumptions), мәселелер (Issues), тәуелділіктер (Dependencies) |
| **README** | жоба не бума сипатталған бірінші файл |
| **Release (релиз)** | өнімнің нақты нұсқасын шығару |
| **Retrospective (ретроспектива)** | өткен кезеңді талдау: не шықты, не шықпады, нені өзгерту керек |
| **RLS (Row Level Security)** | дерекқор ережелері: әр пайдаланушы рұқсат етілген жолдарды ғана көреді және өзгертеді |
| **ROI (Return on Investment)** | салымның өтелімділігі: (әсер − шығын) / шығын × 100 % |
| **Rollback (кері қайтару)** | алдыңғы жұмыс істейтін нұсқаға қайту |
| **RPC (Remote Procedure Call)** | сервердегі функцияны шақыру; жобада — ережелерді тексеретін PostgreSQL функциялары |
| **Runbook** | нақты жағдайда не істеу керегі жазылған қадамдық нұсқаулық |
| **SLA (Service Level Agreement)** | клиент алдындағы қызмет деңгейі туралы міндеттеме; ішкі SLO-дан жұмсақ |
| **SLO (Service Level Objective)** | SLI көрсеткіші бойынша ішкі мақсат |
| **SoW (Statement of Work)** | жұмыс сипаттамасы: орындаушы не істейді, нәтижелер, мерзімдер, қабылдау |
| **Sprint (спринт)** | соңында дайын нәтиже беретін қысқа тұрақты жұмыс циклі (жобада — екі апта) |
| **Staging** | жұмыс ортасының тесттік көшірмесі |
| **Stakeholder (мүдделі тарап)** | жоба әсер ететін немесе жобаға әсер ететін адам не ұйым |
| **Storage (Supabase Storage)** | файлдар қоймасы, мысалы құжат фотолары |
| **Story map** | пайдаланушы тарихтарының картасы: көлденеңінен пайдаланушы жолы, тігінен басымдық |
| **STRIDE** | қауіптің алты түрі: тұлғаны алмастыру, деректі өзгерту, авторлықтан бас тарту, ақпаратты ашу, қызмет көрсетуден бас тарту, құқықты арттыру |
| **Supabase** | PostgreSQL негізіндегі бұлттық қызмет: дерекқор, пайдаланушы кіруі, файл қоймасы |
| **Swift / SwiftUI** | қосымша жазылған Apple тілі мен интерфейс фреймворкі |
| **Threat Dragon** | қауіп модельдерін сызуға арналған OWASP бағдарламасы |
| **Throughput** | өткізу қабілеті: белгілі кезеңде аяқталатын тапсырмалар саны |
| **Trivy** | тәуелділіктер мен конфигурациядағы осалдықтарды іздейтін сканер |
| **UAT (User Acceptance Testing)** | қабылдау тестілеуі: пайдаланушылар өнім олардың міндетін шешетінін тексереді |
| **Uptime Kuma** | қызметтердің қолжетімділігін бақылайтын, өз серверінде тұратын бағдарлама |
| **URL** | интернеттегі ресурс мекенжайы |
| **WBS (Work Breakdown Structure)** | жұмыстардың иерархиялық құрылымы: жоба пакеттерге бөлінеді, әрқайсысының сағаты мен нәтижесі бар |
| **Wiki** | жобаның анықтама беттері орналасқан GitHub бөлімі |
| **WIP (Work In Progress)** | аяқталмаған жұмыс: орындалып жатқан тапсырмалар саны; WIP-лимит тақта бағанындағы санды шектейді |
| **WSJF (Weighted Shortest Job First)** | тапсырма басымдығы: кешігу құнын көлеміне бөлу; мәні үлкен болса, ертерек алынады |
| **Xcode** | Apple әзірлеу ортасы |
| **АТ** | ақпараттық технологиялар |
| **Демеуші (спонсор)** | жобаға ресурс беретін және негізгі шешімдерді қабылдайтын тұлға |
| **ЖИ** | жасанды интеллект |
| **Жоба жарғысы (charter)** | жобаны ашатын құжат: мақсат, шекара, рөлдер, бюджет, өкілеттік |
| **ЗС** | зертханалық сабақ (зертханалық жұмыс); LZ — латынша жазылуы |
| **Инцидент** | қызмет жұмысының жоспардан тыс бұзылуы |
| **Монте-Карло** | өткен өнімділікке сүйеніп, көптеген кездейсоқ сынақ арқылы мерзімді болжау |
| **Сезімталдық талдауы** | бір жорамал өзгергенде нәтиженің қалай өзгеретіні |
| **Сыни жол** | тәуелді жұмыстардың ең ұзын тізбегі; ондағы кешігу бүкіл жобаны жылжытады |
| **Шығынсыздық нүктесі** | табыс шығынға теңесетін көлем |
| **Эскалация** | мәселені шешім нұсқаларымен бірге өкілеттігі жоғары адамға жеткізу |

<!-- terms:end -->
