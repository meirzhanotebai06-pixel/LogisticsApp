# RB-01: LogisticsApp негізгі API қызметі жауап бермейді (HTTP 500/502/504)

Қайнар көз: [ЗС 11, 4-бөлім](../practical-works/lab-11-testing-uat-postmortem-runbook.docx). Триггерлер: Uptime Kuma 'Endpoint DOWN', Sentry 'connection limit exceeded', HTTP 504 өсуі.

## Қадамдар

### 1. Диагностика - Контейнерлер мәртебесін тексеру

```bash
ssh deployer@staging.logisticsapp.kz
docker ps --format 'table {{.Names}}\t{{.Status}}'
```

Күтілетін нәтиже: backend және db контейнерлерінің 'Up' немесе 'Restarting' күйін көру

### 2. Диагностика - Бэкенд қателер логын оқу

```bash
docker logs --tail 100 logisticsapp_backend | grep -E 'ERROR|CRITICAL'
```

Күтілетін нәтиже: Қатенің түпкі себебін (Connection refused немесе Deadlock) дәл анықтау

### 3. Диагностика - База қосылымдарын тексеру

```bash
docker exec -it logisticsapp_db psql -U postgres -d logistics -c \
"SELECT count(*), state FROM pg_stat_activity GROUP BY state;"
```

Күтілетін нәтиже: Белсенді қосылымдар санының 50-ден асқанын растау

### 4. Қалпына келтіру - Кептелген бос қосылымдарды үзу

```bash
docker exec -it logisticsapp_db psql -U postgres -d logistics -c \
"SELECT pg_terminate_backend(pid) FROM pg_stat_activity \
WHERE state = 'idle' AND state_change < current_timestamp - INTERVAL '5' MINUTE;"
```

Күтілетін нәтиже: Бос тұрған кептелістер жойылып, пул босайды

### 5. Қалпына келтіру - Контейнерлерді қайта жүктеу

```bash
docker-compose restart pgbouncer backend
```

Күтілетін нәтиже: Қызметтер жаңа таза жадпен 15 секундта қайта көтеріледі

### 6. Верификация - Healthcheck тексеру

```bash
curl -f -v http://localhost:8000/api/v1/health
curl -f -v http://localhost:8000/api/v1/orders/active
```

Күтілетін нәтиже: HTTP/1.1 200 OK қайтарылуы, JSON мәртебесі: 'healthy'

## Эскалация

| Деңгей | Рөл | Уақыт шегі |
|---|---|---|
| 1-деңгей (L1) | On-call DevOps | Дабыл түскеннен кейін 0 – 15 минут аралығы |
| 2-деңгей (L2) | Tech Lead | 15 минут ішінде L1 нәтиже бермеген жағдайда |
| 3-деңгей (L3) | Release Manager / PM | 30 минуттан асқанда (Rollback шешімі және клиенттік коммуникация) |

Жауапты адамдардың аты-жөні мен байланыс деректері (телефон, Telegram) репозиторийге қойылмады - олар есепте (ЗС 11, 7-кесте).
