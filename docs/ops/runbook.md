# RB-01: Supabase негізгі API / дерекқор қосылымдары жауап бермейді (HTTP 500/502/504)

Қайнар көз: [ЗС 11, 4-бөлім](../practical-works/lab-11-testing-uat-postmortem-runbook.docx). Триггерлер: GitHub Actions «Staging health check» қызыл ([мониторинг](monitoring.md)), 'connection limit exceeded' қателері, HTTP 504 өсуі.

Айнымалылар: `SUPABASE_URL` (негізгі URL, `/rest/v1/` жоқ; staging үшін GitHub Secrets-тегі `STAGING_SUPABASE_URL`), `SUPABASE_ANON_KEY`, `SUPABASE_DB_URL` (Dashboard → Project Settings → Database → Connection string). Мәндерді репозиторийге жазбаңыз.

## Қадамдар

### 1. Диагностика - Supabase жобасы мен API күйін тексеру

```bash
curl -sS --max-time 10 -o /dev/null -w "%{http_code}" "$SUPABASE_URL/rest/v1/" -H "apikey: $SUPABASE_ANON_KEY"
```

Күтілетін нәтиже: HTTP 200; status.supabase.com-да жоба аймағында ақау жоқ

### 2. Диагностика - Қателер логын оқу

Supabase Dashboard → Logs → Postgres Logs / API Logs (сүзгі: ERROR)

Күтілетін нәтиже: Қатенің түпкі себебін (connection limit немесе Deadlock) дәл анықтау

### 3. Диагностика - База қосылымдарын тексеру

```bash
psql "$SUPABASE_DB_URL" -c "SELECT count(*), state FROM pg_stat_activity GROUP BY state;"
```

Күтілетін нәтиже: Белсенді қосылымдар саны жоба лимитіне (Dashboard → Database → Connection pooling) жақындағанын растау

### 4. Қалпына келтіру - Кептелген бос қосылымдарды үзу

```bash
psql "$SUPABASE_DB_URL" -c "SELECT pg_terminate_backend(pid) FROM pg_stat_activity WHERE state = 'idle' AND state_change < now() - interval '5 minutes' AND pid <> pg_backend_pid();"
```

Күтілетін нәтиже: Бос тұрған кептелістер жойылып, пул босайды

### 5. Қалпына келтіру - Қосылым пулын қайта іске қосу

Supabase Dashboard → Project Settings → Database (пул баптаулары); қажет болса Restart project

Күтілетін нәтиже: Қызмет 1–2 минут ішінде қайта көтеріледі

### 6. Верификация - Healthcheck тексеру

```bash
curl -fsS --max-time 10 -o /dev/null -w "%{http_code}" "$SUPABASE_URL/rest/v1/" -H "apikey: $SUPABASE_ANON_KEY"
```

Күтілетін нәтиже: HTTP 200; қолданбада рейстер тізімі ашылады

## Эскалация

| Деңгей | Рөл | Уақыт шегі |
|---|---|---|
| 1-деңгей (L1) | On-call DevOps | Дабыл түскеннен кейін 0 – 15 минут аралығы |
| 2-деңгей (L2) | Tech Lead | 15 минут ішінде L1 нәтиже бермеген жағдайда |
| 3-деңгей (L3) | Release Manager / PM | 30 минуттан асқанда (Rollback шешімі және клиенттік коммуникация) |

Жауапты адамдардың аты-жөні мен байланыс деректері (телефон, Telegram) репозиторийге қойылмады - олар есепте (ЗС 11, 7-кесте).

<!-- terms:start -->

## Терминдер

| Термин | Түсіндірмесі |
|---|---|
| **API** | бағдарламалық интерфейс: бір бағдарламаның екіншісіне жүгіну тәсілі |
| **Git / GitHub** | Git — нұсқаларды басқару жүйесі; GitHub — репозиторийлерді сақтау және бірлесіп жұмыс істеу сайты |
| **GitHub Actions** | GitHub-қа кірістірілген автоматты тексерулер мен тапсырмаларды іске қосу |
| **Healthcheck** | қызметтің жауап беретінін автоматты тексеру |
| **HTTP / HTTPS** | интернеттегі алмасу хаттамасы; HTTPS — шифрланған түрі |
| **L1 / L2 / L3** | қолдау немесе эскалация деңгейлері: алғашқы қабылдау, техникалық талдау, әзірлеуші |
| **PM (Project Manager)** | жоба менеджері: мерзімге, көлемге, бюджетке және тәуекелдерге жауап береді |
| **PostgreSQL** | реляциялық дерекқор |
| **RB-01 …** | runbook сценарийінің нөмірі |
| **Release (релиз)** | өнімнің нақты нұсқасын шығару |
| **Rollback (кері қайтару)** | алдыңғы жұмыс істейтін нұсқаға қайту |
| **Staging** | жұмыс ортасының тесттік көшірмесі |
| **Supabase** | PostgreSQL негізіндегі бұлттық қызмет: дерекқор, пайдаланушы кіруі, файл қоймасы |
| **URL** | интернеттегі ресурс мекенжайы |
| **ЗС** | зертханалық сабақ (зертханалық жұмыс); LZ — латынша жазылуы |
| **Эскалация** | мәселені шешім нұсқаларымен бірге өкілеттігі жоғары адамға жеткізу |

<!-- terms:end -->
