> Орысша нұсқасы: [CODE_REVIEW.md](CODE_REVIEW.md). Аударманы ЖИ жасады, адам тексермеген.

# LogisticsApp 2.0 кодын шолу, мәселелер аудиті және дамыту жоспары

> **Мұрағаттық құжат.** Supabase жүйесіне көшкенге дейінгі 2026-11-22 күніндегі жағдайды сипаттайды (Firebase стегі мен `firestore.rules` енді пайдаланылмайды). Өзекті құжаттар: [README](README.kk.md), [Supabase жүйесіне көшу](SUPABASE_SETUP.kk.md), [ADR-0002](docs/adr/0002-supabase.kk.md).

**Аудит күні:** 2026-11-22  
**Стек:** SwiftUI, iOS (Deployment Target 18.6 / Project 26.0), Firebase (Auth, Firestore, Storage, Analytics), MapKit, CoreLocation  
**Код базасының көлемі:** ~33 файл, ~8 380 жол код  

---

## 1. Жалпы түйін

**LogisticsApp 2.0** — пайдаланушылардың үш рөлі бар логистикаға арналған iOS қосымшасы: **Клиент**, **Жүргізуші** және **Әкімші**. Жобада жақсы функционалдық негіз қаланған:

### Қазірдің өзінде жақсы орындалған жұмыстар
- Рөлге негізделген маршруттау іске асырылған (`ClientMainView`, `DriverView`, `AdminDashboardView`).
- Тапсырыстарға, пайдаланушы профиліне және жүргізушілер тізіміне арналған Firestore real-time жазылымдары (`addSnapshotListener`) бапталған.
- Тіркелу/кіру валидациясы қайта пайдаланылатын жеке `Services/AuthValidation.swift` модуліне шығарылған.
- Үш тілде (KZ / RU / EN) автотолтыруы бар қалалар базасы іске асырылған (`Models/Cities.swift`, `Views/Components/CityAutocompleteField.swift`).
- Сыртқы 2ГИС жүйесінде маршрут құру қосылған (`Services/TwoGISRouteService.swift`).
- Жүргізуші құжаттарын әкімшінің базалық модерациялауы (`AdminService.swift`, `AdminDashboardView.swift`) және рөлді өздігінен `admin` деңгейіне көтеруден қорғайтын `firestore.rules` ережелер файлы бар.

### Қазіргі негізгі тәуекелдер
Жұмыс істейтін прототипке қарамастан, жоба **өндірістік пайдалануға дайын емес**: онда **бизнес-логикадағы сыни қателер** (техпаспорт бірден мерзімі өткен деп есептеліп, верификацияны бұғаттайды; `atCustoms` мәртебесіндегі тапсырыстар жүргізушіде жоғалып кетеді; трек-нөмір бойынша іздеу жұмыс істемейді), **`firestore.rules` ішіндегі сыни қателер мен осалдықтар** (ережелер тапсырыстарды құру мен оқуды бұзады, бірақ жүргізушіге өз құжаттарын өзі растауға және басқалардың дербес деректерін оқуға мүмкіндік береді), сондай-ақ **елеулі техникалық қарыз** (~1 500+ жол ескірген қайталама код, 1000+ жолдық God Views, бұзылған қараңғы тақырып және 0 тест) бар.

---

## 2. Сыни мәселелер (P0 — бірінші кезекте түзету)

### 2.1. `firestore.rules` ішіндегі сыни қателер мен қауіпсіздік осалдықтары
Файл: `LogisticsApp/firestore.rules`

1. **`driverId` өрісінің болмауына байланысты тапсырыстарды құру және оқу бұзылған:**
   - `firestore.rules` ішінде (54, 63, 68, 78, 85-жолдар) `request.resource.data.driverId == null` және `resource.data.driverId == null` тексеріледі.
   - Ал `OrderService.swift` ішінде (210–212-жолдар) `order.driverId == nil` болғанда `driverId` кілті сөздікке **мүлде қосылмайды**. Firestore Rules ішінде жоқ қасиетке жүгіну есептеу қатесін тудырып, сұрауды қабылдамайды (`PERMISSION_DENIED`).
   - **Түзету:** тапсырыс құрғанда әрқашан `"driverId": NSNull()` мәнін айқын жазу және ережелерде `(!('driverId' in resource.data) || resource.data.driverId == null)` шартын тексеру.

2. **`firestore.rules` қосулы кезде жүргізуші панелі бұзылады:**
   - `OrderService.listenToAllOrders()` (`Services/OrderService.swift:73-92`) `whereField` сүзгілерінсіз `orders` коллекциясының **барлығын** сұратады.
   - Firestore жүйесінде *«Rules are not filters»* қағидаты қолданылады: `firestore.rules:60-63` жүргізушіге басқа жүргізушілердің тапсырыстарын оқуға тыйым салатындықтан, бүкіл коллекцияны сұратуды сервер қабылдамайды.
   - **Түзету:** жазылымды екі сұрауға бөлу: қолжетімді тапсырыстар (`.whereField("status", isEqualTo: "accepted").whereField("driverId", isEqualTo: NSNull())`) және ағымдағы жүргізушінің тапсырыстары (`.whereField("driverId", isEqualTo: driverId)`). Құрама индекстері бар `firestore.indexes.json` файлын қосу.

3. **Жүргізуші өз құжаттарын өзі растай алады (`isVerified = true`):**
   - `firestore.rules:23-27`: пайдаланушы `userType` мәнін өзгертпесе, өзінің `users/{userId}` құжатындағы **кез келген** өрісті жаңартуға құқылы. Қаскүнем Firestore жүйесіне тікелей сұрау жіберіп, әкімшіні айналып өтіп, өзіне `vehicleInfo.documents.*.isVerified = true` және `verificationStatus = "approved"` мәндерін қоя алады.
   - **Түзету:** профиль иесіне `isVerified`, `verificationStatus` (жаңа құжат жүктелгенде `"pending"` мәніне қайтарудан басқа), `verifiedAt`, `rejectionReason` өрістерін өзгертуге тыйым салу немесе верификация мәртебелерін жеке ішкі коллекцияға/Cloud Function жүйесіне шығару.

4. **Кез келген пайдаланушы (клиентті қоса алғанда) басқа біреудің тапсырыстарын оқып, «қабылдай» алады:**
   - `firestore.rules:60-63` кез келген авторизацияланған пайдаланушыға жүргізушісі жоқ барлық тапсырысты (оның ішінде `clientName`, `clientPhone`, мекенжайларды) оқуға рұқсат береді.
   - `firestore.rules:67-69` **кез келген** авторизацияланған пайдаланушыға (`userType == 'driver'` және құжаттардың верификациясы тексерілмей) өзін `driverId` ретінде тағайындауға және бір мезгілде тапсырыстың кез келген өрісін (`weight`, `clientId`, `tariffType` және т.б.) қайта жазуға рұқсат береді.
   - `firestore.rules:72-73` жүргізушіге өз тапсырысының тек `status` және `deliveredAt` өрістерін ғана емес, кез келген өрісін өзгертуге мүмкіндік береді.
   - **Түзету:** серверде `driver` рөлін және құжаттардың верификациясын тексеру, өзгертуге болатын кілттерді `request.resource.data.diff(resource.data).affectedKeys().hasOnly([...])` арқылы шектеу.

5. **Барлық жүргізушілердің дербес деректерінің (PII) таралуы:**
   - `firestore.rules:16-19`: `resource.data.userType == 'driver'` **кез келген** авторизацияланған пайдаланушыға кез келген жүргізушінің толық құжатын, соның ішінде ЖСН (`iin`), Т.А.Ә., жүргізуші куәлігінің нөмірлерін, VIN, техпаспортты және құжат файлдарына сілтемелерді (`fileURL`) оқуға рұқсат береді.
   - **Түзету:** жүргізушінің жария профилін (аты, рейтингі, көлік моделі) жеке құжаттардан бөлу (құжаттарды тек иесі мен `isAdmin()` қол жеткізе алатын `users/{uid}/privateDocuments` ішкі коллекциясында сақтау).

6. **Firebase Storage үшін ережелер жоқ және `notifications` коллекциясы ашық:**
   - Репозиторийде `storage.rules` жоқ.
   - `firestore.rules:105` ішіндегі `/notifications` үшін `allow create: if request.auth != null;` кез келген пайдаланушыға басқа `userId` мәндері үшін хабарламалар жасауға мүмкіндік береді.
   - `firestore.rules:35-47` ішінде `isOrderClient()`, `isOrderDriver()`, `isAvailableOrder()` көмекші функциялары анықталған, бірақ олар еш жерде пайдаланылмайды.

---

### 2.2. Техпаспорттағы сыни қате: құжат сақталғаннан кейін бірден мерзімі өткен болып саналады
Файлдар: `LogisticsApp/Views/DocumentDetailView.swift:47, 194-216`, `LogisticsApp/Views/AdminDashboardView.swift:328`, `LogisticsApp/Services/VehicleService.swift:102-105`

- `DocumentDetailView.init` ішінде `_expiryDate` өрісіне әдепкіде `Date()` (ағымдағы уақыт) орнатылады.
- `vehicleRegistrationForm()` ішінде (техпаспорт формасы) **қолданылу мерзіміне арналған `DatePicker` жоқ** (бұл қисынды — техпаспорттың аяқталу мерзімі жоқ).
- Алайда сақтау кезінде `DocumentInfo` ішіне бәрібір `expiryDate = Date()` жазылады. Бір секундтан кейін `document.isExpired` (`expiryDate < Date()`) мәні `true` болады!
- **Салдары:**
  1. `AdminDashboardView` ішінде техпаспортқа арналған «Растау» / «Қабылдамау» батырмалары **біржола бұғатталады** (`.disabled(isUpdating || document.isExpired)`).
  2. `VehicleService.areAllDocumentsValid` әкімші UI-ды айналып өтсе де, **әрқашан `false` қайтарады**.
- **Түзету:** қолданылу мерзімі жоқ құжаттар (техпаспорт) үшін `expiryDate: Date?` өрісін міндетті емес ету немесе `vehicleRegistration` үшін `isExpired` мәнін тексермеу.

---

### 2.3. «Кеденде» (`atCustoms`) мәртебесіндегі тапсырыс жүргізушіде із-түзсіз жоғалады
Файл: `LogisticsApp/Views/DriverView.swift:26-36, 1017-1019`

- `DriverOrderDetailView` ішінде жүргізуші тапсырысты `"atCustoms"` мәртебесіне ауыстыра алады.
- Бірақ `assignedOrders` сүзгісі тек `($0.status == "inTransit" || $0.status == "accepted")` шартын, ал `completedOrders` тек `$0.status == "delivered"` шартын тексереді.
- **Салдары:** тапсырысты «Кеденде» мәртебесіне ауыстырғаннан кейін жүргізуші оны барлық қойындыдан жоғалтады және «Жеткізілді» мәртебесіне ауыстыру үшін қайта аша алмайды.
- **Түзету:** `"atCustoms"` мәнін `assignedOrders` құрамына қосу (ал дұрысы — есептелетін `isActive` қасиеті бар қатаң `enum OrderStatus` пайдалану).

---

### 2.4. Расталмаған жүргізуші тапсырыстарды қабылдай алады + Race Condition
Файлдар: `LogisticsApp/Views/DriverView.swift:42-46, 164-178`, `LogisticsApp/Services/OrderService.swift:144-156`

- Құжаттар расталмаса, `DriverView` тек `DocumentWarningBanner` баннерін көрсетеді, бірақ «Тапсырысты қабылдау» батырмасын басуға **тыйым салмайды**.
- `OrderService.assignOrderToDriver` транзакциясыз кәдімгі `updateData(...)` пайдаланады. Егер екі жүргізуші бір мезгілде «Тапсырысты қабылдау» батырмасын басса, екіншісі біріншісінің `driverId` мәнін еш хабарлаусыз қайта жазады.
- **Түзету:**
  1. UI ішінде тапсырыстарды қабылдауды бұғаттау + Firestore Rules / Cloud Functions жағында верификацияны тексеру.
  2. `assignOrderToDriver` функциясын `driverId == nil` және `status == "accepted"` шарттарын тексеретін `db.runTransaction { ... }` арқылы қайта жазу.

---

### 2.5. Жоба конфигурациясы мен Firebase инициализациясындағы қателер
Файлдар: `LogisticsApp.xcodeproj/project.pbxproj`, `GoogleService-Info.plist`, `LogisticsApp/LogisticsApp.swift`, `LogisticsApp/FirebaseManager.swift`

1. **`PRODUCT_BUNDLE_IDENTIFIER` сәйкессіздігі:**
   - `GoogleService-Info.plist:12` → `com.meirzhan.LogisticsApp`
   - `project.pbxproj:292` (Debug) → `kz.meirzhan.LogisticsApp` (**сәйкес келмейді!**)
   - `project.pbxproj:325` (Release) → `com.meirzhan.LogisticsApp`
2. **`IPHONEOS_DEPLOYMENT_TARGET` сәйкессіздігі:**
   - Жоба деңгейі (`project.pbxproj:203, 261`): `26.0`.
   - Таргет деңгейі (`project.pbxproj:286, 319`): `18.6` (iOS 16–18.5 пайдаланушыларын қамтымайды, жобаның API интерфейстері iOS 16/17 жүйесінде еш қиындықсыз жұмыс істесе де).
3. **Іске қосылғанда құлау қаупі және `FirebaseApp.configure()` функциясының екі рет шақырылуы:**
   - `LogisticsApp.swift:24` ішінде `@StateObject private var authService = AuthService()` `App` құрылған кезде инициализацияланады, ал `AuthService.init()` бірден `Firestore.firestore()` және `Auth.auth()` функцияларына жүгінеді — бұл `AppDelegate.didFinishLaunchingWithOptions` ішіндегі `FirebaseApp.configure()` шақырылуынан **бұрын** орындалуы мүмкін.
   - `FirebaseManager.swift:16` ішінде `FirebaseApp.configure()` функциясы `FirebaseApp.app() == nil` шартын тексермей қайта шақырылады, бұл `FirebaseManager.shared` нысанына жүгінгенде құлауға әкеледі. Ал `FirebaseManager` өзі еш жерде пайдаланылмайды — файлды жою немесе сервистерді құрғанға дейін оны инициализацияның бірыңғай нүктесі ретінде пайдалану керек.
4. **Коммитке енгізілген `GoogleService-Info.plist` және Firebase App Check болмауы:**
   - iOS API Key классикалық мағынада құпия болмаса да, Firestore ережелері қорғалмаған жағдайда кез келген адам жария репозиторийдегі `PROJECT_ID` және `API_KEY` мәндерін пайдалана алады. **Firebase App Check** қосу және dev/prod орталарына арналған конфигурацияларды бөлу ұсынылады.

---

## 3. Функционалдық қателер мен дәлсіздіктер (P1 — жақын арада түзету)

### 3.1. `ClientMainView` ішіндегі трек-нөмір бойынша іздеу жұмыс істемейді
Файлдар: `LogisticsApp/Views/ClientMainView.swift:266-275`, `LogisticsApp/Services/TrackingService.swift:163-172`

- Іздеу `trackingService.shipments` бойынша жүргізіледі, бірақ `TrackingService` — бос массиві бар ескі жергілікті сервис (`loadSampleData()` бос).
- Нақты тапсырыстар `OrderService` ішінде (Firestore) құрылады және сақталады.
- **Нәтиже:** клиент өз тапсырысын трек-нөмір бойынша **ешқашан** таба алмайды (әрқашан «Тапсырыс табылмады» ескертуі көрсетіледі).
- **Түзету:** `orderService.orders` ішінен іздеу (және/немесе қол жеткізу құқықтарын ескере отырып, Firestore жүйесіне `trackNumber` бойынша нақты сұрау орындау) және `ClientOrderDetailView` ашу.

### 3.2. Тапсырыстың қорытынды бағасы Firestore жүйесінде сақталмайды
Файлдар: `LogisticsApp/Views/NewOrderView.swift:214-258`, `LogisticsApp/Services/OrderService.swift:15-69`, `LogisticsApp/Views/DriverView.swift:589-599`

- Тапсырыс жасау экранында баға есептеледі (тарифтің базалық мөлшерлемесі + 500 ₸ сақтандыру + 1000 ₸ жеделдік), бірақ баға `Order` және Firestore жүйесіне **берілмейді және сақталмайды**.
- `ClientOrderDetailView` ішінде клиент өз тапсырысының құнын мүлде көрмейді.
- `DriverView` ішінде (`CompletedOrderCard.calculateEarnings()`) жүргізушінің табысы тек базалық тарифтің `60%` мөлшеріндегі қатаң кодталған мәнмен қайта есептеледі (қосымша қызметтерді, салмақты, қашықтықты және болашақтағы тариф өзгерістерін ескерместен).
- **Түзету:** `Order` моделіне `price: Double` (немесе `Int`), `currency: String`, `driverEarning: Double` өрістерін қосып, оларды сақтау (ал дұрысы — Cloud Function арқылы серверде тексеру/есептеу).

### 3.3. Құжат файлдарын жүктеу және қарау іске асырылмаған
Файлдар: `LogisticsApp/Services/StorageService.swift`, `LogisticsApp/Views/DocumentDetailView.swift:285`, `LogisticsApp/Views/AdminDashboardView.swift`

- `StorageService` толық жазылған, бірақ **еш жерде шақырылмайды**.
- `DocumentDetailView.swift:285` ішінде `fileURL: nil` беріледі — жүргізуші құжаттың фотосын/сканын тіркей алмайды (`VehicleInfoView.swift:2` ішінде тіпті пайдаланылмайтын `import PhotosUI` болса да).
- `AdminDashboardView` ішінде әкімші құжаттарды фотоны/PDF файлды қарамай, тек мәтіндік өрістер бойынша тексереді.

### 3.4. `DocumentDetailView` және `VehicleInfoView` құжат формаларының қателері
- **Сәтті аяқталғаны туралы жалған хабарлама (`DocumentDetailView.swift:276-309`):** `saveDocument()` функциясы `VehicleInfoView` ішіндегі `Task { try await vehicleService.saveDocument(...) }` нәтижесін күтпестен, бірден синхронды түрде `isLoading = false` және `showSuccess = true` мәндерін орнатады. Желі/Firestore қатесі болғанда пайдаланушы «Сәтті сақталды!» хабарламасын көреді және экран жабылады.
- **Сақтандырудың бұзылған `Picker` элементі (`DocumentDetailView.swift:50, 151-154`):** бастапқы мәні `_insuranceType = ""`, ал таңдау элементінің тегтері — `"ОСАГО"` және `"КАСКО"`. Таңдау элементі қолмен ауыстырылмаса, `nil` сақталады.
- **Деректемелер валидациясының болмауы:** `canSave` тек `!documentNumber.isEmpty` шартын тексереді (`DocumentDetailView.swift:236-238`). ЖСН ұзындығы/пішімі (12 цифр), VIN (17 таңба), көлік жылы, сондай-ақ `issueDate <= expiryDate` шарты мен негізгі өрістердің міндетті толтырылуы тексерілмейді.
- **`VehicleInfoView` күйінің сәйкессіздігі:** жергілікті `@State private var vehicleInfo` `authService.currentUser?.vehicleInfo` өзгергенде реактивті түрде жаңартылмайды (мысалы, әкімші құжатты нақты уақытта мақұлдағанда немесе қабылдамағанда).
- **Қате `.alert` байланыстырылуы:** `DocumentDetailView.swift:135` және `VehicleInfoView.swift:106` ішіндегі `.alert("Қате", isPresented: .constant(errorMessage != nil))` — SwiftUI антипаттерні, оны `Binding(get:set:)` нұсқасымен ауыстыру керек.

### 3.5. Авторизация мен тіркелудегі қателер және аяқталмаған тұстар
Файлдар: `LoginView.swift`, `RegistrationView.swift`, `AuthService.swift`, `AuthValidation.swift`

- **UI ішіндегі артық элементтер мен қателер:**
  - `LoginView.swift:18`: `Text("# Login")` — Markdown тақырыбының қалдығы.
  - `LoginView.swift:22`: `"Сөлем!"` орнына `"Сәлем!"`.
  - `LoginView.swift:30` және `ClientMainView.swift:42`: `"кадағалаңыз"` / `"кадағалау"` орнына `"қадағалаңыз"` / `"қадағалау"`.
  - `LoginView.swift:106-112`: `"Жүйеден шығу (тест)"` жөндеу батырмасы кодта қалып қойған.
- **Кіру экранындағы пайдасыз рөл ауыстырғышы (`LoginView.swift:9, 39-43`):** `selectedUserType` (Клиент / Жүргізуші) кіру кезінде еш жерде пайдаланылмайды және пайдаланушыны тек шатастырады (оның үстіне үшінші `admin` рөлі бар).
- **Сәттілік хабарламасының қызыл түспен көрсетілуі (`LoginView.swift:120`):** тіркелгеннен кейін `"Тіркелу сәтті аяқталды! Енді кіріңіз."` `errorMessage` ішіне жазылып, қызыл түспен көрсетіледі (`.foregroundColor(.red)`).
- **Құпиясөзді қалпына келтіру («Құпия сөзді ұмыттыңыз ба?»)** және құпиясөздің көрінуін ауыстырғыш жоқ.
- **«Жетім» аккаунт қаупі (`AuthService.swift:132-180`):** егер `Auth.auth().createUser` сәтті орындалып, ал `saveUserToFirestore` сәтсіз аяқталса, пайдаланушы Firebase Auth жүйесінде Firestore құжатынсыз қалады және қайта тіркеле де, кіре де алмайды. Жазу қатесі кезінде Firebase пайдаланушысын жою немесе алғашқы кіру кезінде профиль құру қажет.
- **`forceLogoutAfterRegistration` кезіндегі күйлер жарысы:** `createUser` орындалғаннан кейін бірден `authStateHandle` іске қосылып, әлі құрылмаған құжат үшін `fetchUserData` функциясын бастайды, содан кейін `forceLogoutAfterRegistration()` `signOut()` орындайды, ал одан кейін құпиясөз ашық күйінде кері шақыру арқылы `LoginView` ішіне беріледі. Профиль сәтті сақталғаннан кейін пайдаланушыны бірден авторизациялаған дұрыс (және қосымша `sendEmailVerification` жіберуге болады).
- **Тым қатаң құпиясөз ережесі (`AuthValidation.swift:118-122`):** `^[a-zA-Z0-9]+$` арнайы таңбаларға (оның ішінде iCloud Keychain AutoFill ішіндегі дефистерге) тыйым салады және тіпті `login` кезінде де тексеріледі, бұл сенімді құпиясөзі бар пайдаланушының кіруін бұғаттауы мүмкін.
- **Телефон нөмірін дәл емес пішімдеу (`RegistrationView.swift:165, 180`):** `"+7\(phone.dropFirst(1))"` пайдаланушы қате префикс енгізсе де, бірінші цифрды еш хабарлаусыз `+7` мәніне ауыстырады, ал `AuthValidation` ішіндегі `isValidPhone` Қазақстан пішімін (`+7 7XX...`) тексермейді.
- **Әр іске қосылған сайын жоқ `test` коллекциясына артық жазу (`AuthService.swift:20, 273-284`):** `checkFirebaseConnection()` `test/connection` ішіне жазуға тырысады, бұл әрқашан құқық қатесімен аяқталып, артық желілік трафик тудырады.

### 3.6. UI ішіндегі жұмыс істемейтін батырмалар, уақытша шешімдер және логикалық дәлсіздіктер
- `ClientMainView.swift:175-177`: `"Барлығын көру (\(completedOrders.count))"` батырмасы ештеңе істемейді — аяқталған 3 тапсырыстан артық тарихты ашу мүмкін емес.
- `ClientMainView.swift:200-205` және `DriverView.swift:118-120`: `"Жеке кабинет"` және `"Баптаулар"` мәзір тармақтары — бос тұйықтауыштар.
- `TariffsView.swift:143-146`: `"Таңдау"` батырмасы тек `print(...)` орындайды және таңдалған тарифті `NewOrderView` ішіне бермейді.
- `NewOrderView.swift:207-212`: қалалары бірдей тапсырыс жасауға болады (`Алматы → Алматы`) — `fromAddress != toAddress` тексеруі жоқ.
- `NewOrderView.swift:265-267`: форманы `DispatchQueue.main.asyncAfter(deadline: .now() + 2)` арқылы тазалау ескерту ашық тұрғанда таймер бойынша іске қосылады — бұл ашық ескерту мәтінінің өзінде `selectedTariff` мәнін бастапқы күйге қайтара алады!
- `DriverView.swift:13, 226`: `isOnDuty` ауыстырғышы («Жұмыс режимінде» / «Демалыста») тек жергілікті `@State` ішінде болады, қайта іске қосылғанда бастапқы күйге қайтады, Firestore жүйесінде сақталмайды және тапсырыстардың қолжетімділігіне еш әсер етпейді.
- `ClientMainView.swift:236-240`: `if let order = selectedOrderForMap` тексеруі бар `.sheet(isPresented: $showRouteMap)` — sheet алғаш ашылғанда бос болуы мүмкін классикалық SwiftUI қатесі. `.sheet(item: $selectedOrderForMap)` пайдалану керек.
- `DriverView.swift:10-11` және `ClientMainView.swift:17-18`: пайдаланылмайтын `showOrderDetail` айнымалысы жарияланған.

### 3.7. Карталар, геолокация және сыртқы сілтемелер мәселелері
- **Жүргізушінің қатаң кодталған геолокациясы (`DriverView.swift:12`):** `driverLocation` әрқашан Алматы координаталарына (`43.2380, 76.8829`) тең, `CLLocationManager` қосылмаған.
- **Картада маршрут сызығы жоқ:** `RouteMapView`, `OrderRouteMapView` және `DriverMapViewNew` ішінде `MapPolyline` / `MKDirections` қолданылмай, тек қала маркерлері көрсетіледі.
- **Картадағы түйреуіштердің жыпылықтауы:** `RouteAnnotation`, `RouteAnnotationItem`, `DriverMapAnnotationNew` есептелетін қасиеттердің (`routeAnnotations`, `mapAnnotations`) ішінде `let id = UUID()` жасайды. SwiftUI View әр жаңартылған сайын түйреуіштер қайта жасалады.
- **Координаталарды регистрге сезімтал іздеу:** `OrderRouteMapView.swift:503-504` және `DriverView.swift:695` `CitiesDatabase.getCoordinate(cityName:)` орнына `cityCoordinates[address]` мәніне тікелей жүгінеді.
- **`Info.plist` кілттерінің болмауы:** `NSLocationWhenInUseUsageDescription` (GPS үшін қажет болады) және `LSApplicationQueriesSchemes` (WhatsApp / 2ГИС / қоңыраулар үшін `canOpenURL` дұрыс тексерілуі үшін) жоқ.
- **`tel://` ішіндегі нөмірлерді өңдеу қателері:** `ContactCourierView.swift:160` және `DriverShipmentDetailView.swift:404` ішінде `+` белгісі жойылады (`tel://77771234567`), бұл iOS жүйесінде халықаралық нөмірлерді теруді бұзуы мүмкін.

### 3.8. Толығымен бұзылған қараңғы тақырып (Dark Mode)
Барлық дерлік экранда (`ClientMainView`, `DriverView`, `AdminDashboardView`, `VehicleInfoView`, `MapView`, `TariffsView`, `CityAutocompleteField`, `Components`, `ShipmentDetailView`, `DriverShipmentDetailView`) карточкалардың фоны үшін `.background(Color.white)` қатаң бекітілген, ал мәтін жүйелік `.primary` мәнін пайдаланады (ол Dark Mode режимінде ақ түске айналады).  
**Нәтиже:** iOS жүйесінің қараңғы тақырыбында карточкалар ақ мәтінімен бірге ақ болып қалады — интерфейсті оқу мүмкін емес.  
**Түзету:** `Color.white` мәнін `Color(.secondarySystemGroupedBackground)` немесе `Color(.systemBackground)` мәніне ауыстыру.

---

## 4. Архитектуралық мәселелер және код сапасы (P2)

### 4.1. Деректердің екі параллель қабаты және ~1 500+ жол өлі код
Жобада жаңа нұсқаның (Firebase) жанында алдыңғы нұсқаның іздері (жергілікті моктар) қалған:

| Ескірген қабат (Firebase жүйесімен байланыспаған) | Жаңа қабат (Firebase) |
|---|---|
| `TrackingService.swift` (түсініктемеге айналдырылған 157 жол кодты қоса алғанда!) | `OrderService.swift` |
| `Shipment`, `ShipmentDetails`, `ContactInfo`, `PackageInfo`, `PaymentInfo` (`Models.swift`) | `Order` (`OrderService.swift`) |
| `ShipmentCard` (`Data Models/Components.swift`) | `ClientOrderCard` (`ClientMainView.swift`) |
| `ShipmentDetailView.swift` (салмақ/баға трек префиксі бойынша болжанады!) | `ClientOrderDetailView` (`ClientMainView.swift`) |
| `DriverShipmentDetailView.swift` (546 жол — еш жерде шақырылмайды) | `DriverOrderDetailView` (`DriverView.swift`) |
| `ContactCourierView.swift` (378 жол — жалған «Аслан Курьеров», еш жерде шақырылмайды) | `ClientOrderDetailView` ішіндегі қоңырау/WhatsApp батырмалары |
| `RouteMapView.swift` | `OrderRouteMapView` (`ClientMainView.swift`) |
| `FirebaseTestView.swift`, `TestDataManager.swift` | Негізгі таргеттегі жөндеу файлдары |
| `Assets.xcassets/VehicleInfoView.dataset/VehicleInfoView.swift` | Asset Catalog ішіндегі View ескі компиляцияланбайтын көшірмесі! |

**Ұсыныс:** өлі кодты жою және модельдерді бірыңғай таза `Order` домендік моделіне біріктіру (`OrderService.swift` файлынан `Models/Order.swift` файлына, ал `DocumentType` түрін `VehicleInfoView.swift` файлынан `Models/Document.swift` файлына көшіру).

### 4.2. Архитектураның (MVVM) болмауы және «God Views»
- `DriverView.swift` — **1 157 жол** (бір файлда 13 құрылым бар!).
- `ClientMainView.swift` — **1 034 жол** (бір файлда 8 құрылым бар!).
- `VehicleInfoView.swift` — **470 жол**.
- Желілік логика, бизнес-ережелер, күндерді/телефондарды пішімдеу, валидация және UI `View` ішінде араласып кеткен.
- Тәуелділіктердің бірыңғай контейнері жоқ: `NewOrderView`, `ClientMainView` және `DriverView` жеке `OrderService` даналарын жасайды.

### 4.3. Кодтың жаппай қайталануы
- **Тапсырыс мәртебелері** (`statusText`, `statusColor`, `statusIcon`) әртүрлі View ішінде 5+ рет қайталанған. Олар бір `enum OrderStatus: String, Codable, CaseIterable` қасиеттері болуы керек.
- **`DateFormatter`** 7 файлда әр шақыру сайын қайта жасалады (ал `Extensions.swift` мүлде пайдаланылмайды!). `DateFormatter` құру — ресурсты көп қажет ететін операция; бір `static let` пішімдегішін немесе iOS 15+ жүйесіне кіріктірілген `Date.FormatStyle` пайдалану керек.
- **Қоңырау және WhatsApp** нөмірді тазалаудың әртүрлі логикасымен 4 рет қайталанған. Оларды `ContactActionService` / `PhoneFormatter` құрамына шығару керек.
- **Тарифтер** (`let tariffs = [...]`) `NewOrderView.swift` және `TariffsView.swift` файлдарына көшірілген. Оларды бірыңғай дереккөзге (содан кейін Firestore жүйесіне) шығару керек.
- **Компонент атауларының қайшылықтары:** `DetailRow` vs `DetailRowClient`, `InfoRow` (екі файлда), `ContactInfoRow` vs `CourierContactInfoRow`, `*New` жұрнақтары (`CurrentDeliveriesViewNew`, `DriverMapViewNew`).

### 4.4. Firestore және модельдермен жұмыстың осалдығы
- `FirebaseFirestore` ішіндегі кіріктірілген `Codable` қолдауының (`document.data(as: Order.self)`, `setData(from: order)`, `@DocumentID`) орнына **сөздіктерді қолмен талдау** (`fromDictionary` / `orderToDict` / `documentInfoToDict`).
- **Сандарды талдау кезінде тапсырыстардың жоғалу ықтималдығы:** `OrderService.swift:268` ішінде `dict["weight"] as? Double` қолданылады. Егер Firestore жүйесінде бүтін сан (`NSNumber`/`Int`) жазылса, `Double` түріне келтіру `nil` қайтарады да, тапсырыс `compactMap` арқылы еш хабарлаусыз сүзгіден шығарылып қалады.
- **Дерекқордағы локализацияланған жолдар:** `packageType` (`"Орташа пакет"`) және `tariffType` (`"Экспресс"`) Firestore жүйесінде тұрақты кілттердің (`"medium"`, `"express"`) орнына қазақша мәтін ретінде сақталады. Бұл қалыпты көптілділікті мүмкін етпейді және тұжырымдар өзгергенде есептеулерді бұзады.
- **Қателерді өңдеу және көпағындылық:**
  - `OrderService` және `DriverView` қателерді `print(...)` арқылы «жұтып қояды» — желі/құқық ақаулары кезінде пайдаланушы кері байланыс алмайды.
  - `OrderService.swift:88, 112, 136` ішінде `@Published var orders` жаңартылуы негізгі ағында орындалатынына кепілдік жоқ (`AuthService` және `AdminService` жағдайынан өзгеше). Барлық `ObservableObject` сервистері/ViewModel үшін `@MainActor` белгісін айқын қойған жөн.
- **Дербес деректерді журналға жазу:** `AuthService.swift:84` пайдаланушы құжатының толық сөздігін (email, телефон, ЖСН, құжат нөмірлері) `print` арқылы шығарады. Жеке деректерді бүркемелейтін (`.private`) `os.Logger` жүйесіне көшу керек.

### 4.5. Ескірген (Deprecated) SwiftUI / MapKit API интерфейстері
iOS 18.6 таргетінде жоба iOS 13–15 кезеңіндегі ескірген құрылымдарды пайдаланады:
- `NavigationView` → `NavigationStack` нұсқасына ауыстыру.
- `.navigationBarItems(...)` / `.navigationBarTitle(...)` → `.toolbar` және `.navigationTitle` нұсқаларына ауыстыру.
- `@Environment(\.presentationMode)` → `@Environment(\.dismiss)` нұсқасына ауыстыру.
- `.actionSheet(...)` → `.confirmationDialog(...)` нұсқасына ауыстыру.
- `Map(coordinateRegion:annotationItems:)` → жаңа MapKit SwiftUI API нұсқасына (`Map(position:)` + `Marker` / `Annotation` + `MapPolyline`) ауыстыру.
- `.onChange(of:) { newValue in }` → екі параметрлі `.onChange(of:) { _, newValue in }` нұсқасына ауыстыру.

### 4.6. Тілдердің араласуы және локализацияның болмауы
- Клиент пен жүргізуші интерфейстері қазақ тілінде (қателермен және `Трек-номер`, `Статус`, `Техосмотр`, `Двигатель нөмірі` сияқты орысша қосындылармен).
- Әкімші панелі (`AdminDashboardView`, `AdminService`) толығымен орыс тілінде.
- Қателердің бір бөлігі өңделмеген ағылшынша `error.localizedDescription` түрінде шығарылады.
- Жобада `Localizable.xcstrings` (String Catalog) жасалмаған, бірақ `LOCALIZATION_PREFERS_STRING_CATALOGS = YES` қосулы.

### 4.7. Тесттер мен CI/CD болмауы
- `LogisticsApp.xcodeproj` ішінде тест таргеттері (`LogisticsAppTests`, `LogisticsAppUITests`) жоқ — **0 автоматты тест**.
- Құрастыруды, тесттерді және линтингті (`SwiftLint`) тексеруге арналған GitHub Actions жоқ.

---

## 5. Нені күшейтіп, қосуды ұсынамын

### Өнімді жақсарту (құндылығы жоғары мүмкіндіктер)
1. **Жүргізуші құжаттарын толық жүктеу және тексеру:**
   - `StorageService` жүйесіне жүктемес бұрын суреттерді автоматты түрде сыға отырып, `DocumentDetailView` ішінде фото (камера / `PhotosPicker` арқылы галерея) және PDF (`fileImporter`) тіркеу.
   - Жүктелген скандарды/фотоларды `AdminDashboardView` ішінде үлкейтіп қарау.
   - Құжат мерзімі аяқталуына 30 / 7 / 1 күн қалғанда жүргізушіге автоматты еске салғыштар жіберу (және мерзімі аяқталғанда желіге шығуын автоматты бұғаттау).
2. **Нақты GPS-трекинг және толық навигация:**
   - Жүргізуші үшін `CLLocationManager` қосу (`isOnDuty` белсенді болғанда және тапсырысты орындау кезінде), координаталарды Firestore / Realtime Database жүйесіне мерзімді түрде жіберу.
   - Клиенттің картасында курьердің нақты орналасқан жерін көрсету және `MKDirections` + `MapPolyline` арқылы маршрутты/ETA есептеу (сондай-ақ 2ГИС / Apple Maps / Yandex Navigator ішінде ашу батырмасы).
   - Статикалық тізімдегі қалалардың орталықтарын ғана емес, нақты мекенжайларды (көше, үй) геокодтау.
3. **Push хабарламалары (Firebase Cloud Messaging + Cloud Functions):**
   - Клиентке: жүргізуші тапсырысты қабылдады, мәртебе өзгерді (`inTransit`, `atCustoms`, `delivered`), курьер жақын жерде.
   - Жүргізушіге: жақын жерде жаңа қолжетімді тапсырыс бар, құжатты әкімші тексеруінің нәтижесі (мақұлданды/себебі көрсетіліп қабылданбады).
   - Әкімшіге: тексеруге жаңа құжат түсті.
4. **Ашық баға белгілеу, төлем және жүргізушінің әмияны:**
   - Динамикалық баға калькуляторы: базалық тариф + салмақ + қалалар арасындағы қашықтық + қосымша қызметтер, бағаны серверде бекіту (Cloud Function).
   - Төлем мәртебелері (картамен / Apple Pay / Kaspi QR / алған кезде қолма-қол төлеу).
   - Жүргізушіге арналған «Табыс және статистика» бөлімі (күн/апта/ай бойынша, орындалған тапсырыстар саны).
5. **Клиент пен жүргізуші UX-ін аяқтау:**
   - **Клиенттің тапсырыстан бас тартуы** (`firestore.rules` ішінде `status == 'cancelled' үшін ереже жазылған, бірақ UI ішінде бас тарту батырмасы жоқ!).
   - **Жеткізуді растау (Proof of Delivery):** жеткізілген сәлемдеменің фотосы немесе алушының бір реттік PIN/QR коды.
   - Әр кезеңнің нақты күні/уақыты көрсетілген **мәртебелер тарихы (Timeline)**.
   - **Профиль және баптаулар экраны** (атты/телефонды өңдеу, KZ/RU/EN тілін ауыстыру, құпиясөзді қалпына келтіру, аккаунтты жою — **App Store Review Guidelines 5.1.1(v) міндетті талабы!**).
   - Жеткізу аяқталғаннан кейінгі **рейтинг және пікірлер** (`firestore.rules` ішінде `reviews` үшін бастапқы құрылым бар).
   - Тапсырыс бойынша клиент ↔ жүргізуші арасындағы **ішкі чат** (WhatsApp жүйесіне мәжбүрлі өтудің орнына).
   - Жүргізушіге қолжетімді тапсырыстарды **сүзу және сұрыптау** (жөнелту/жеткізу қаласы, салмақ, жеделдік, тариф бойынша).
6. **Әкімші панелін күшейту:**
   - Қойындылар: *Тексерудегі құжаттар*, *Барлық тапсырыстар* (жүргізушіні қолмен қайта тағайындау немесе тапсырыстан бас тарту мүмкіндігімен), *Пайдаланушылар* (бұғаттау/бұғаттан шығару), *Тарифтер мен бөлімшелер* (қосымшадағы қатаң кодтаудың орнына Firestore арқылы басқару), *Базалық аналитика*.
   - Жүргізушілерді верификация мәртебесі бойынша сүзу (күтуде / қабылданбады / мақұлданды) және іздеу.

### Техникалық күшейту
- **MVVM + Repository / Service Protocols нұсқасына көшу** (тесттеуге қолайлы болуы үшін тәуелділіктерді протоколдар арқылы енгізу).
- Маңызды операцияларға арналған **Cloud Functions (TypeScript)**: тапсырыс бағасын есептеу және бекіту, тапсырысты атомарлық қабылдау, Push хабарламаларының триггерлері, бірегей трек-нөмір жасау, әкімші құқықтарын **Firebase Custom Claims** арқылы тексеру (`firestore.rules` ішіндегі ақшаға түсетін және әр сұрауды баяулататын артық `get()` орнына!).
- **Firebase Crashlytics** және құрылымдалған журналдау (`os.Logger`).
- **Офлайн индикаторы (`NWPathMonitor`)** және әр экрандағы дұрыс `loading / empty / error` күйлері.
- **`Localizable.xcstrings` арқылы локализация** (KZ, RU, EN).
- **Dark Mode және Dynamic Type қолдауы** (қолжетімділік).

---

## 6. Әрі қарай дамыту жоспары (Roadmap)

### 1-кезең: Тұрақтандыру, қауіпсіздік және кедергілерді түзету (1–2 апта)
*Мақсат: негізгі сценарийлер сенімді жұмыс істеуі үшін барлық сыни қателер мен қауіпсіздік осалдықтарын жою.*

- [ ] **Firestore & Storage қауіпсіздігі:**
  - `firestore.rules` файлын түзету (жоқ `driverId` мәнін, тапсырысты қабылдау кезінде `driver` рөлін тексеру, құжаттарды өздігінен растауға тыйым салу, `affectedKeys` шектеуі, жүргізушілердің PII деректерін қорғау, пайдаланылмайтын функцияларды тазалау).
  - `storage.rules` (құжаттарды тек иесінің өлшем/MIME түрі шектеуімен жүктеуі, тек иесі мен әкімшінің оқуы) және `firestore.indexes.json` қосу.
  - `OrderService.createOrder` ішінде `"driverId": NSNull()` мәнін айқын жазу.
  - `listenToAllOrders()` функциясын екі қауіпсіз сұрауға бөлу (қолжетімді + жүргізушінің тапсырыстары).
  - `assignOrderToDriver` функциясын Firestore Transaction жүйесіне көшіру + қабылдау алдында құжаттардың верификациясын тексеру.
- [ ] **Сыни қателерді түзету:**
  - Техпаспорт үшін `expiryDate` өрісін міндетті емес ету (мәңгілік мерзім өтуді түзету).
  - `DriverView` ішінде `"atCustoms"` мәнін `assignedOrders` құрамына қосу.
  - `ClientMainView` ішіндегі трек-нөмір бойынша іздеуді түзету (`OrderService` арқылы іздеу).
  - Тапсырыс бағасын `Order` / Firestore жүйесінде сақтау және оны клиент пен жүргізушіге көрсету.
  - `DocumentDetailView` түзету (нақты async `saveDocument`, `insuranceType` әдепкі мәні, ЖСН/VIN/күндер валидациясы).
  - `LoginView` / `RegistrationView` / `AuthService` түзету (`# Login`, артық `Picker`, жөндеу батырмасын, қателерді, `checkFirebaseConnection()` алып тастау, сәттілік хабарламасының түсін түзету, құпиясөз валидациясын жұмсарту, «Құпиясөзді ұмыттыңыз ба?» қосу, тіркелу кезінде профильді жазу ақауын өңдеу).
- [ ] **Xcode конфигурациясы:**
  - Debug/Release және `GoogleService-Info.plist` ішіндегі `PRODUCT_BUNDLE_IDENTIFIER` мәндерін синхрондау.
  - `IPHONEOS_DEPLOYMENT_TARGET` мәнін төмендету және сәйкестендіру (мысалы, `17.0`).
  - `FirebaseManager.swift` файлын жою және `AuthService` инициализациясынан бұрын `FirebaseApp.configure()` шақырылуын қамтамасыз ету.

### 2-кезең: Архитектураны рефакторингтеу, тазалау және UI жетілдіру (2 апта)
*Мақсат: техникалық қарыздан арылып, кодты масштабталатын ету.*

- [ ] Өлі кодты жою (`TrackingService`, `DriverShipmentDetailView`, `ContactCourierView`, `ShipmentDetailView`, `RouteMapView`, `FirebaseTestView`, `TestDataManager`, `Assets.xcassets/VehicleInfoView.dataset`).
- [ ] Бірыңғай модельдерді (`Models/Order.swift`, `Models/OrderStatus.swift`, `Models/Tariff.swift`, `Models/Document.swift`) бөлу және барлық enum үшін тұрақты ағылшынша кілттерді қолданып, Firestore жүйесін `Codable` (`@DocumentID`) нұсқасына көшіру.
- [ ] `ClientMainView` және `DriverView` құрылымдарын жеке экрандарға, қайта пайдаланылатын компоненттерге (`Components/`) және `@MainActor` бар `ViewModel` нұсқаларына бөлу.
- [ ] Ортақ утилиталарды шығару: `Formatters.swift` (қайта пайдаланылатын `DateFormatter`/`NumberFormatter`), `ContactHelper.swift` (қоңырау/WhatsApp/SMS).
- [ ] Dark Mode режимін түзету (барлық `Color.white` мәндерін семантикалық түстерге ауыстыру), deprecated SwiftUI/MapKit API интерфейстерінен заманауи нұсқаларға (`NavigationStack`, `.toolbar`, `@Environment(\.dismiss)`, `.confirmationDialog`, жаңа `Map`) көшу.
- [ ] `Localizable.xcstrings` (KZ / RU / EN) қосу және барлық экранды (әкімші панелі мен қателерді қоса алғанда) аудару.
- [ ] `LogisticsAppTests` таргетін (`AuthValidation`, баға есептеу, мәртебелердің ауысуы, модельдерді талдау, `CitiesDatabase`, `TwoGISRouteService` үшін unit-тесттер) және базалық CI қосу.

### 3-кезең: MVP 2.0 үшін негізгі өнім мүмкіндіктері (3–4 апта)
*Мақсат: прототипті толыққанды логистикалық өнімге айналдыру.*

- [ ] `DocumentDetailView` ішінде `StorageService` қосу (фото/PDF жүктеу) және `AdminDashboardView` ішінде скандарды қарау.
- [ ] «Жеке кабинет» (профильді өңдеу + **App Store үшін аккаунтты жою**) және «Баптаулар» (тіл, тақырып, хабарламалар) экрандарын іске асыру.
- [ ] Клиенттің тапсырыстан бас тартуын, барлық аяқталған тапсырыстар тарихын («Барлығын көру») және `TariffsView` ішінен тарифті таңдап, `NewOrderView` экранына өтуді іске асыру.
- [ ] `CLLocationManager`, жүргізушінің нақты орнын, `isOnDuty` мәртебесін Firestore жүйесінде сақтауды және маршрут сызығын салуды (`MapPolyline` / `MKDirections`) қосу.
- [ ] Push хабарламаларын (FCM) және базалық Firebase Cloud Functions функцияларын (мәртебе триггерлері, верификация, бағаны серверде есептеу) енгізу.
- [ ] Жүргізушінің рейтингін/пікірлерін, жүргізуші үшін тапсырыстарды сүзуді және тапсырыс мәртебесінің өзгеру тарихын (Timeline) қосу.

### 4-кезең: Масштабтау және App Store релизіне дайындық (3–4 апта)
*Мақсат: нақты пайдаланушыларға және коммерциялық пайдалануға дайын болу.*

- [ ] Төлем провайдерін (Kaspi / FreedomPay / Apple Pay) және жүргізушілердің табысын/төлемдерін есепке алуды интеграциялау.
- [ ] Proof of Delivery (табыстауды растау фотосы/қолы немесе OTP коды) және PDF жүкқұжаты/чек.
- [ ] 35 қала тізімінің орнына «есіктен есікке дейінгі» мекенжайларды толық геокодтау (2ГИС API / MapKit `MKLocalSearch`).
- [ ] Кеңейтілген әкімші панелі (тапсырыстарды, тарифтерді, кеңселерді басқару, аналитика, Firebase Custom Claims).
- [ ] Firebase App Check, Crashlytics, Analytics, сыни сценарийлердің UI тесттерін және App Store Review Guidelines талаптарына сәйкестік аудитін қосу.

---

## 7. Басымдықтардың қысқаша чек-парағы (ертең неден бастау керек)

1. `firestore.rules` файлын түзету + `driverId` үшін `NSNull()` қосу + `listenToAllOrders()` сұрауын бөлу (әйтпесе дерекқор не қауіпсіз емес, не жұмыс істемейді).
2. Техпаспорттың `expiryDate` қатесін және `atCustoms` мәртебесінің жоғалуын түзету.
3. Жүргізуші тапсырысты қабылдағанда транзакцияны және құжаттар верификациясын тексеруді қосу.
4. `ClientMainView` ішіндегі трек-нөмір бойынша іздеуді түзету және бағаны `Order` ішінде сақтау.
5. `PRODUCT_BUNDLE_IDENTIFIER` мәндерін сәйкестендіру және өлі кодты (`TrackingService` және ескі View) жою.

<!-- terms:start -->

## Терминдер

| Термин | Түсіндірмесі |
|---|---|
| **2GIS** | карта және ұйымдар анықтамалығы қызметі |
| **ADR (Architecture Decision Record)** | архитектуралық шешім жазбасы: контекст, нұсқалар, таңдау, салдар |
| **API** | бағдарламалық интерфейс: бір бағдарламаның екіншісіне жүгіну тәсілі |
| **Auth (Supabase Auth)** | пайдаланушыларды тіркеу және кіргізу |
| **CD (Continuous Delivery)** | үздіксіз жеткізу: тексерілген өзгеріс кез келген сәтте шығаруға дайын |
| **CI (Continuous Integration)** | үздіксіз интеграция: әр өзгеріс автоматты түрде жиналып тексеріледі |
| **Code review (ревью)** | біріктіруге дейін өзгерісті басқа адамның тексеруі |
| **Deploy (жайғастыру)** | жаңа нұсқаны жұмыс не тест ортасына орнату |
| **FCM (Firebase Cloud Messaging)** | Google push-хабарлама қызметі |
| **Firebase** | Google бұлттық платформасы; жобада Supabase-ке өткенге дейін қолданылған |
| **Git / GitHub** | Git — нұсқаларды басқару жүйесі; GitHub — репозиторийлерді сақтау және бірлесіп жұмыс істеу сайты |
| **GitHub Actions** | GitHub-қа кірістірілген автоматты тексерулер мен тапсырмаларды іске қосу |
| **GPS** | спутник арқылы орынды анықтау |
| **ID** | идентификатор — жазбаның бірегей белгісі |
| **iOS** | iPhone-ның операциялық жүйесі |
| **MapKit** | карта мен маршрутқа арналған Apple фреймворкі |
| **Markdown** | мәтіндік құжаттарды белгілеудің қарапайым тілі (.md) |
| **MIME** | файл түрінің белгісі, мысалы image/jpeg |
| **MVP (Minimum Viable Product)** | пайдаланушыға беріп, идеяны тексеруге болатын өнімнің ең шағын нұсқасы |
| **MVVM** | интерфейс архитектурасы: Model — View — ViewModel |
| **OTP** | бір реттік растау коды |
| **P0, P1, P2, P3** | басымдық: P0 — сыни, әрі қарай кемиді |
| **PDF / JPEG / PNG** | файл пішімдері: құжат және суреттің екі түрі |
| **PII** | адамды анықтауға болатын дербес деректер |
| **Production (prod)** | нақты пайдаланушылары бар жұмыс ортасы |
| **QR / PIN** | QR — сканерленетін графикалық код; PIN — қысқа сандық код |
| **README** | жоба не бума сипатталған бірінші файл |
| **Release (релиз)** | өнімнің нақты нұсқасын шығару |
| **Storage (Supabase Storage)** | файлдар қоймасы, мысалы құжат фотолары |
| **Supabase** | PostgreSQL негізіндегі бұлттық қызмет: дерекқор, пайдаланушы кіруі, файл қоймасы |
| **Swift / SwiftUI** | қосымша жазылған Apple тілі мен интерфейс фреймворкі |
| **SwiftLint** | Swift кодының стилі мен жиі қателерін тексеру құралы |
| **UI** | пайдаланушы интерфейсі: экрандар мен басқару элементтері |
| **UUID** | бірегей 128 биттік идентификатор |
| **UX** | пайдаланушы тәжірибесі: міндетті шешудің қаншалықты ыңғайлы екені |
| **VIN** | көліктің сәйкестендіру нөмірі |
| **Xcode** | Apple әзірлеу ортасы |
| **ЖИ** | жасанды интеллект |
| **ЖСН** | ҚР азаматының жеке сәйкестендіру нөмірі |
| **ОСАГО / КАСКО** | жүргізуші жауапкершілігін міндетті сақтандыру / көлікті ерікті сақтандыру |

<!-- terms:end -->
