import Foundation
import SwiftData

/// Резервная копия данных в JSON. Пароли из «Доступов» намеренно не выгружаются.
@MainActor
enum DataExporter {
    static func export(_ context: ModelContext) -> URL? {
        func all<T: PersistentModel>(_ type: T.Type) -> [T] { (try? context.fetch(FetchDescriptor<T>())) ?? [] }
        let iso = ISO8601DateFormatter()
        func d(_ date: Date?) -> String { date.map { iso.string(from: $0) } ?? "" }

        let allTasks = all(TaskItem.self)
        func blockers(_ t: TaskItem) -> [String] { t.blockedByIDs.compactMap { id in allTasks.first { $0.id == id }?.title } }
        func img(_ data: Data?) -> String { data?.base64EncodedString() ?? "" }

        var root: [String: Any] = [
            "exportedAt": iso.string(from: .now),
            "app": "Aurova"
        ]
        root["tasks"] = all(TaskItem.self).map { ["title": $0.title, "notes": $0.notes, "status": $0.statusRaw, "date": d($0.date), "tags": $0.tags, "stage": $0.stage, "estimateMinutes": $0.timeEstimateMinutes ?? 0, "complexity": $0.complexityRaw ?? "", "goal": $0.goal?.title ?? "", "idea": $0.idea?.title ?? "", "client": $0.client?.name ?? "", "trip": $0.trip?.title ?? "", "parent": $0.parentTask?.title ?? "", "blockedBy": blockers($0), "priority": $0.priority, "hasTime": $0.hasTime, "list": $0.listName, "repeat": $0.repeatRaw ?? "", "repeatInterval": $0.repeatInterval, "reminder": $0.reminderMinutes, "pinned": $0.isPinned] as [String: Any] }
        root["goals"] = all(Goal.self).map { ["title": $0.title, "status": $0.statusRaw, "scope": $0.scopeRaw, "deadline": d($0.deadline), "milestones": $0.milestones, "area": $0.lifeArea?.name ?? "", "cover": img($0.coverData)] as [String: Any] }
        root["ideas"] = all(Idea.self).map { ["title": $0.title, "status": $0.statusRaw, "description": $0.ideaDescription, "hypothesis": $0.hypothesis, "goal": $0.goal?.title ?? "", "area": $0.lifeArea?.name ?? ""] as [String: Any] }
        root["habitDays"] = all(HabitDay.self).map { ["date": d($0.date), "sport": $0.sport, "water": $0.waterWithLemon, "journal": $0.journal, "english": $0.english, "finance": $0.financeTracking, "meditation": $0.meditation, "reading": $0.reading, "energy": $0.energyLevel ?? 0, "moods": $0.moods] as [String: Any] }
        root["lifeAreas"] = all(LifeArea.self).map { ["name": $0.name, "emoji": $0.emoji, "score": $0.score, "focus": $0.focus, "notes": $0.quickNotes, "answers": $0.answers, "cover": img($0.coverData)] as [String: Any] }
        root["notes"] = all(Note.self).map { ["title": $0.title, "body": $0.body, "category": $0.category, "favorite": $0.isFavorite, "pinned": $0.isPinned, "date": d($0.createdAt)] as [String: Any] }
        root["shoppingLists"] = all(ShoppingList.self).map { l -> [String: Any] in
            let items = l.allItems.map { ["key": $0.key, "name": $0.name, "emoji": $0.emoji, "category": $0.categoryID, "frozen": $0.isFrozen, "qty": $0.quantity, "note": $0.note, "checked": $0.isChecked, "added": d($0.addedAt)] as [String: Any] }
            return ["name": l.name, "emoji": l.emoji, "color": l.colorIndex, "order": l.sortOrder, "view": l.viewMode, "group": l.groupByCategory, "sort": l.sortMode, "reminder": d(l.reminder), "items": items]
        }
        root["shoppingTemplates"] = all(ShoppingTemplate.self).map { ["name": $0.name, "items": $0.items] as [String: Any] }
        root["shoppingRecipes"] = all(ShoppingRecipe.self).map { ["title": $0.title, "photo": img($0.photoData), "ingredients": $0.ingredients, "steps": $0.steps] as [String: Any] }
        root["pets"] = all(Pet.self).map { p -> [String: Any] in
            ["id": p.id.uuidString, "name": p.name, "species": p.species, "breed": p.breed, "sex": p.sex, "birth": d(p.birthDate), "color": p.colorIndex, "order": p.sortOrder,
             "chip": p.chipNumber, "passport": p.passportNumber, "owner": p.ownerName, "coat": p.coat, "neutered": p.isNeutered, "walks": p.walksOutside, "notes": p.notes, "photo": img(p.photoData),
             "allergies": p.allergies, "chronic": p.chronic, "meds": p.permanentMeds, "surgeries": p.surgeries, "vetName": p.vetName, "vetPhone": p.vetPhone,
             "backup": p.backupContact, "instructions": p.emergencyInstructions]
        }
        root["petRecords"] = all(PetRecord.self).map { r -> [String: Any] in
            ["id": r.id.uuidString, "pet": r.petID.uuidString, "kind": r.kind, "date": d(r.date), "title": r.title, "subtitle": r.subtitle, "notes": r.notes, "value": r.value,
             "unit": r.unit, "next": d(r.nextDate), "done": r.isDone, "category": r.category, "duration": r.durationDays, "tags": r.tags, "extra": r.extra, "repeat": r.repeatDays, "importance": r.importance, "lead": r.leadMinutes, "doctor": r.doctor, "diagnosis": r.diagnosis, "photo": img(r.photoData)]
        }
        root["customProducts"] = all(CustomProduct.self).map { ["id": $0.id.uuidString, "name": $0.name, "category": $0.categoryID, "emoji": $0.emoji, "photo": img($0.photoData)] as [String: Any] }
        root["wishlist"] = all(WishItem.self).map { ["title": $0.title, "category": $0.category, "price": $0.price ?? 0, "link": $0.link, "priority": $0.priority, "store": $0.store, "saved": $0.savedAmount, "archived": $0.isArchived, "reason": $0.archiveReason, "photo": img($0.photoData)] as [String: Any] }
        root["weeklyReflections"] = all(WeeklyReflection.self).map { ["weekStart": d($0.weekStart), "plus": $0.plus, "minus": $0.minus, "next": $0.next, "brainDump": $0.brainDump, "weekPlan": $0.weekPlan, "answers": $0.answers, "freeWriting": $0.freeWriting, "wishes": $0.wishes] as [String: Any] }
        root["monthlyReflections"] = all(MonthlyReflection.self).map { ["monthStart": d($0.monthStart), "score": $0.score, "focus": $0.focus, "answers": $0.answers] as [String: Any] }
        root["clients"] = all(Client.self).map { c -> [String: Any] in
            ["name": c.name, "status": c.statusRaw, "service": c.service, "source": c.source, "request": c.request, "nextContact": d(c.nextContactDate),
             "payments": c.payments.map { ["title": $0.title, "amount": $0.amount, "date": d($0.date), "status": $0.statusRaw, "archived": $0.isArchived] as [String: Any] }]
        }
        root["trips"] = all(Trip.self).map { ["title": $0.title, "countries": $0.countries, "status": $0.statusRaw, "start": d($0.startDate), "end": d($0.endDate), "budgetLines": $0.budgetLines, "tickets": $0.ticketItems, "bookings": $0.bookingItems, "itinerary": $0.itinerary, "cover": img($0.coverData)] as [String: Any] }
        root["courses"] = all(Course.self).map { ["title": $0.title, "status": $0.statusRaw, "lessons": $0.lessons, "materials": $0.materials] as [String: Any] }
        root["content"] = all(ContentItem.self).map { ["topic": $0.topic, "platform": $0.platform, "status": $0.status, "date": d($0.publishDate), "reach": $0.reach, "followers": $0.followers, "text": $0.postText] as [String: Any] }
        root["categories"] = all(Category.self).map { c -> [String: Any] in
            ["name": c.name, "cover": img(c.coverData),
             "resources": c.resources.map { ["title": $0.title, "author": $0.author, "url": $0.urlString ?? "", "status": $0.statusRaw, "minutes": $0.durationMinutes ?? 0, "language": $0.language ?? "", "rating": $0.rating ?? 0, "favorite": $0.isFavorite] as [String: Any] }]
        }
        root["books"] = all(Book.self).map { ["title": $0.title, "author": $0.author, "progress": $0.progressRaw] as [String: Any] }
        root["taskTemplates"] = all(TaskTemplate.self).map { ["title": $0.title, "notes": $0.notes, "color": $0.colorIndex, "hasTime": $0.hasTime, "time": $0.timeMinutes, "priority": $0.priority, "items": $0.subtaskTitles] as [String: Any] }
        root["plans12"] = all(Plan12.self).map { ["title": $0.title, "vision": $0.vision, "start": d($0.startDate), "tactics": $0.tactics, "checks": $0.checks, "reviews": $0.reviews] as [String: Any] }
        root["diary"] = all(DiaryEntry.self).map { ["key": $0.dayKey, "date": d($0.date), "text": $0.text, "mood": $0.mood, "photo": img($0.photo)] as [String: Any] }
        root["walks"] = all(WalkRecord.self).map { ["date": d($0.date), "minutes": $0.minutes, "distance": $0.distance, "route": img($0.routeData)] as [String: Any] }
        root["countdowns"] = all(CountdownItem.self).map { ["title": $0.title, "icon": $0.icon, "date": d($0.date)] as [String: Any] }
        root["watch"] = all(WatchItem.self).map { ["title": $0.title, "kind": $0.kind, "status": $0.status, "release": $0.releaseDate.map { d($0) } ?? "", "rating": $0.rating, "note": $0.note] as [String: Any] }
        root["weights"] = all(WeightEntry.self).map { ["date": d($0.date), "kg": $0.kg, "note": $0.note] as [String: Any] }
        root["stepDays"] = all(StepDay.self).map { ["key": $0.dayKey, "date": d($0.date), "steps": $0.steps, "distance": $0.distance] as [String: Any] }
        root["birthdays"] = all(Birthday.self).map { ["name": $0.name, "day": $0.day, "month": $0.month, "year": $0.year, "remind": $0.remind, "note": $0.note] as [String: Any] }
        root["lastTime"] = all(LastTimeItem.self).map { ["title": $0.title, "icon": $0.icon, "last": d($0.lastDate), "every": $0.remindEveryDays, "streak": $0.isStreak] as [String: Any] }
        root["water"] = all(WaterEntry.self).map { ["amount": $0.amount, "kind": $0.kind, "date": d($0.date)] as [String: Any] }
        root["accessServices"] = all(AccessItem.self).map { ["service": $0.service, "login": $0.login, "website": $0.website] as [String: Any] }

        guard JSONSerialization.isValidJSONObject(root),
              let data = try? JSONSerialization.data(withJSONObject: root, options: [.prettyPrinted, .sortedKeys]) else { return nil }
        let name = "LifeOS-backup-\(Int(Date().timeIntervalSince1970)).json"
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(name)
        do { try data.write(to: url); return url } catch { return nil }
    }
}
