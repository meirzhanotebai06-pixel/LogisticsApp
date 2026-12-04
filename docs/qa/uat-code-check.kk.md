> Орысша нұсқасы: [uat-code-check.md](uat-code-check.md). Аударманы ЖИ жасады, адам тексермеген.

> **Оқу интерпретациясы.** Рөлдерді Bilbo ИИ-моделі ойнайды; нақты қатысушылар тартылған жоқ. Бұл сұхбат та, UAT та, қолтаңба да, тапсырыс берушінің немесе демеушінің шешімі де емес және бұл деректер жобаның метрикаларында пайдаланылмайды.

# UAT сценарийлерін кодпен салыстыру

- Зертханалық жұмыс: ЛЗ 11
- Күні: 2026-12-02
- Рөлді орындаушы: Bilbo ИИ-моделі (жобаның кодын біледі, сондықтан тәуелсіз емес)
- Модельге берілген тапсырма: [model-messages.md](../simulations/model-messages.kk.md) ішіндегі «ЛЗ 11» блогы

Бұл қабылдау емес, бастапқы код бойынша тексеру: мұнда «өтті» және «өтпеді» деген сөздер жоқ. Қорытындылар [uat.json](uat.json) файлында ескерілген ([табылған мәселелерді](../simulations/findings-2026-12-02.kk.md) қараңыз).

## UAT-01…UAT-10 — кодпен салыстыру

Мәртебе бастапқы кодтың docs/qa/uat.json файлындағы бүкіл критерийге сәйкестігін көрсетеді. Қосымша мен сценарийлер іске қосылған жоқ. uat.json файлындағы нәтижелер толтырылған жоқ.

| Сценарий | Мәртебе | Экрандар, функциялар және нақтылаулар |
|---|---|---|
| UAT-01 · Тапсырыс берушіні тіркеу | түсініксіз | LogisticsApp/Views/RegistrationView.swift — register() және isFormValid. LogisticsApp/Services/AuthService.swift — register() Supabase Auth-ты шақырады және профильді бөлек жасайды. LogisticsApp/Views/ContentView.swift профильдегі рөл бойынша кабинетті ашады. Сценарийде аты, телефоны және құпиясөзді қайталау көрсетілмеген. Стендте email растау баптауын және кабинетке кірудің күтілетін сәтін көрсету қажет. |
| UAT-02 · Өтінімді жариялау | кодта іске асырылған | LogisticsApp/Views/FreightForms.swift — FreightRequestForm.publish() өтінімді жібереді, finish() трек-нөмірді көрсетеді. LogisticsApp/Services/FreightService.swift — publish() және load(). LogisticsApp/Views/FreightWorkspaceView.swift өтінімді көрсетеді, ал LogisticsApp/Models/FreightCore.swift published белгісін «Ұсыныстарды қабылдау» деп белгілейді. supabase/migrations/202611290002_workflow_updates.sql өтінімнің жасалуын және серверлік трек-нөмірді анықтайды. Пішінде тиеу уақытын қолмен енгізу табылған жоқ: нобай мерзімдерді белгілейді, ал RPC олардың мәндерін өңдейді. UAT қадамдарына міндетті нақты мекенжайлар мен байланысты да қосу қажет. Егер дәл серверлік трек-нөмір тексерілсе, оны өтінім карточкасымен салыстыру керек: finish() резервтік кодты көрсете алады. |
| UAT-03 · Жүктің бос атауы | табылған жоқ | Жариялауды бұғаттау бар: LogisticsApp/Services/FreightService.swift файлындағы FreightDraft.valid атауды тексереді, ал LogisticsApp/Views/FreightForms.swift файлындағы submissionBar түймені өшіреді және жалпы нұсқауды көрсетеді. cargoTitleCard ішінде осы қате кезінде дәл атау өрісін ерекшелеу жоқ. Ерекшелеудің міндетті екенін және қандай визуалды күй күтілетінін нақтылау қажет. |
| UAT-04 · Жабық ұсыныс | кодта іске асырылған | LogisticsApp/Views/FreightDetailView.swift — FreightBidForm.submit() және read(). LogisticsApp/Services/FreightService.swift — bid() және bids(). supabase/migrations/202611290002_workflow_updates.sql — freight_submit_bid; supabase/migrations/202611270001_freight.sql — freight_bid_read. Көрінуін тексеру үшін тапсырыс берушінің, автордың және басқа тасымалдаушының бөлек аккаунттары қажет. Ұсыныстың көрінуін ұсыныстарды қабылдау кезеңінде, таңдау жасалғанға дейін салыстыру керек. |
| UAT-05 · Расталған көлігі жоқ тасымалдаушы | түсініксіз | LogisticsApp/Views/FreightDetailView.swift «Көлік расталмаған» деген себепті көрсетеді және өтінім беруді жабады. LogisticsApp/Views/AdminDashboardView.swift және LogisticsApp/Services/AdminService.swift reviewDocument() арқылы құжаттарды тексеруді іске асырады. LogisticsApp/Views/FreightForms.swift файлындағы AdminTruckForm.save() тексерілген көлікті бөлек жариялайды. Серверлік тексерулер — supabase/migrations/202611290001_verified_truck.sql және supabase/migrations/202611290002_workflow_updates.sql файлдарында. «Растаудан кейін» деген тұжырым екіұшты: жаңа көлік үшін құжаттарды растау және көлік карточкасын жариялау — әртүрлі әрекеттер. |
| UAT-06 · Тасымалдаушыны таңдау және растау | кодта іске асырылған | LogisticsApp/Views/FreightDetailView.swift — таңдау және растау әрекеттері. LogisticsApp/Services/FreightService.swift — choose() және confirm(). supabase/migrations/202611290002_workflow_updates.sql — freight_choose_bid awaiting_confirmation күйіне, freight_confirm agreed күйіне ауыстырады. «Рейс келісілді» екінші әрекеттен кейін пайда болады. |
| UAT-07 · Рейсті орындау және жабу | кодта іске асырылған | LogisticsApp/Views/FreightDetailView.swift — FreightActionForm.submit(), журналға арналған read() және жабу әрекеті. LogisticsApp/Services/FreightService.swift — uploadEvidence(), transition(), events(). LogisticsApp/Models/FreightCore.swift — driverNext және needsEvidence. supabase/migrations/202611270001_freight.sql — freight_transition. «Растау файлы бар» деген тіркес барлық кезеңге қойылатын талап ретінде оқылуы мүмкін. Код loaded, unloaded және documents_ready үшін бөлек файл талап етеді. Жабуды тапсырыс беруші орындайды. |
| UAT-08 · Басқа біреудің өтініміндегі нақты мекенжайлар мен байланыстар | кодта іске асырылған | LogisticsApp/Views/FreightDetailView.swift — read() құпия мәліметтерді тек рейс қатысушысы үшін сұратады. LogisticsApp/Services/FreightService.swift — details(). supabase/migrations/202611270001_freight.sql — freight_member() арқылы freight_private_read. Тексеруді екі жағдайға бөлу керек: басқа тапсырыс беруші және таңдалмаған тасымалдаушы. Карточканың өзіне қолжетімділік әртүрлі болуы мүмкін, критерий нақты мекенжайлар мен байланыс үшін ортақ. |
| UAT-09 · Жүкті қабылдауға дейін бас тарту | кодта іске асырылған | LogisticsApp/Views/FreightDetailView.swift — бас тарту әрекеті және FreightActionForm.submit(). LogisticsApp/Models/FreightCore.swift — canCancel. LogisticsApp/Services/FreightService.swift — transition(). supabase/migrations/202611270001_freight.sql — freight_transition рөлді, бастапқы кезеңді және түсіндірмені тексереді. Сценарийде бір бастапқы мәртебені, мысалы arrived, белгілеу және түсіндірмені енгізуді көрсету дұрысырақ. |
| UAT-10 · Тілді ауыстыру | түсініксіз | LogisticsApp/Views/SettingsView.swift InterfaceLanguagePicker ашады. LogisticsApp/LogisticsApp.swift interfaceLanguage сақтайды және locale өзгертеді. Жолдар LogisticsApp/kk.lproj/Localizable.strings және LogisticsApp/ru.lproj/Localizable.strings файлдарында орналасқан. Ауыстырғыш іске асырылған. «Негізгі экрандарда» деген критерий үшін қателерді, мәртебелерді және жүйелік диалогтарды қоса алғанда, экрандардың, рөлдердің және күйлердің тізімі қажет. |

<!-- terms:start -->

## Терминдер

| Термин | Түсіндірмесі |
|---|---|
| **Auth (Supabase Auth)** | пайдаланушыларды тіркеу және кіргізу |
| **Bilbo / Harry** | оқу сценарийлері мен өлшемдеріндегі ЖИ-қатысушылардың шартты аттары; нақты адамдар емес (docs/simulations/README қараңыз) |
| **RPC (Remote Procedure Call)** | сервердегі функцияны шақыру; жобада — ережелерді тексеретін PostgreSQL функциялары |
| **Supabase** | PostgreSQL негізіндегі бұлттық қызмет: дерекқор, пайдаланушы кіруі, файл қоймасы |
| **UAT (User Acceptance Testing)** | қабылдау тестілеуі: пайдаланушылар өнім олардың міндетін шешетінін тексереді |
| **Демеуші (спонсор)** | жобаға ресурс беретін және негізгі шешімдерді қабылдайтын тұлға |
| **ЖИ** | жасанды интеллект |
| **ЗС** | зертханалық сабақ (зертханалық жұмыс); LZ — латынша жазылуы |

<!-- terms:end -->
