import Foundation
import SwiftData

/// In-memory model container with sample rows, used by SwiftUI previews only.
@MainActor
enum PreviewData {
    static let container: ModelContainer = {
        let schema = Schema([
            TaskItem.self,
            Goal.self,
            HabitDay.self,
            PersonalAssistant.self,
            Idea.self,
            ShoppingList.self,
            Pet.self,
            PetRecord.self,
            ShoppingItem.self,
            CustomProduct.self,
            ShoppingTemplate.self,
            ShoppingRecipe.self,
            ProductUsage.self,
            Category.self,
            Resource.self,
            Book.self,
            LifeArea.self,
            FileItem.self,
            Client.self,
            Payment.self,
        ClientReview.self,
        Achievement.self,
        WeeklyReflection.self,
        MonthlyReflection.self,
        Note.self,
        WishItem.self,
        AccessItem.self,
        Course.self,
        ContentPlatform.self,
        ContentItem.self,
            Trip.self,
            CustomHabit.self,
        TaskAttachment.self,
        Birthday.self,
        LastTimeItem.self,
        WaterEntry.self,
        WeightEntry.self,
        CountdownItem.self,
        WatchItem.self,
        StepDay.self,
        WalkRecord.self,
        TrashedTask.self,
        TaskTemplate.self, Plan12.self, DiaryEntry.self,
        ])
        let configuration = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
        let container = try! ModelContainer(for: schema, configurations: [configuration])
        let context = container.mainContext

        let assistant = PersonalAssistant(
            name: "Стас",
            quote: "Будь себе светом. Будь себе тишиной. Будь себе опорой."
        )
        context.insert(assistant)

        let goal = Goal(title: "Запустить MVP Aurova", status: .inProgress, scope: .month, isFocus: true)
        context.insert(goal)

        let today = TaskItem(title: "Проверить дашборд", status: .notStarted, date: .now, goal: goal)
        let overdue = TaskItem(
            title: "Отправить отчёт ИП",
            status: .inProgress,
            date: Calendar.current.date(byAdding: .day, value: -2, to: .now),
            goal: goal
        )
        context.insert(today)
        context.insert(overdue)

        let habit = HabitDay(date: .now)
        habit.sport = true
        habit.reading = true
        context.insert(habit)

        let idea = Idea(
            title: "Темплейт утреннего ревью",
            status: .inProgress,
            priority: .high,
            impact: .high,
            effort: .low,
            source: .selfObservation,
            categories: ["Проект"]
        )
        context.insert(idea)

        let category = Category(name: "Книги")
        context.insert(category)
        let resource = Resource(title: "Atomic Habits", author: "James Clear", status: .inProgress, category: category)
        context.insert(resource)

        let book = Book(title: "Deep Work", author: "Cal Newport", progress: .reading)
        context.insert(book)

        let lifeArea = LifeArea(name: "Здоровье", score: 7)
        goal.lifeArea = lifeArea
        context.insert(lifeArea)

        try? context.save()
        return container
    }()
}
