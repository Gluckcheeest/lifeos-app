import Foundation
import SwiftData

/// Восстановление из JSON-копии (см. DataExporter). Режим слияния: то, что уже есть
/// (по названию и дате), не дублируется. Пароли из «Доступов» в копии нет, их вводят заново.
@MainActor
enum DataImporter {
    struct Result { var added = 0; var skipped = 0 }

    static func importBackup(from url: URL, into context: ModelContext) -> Result? {
        let access = url.startAccessingSecurityScopedResource()
        defer { if access { url.stopAccessingSecurityScopedResource() } }
        guard let data = try? Data(contentsOf: url),
              let root = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] else { return nil }

        let iso = ISO8601DateFormatter()
        func date(_ v: Any?) -> Date? { (v as? String).flatMap { $0.isEmpty ? nil : iso.date(from: $0) } }
        func str(_ v: Any?) -> String { v as? String ?? "" }
        func int(_ v: Any?) -> Int { (v as? Int) ?? Int((v as? Double) ?? 0) }
        func dbl(_ v: Any?) -> Double { (v as? Double) ?? Double((v as? Int) ?? 0) }
        func strs(_ v: Any?) -> [String] { v as? [String] ?? [] }
        func rows(_ key: String) -> [[String: Any]] { root[key] as? [[String: Any]] ?? [] }
        func existing<T: PersistentModel>(_ type: T.Type) -> [T] { (try? context.fetch(FetchDescriptor<T>())) ?? [] }

        func img(_ v: Any?) -> Data? { (v as? String).flatMap { $0.isEmpty ? nil : Data(base64Encoded: $0) } }

        var r = Result()
        func add<T: PersistentModel>(_ model: T) { context.insert(model); r.added += 1 }

        let areasForLinks = existing(LifeArea.self)
        // Цели
        let goalTitles = Set(existing(Goal.self).map(\.title))
        for g in rows("goals") where !goalTitles.contains(str(g["title"])) {
            let goal = Goal(title: str(g["title"]))
            goal.statusRaw = str(g["status"]).isEmpty ? goal.statusRaw : str(g["status"])
            goal.scopeRaw = str(g["scope"]).isEmpty ? goal.scopeRaw : str(g["scope"])
            goal.deadline = date(g["deadline"])
            goal.milestones = strs(g["milestones"])
            goal.coverData = img(g["cover"])
            goal.lifeArea = areasForLinks.first { $0.name == str(g["area"]) }
            add(goal)
        }
        let taskKeys = Set(existing(TaskItem.self).map { $0.title + "|" + ($0.date.map { iso.string(from: $0) } ?? "") })
        for t in rows("tasks") {
            let key = str(t["title"]) + "|" + str(t["date"])
            if taskKeys.contains(key) { r.skipped += 1; continue }
            let task = TaskItem(title: str(t["title"]), notes: str(t["notes"]), date: date(t["date"]), tags: strs(t["tags"]))
            if !str(t["status"]).isEmpty { task.statusRaw = str(t["status"]) }
            task.stage = str(t["stage"])
            task.priority = int(t["priority"])
            task.hasTime = t["hasTime"] as? Bool ?? false
            if !str(t["list"]).isEmpty { task.listName = str(t["list"]) }
            if !str(t["repeat"]).isEmpty { task.repeatRaw = str(t["repeat"]) }
            if t["repeatInterval"] != nil { task.repeatInterval = max(1, int(t["repeatInterval"])) }
            if t["reminder"] != nil { task.reminderMinutes = int(t["reminder"]) }
            task.isPinned = t["pinned"] as? Bool ?? false
            let m = int(t["estimateMinutes"]); task.timeEstimateMinutes = m == 0 ? nil : m
            if !str(t["complexity"]).isEmpty { task.complexityRaw = str(t["complexity"]) }
            task.goal = existing(Goal.self).first { $0.title == str(t["goal"]) && !str(t["goal"]).isEmpty }
            task.idea = existing(Idea.self).first { $0.title == str(t["idea"]) && !str(t["idea"]).isEmpty }
            task.client = existing(Client.self).first { $0.name == str(t["client"]) && !str(t["client"]).isEmpty }
            task.trip = existing(Trip.self).first { $0.title == str(t["trip"]) && !str(t["trip"]).isEmpty }
            add(task)
        }
        // Подзадачи и блокировки: второй проход по названиям
        let pool = existing(TaskItem.self)
        for t in rows("tasks") {
            guard let task = pool.first(where: { $0.title == str(t["title"]) && ($0.date.map { iso.string(from: $0) } ?? "") == str(t["date"]) }) else { continue }
            if task.parentTask == nil, !str(t["parent"]).isEmpty,
               let parent = pool.first(where: { $0.title == str(t["parent"]) && $0.id != task.id }) { task.parentTask = parent }
            for name in strs(t["blockedBy"]) {
                if let b = pool.first(where: { $0.title == name && $0.id != task.id }), !task.blockedByIDs.contains(b.id) { task.blockedByIDs.append(b.id) }
            }
        }
        let planKeys = Set(existing(Plan12.self).map { "\($0.title)|\($0.startDate.timeIntervalSince1970)" })
        for p in rows("plans12") {
            let start = date(p["start"]) ?? Date()
            guard !planKeys.contains("\(str(p["title"]))|\(start.timeIntervalSince1970)") else { continue }
            let plan = Plan12()
            plan.title = str(p["title"]); plan.vision = str(p["vision"]); plan.startDate = start
            plan.tactics = strs(p["tactics"]); plan.checks = strs(p["checks"]); plan.reviews = strs(p["reviews"])
            add(plan)
        }
        let diaryKeys = Set(existing(DiaryEntry.self).map(\.dayKey))
        for e in rows("diary") where !diaryKeys.contains(str(e["key"])) && !str(e["key"]).isEmpty {
            let entry = DiaryEntry()
            entry.dayKey = str(e["key"]); entry.date = date(e["date"]) ?? Date()
            entry.text = str(e["text"]); entry.mood = int(e["mood"]); entry.photo = img(e["photo"])
            add(entry)
        }
        // Фото к уже существующим дням, у которых своего фото ещё нет.
        for e in rows("diary") {
            guard let photo = img(e["photo"]), !str(e["key"]).isEmpty,
                  let old = existing(DiaryEntry.self).first(where: { $0.dayKey == str(e["key"]) }),
                  old.photo == nil else { continue }
            old.photo = photo
        }
        let weightKeys = Set(existing(WeightEntry.self).map { "\(Int($0.date.timeIntervalSince1970))|\($0.kg)" })
        for w in rows("weights") {
            guard let when = date(w["date"]), !weightKeys.contains("\(Int(when.timeIntervalSince1970))|\(dbl(w["kg"]))") else { continue }
            let entry = WeightEntry()
            entry.date = when; entry.kg = dbl(w["kg"]); entry.note = str(w["note"])
            add(entry)
        }
        let walkKeys = Set(existing(WalkRecord.self).map { Int($0.date.timeIntervalSince1970) })
        for w in rows("walks") {
            guard let when = date(w["date"]), !walkKeys.contains(Int(when.timeIntervalSince1970)) else { continue }
            let walk = WalkRecord()
            walk.date = when; walk.minutes = int(w["minutes"]); walk.distance = dbl(w["distance"]); walk.routeData = img(w["route"])
            add(walk)
        }
        let stepKeys = Set(existing(StepDay.self).map(\.dayKey))
        for s in rows("stepDays") where !stepKeys.contains(str(s["key"])) && !str(s["key"]).isEmpty {
            let day = StepDay()
            day.dayKey = str(s["key"]); day.date = date(s["date"]) ?? Date()
            day.steps = int(s["steps"]); day.distance = dbl(s["distance"])
            add(day)
        }
        let templateTitles = Set(existing(TaskTemplate.self).map(\.title))
        for t in rows("taskTemplates") where !templateTitles.contains(str(t["title"])) {
            let tpl = TaskTemplate()
            tpl.title = str(t["title"]); tpl.notes = str(t["notes"]); tpl.colorIndex = int(t["color"])
            tpl.hasTime = t["hasTime"] as? Bool ?? false; tpl.timeMinutes = int(t["time"]); tpl.priority = int(t["priority"])
            tpl.subtaskTitles = strs(t["items"])
            add(tpl)
        }
        let birthdayKeys = Set(existing(Birthday.self).map { "\($0.name)|\($0.day)|\($0.month)" })
        for b in rows("birthdays") where !birthdayKeys.contains("\(str(b["name"]))|\(int(b["day"]))|\(int(b["month"]))") {
            let bd = Birthday(name: str(b["name"]), day: int(b["day"]), month: int(b["month"]), year: int(b["year"]))
            bd.remind = b["remind"] as? Bool ?? true; bd.note = str(b["note"])
            add(bd)
        }
        let cdKeys = Set(existing(CountdownItem.self).map(\.title))
        for c in rows("countdowns") where !cdKeys.contains(str(c["title"])) {
            add(CountdownItem(title: str(c["title"]), icon: str(c["icon"]).isEmpty ? "calendar" : str(c["icon"]), date: date(c["date"]) ?? .now))
        }
        let watchKeys = Set(existing(WatchItem.self).map(\.title))
        for w in rows("watch") where !watchKeys.contains(str(w["title"])) {
            let wi = WatchItem(title: str(w["title"]), kind: str(w["kind"]).isEmpty ? "movie" : str(w["kind"]))
            wi.status = str(w["status"]).isEmpty ? "planned" : str(w["status"])
            wi.releaseDate = date(w["release"])
            wi.rating = int(w["rating"])
            wi.note = str(w["note"])
            add(wi)
        }
        let lastKeys = Set(existing(LastTimeItem.self).map(\.title))
        for l in rows("lastTime") where !lastKeys.contains(str(l["title"])) {
            let li = LastTimeItem(title: str(l["title"]), icon: str(l["icon"]).isEmpty ? "clock.arrow.circlepath" : str(l["icon"]), lastDate: date(l["last"]) ?? .now, remindEveryDays: int(l["every"]))
            li.isStreak = (l["streak"] as? Bool) ?? false
            add(li)
        }
        let waterKeys = Set(existing(WaterEntry.self).map { iso.string(from: $0.date) })
        for w in rows("water") where !waterKeys.contains(str(w["date"])) {
            guard let when = date(w["date"]) else { continue }
            add(WaterEntry(amount: int(w["amount"]), kind: str(w["kind"]).isEmpty ? "water" : str(w["kind"]), date: when))
        }
        let ideaTitles = Set(existing(Idea.self).map(\.title))
        for i in rows("ideas") where !ideaTitles.contains(str(i["title"])) {
            let idea = Idea(title: str(i["title"]))
            if !str(i["status"]).isEmpty { idea.statusRaw = str(i["status"]) }
            idea.ideaDescription = str(i["description"]); idea.hypothesis = str(i["hypothesis"])
            idea.goal = existing(Goal.self).first { $0.title == str(i["goal"]) && !str(i["goal"]).isEmpty }
            idea.lifeArea = areasForLinks.first { $0.name == str(i["area"]) }
            add(idea)
        }
        let dayKeys = Set(existing(HabitDay.self).map(\.dayKey))
        for h in rows("habitDays") {
            guard let dt = date(h["date"]) else { continue }
            let day = HabitDay(date: dt)
            if dayKeys.contains(day.dayKey) { r.skipped += 1; continue }
            day.sport = h["sport"] as? Bool ?? false; day.waterWithLemon = h["water"] as? Bool ?? false
            day.journal = h["journal"] as? Bool ?? false; day.english = h["english"] as? Bool ?? false
            day.financeTracking = h["finance"] as? Bool ?? false; day.meditation = h["meditation"] as? Bool ?? false
            day.reading = h["reading"] as? Bool ?? false
            let e = int(h["energy"]); day.energyLevel = e == 0 ? nil : e
            day.moods = strs(h["moods"])
            add(day)
        }
        // Сферы: обновляем существующие по имени, новые создаём
        let areas = existing(LifeArea.self)
        for a in rows("lifeAreas") {
            let name = str(a["name"])
            if let area = areas.first(where: { $0.name == name }) {
                if area.focus.isEmpty { area.focus = str(a["focus"]) }
                if area.coverData == nil { area.coverData = img(a["cover"]) }
                if area.quickNotes.isEmpty { area.quickNotes = str(a["notes"]) }
                if area.answers.isEmpty { area.answers = strs(a["answers"]) }
                r.skipped += 1
            } else {
                let area = LifeArea(name: name, score: int(a["score"]))
                area.coverData = img(a["cover"]); area.emoji = str(a["emoji"]); area.focus = str(a["focus"]); area.quickNotes = str(a["notes"]); area.answers = strs(a["answers"])
                add(area)
            }
        }
        let noteKeys = Set(existing(Note.self).map { $0.title + "|" + iso.string(from: $0.createdAt) })
        for n in rows("notes") where !noteKeys.contains(str(n["title"]) + "|" + str(n["date"])) {
            let note = Note(title: str(n["title"]), body: str(n["body"]), category: str(n["category"]))
            note.isFavorite = n["favorite"] as? Bool ?? false
            note.isPinned = n["pinned"] as? Bool ?? false
            if let d = date(n["date"]) { note.createdAt = d }
            add(note)
        }
        let petIDs = Set(existing(Pet.self).map { $0.id.uuidString })
        for pr in rows("pets") where !petIDs.contains(str(pr["id"])) {
            let p = Pet(name: str(pr["name"]), species: str(pr["species"]).isEmpty ? "dog" : str(pr["species"]))
            if let u = UUID(uuidString: str(pr["id"])) { p.id = u }
            p.breed = str(pr["breed"]); p.sex = str(pr["sex"]); p.birthDate = date(pr["birth"])
            p.colorIndex = int(pr["color"]); p.sortOrder = int(pr["order"])
            p.chipNumber = str(pr["chip"]); p.passportNumber = str(pr["passport"]); p.ownerName = str(pr["owner"])
            p.coat = str(pr["coat"]); p.isNeutered = pr["neutered"] as? Bool ?? false; p.walksOutside = pr["walks"] as? Bool ?? true; p.notes = str(pr["notes"]); p.photoData = img(pr["photo"])
            p.allergies = str(pr["allergies"]); p.chronic = str(pr["chronic"]); p.permanentMeds = str(pr["meds"]); p.surgeries = str(pr["surgeries"])
            p.vetName = str(pr["vetName"]); p.vetPhone = str(pr["vetPhone"]); p.backupContact = str(pr["backup"]); p.emergencyInstructions = str(pr["instructions"])
            add(p)
        }
        let recIDs = Set(existing(PetRecord.self).map { $0.id.uuidString })
        for rr in rows("petRecords") where !recIDs.contains(str(rr["id"])) {
            guard let pid = UUID(uuidString: str(rr["pet"])) else { continue }
            let r = PetRecord(petID: pid, kind: str(rr["kind"]), date: date(rr["date"]) ?? .now)
            if let u = UUID(uuidString: str(rr["id"])) { r.id = u }
            r.title = str(rr["title"]); r.subtitle = str(rr["subtitle"]); r.notes = str(rr["notes"]); r.value = dbl(rr["value"])
            r.unit = str(rr["unit"]); r.nextDate = date(rr["next"]); r.isDone = rr["done"] as? Bool ?? true
            r.category = str(rr["category"]); r.durationDays = int(rr["duration"]); r.tags = strs(rr["tags"])
            r.extra = str(rr["extra"]); r.repeatDays = int(rr["repeat"]); r.importance = int(rr["importance"]); r.leadMinutes = int(rr["lead"])
            r.doctor = str(rr["doctor"]); r.diagnosis = str(rr["diagnosis"]); r.photoData = img(rr["photo"])
            add(r)
        }
        let customIDs = Set(existing(CustomProduct.self).map { $0.id.uuidString })
        for c in rows("customProducts") where !customIDs.contains(str(c["id"])) {
            let cp = CustomProduct(name: str(c["name"]), categoryID: str(c["category"]))
            if let u = UUID(uuidString: str(c["id"])) { cp.id = u }
            cp.emoji = str(c["emoji"]); cp.photoData = img(c["photo"]); add(cp)
        }
        let listNames = Set(existing(ShoppingList.self).map(\.name))
        for l in rows("shoppingLists") where !listNames.contains(str(l["name"])) {
            let list = ShoppingList(name: str(l["name"]), colorIndex: int(l["color"]), emoji: str(l["emoji"]).isEmpty ? "🛒" : str(l["emoji"]))
            list.sortOrder = int(l["order"]); list.viewMode = str(l["view"]).isEmpty ? "tiles" : str(l["view"])
            list.groupByCategory = l["group"] as? Bool ?? false; list.sortMode = str(l["sort"]).isEmpty ? "added" : str(l["sort"])
            list.reminder = date(l["reminder"])
            add(list)
            for it in (l["items"] as? [[String: Any]] ?? []) {
                let p = ShopProduct(key: str(it["key"]), name: str(it["name"]), emoji: str(it["emoji"]), categoryID: str(it["category"]), frozen: it["frozen"] as? Bool ?? false, photo: nil)
                let item = ShoppingItem(product: p, list: list)
                item.quantity = str(it["qty"]); item.note = str(it["note"]); item.isChecked = it["checked"] as? Bool ?? false
                if let d = date(it["added"]) { item.addedAt = d }
                context.insert(item)
            }
        }
        let tplNames = Set(existing(ShoppingTemplate.self).map(\.name))
        for t in rows("shoppingTemplates") where !tplNames.contains(str(t["name"])) {
            let tpl = ShoppingTemplate(name: str(t["name"])); tpl.items = strs(t["items"]); add(tpl)
        }
        let recipeTitles = Set(existing(ShoppingRecipe.self).map(\.title))
        for rc in rows("shoppingRecipes") where !recipeTitles.contains(str(rc["title"])) {
            let rec = ShoppingRecipe(title: str(rc["title"])); rec.photoData = img(rc["photo"]); rec.ingredients = strs(rc["ingredients"]); rec.steps = strs(rc["steps"]); add(rec)
        }
        let wishTitles = Set(existing(WishItem.self).map(\.title))
        for w in rows("wishlist") where !wishTitles.contains(str(w["title"])) {
            let item = WishItem(title: str(w["title"]), category: str(w["category"]))
            let p = dbl(w["price"]); item.price = p == 0 ? nil : p
            item.link = str(w["link"]); item.priority = str(w["priority"]); item.store = str(w["store"])
            item.photoData = img(w["photo"]); item.savedAmount = dbl(w["saved"]); item.isArchived = w["archived"] as? Bool ?? false; item.archiveReason = str(w["reason"])
            add(item)
        }
        let weekStarts = Set(existing(WeeklyReflection.self).map(\.weekStart))
        for w in rows("weeklyReflections") {
            guard let ws = date(w["weekStart"]), !weekStarts.contains(ws) else { r.skipped += 1; continue }
            let ref = WeeklyReflection(weekStart: ws)
            ref.plus = str(w["plus"]); ref.minus = str(w["minus"]); ref.next = str(w["next"])
            ref.brainDump = str(w["brainDump"]); ref.weekPlan = str(w["weekPlan"]); ref.answers = strs(w["answers"])
            ref.freeWriting = str(w["freeWriting"]); ref.wishes = str(w["wishes"])
            add(ref)
        }
        let monthStarts = Set(existing(MonthlyReflection.self).map(\.monthStart))
        for m in rows("monthlyReflections") {
            guard let ms = date(m["monthStart"]), !monthStarts.contains(ms) else { r.skipped += 1; continue }
            let ref = MonthlyReflection(monthStart: ms)
            ref.score = int(m["score"]); ref.focus = str(m["focus"]); ref.answers = strs(m["answers"])
            add(ref)
        }
        let clientNames = Set(existing(Client.self).map(\.name))
        for c in rows("clients") where !clientNames.contains(str(c["name"])) {
            let client = Client(name: str(c["name"]), source: str(c["source"]), request: str(c["request"]), service: str(c["service"]))
            if !str(c["status"]).isEmpty { client.statusRaw = str(c["status"]) }
            client.nextContactDate = date(c["nextContact"])
            add(client)
            for p in c["payments"] as? [[String: Any]] ?? [] {
                let pay = Payment(amount: dbl(p["amount"]), date: date(p["date"]) ?? .now, client: client)
                pay.title = str(p["title"])
                if !str(p["status"]).isEmpty { pay.statusRaw = str(p["status"]) }
                pay.isArchived = p["archived"] as? Bool ?? false
                context.insert(pay)
            }
        }
        let tripTitles = Set(existing(Trip.self).map(\.title))
        for t in rows("trips") where !tripTitles.contains(str(t["title"])) {
            let trip = Trip(title: str(t["title"]), countries: str(t["countries"]), startDate: date(t["start"]), endDate: date(t["end"]))
            if !str(t["status"]).isEmpty { trip.statusRaw = str(t["status"]) }
            trip.budgetLines = strs(t["budgetLines"]); trip.ticketItems = strs(t["tickets"])
            trip.bookingItems = strs(t["bookings"]); trip.itinerary = strs(t["itinerary"]); trip.coverData = img(t["cover"])
            add(trip)
        }
        let courseTitles = Set(existing(Course.self).map(\.title))
        for c in rows("courses") where !courseTitles.contains(str(c["title"])) {
            let course = Course(title: str(c["title"]))
            if !str(c["status"]).isEmpty { course.statusRaw = str(c["status"]) }
            course.lessons = strs(c["lessons"]); course.materials = strs(c["materials"])
            add(course)
        }
        let contentKeys = Set(existing(ContentItem.self).map { $0.topic + "|" + ($0.publishDate.map { iso.string(from: $0) } ?? "") })
        for c in rows("content") where !contentKeys.contains(str(c["topic"]) + "|" + str(c["date"])) {
            let item = ContentItem(topic: str(c["topic"]))
            item.platform = str(c["platform"]); if !str(c["status"]).isEmpty { item.status = str(c["status"]) }
            item.publishDate = date(c["date"]); item.reach = int(c["reach"]); item.followers = int(c["followers"]); item.postText = str(c["text"])
            add(item)
        }
        let categoryNames = Set(existing(Category.self).map(\.name))
        for c in rows("categories") where !categoryNames.contains(str(c["name"])) {
            let cat = Category(name: str(c["name"]))
            cat.coverData = img(c["cover"])
            add(cat)
            for x in c["resources"] as? [[String: Any]] ?? [] {
                let res = Resource(title: str(x["title"]), author: str(x["author"]), urlString: str(x["url"]).isEmpty ? nil : str(x["url"]))
                if !str(x["status"]).isEmpty { res.statusRaw = str(x["status"]) }
                res.durationMinutes = int(x["minutes"]) == 0 ? nil : int(x["minutes"])
                res.language = str(x["language"]).isEmpty ? nil : str(x["language"])
                res.rating = int(x["rating"]) == 0 ? nil : int(x["rating"])
                res.isFavorite = x["favorite"] as? Bool ?? false
                res.category = cat
                context.insert(res)
            }
        }
        let bookTitles = Set(existing(Book.self).map(\.title))
        for b in rows("books") where !bookTitles.contains(str(b["title"])) {
            let book = Book(title: str(b["title"]), author: str(b["author"]))
            if !str(b["progress"]).isEmpty { book.progressRaw = str(b["progress"]) }
            add(book)
        }
        let accessNames = Set(existing(AccessItem.self).map(\.service))
        for a in rows("accessServices") where !accessNames.contains(str(a["service"])) {
            let item = AccessItem(service: str(a["service"]))
            item.login = str(a["login"]); item.website = str(a["website"])
            add(item)
        }
        try? context.save()
        return r
    }
}
