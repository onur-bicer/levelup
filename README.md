<a id="top"></a>

<p align="center">
  <img src="levelup_app/assets/icon/levelup_256.png" width="112" alt="LevelUp icon">
</p>

<h1 align="center">LevelUp</h1>

<p align="center">
  <b>Habits, goals, exams, workouts and your daily journal, all in one Windows app.</b><br>
  It runs offline, and your focus timer is a flight on a world map.
</p>

<p align="center">
  <a href="https://github.com/onur-bicer/levelup/releases/latest"><img src="https://img.shields.io/badge/Download_for_Windows-2850F0?style=for-the-badge&logoColor=white" alt="Download for Windows"></a>
  <a href="#build-it-yourself"><img src="https://img.shields.io/badge/Build_it_yourself-15171A?style=for-the-badge" alt="Build it yourself"></a>
  <a href="README.tr.md"><img src="https://img.shields.io/badge/T%C3%BCrk%C3%A7e-F2F3EF?style=for-the-badge" alt="Türkçe"></a>
</p>

<p align="center">
  <a href="LICENSE"><img src="https://img.shields.io/badge/license-Apache--2.0-2850F0?style=flat-square" alt="License: Apache-2.0"></a>
  <img src="https://img.shields.io/badge/Windows-10%20%7C%2011-15171A?style=flat-square" alt="Windows 10 | 11">
  <img src="https://img.shields.io/badge/Flutter-desktop-15171A?style=flat-square" alt="Flutter desktop">
  <img src="https://img.shields.io/badge/offline-no%20account-F2A20C?style=flat-square" alt="Offline, no account">
  <img src="https://img.shields.io/badge/languages-EN%20%7C%20TR-15171A?style=flat-square" alt="English and Turkish">
  <a href="https://github.com/onur-bicer/levelup/stargazers"><img src="https://img.shields.io/github/stars/onur-bicer/levelup?style=flat-square&color=2850F0&cacheSeconds=3600" alt="GitHub stars"></a>
</p>

<p align="center">
  <a href="docs/levelup-demo.mp4"><img src="docs/demo.gif" width="880" alt="LevelUp in 20 seconds"></a><br>
  <sub>Watch with sound: <a href="docs/levelup-demo.mp4">docs/levelup-demo.mp4</a></sub>
</p>

<p align="center">
  <a href="#who-is-it-for">Who it's for</a> ·
  <a href="#whats-in-it">What's in it</a> ·
  <a href="#install">Install</a> ·
  <a href="#build-it-yourself">Build</a> ·
  <a href="#take-it-and-make-it-yours">Fork it</a> ·
  <a href="#license-and-attribution">License</a>
</p>

<br>

<h2 align="center" id="who-is-it-for">Who is it for?</h2>

<table align="center">
  <tr>
    <td width="33%" valign="top" align="center"><b>You have a goal</b><br><sub>and want to see how close you're getting.</sub></td>
    <td width="33%" valign="top" align="center"><b>You want a record</b><br><sub>of your progress and a better grip on your own days.</sub></td>
    <td width="33%" valign="top" align="center"><b>You want one place</b><br><sub>for your habits, your workouts and your classes.</sub></td>
  </tr>
</table>

<p align="center"><b>Then LevelUp is for you.</b></p>

<br>

<h2 align="center" id="take-it-and-make-it-yours">Take it and make it yours</h2>

<p align="center">
  You can use LevelUp as it is. You can also fork it and rework it with whatever AI coding tool you like:<br>
  add a section, change the colours, translate it, swap the plane for a train.<br>
  <a href="FORKING.md"><b>FORKING.md</b></a> tells you where things are. The one condition: keep the <a href="NOTICE">NOTICE</a> file and link back to this repo.
</p>

<p align="center"><sub>If you end up using it, a star makes it easier for other people to find.</sub></p>

<div align="center">

| At a glance | |
|---|---|
| Sections | 10, hide the ones you don't use |
| Places on the focus map | about 140,000 |
| Account or internet | not needed |
| Languages | English and Turkish |
| Installer | 15 MB, Windows 10 / 11 |
| License | Apache-2.0 |

</div>

<br>

<h2 id="whats-in-it">What's in it</h2>

<table>
  <tr>
    <td width="55%"><img src="docs/screenshots/en/today.png" alt="Today screen"></td>
    <td width="45%" valign="middle">
      <h3>Today</h3>
      Where you start. Tick off habits, see how many days are left until the next exam, check which workout is next, and rate the day in the evening.
    </td>
  </tr>
  <tr>
    <td width="45%" valign="middle">
      <h3>Focus flights</h3>
      Pick a destination (the map knows about 140,000 places), tear the stub off the boarding pass and the plane takes off. It lands when the time is up, you get a notification, and the flight goes into your ticket archive. Cabin noise is optional.
    </td>
    <td width="55%"><img src="docs/screenshots/en/boarding.png" alt="Boarding pass"></td>
  </tr>
  <tr>
    <td width="55%"><img src="docs/screenshots/en/report.png" alt="Report"></td>
    <td width="45%" valign="middle">
      <h3>Reports and roadmap</h3>
      Weekly and monthly reports compare against the previous period. The 8-week roadmap shows which weeks your exams pile up in, and suggests a pace.
    </td>
  </tr>
  <tr>
    <td width="45%" valign="middle">
      <h3>Yours to shape</h3>
      Don't need exams or the gym? Turn them off in Settings › Sections. They leave the sidebar, the Today screen and the reports, and their data stays where it was. Switch between English and Turkish in Settings › Language.
    </td>
    <td width="55%"><img src="docs/screenshots/en/settings.png" alt="Settings: language and sections"></td>
  </tr>
</table>

**Also inside**

- **Habits**, daily or a few times a week. Forgot to tick one yesterday? Fix it in the 8-week grid.
- **Goals** with a deadline and a progress percentage.
- **Exams** with dates, how ready you feel, and study notes. A reminder comes the evening before and on the morning of the exam.
- **Gym**, which cycles through push, pull and legs on its own and keeps a year-long grid.
- **Journal**: a 1–5 score for the day, a line or two, and a mood chart.
- **Calendar** with day notes and tasks.
- **Levels**: everything you log earns XP, and your level sits in the sidebar.
- **Private**: no account and nothing goes online. Your data is one SQLite file on your own PC, with JSON backup and restore in Settings.
- **At home on Windows**: tray icon, Windows notifications, start with Windows, and it respects reduced motion.

<table>
  <tr>
    <td align="center"><img src="docs/screenshots/en/focus.png" alt="Focus flight"><br><sub>Focus flight</sub></td>
    <td align="center"><img src="docs/screenshots/en/roadmap.png" alt="Roadmap"><br><sub>Roadmap</sub></td>
    <td align="center"><img src="docs/screenshots/en/habits.png" alt="Habits"><br><sub>Habits</sub></td>
  </tr>
</table>

<br>

<h2 id="install">Install</h2>

1. Download `LevelUp-Setup-x.y.z.exe` from [Releases](https://github.com/onur-bicer/levelup/releases/latest).
2. Run it and follow the wizard: language, license, install folder, Start menu folder, desktop shortcut and (optionally) start with Windows.
3. Windows SmartScreen may warn you because the installer is not code-signed. Click *More info → Run anyway*, or [build it yourself](#build-it-yourself).

> [!NOTE]
> It installs for your user only by default, so it doesn't ask for admin rights. Uninstalling leaves your data in `%APPDATA%\com.levelup`; reinstall and you're back where you were.
> Requires Windows 10 or 11, 64-bit.

<br>

<h2 id="build-it-yourself">Build it yourself</h2>

| You need | |
|---|---|
| [Flutter](https://docs.flutter.dev/get-started/install/windows/desktop) | stable channel, Dart 3.14 or newer |
| [Visual Studio 2022+](https://visualstudio.microsoft.com/) | with the **Desktop development with C++** workload |
| Git | any recent version |

```powershell
git clone https://github.com/onur-bicer/levelup.git
cd levelup\levelup_app
flutter pub get
flutter build windows --release
.\build\windows\x64\runner\Release\levelup.exe
```

The `build\windows\x64\runner\Release` folder is the whole app. Copy it wherever you like.

<details>
<summary><b>App closes as soon as it opens?</b></summary>
<br>

The build probably skipped the sqlite3 library. Check that `build\windows\x64\runner\Release\data\flutter_assets\NativeAssetsManifest.json` mentions `sqlite3`. If it doesn't, clean and rebuild:

```powershell
Remove-Item -Recurse -Force .dart_tool\hooks_runner, .dart_tool\flutter_build, build\native_assets
flutter build windows --release
```

</details>

<details>
<summary><b>Make the installer</b> (optional)</summary>
<br>

With [Inno Setup 6](https://jrsoftware.org/isinfo.php):

```powershell
cd ..
& "$env:LOCALAPPDATA\Programs\Inno Setup 6\ISCC.exe" installer\levelup.iss
# -> installer\Output\LevelUp-Setup-1.0.0.exe
```

If Inno Setup is installed for all users, `ISCC.exe` is in `C:\Program Files (x86)\Inno Setup 6\`.

</details>

<details>
<summary><b>Try it without touching your real data</b></summary>
<br>

Point `LEVELUP_DATA_DIR` at an empty folder before you start the app. It will keep its database there instead of in `%APPDATA%`.

</details>

<br>

<h2 id="forking-and-ai-agents">Forking and AI agents</h2>

[FORKING.md](FORKING.md) covers the code layout, how to add a section or a language, the design and animation rules, and the build problems you might run into. If an AI agent is doing the work, it also has to follow [AGENTS.md](AGENTS.md).

<br>

<h2 id="license-and-attribution">License and attribution</h2>

LevelUp is licensed under the [Apache License 2.0](LICENSE) with a [NOTICE](NOTICE) file.

> [!IMPORTANT]
> If you share it, fork it, port it or reuse any part of it, the license asks two things of you: keep the NOTICE file, and credit this project with a link to https://github.com/onur-bicer/levelup in your README and on your app's About or License screen.

| Third-party material | Source | License |
|---|---|---|
| City data | [countries-states-cities-database](https://github.com/dr5hn/countries-states-cities-database) by dr5hn; the app ships a trimmed derivative (`assets/map/world_cities.tsv.gz`: names, country codes, coordinates) | [ODbL 1.0](https://opendatacommons.org/licenses/odbl/1-0/) |
| Coastlines | [Natural Earth](https://www.naturalearthdata.com/) | Public domain |
| Font | [Bricolage Grotesque](https://github.com/ateliertriay/bricolage) | SIL Open Font License 1.1 |
| Flutter and Dart packages | see *Settings → Licenses and sources* in the app | each its own |

<br>

<p align="center">
  <sub>Made by <a href="https://github.com/onur-bicer">Onur Biçer</a> · Copyright 2026 · Apache-2.0 · <a href="#top">Back to top</a></sub>
</p>
