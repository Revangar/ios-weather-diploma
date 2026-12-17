# IOSADV — Локализация WeatherDiploma

## Что локализовано

- **Русский и английский** интерфейс, onboarding, экраны прогноза, управление городами, настройки, уведомления, сообщения об ошибках и подписи VoiceOver.
- `Localizable.strings`: 102 ключа для обеих языковых версий, включая форматные строки с аргументами.
- `Localizable.stringsdict`: формы множественного числа для городов. Примеры: **1 город / 2 города / 5 городов** и **1 city / 2 cities / 5 cities**.
- `InfoPlist.strings`: название приложения и описание разрешения геопозиции.
- Все экраны программные на UIKit. Storyboard и `Storyboard.strings` в проекте отсутствуют.
- Launch Screen содержит только статический цвет, пользовательских надписей нет.
- Идентификаторы `accessibilityIdentifier`, ключи Core Data и UserDefaults, URL и имена JSON-полей **не переводятся**: они являются частью программного контракта.

## Проверка на Mac

Из корня репозитория:

```bash
python3 scripts/check_localizations.py

for lang in ru en; do
  for resource in Localizable.strings Localizable.stringsdict InfoPlist.strings; do
    plutil -lint "WeatherDiploma/Resources/$lang.lproj/$resource"
  done
done

xcodebuild -project WeatherDiploma.xcodeproj -scheme WeatherDiploma \
  -configuration Debug -destination 'generic/platform=iOS Simulator' \
  CODE_SIGNING_ALLOWED=NO build
```

Для просмотра интерфейса в Xcode откройте **Product → Scheme → Edit Scheme → Run → Arguments Passed On Launch** и укажите:

- Английский: `-AppleLanguages` `(en)` `-AppleLocale` `en_US`
- Русский: `-AppleLanguages` `(ru)` `-AppleLocale` `ru_RU`

Параметры каждого языка заменяют друг друга, одновременно их не указывают. Можно также менять язык приложения через **Settings → Weather → Preferred Language**, если он доступен на устройстве.

В тестах существующие сценарии закреплены за русским языком, а `testEnglishLocalizationShowsTranslatedInterface` проверяет английский onboarding и настройки. Unit-тест проверяет доступность обеих таблиц и формы множественного числа.

## Фактически выполнено на Mac (17.12.2026, Xcode 27.2)

- `python3 scripts/check_localizations.py`: **PASS, 102/102 ключа** ru/en, форматные аргументы и правила плюрализации.
- `plutil -lint`: **PASS** для всех шести `.strings` / `.stringsdict` / `InfoPlist.strings` и `project.pbxproj`.
- `xcodebuild` Debug, `generic/platform=iOS Simulator`: **BUILD SUCCEEDED**.
- `xcodebuild` Release, `generic/platform=iOS Simulator`: **BUILD SUCCEEDED**.
- `xcodebuild build-for-testing`: **TEST BUILD SUCCEEDED** (все тестовые targets компилируются).
- Проверено фактическое раскрытие `.stringsdict` через Foundation из собранного app bundle:
  - ru: `1 город`, `2 города`, `5 городов`, `21 город`;
  - en: `1 city`, `2 cities`, `5 cities`, `21 city`.

**Не выполнялось:** запуск unit/UI-тестов на iPhone/iPad Simulator. На этом Mac установлена Xcode 27.2, но `simctl list runtimes` пуст. Попытка загрузить runtime через `xcodebuild -downloadPlatform iOS` завершилась SIGTERM (143), runtime не установился. Физические устройства не использовались.

Сеть, Core Data и навигация исходного приложения не изменялись. `main` не затронут.
