import SwiftUI
import SwiftData
import CoreLocation

/// Режим для автоматических скриншотов в CI: приложение запускается с `-shot <экран>`
/// и сразу показывает нужный экран на демо-данных.
enum ShotMode {
    static var scene: String? { UserDefaults.standard.string(forKey: "shot") }
    static var petTab: Int { UserDefaults.standard.integer(forKey: "shotTab") }
    static var active: Bool { scene != nil }
}

struct ShotRootView: View {
    let scene: String
    @Query(sort: \Pet.sortOrder) private var pets: [Pet]

    var body: some View {
        if scene == "root" {
            RootTabView()
        } else {
            NavigationStack { content }
        }
    }

    @ViewBuilder
    private var content: some View {
        switch scene {
        case "countdowns": CountdownsView().warmScreen()
        case "watchlist": WatchlistView().warmScreen()
        case "shopping": ShoppingHomeView().warmScreen()
        case "trips": TripsView().warmScreen()
        case "ideas": IdeasBoardView().warmScreen()
        case "library": LibraryView().warmScreen()
        case "crm": CRMView().warmScreen()
        case "wishlist": WishlistView().warmScreen()
        case "focus": FocusTimerView().warmScreen()
        case "achievements": AchievementsView().warmScreen()
        case "today":
            DashboardView()
        case "habits":
            HabitsTodayView().warmScreen()
        case "calendar":
            MonthCalendarView().warmScreen()
        case "matrix":
            EisenhowerView().warmScreen()
        case "capture":
            CaptureView().warmScreen()
        case "tabsettings":
            TabBarSettingsView().warmScreen()
        case "birthdays":
            BirthdaysView()
        case "lasttime":
            LastTimeView()
        case "walks":
            NavigationStack { WalksView() }
        case "weight":
            NavigationStack { WeightView().warmScreen() }
        case "water":
            WaterView()
        case "steps":
            StepsView()
        case "habitstats":
            HabitStatsView(habit: ShotSeeder.statsHabit())
        case "reschedule":
            RescheduleSheet(task: TaskItem(title: "Позвонить в сервис", date: .now)) {}
        case "weekstart":
            NavigationStack { WeekStartView().warmScreen() }
                .onAppear { UserDefaults.standard.set(1, forKey: "weekStart") }
        case "steps-awards":
            NavigationStack { StepsAwardsView() }
        case "wallpaper-focus":
            WallpaperSetupView().onAppear { UserDefaults.standard.set("focus", forKey: "wallpaperLayout") }
        case "wallpaper":
            WallpaperSetupView()
        case "personal":
            PersonalizationView()
        case "onboarding":
            OnboardingView()
        case "plan12":
            Plan12View().warmScreen()
        case "goals-year":
            NavigationStack { GoalsListView(initialScope: .year).warmScreen() }
        case "reminders":
            NavigationStack { RemindersImportView().warmScreen() }
        case "applecal":
            NavigationStack { CalendarSyncView().warmScreen() }
        case "shifts":
            NavigationStack { ShiftScheduleView().warmScreen() }
                .onAppear { UserDefaults.standard.set("cycle", forKey: "shiftMode"); UserDefaults.standard.set(2, forKey: "shiftWork"); UserDefaults.standard.set(2, forKey: "shiftOff") }
        case "homeblocks":
            NavigationStack { HomeBlocksView().warmScreen() }
        case "notes":
            NavigationStack { NotesView().warmScreen() }
        case "notes-trash":
            NavigationStack { NotesTrashView().warmScreen() }
        case "yearreview":
            NavigationStack { YearReviewView().warmScreen() }
        case "diary":
            DiaryView().warmScreen()
        case "settings":
            SettingsView().warmScreen()
        case "set-appearance":
            AppearanceSettingsView().warmScreen()
        case "set-reminders":
            TaskRemindersSettingsView().warmScreen()
        case "templates":
            TaskTemplatesView().warmScreen()
        case "trash":
            TaskTrashView().warmScreen()
        case "stats":
            TaskStatsView().warmScreen()
        case "backup":
            BackupView().warmScreen()
        case "storage":
            StorageView().warmScreen()
        case "life-cards":
            ScrollView { LifeCards().padding(DS.s16).padding(.top, 60) }.warmScreen()
        case "today-pets":
            ScrollView { PetTodayCard().padding(DS.s16).padding(.top, 60) }.warmScreen()
        case "pet-wizard":
            PetWizardView(nextOrder: 2)
        case "pet-walk-card":
            PetWalkSummaryView(result: ShotSeeder.sampleWalk)
        case "pet-walks":
            if let p = pets.first { PetWalksView(pet: p).warmScreen() }
        case "pet-care":
            if let p = pets.first { NavigationStack { PetRecordListView(pet: p, kind: .care).warmScreen() } }
        case "pet-vaccines":
            if let p = pets.first { NavigationStack { PetRecordListView(pet: p, kind: .vaccine).warmScreen() } }
        case "pet-feeding":
            if let p = pets.first { PetFeedingView(pet: p).warmScreen() }
        default:
            PetsHomeView().warmScreen()
        }
    }
}

@MainActor
enum ShotSeeder {
    /// Привычка с историей отметок для скриншота статистики.
    static func statsHabit() -> CustomHabit {
        let h = CustomHabit(title: "Читать 20 минут", icon: "book.fill", quote: "Каждый день по чуть-чуть")
        let cal = Calendar.current
        for off in 0..<100 where (off * 7 + off / 3) % 4 != 0 {
            if let d = cal.date(byAdding: .day, value: -off, to: .now) { h.toggle(on: d) }
        }
        return h
    }

    /// Нарисованное «фото» для скриншотов: закат над холмами.
    static func samplePhoto() -> Data? {
        let size = CGSize(width: 900, height: 600)
        let img = UIGraphicsImageRenderer(size: size).image { ctx in
            let cg = ctx.cgContext
            let colors = [UIColor(red: 0.98, green: 0.62, blue: 0.40, alpha: 1).cgColor,
                          UIColor(red: 0.55, green: 0.38, blue: 0.70, alpha: 1).cgColor]
            if let g = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors as CFArray, locations: [0, 1]) {
                cg.drawLinearGradient(g, start: .zero, end: CGPoint(x: 0, y: size.height), options: [])
            }
            UIColor(white: 1, alpha: 0.9).setFill()
            cg.fillEllipse(in: CGRect(x: 600, y: 150, width: 90, height: 90))
            UIColor(red: 0.20, green: 0.16, blue: 0.32, alpha: 1).setFill()
            let hills = UIBezierPath()
            hills.move(to: CGPoint(x: 0, y: 600))
            hills.addLine(to: CGPoint(x: 0, y: 430))
            hills.addCurve(to: CGPoint(x: 900, y: 450), controlPoint1: CGPoint(x: 250, y: 330), controlPoint2: CGPoint(x: 600, y: 540))
            hills.addLine(to: CGPoint(x: 900, y: 600))
            hills.close(); hills.fill()
        }
        return img.jpegData(compressionQuality: 0.8)
    }
    static func loop(scale: Double, phase: Double) -> [CLLocationCoordinate2D] {
        (0..<140).map { i in
            let t = Double(i) / 139 * 2 * Double.pi
            let r = 0.0011 * scale * (1 + 0.35 * sin(3 * t + phase))
            return CLLocationCoordinate2D(latitude: 44.4268 + r * sin(t) * 0.8, longitude: 26.1025 + r * cos(t) * 1.2)
        }
    }

    static var sampleWalk: PetWalkResult {
        PetWalkResult(names: ["Джек", "Сириус"], date: .now, minutes: 41, distance: 3120, coords: loop(scale: 1, phase: 0.4))
    }

    static func seedLife(_ c: ModelContext) {
        for (k, loops) in [(1, 1.0), (3, 1.6), (6, 0.7)] {
            let w = WalkRecord()
            w.date = Calendar.current.date(byAdding: .hour, value: -24 * k - 3, to: .now) ?? .now
            w.minutes = 25 + k * 6; w.distance = 1800 * loops + 400 * Double(k)
            let pts: [CLLocationCoordinate2D] = (0..<60).map { i in
                let t = Double(i) / 59 * 2 * .pi * loops
                return CLLocationCoordinate2D(latitude: 44.43 + 0.004 * sin(t) + 0.0006 * Double(i % 5), longitude: 26.10 + 0.006 * sin(t * 2) * 0.6 + 0.002 * cos(t))
            }
            w.routeData = PetRouteStore.encode(pts)
            c.insert(w)
        }
        for back in 0..<45 {
            let s = StepDay()
            let d = Calendar.current.date(byAdding: .day, value: -back, to: Calendar.current.startOfDay(for: .now)) ?? .now
            s.date = d; s.dayKey = DiaryEntry.key(for: d)
            s.steps = back == 20 ? 21_400 : [11_200, 12_400, 9_300, 10_800, 13_100, 10_200, 8_700][back % 7]
            s.distance = Double(s.steps) * 0.74
            c.insert(s)
        }
        for back in stride(from: 40, through: 0, by: -3) {
            let w = WeightEntry()
            w.date = Calendar.current.date(byAdding: .day, value: -back, to: .now) ?? .now
            w.kg = 84.6 - Double(40 - back) * 0.09 + [0.3, -0.2, 0.1, -0.1][back % 4]
            c.insert(w)
        }
        let have = (try? c.fetch(FetchDescriptor<Birthday>())) ?? []
        guard have.isEmpty else { return }
        let cal = Calendar.current
        func md(_ off: Int) -> (Int, Int) {
            let d = cal.date(byAdding: .day, value: off, to: .now) ?? .now
            return (cal.component(.day, from: d), cal.component(.month, from: d))
        }
        for (name, off, year) in [("Юлия", 1, 1996), ("Андрей", 6, 0), ("Мама", 19, 1968), ("Максим", 74, 1991), ("Ира", 210, 1999)] {
            let (d, m) = md(off)
            c.insert(Birthday(name: name, day: d, month: m, year: year))
        }
        let ago: [(String, String, Int, Int)] = [("Стрижка", "scissors", 64, 45), ("Дантист", "cross.case", 210, 180), ("Замена масла", "car", 40, 365), ("Уборка", "sparkles", 6, 14), ("Звонок маме", "phone", 3, 7)]
        for (title, icon, days, every) in ago {
            c.insert(LastTimeItem(title: title, icon: icon, lastDate: cal.date(byAdding: .day, value: -days, to: .now) ?? .now, remindEveryDays: every))
        }
        let drinks: [(DrinkKind, Int, Int)] = [(.water, 250, 8), (.coffee, 200, 9), (.water, 300, 11), (.tea, 300, 14), (.water, 250, 16)]
        for (kind, ml, hour) in drinks {
            let date = cal.date(bySettingHour: hour, minute: 10, second: 0, of: .now) ?? .now
            c.insert(WaterEntry(amount: ml, kind: kind.rawValue, date: min(date, .now)))
        }
        for off in 1...5 {
            let date = cal.date(bySettingHour: 12, minute: 0, second: 0, of: cal.date(byAdding: .day, value: -off, to: .now) ?? .now) ?? .now
            c.insert(WaterEntry(amount: 1100 + off * 170, kind: "water", date: date))
        }
        try? c.save()
    }

    static func seedTaskTools(_ c: ModelContext) {
        let have = (try? c.fetch(FetchDescriptor<TaskTemplate>())) ?? []
        guard have.isEmpty else { return }
        let cal0 = Calendar.current
        let yearGoals: [(String, Int, Int)] = [("Запустить курс и набрать 100 учеников", 5, 3), ("Открыть второй магазин", 4, 1), ("Выучить румынский до B1", 6, 2)]
        let careerArea = LifeArea(name: "Карьера", score: 7); careerArea.focus = "Курс и запуск платформы"
        let moneyArea = LifeArea(name: "Финансы", score: 6)
        let growthArea = LifeArea(name: "Развитие", score: 5)
        [careerArea, moneyArea, growthArea].forEach { c.insert($0) }
        for spec in yearGoals {
            let g = Goal(title: spec.0, status: .inProgress, scope: .year, isFocus: spec.0.hasPrefix("Запустить"))
            g.lifeArea = spec.0.hasPrefix("Запустить") ? careerArea : (spec.0.hasPrefix("Открыть") ? moneyArea : growthArea)
            g.deadline = cal0.date(from: DateComponents(year: cal0.component(.year, from: .now), month: 12, day: 31))
            c.insert(g)
            for k in 0..<spec.1 {
                let t = TaskItem(title: "Шаг \(k + 1)")
                t.goal = g
                if k < spec.2 { t.status = .complete }
                c.insert(t)
            }
        }
        let noteSpecs: [(String, String, String, Bool, Bool)] = [
            ("План запуска курса", "Три модуля, пробный урок бесплатно, запуск в феврале.", "Бизнес-мысли", true, true),
            ("Что дало энергию на неделе", "Прогулки с собаками, утренний час без телефона.", "Саморефлексия", false, false),
            ("Идея для видео", "Показать день в Бухаресте без монтажа, одним дублем.", "Вдохновение", false, false),
            ("Благодарность", "Дом, здоровье, работа, которая нравится.", "Ежедневная благодарность", true, false)
        ]
        for (i, spec) in noteSpecs.enumerated() {
            let n = Note(title: spec.0, body: spec.1, category: spec.2)
            n.isFavorite = spec.3; n.isPinned = spec.4
            n.createdAt = cal0.date(byAdding: .day, value: -i * 3, to: .now) ?? .now
            c.insert(n)
        }
        let gone = Note(title: "Старый черновик", body: "Не нужен.", category: "")
        gone.trashedAt = cal0.date(byAdding: .day, value: -4, to: .now)
        c.insert(gone)
        let diaryTexts = ["Сделал большую часть урока, вечером прогулка с собаками.", "", "Тяжёлый день, много созвонов, но вечером всё выровнялось.", "Запустил первую версию приложения на телефоне.", "Спокойный день дома."]
        for back in 0..<18 {
            let e = DiaryEntry()
            let dd = cal0.date(byAdding: .day, value: -back, to: .now) ?? .now
            e.date = dd; e.dayKey = DiaryEntry.key(for: dd)
            e.mood = [4, 3, 2, 5, 4, 3, 4][back % 7]
            e.text = diaryTexts[back % diaryTexts.count]
            if back == 0 { e.photo = ShotSeeder.samplePhoto() }
            c.insert(e)
        }
        for yearsBack in [1, 2] {
            let e = DiaryEntry()
            let dd = cal0.date(byAdding: .year, value: -yearsBack, to: .now) ?? .now
            e.date = dd; e.dayKey = DiaryEntry.key(for: dd)
            e.mood = yearsBack == 1 ? 5 : 3
            e.text = yearsBack == 1 ? "Прилетел в Бухарест, первый вечер в новом доме." : "Обычный рабочий день, начал вести заметки."
            if yearsBack == 1 { e.photo = ShotSeeder.samplePhoto() }
            c.insert(e)
        }
        let plan = Plan12()
        plan.title = "Запустить курс"
        plan.vision = "Через 12 недель курс записан, лендинг работает, первые 30 учеников прошли уроки."
        plan.startDate = Calendar.current.date(byAdding: .day, value: -24, to: .now) ?? .now
        plan.tactics = ["Записать два урока", "Три часа глубокой работы без телефона", "Опубликовать пост о курсе"]
        plan.checks = ["1|0", "1|1", "1|2", "2|0", "2|1", "3|0", "3|2", "4|0", "4|1"]
        plan.reviews = ["4|Уроки идут быстрее, мешали созвоны по вечерам."]
        c.insert(plan)
        let cal = Calendar.current
        let specs: [(String, Int, Bool, Int, [String])] = [
            ("Собрать чемодан в поездку", 0, false, 2, ["Документы и карты", "Зарядки", "Одежда по погоде", "Аптечка"]),
            ("Утренняя планёрка", 3, true, 0, []),
            ("Уборка перед гостями", 3 + 0, false, 1, ["Пропылесосить", "Протереть пыль", "Вынести мусор"])
        ]
        for (i, spec) in specs.enumerated() {
            let t = TaskTemplate()
            t.title = spec.0
            t.colorIndex = [1, 0, 3][i]
            t.hasTime = spec.2
            t.timeMinutes = 9 * 60 + 30
            t.priority = spec.3
            t.subtaskTitles = spec.4
            c.insert(t)
        }
        for (title, ago) in [("Позвонить родителям", 0), ("Оплатить интернет", 3)] {
            let tr = TrashedTask()
            tr.title = title
            tr.deletedAt = cal.date(byAdding: .day, value: -ago, to: .now) ?? .now
            c.insert(tr)
        }
        let lists = ["Входящие", "Работа", "Дом", "Входящие", "Здоровье"]
        for off in 0...20 {
            if off % 7 == 4 { continue }
            let n = 1 + (off * 5) % 4
            for k in 0..<n {
                let day = cal.date(byAdding: .day, value: -off, to: .now) ?? .now
                let hour = [8, 11, 14, 17, 20][(off + k * 2) % 5]
                let at = min(cal.date(bySettingHour: hour, minute: 10 + k * 7, second: 0, of: day) ?? day, .now)
                let task = TaskItem(title: "Готовая задача \(off)-\(k)", date: at)
                task.status = .complete
                task.listName = lists[(off + k) % lists.count]
                task.activity.append("\(Int(at.timeIntervalSince1970))|Выполнена")
                c.insert(task)
            }
        }
        try? c.save()
    }

    static func seed(_ c: ModelContext) {
        seedLife(c)
        seedTaskTools(c)
        let existing = (try? c.fetch(FetchDescriptor<Pet>())) ?? []
        guard existing.isEmpty else { return }
        let cal = Calendar.current
        func day(_ off: Int, _ h: Int = 9, _ m: Int = 0) -> Date {
            let base = cal.date(byAdding: .day, value: off, to: .now) ?? .now
            return cal.date(bySettingHour: h, minute: m, second: 0, of: base) ?? base
        }

        let jack = Pet(name: "Джек", species: "dog")
        jack.breed = "Гаванский бишон"
        jack.sex = "Мальчик"
        jack.birthDate = cal.date(byAdding: .year, value: -4, to: .now)
        jack.sortOrder = 0
        let sirius = Pet(name: "Сириус", species: "dog")
        sirius.breed = "Чихуахуа"
        sirius.sex = "Мальчик"
        sirius.birthDate = cal.date(byAdding: .year, value: -2, to: .now)
        sirius.sortOrder = 1
        sirius.colorIndex = 1
        c.insert(jack)
        c.insert(sirius)

        @discardableResult
        func rec(_ pet: Pet, _ kind: PetKind, _ date: Date, _ f: (PetRecord) -> Void = { _ in }) -> PetRecord {
            let r = PetRecord(petID: pet.id, kind: kind.rawValue, date: date)
            f(r)
            c.insert(r)
            return r
        }

        for i in 0..<6 {
            rec(jack, .weight, day(-150 + i * 30)) { $0.value = 5.2 + 0.12 * Double(i); $0.unit = "кг" }
        }

        var feeds: [PetRecord] = []
        for (t, h, m) in [("Завтрак", 8, 0), ("Обед", 13, 0), ("Ужин", 18, 0)] {
            feeds.append(rec(jack, .routine, day(-30, h, m)) {
                $0.title = t; $0.category = "Еда"; $0.value = 55; $0.unit = "г"; $0.repeatDays = 1; $0.tags = [PetCareLogic.autoTag]
            })
        }
        for (t, h, m) in [("Утренняя прогулка", 8, 30), ("Дневная прогулка", 14, 0), ("Вечерняя прогулка", 20, 0)] {
            rec(jack, .routine, day(-30, h, m)) {
                $0.title = t; $0.category = "Прогулка"; $0.value = 20; $0.unit = "мин"; $0.repeatDays = 1
            }
        }
        if let first = feeds.first {
            rec(jack, .routineLog, day(0, 8, 2)) {
                $0.extra = first.id.uuidString; $0.category = "Еда"; $0.value = 55; $0.title = "Завтрак"
            }
        }
        rec(jack, .food, .now) { $0.title = "Acana Light"; $0.value = 2400; $0.unit = "г"; $0.extra = "current" }

        let minutes: [Int: Double] = [-6: 22, -5: 35, -4: 28, -2: 41, -1: 30, 0: 25]
        for (off, mins) in minutes {
            rec(jack, .routineLog, day(off, 8, 40)) {
                $0.extra = "extra"; $0.category = "Прогулка"; $0.title = "Прогулка"
                $0.value = mins; $0.unit = "мин"; $0.distance = mins * 75
                $0.routeData = PetRouteStore.encode(loop(scale: 0.6 + mins / 60, phase: Double(off)))
            }
        }

        rec(jack, .vaccine, day(3)) { $0.title = "Бешенство"; $0.isDone = false }
        rec(jack, .reminder, day(-30)) {
            $0.title = "Капли от блох"; $0.category = "Профилактика"; $0.isDone = true
            $0.nextDate = day(-1); $0.repeatDays = 30
        }
        rec(jack, .reminder, day(-14)) {
            $0.title = "Чистка ушей"; $0.category = "Гигиена"; $0.isDone = true
            $0.nextDate = day(0, 19, 0); $0.repeatDays = 14
        }
        rec(jack, .medication, day(-2)) {
            $0.title = "Синулокс"; $0.tags = ["09:00", "21:00"]; $0.durationDays = 7
            $0.repeatDays = 1; $0.extra = "После еды"; $0.subtitle = "1 таблетка"
        }
        try? c.save()
    }
}
