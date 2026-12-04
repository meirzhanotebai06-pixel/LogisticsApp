> **Учебная интерпретация.** Роли играет ИИ-модель Bilbo; реальные участники не привлекались. Это не интервью, не UAT, не подпись и не решение заказчика или спонсора, и в метриках проекта эти данные не используются.

# Сверка сценариев UAT с кодом

- Лабораторная: ЛЗ 11
- Дата: 2026-12-02
- Исполнитель роли: ИИ-модель Bilbo (знает код проекта, поэтому не независима)
- Задание модели: блок «ЛЗ 11» в [model-messages.md](../simulations/model-messages.md)

Это проверка по исходникам, а не приёмка: слов «пройден» и «не пройден» здесь нет. Выводы учтены в [uat.json](uat.json) (см. [находки](../simulations/findings-2026-12-02.md)).

## UAT-01…UAT-10 — сверка с кодом

Статус отражает соответствие исходников всему критерию из docs/qa/uat.json. Приложение и сценарии не запускал. Результаты в uat.json не заполнял.

| Сценарий | Статус | Экраны, функции и уточнения |
|---|---|---|
| UAT-01 · Регистрация заказчика | неясно | LogisticsApp/Views/RegistrationView.swift — register() и isFormValid. LogisticsApp/Services/AuthService.swift — register() вызывает Supabase Auth и отдельно создаёт профиль. LogisticsApp/Views/ContentView.swift открывает кабинет по роли из профиля. В сценарии пропущены имя, телефон и повтор пароля. Нужно указать настройку подтверждения email на стенде и ожидаемый момент входа в кабинет. |
| UAT-02 · Публикация заявки | реализовано в коде | LogisticsApp/Views/FreightForms.swift — FreightRequestForm.publish() отправляет заявку, finish() показывает трек-номер. LogisticsApp/Services/FreightService.swift — publish() и load(). LogisticsApp/Views/FreightWorkspaceView.swift показывает заявку, а LogisticsApp/Models/FreightCore.swift задаёт подпись published — «Приём предложений». supabase/migrations/202611290002_workflow_updates.sql определяет создание заявки и серверный трек-номер. В форме не найден ручной ввод времени погрузки: черновик задаёт сроки, а RPC обрабатывает их значения. В шаги UAT также нужно добавить обязательные точные адреса и контакт. Если проверяется именно серверный трек-номер, его следует сверить с карточкой заявки: finish() умеет показать резервный код. |
| UAT-03 · Пустое название груза | не найдено | Блокировка публикации есть: FreightDraft.valid в LogisticsApp/Services/FreightService.swift проверяет название, а submissionBar в LogisticsApp/Views/FreightForms.swift отключает кнопку и показывает общую подсказку. В cargoTitleCard нет выделения именно поля названия при этой ошибке. Нужно уточнить, является ли выделение обязательным и какое визуальное состояние ожидается. |
| UAT-04 · Закрытое предложение | реализовано в коде | LogisticsApp/Views/FreightDetailView.swift — FreightBidForm.submit() и read(). LogisticsApp/Services/FreightService.swift — bid() и bids(). supabase/migrations/202611290002_workflow_updates.sql — freight_submit_bid; supabase/migrations/202611270001_freight.sql — freight_bid_read. Для проверки видимости нужны отдельные аккаунты заказчика, автора и другого перевозчика. Сверять видимость предложения на этапе приёма предложений, до выбора. |
| UAT-05 · Перевозчик без подтверждённой машины | неясно | LogisticsApp/Views/FreightDetailView.swift показывает причину «Машина не подтверждена» и закрывает подачу. LogisticsApp/Views/AdminDashboardView.swift и LogisticsApp/Services/AdminService.swift реализуют проверку документов через reviewDocument(). AdminTruckForm.save() в LogisticsApp/Views/FreightForms.swift отдельно публикует проверенную машину. Серверные проверки — в supabase/migrations/202611290001_verified_truck.sql и supabase/migrations/202611290002_workflow_updates.sql. Формулировка «после подтверждения» двусмысленна: для новой машины подтверждение документов и публикация карточки машины — разные действия. |
| UAT-06 · Выбор и подтверждение перевозчика | реализовано в коде | LogisticsApp/Views/FreightDetailView.swift — действия выбора и подтверждения. LogisticsApp/Services/FreightService.swift — choose() и confirm(). supabase/migrations/202611290002_workflow_updates.sql — freight_choose_bid переводит в awaiting_confirmation, freight_confirm — в agreed. «Рейс согласован» появляется после второго действия. |
| UAT-07 · Выполнение и закрытие рейса | реализовано в коде | LogisticsApp/Views/FreightDetailView.swift — FreightActionForm.submit(), read() для журнала и действие закрытия. LogisticsApp/Services/FreightService.swift — uploadEvidence(), transition(), events(). LogisticsApp/Models/FreightCore.swift — driverNext и needsEvidence. supabase/migrations/202611270001_freight.sql — freight_transition. Фраза «с файлом-подтверждением» может читаться как требование для всех этапов. Код требует отдельный файл для loaded, unloaded и documents_ready. Закрытие выполняет заказчик. |
| UAT-08 · Точные адреса и контакты чужой заявки | реализовано в коде | LogisticsApp/Views/FreightDetailView.swift — read() запрашивает приватные детали только для участника рейса. LogisticsApp/Services/FreightService.swift — details(). supabase/migrations/202611270001_freight.sql — freight_private_read через freight_member(). Разделить проверку на два случая: чужой заказчик и перевозчик, которого не выбрали. Доступность самой карточки может различаться, критерий общий для точных адресов и контакта. |
| UAT-09 · Отмена до приёма груза | реализовано в коде | LogisticsApp/Views/FreightDetailView.swift — действие отмены и FreightActionForm.submit(). LogisticsApp/Models/FreightCore.swift — canCancel. LogisticsApp/Services/FreightService.swift — transition(). supabase/migrations/202611270001_freight.sql — freight_transition проверяет роль, исходный этап и пояснение. В сценарии лучше зафиксировать один исходный статус, например arrived, и указать ввод пояснения. |
| UAT-10 · Смена языка | неясно | LogisticsApp/Views/SettingsView.swift открывает InterfaceLanguagePicker. LogisticsApp/LogisticsApp.swift сохраняет interfaceLanguage и меняет locale. Строки находятся в LogisticsApp/kk.lproj/Localizable.strings и LogisticsApp/ru.lproj/Localizable.strings. Переключатель реализован. Для критерия «в основных экранах» нужен перечень экранов, ролей и состояний, включая ошибки, статусы и системные диалоги. |

<!-- terms:start -->

## Термины

| Термин | Что это |
|---|---|
| **Auth (Supabase Auth)** | регистрация и вход пользователей |
| **Bilbo / Harry** | условные имена ИИ-участников учебных сценариев и замеров; это не реальные люди (см. docs/simulations/README) |
| **RPC (Remote Procedure Call)** | вызов функции на сервере; в проекте — функции PostgreSQL, проверяющие правила |
| **Supabase** | облачный сервис на PostgreSQL: база данных, вход пользователей, хранилище файлов |
| **UAT (User Acceptance Testing)** | приёмочное тестирование: пользователи проверяют, решает ли продукт их задачи |
| **ИИ** | искусственный интеллект |
| **ЛЗ** | лабораторное занятие (лабораторная работа); LZ — то же латиницей |
| **Спонсор** | тот, кто даёт ресурсы проекту и принимает ключевые решения |

<!-- terms:end -->
