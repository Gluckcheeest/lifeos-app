# Life OS — iOS

Личный органайзер для iOS: задачи, цели, привычки, банк идей, библиотека ресурсов и дашборд «Личный ассистент». Нативная реализация (SwiftUI + SwiftData + CloudKit) переноса Notion-шаблона «Life OS», по полному ТЗ.

## Статус

**Phase 1 (MVP) — в разработке.** Готово в этом коммите:

- Модели: `TaskItem`, `Goal`, `HabitDay`, `PersonalAssistant` (SwiftData).
- Экраны: Дашборд («Сегодня»), Задачи (список + форма + подзадачи), Цели (список + форма + прогресс), Привычки (чек-лист дня).
- Таб-бар на 4 вкладки.
- Базовая синхронизация через CloudKit (приватная база), с локальным фоллбэком, если контейнер ещё не настроен.
- Home Screen виджет дашборда (пока с плейсхолдер-данными — подключение к общему хранилищу через App Group будет в следующей итерации).

**Дальше по плану (см. ТЗ, §8):**

- Phase 2: Банк идей/Проекты, Библиотека (Категории/Ресурсы/Книги), Сферы жизни, Shortcuts/Siri, уведомления.
- Phase 3: Файлы, CRM, Путешествия, Apple Watch, iPad-оптимизация.

## Структура проекта

Проект собирается через [XcodeGen](https://github.com/yonaskolb/XcodeGen) — `.xcodeproj` не хранится в репозитории, он генерируется из `project.yml`.

```
Sources/
  LifeOS/              — основное приложение
    App/               — точка входа (LifeOSApp.swift)
    Models/             — SwiftData-модели
    Views/              — экраны по модулям (Dashboard, Tasks, Goals, Habits)
    Support/            — вспомогательный код, preview-данные
  LifeOSWidgets/        — расширение Home Screen-виджетов
project.yml             — конфигурация XcodeGen
```

## Как открыть проект в Xcode (на Mac)

1. Установить XcodeGen: `brew install xcodegen`
2. В корне репозитория: `xcodegen generate`
3. Открыть `LifeOS.xcodeproj` в Xcode 16+ (iOS 17 SDK).
4. Для запуска на симуляторе код-подпись не нужна. Для устройства/CloudKit — потребуется Apple Developer аккаунт и свой Team ID в настройках подписи.

## CI

`.github/workflows/build.yml` на каждый push/PR в `main` генерирует проект через XcodeGen и собирает приложение под iOS Simulator без код-подписи (macOS runner GitHub Actions).
