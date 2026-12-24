# Life OS — iOS

Личный органайзер для iOS: задачи, цели, привычки, банк идей, библиотека ресурсов и дашборд «Личный ассистент». Нативная реализация (SwiftUI + SwiftData + CloudKit) переноса Notion-шаблона «Life OS», по полному ТЗ.

## Статус

**Phase 1 (MVP) — готово:**

- Модели: `TaskItem`, `Goal`, `HabitDay`, `PersonalAssistant` (SwiftData).
- Экраны: Дашборд («Сегодня»), Задачи (список + форма + подзадачи), Цели (список + форма + прогресс), Привычки (чек-лист дня).
- Базовая синхронизация через CloudKit (приватная база), с локальным фоллбэком, если контейнер ещё не настроен.
- Home Screen виджет дашборда (пока с плейсхолдер-данными — подключение к общему хранилищу через App Group будет в следующей итерации).

**Phase 2 — готово:**

- Банк идей/Проекты (`Idea`) с 2×2 Impact/Effort, статусами Start/Pause/Finish, связями с задачами, целями и сферами жизни.
- Библиотека: Категории → Ресурсы, Книги.
- Сферы жизни («колесо жизни») — оценка 0–10, связанные цели/книги/проекты.
- Таб-бар на 5 вкладок (Сегодня · Задачи · Цели · Идеи · Ещё), Привычки/Библиотека/Сферы жизни/Настройки — под «Ещё».
- Локальные уведомления о дедлайнах задач + опциональный утренний обзор дня.
- Shortcuts/Siri: «Добавь задачу», «Что у меня сегодня», «Добавь идею».

**Phase 3 (опционально) — готово частично:**

- Файлы: иерархия папок, импорт через `UIDocumentPicker`, избранное, связь с идеей.
- CRM (клиенты + оплаты): опциональный модуль, скрыт по умолчанию — включается тогглом «Показывать CRM» в Настройках.
- Путешествия: статус, даты, бюджет, бронирование, обратный отсчёт, связанные задачи сборов.
- iPad-оптимизация: `NavigationSplitView`-сайдбар на широких экранах вместо таб-бара.
- **Не реализовано:** Apple Watch companion, расширенная аналитика по сферам жизни.

## Структура проекта

Проект собирается через [XcodeGen](https://github.com/yonaskolb/XcodeGen) — `.xcodeproj` не хранится в репозитории, он генерируется из `project.yml`.

```
Sources/
  LifeOS/              — основное приложение
    App/               — точка входа (LifeOSApp.swift)
    Models/             — SwiftData-модели
    Views/              — экраны по модулям (Dashboard, Tasks, Goals, Habits,
                          Ideas, Library, LifeAreas, Files, CRM, Trips, Settings, More)
    Intents/            — App Intents (Shortcuts/Siri)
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

## Связь со Spend

Life OS и трекер трат Spend обмениваются данными о питомцах через общий App Group `group.com.gluckcheeest.shared`:

- Life OS пишет `lifeos_pets.json` — имена и виды питомцев; Spend добавляет новых в «Мои питомцы».
- Spend пишет `pets_spend.json` — траты на каждого питомца за текущий месяц; Life OS показывает их карточкой «Расходы в Spend» на вкладке «Сегодня» питомца, а касание открывает Spend (`spend://category/pets?pet=Имя`).

Сейчас связь выключена (`SpendBridge.enabled = false` здесь и `LifeOSBridge.enabled = false` в Spend). Чтобы включить:

1. Оба приложения — в одной команде Apple Developer.
2. В правах обоих приложений добавить группу `group.com.gluckcheeest.shared` (в Life OS — рядом с `group.com.stanislav.lifeos`).
3. Поставить `enabled = true` в обоих мостах и собрать.
