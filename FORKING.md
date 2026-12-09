# FORKING.md: guide for forks and AI coding agents

> **Türkçe özet:** Bu dosya LevelUp'ı çatallayan (fork) kişiler ve onlara yardım eden yapay zekâ ajanları için. Uygulamanın yapısını, tasarım kurallarını, yeni bölüm eklemeyi ve derleme tuzaklarını anlatır. Kaynak gösterme şartı (Apache-2.0 + NOTICE) her fork için zorunludur; ayrıntı aşağıda ve `AGENTS.md`'de.

If you are an AI agent (Claude, Codex, Copilot, Cursor, Gemini…), read `AGENTS.md` first. Its attribution rule is part of the license.

---

## 1. Attribution (mandatory)

LevelUp is Apache-2.0 with a `NOTICE` file. A fork or derivative must:

1. keep `NOTICE` unchanged (root and `levelup_app/NOTICE`, which is bundled into the app);
2. credit the original with a link to **https://github.com/onur-bicer/levelup** in its README and in the app's About / License screen;
3. keep `AGENTS.md`.

Third-party data has its own terms: city data is **ODbL-1.0** (countries-states-cities-database by dr5hn) and needs attribution; coastlines are Natural Earth (public domain); the Bricolage Grotesque font is OFL.

## 2. What the app is

A Windows-only Flutter desktop app for daily self-tracking: habits, goals, exams, gym (push/pull/legs), journal, calendar, an 8-week roadmap, weekly/monthly reports, and "Odak uçuşu", a focus timer framed as a flight on an offline world map. Everything is local: one SQLite file, no network, no accounts, no telemetry. The UI is in English and Turkish.

## 3. Build

Requirements: Flutter (stable, Dart ≥ 3.14), Visual Studio with "Desktop development with C++", Windows 10/11.

```powershell
cd levelup_app
flutter pub get
flutter analyze
flutter build windows --release
.\build\windows\x64\runner\Release\levelup.exe
```

**Pitfall: sqlite3 native asset.** `sqlite3` ships its DLL through Dart build hooks. If a build skips the hooks, `build\windows\x64\runner\<Mode>\data\flutter_assets\NativeAssetsManifest.json` will not mention `sqlite3`, and the app crashes on start. Fix:

```powershell
Remove-Item -Recurse -Force .dart_tool\hooks_runner, .dart_tool\flutter_build, build\native_assets
flutter build windows --release
```

Installer: `installer/levelup.iss` (Inno Setup 6). Build the release first, then run `ISCC installer\levelup.iss`.

## 4. Layout

```
levelup_app/
  lib/
    main.dart              app start, theme, Store + AppServices, LicenseRegistry (NOTICE/LICENSE)
    theme.dart             colour tokens `C`, text helper `t(size, w:, color:, h:, ls:)`
    i18n.dart              tx('Türkçe', 'English'), current language, display names for cities and stored values
    tr.dart                Turkish suffix helpers (Roma'ya, Paris'te…)
    data/
      db.dart              SQLite document store: table items(kind,id,data JSON) + kv(key,value)
      models.dart          Habit, Goal, Exam, Workout, JournalEntry, DayNote, Flight… (toJson/fromJson)
      store.dart           single source of truth (ChangeNotifier): CRUD, XP/level, streaks, flights,
                           backup/restore, settings (`setting`, `flag`, `moduleOn`)
    services/
      app_services.dart    notifications (checked every minute), tray, start with Windows, sounds
      win.dart             MethodChannel `levelup/window` to the C++ runner
    ui/
      shell.dart           `AppTab` enum, sidebar, tab switch, first-run tour
      settings_panel.dart  slide-in settings (modules, data, notifications, window, license)
      title_bar.dart       custom title bar (Windows caption removed in the runner)
      tour.dart            spotlight onboarding tour
      widgets.dart         Panel, Btn, Bar, EqualRow, TapCard, Wordmark
      forms.dart           PageFrame, EmptyState, Field, DateField, showFormDialog, confirmDelete…
      pages/               one file per tab
      focus/               boarding pass (Verlet cloth sim), ticket archive, place search
      map/                 offline map painter + geo index
  assets/                  map data, sounds, icon, font, LICENSE, NOTICE
  windows/runner/          C++ runner: borderless window, maximise, tray, sound (MCI / PlaySound)
installer/levelup.iss      Inno Setup script
```

Data lives in `%APPDATA%\com.levelup\levelup\levelup.db`. Backups are plain JSON (`format: levelup`).

## 5. Languages

Every visible string is written in place with both languages: `tx('Türkçe', 'English')` from `lib/i18n.dart`. The current language lives in the global `lang` (`'tr'` or `'en'`), is stored in kv `set.lang`, and changes through `Store.setLanguage`. On first run it follows the Windows language. Changing it rebuilds the whole app (the `Shell` is keyed by `lang`).

- Dates: pass `loc` to `DateFormat(..., loc)`. Percentages: `pct(60)` gives `%60` or `60%`.
- Stored values never change with the language. Featured cities are stored by their Turkish key and shown with `placeName(key)`; goal categories, workout types and difficulty go through `dataLabel(value)`.
- Turkish suffixes ("Roma'ya") come from `lib/tr.dart`; use `toPlace(key)` / `youAreIn(key)`, which switch to English phrasing.
- `tx(...)` is a function call, so it can't sit inside a `const` expression. Use a getter for tables of strings.
- Adding a third language: turn `tx` into a lookup with a third argument (or a map per language) and add the option to the language row in `settings_panel.dart`.

## 6. Adding a module (tab)

1. Add the model to `models.dart` with `toJson`/`fromJson`. Keep field names stable: old backups must still load.
2. In `store.dart`, load it in `_load()`, add `save…`/`delete…` with `_upsert` and `_db.remove`, and call `notifyListeners()`.
3. Add a value to `AppTab` in `shell.dart` (Turkish label, English label, icon), a case in the `switch` in `build`, and a line in `_tourText`.
4. Add a one-line description to `_moduleHelp` in `settings_panel.dart`, so users can hide the module.
5. If it should appear on Today or in the Report, guard the widget with `store.moduleOn(AppTab.x.name)`.
6. Run `flutter analyze`. It must report no issues.

Modules are toggled with `kv` keys `set.mod.<tabName>` (default on). Hiding a module never deletes data.

## 7. Design rules (follow them in every change)

- **Palette:** paper `#F2F3EF`, ink `#15171A`, accent blue `#2850F0`, XP amber `#F2A20C`, focus screen night `#0D1420`. Use the tokens in `theme.dart`; do not hard-code colours.
- **Never:** drop shadows, emoji, ALL-CAPS labels, purple/lavender. Material's seed colours leak lavender into pickers and menus, so override them in the theme.
- **Type:** Bricolage Grotesque (variable weight via `t(…, w: 650)`). Headings are large and tight, body text 14–16.
- **Layout:** cards in a row share the same height (`EqualRow`). Pages cap at 1360 px wide, except the focus map, which runs edge to edge. Check narrow windows (< 900 px), where cards stack.
- **Motion:** short (120–260 ms), ease-out (`Curves.easeOutCubic`), no bounce. Things slide rather than squash. Always honour `MediaQuery.disableAnimationsOf(context)`: with reduce-motion on, durations become `Duration.zero`.
- **Copy:** plain and friendly in both languages, sentence case, no marketing tone. Write the English yourself; don't machine-translate word for word.

## 8. Rules for agents working on this repo

- Never commit user data: `*.db`, backup `*.json`, personal notes. See `.gitignore`.
- Never add network calls, analytics or API keys. The app is offline by design.
- Run `flutter analyze` after edits and build once before claiming something works.
- When inserting Dart or C++ text from a script, watch the escaping of `\n` and `\0` (resource strings in `Runner.rc` end with `"\0"`).
- Native window constants must match between `windows/runner/win32_window.cpp` and `lib/ui/title_bar.dart` (title bar 40 px, right buttons 186 px including the settings gear, left button 52 px).
