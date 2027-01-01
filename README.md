# AllyOptimizer

One-button cleanup and setup for the **ROG Xbox Ally** and **ROG Xbox Ally X**, and for **regular Windows PCs**.

It removes Windows bloat, turns off telemetry and ads, installs Chrome, and frees up disk space. Everything the handheld needs (Xbox, Armoury Crate, the Store, AMD drivers) is left alone.

Running SteamOS instead of Windows? Use [SteamOSOptimizer](https://github.com/LuscyPierson/SteamOSOptimizer).

## Quick start (one button)

### On a handheld (easiest)

Use whichever is easier:
- **Browser:** open **[luscypierson.github.io/AllyOptimizer](https://luscypierson.github.io/AllyOptimizer/)** and tap **Download AllyOptimizer**. Open the downloaded file. If Windows says "Windows protected your PC", tap **More info**, then **Run anyway**.
- **Run box or cmd:** press **Win + R** (or open cmd), type this and press Enter:
  ```
  powershell "irm luscypierson.github.io/AllyOptimizer/i|iex"
  ```

On a handheld the window opens full screen and works with the built-in controller: **A** presses the selected button, and the D-pad moves between buttons. **Optimize** is selected when the window opens, so you just press **A**.

### On any PC

The first time, open **Command Prompt** (or PowerShell), paste this and press Enter:

```bat
powershell -NoProfile -ExecutionPolicy Bypass -Command "irm https://raw.githubusercontent.com/LuscyPierson/AllyOptimizer/main/install.ps1 | iex"
```

Click **Yes** on the Administrator prompt. The AllyOptimizer window opens, and an **AllyOptimizer** button is added to your desktop for next time. That button always runs the latest version.

1. Click **Optimize**. Everything runs, with live progress in the window. When it's done, the device restarts after a 60-second countdown (**Not now** cancels it).
2. After the restart, the window opens again by itself and finishes the steps that need a restart first: app removals that got stuck, Xbox app and Gaming Services updates, and the Windows updates that only appear after a restart. If Windows needs more restarts for updates, it restarts and carries on, up to 3 times, then removes itself.

Two things Windows doesn't let a script do. Both are one tap:
- **Home app:** set it to Xbox in **Settings > Gaming > Full screen experience**. The window reminds you at the end.
- **ASUS updates (Ally only):** after the restart, once the Windows updates are done, Armoury Crate SE opens and runs **Update Center > Check for updates > Update all** by itself. Keep the handheld plugged in. A BIOS update ends with a restart that Armoury Crate asks you to confirm.

If something goes wrong, the window says so, and the full log is at `C:\ProgramData\AllyOptimizer\AllyOptimizer.log`.

### Handheld or PC

The window picks the mode on its own, and you can change it in the **Mode** box before clicking Optimize:

| Mode | Picked for | Difference |
|---|---|---|
| **Handheld** | ROG Xbox Ally / Ally X | Every step. |
| **PC** | Any other Windows PC | Skips the handheld-only steps (auto turn-off on battery, Armoury Crate SE) and keeps everyday apps: Notepad, Calculator, Paint, Photos, Snipping Tool, Camera, Sound Recorder, Sticky Notes and Clock. |

Choose **Handheld** on a handheld that isn't an Xbox Ally (Legion Go, MSI Claw, original ROG Ally). Untick **Xbox full screen experience** to leave it out.

### Without the window

For the console version, which starts straight away with no window, put `set ALLY_CONSOLE=1 && ` in front of the command. With it, `set ALLY_MODE=PC && `, `set ALLY_MODE=Handheld && ` and `set ALLY_FSE=0 && ` choose the mode and leave out the full screen experience.

## Quick start (from a USB drive)

**Make the USB drive** (once):
- **On any computer:** on GitHub click **Code > Download ZIP**, unzip it, rename the folder to `AllyOptimizer` and copy it to the USB drive.
- **On a Mac,** from this folder in Terminal:

  ```bash
  bash make-usb.sh /Volumes/YOUR_USB_NAME
  ```

**On the Ally or PC:** plug in the drive, open it and double-click **`AllyOptimizer\Run AllyOptimizer.cmd`**. Click **Yes** on the Administrator prompt, then **Optimize**.

Or run it as a command: press **Win+R**, paste this and press Enter. It finds the drive by itself, whatever its letter:

```
powershell -c "gdr -PSP FileSystem|foreach{gci $_.Root -Filter 'Run AllyOptimizer.cmd' -Depth 1 -EA 0}|select -f 1|foreach{start $_.FullName}"
```

- **With internet** it runs the latest version from GitHub, so the drive never goes out of date.
- **Without internet** it copies the files on the drive to the PC and runs them. You can unplug the drive; the steps after the restart still work. Steps that download things (updates, Chrome, the Xbox app) are skipped or wait for a connection.
- **Options:** in cmd, run the file with `-Console` for the no-window version, or `-Offline` to always use the files on the drive, for example `"E:\AllyOptimizer\Run AllyOptimizer.cmd" -Console`.

To use the console version from a folder, run `Main.ps1` (`-Mode PC` or `-Mode Handheld` to choose the mode).

### Restore point

A System Restore point is always made first. If System Protection is off (common on desktop PCs), it's turned on. If a restore point still can't be made, AllyOptimizer stops and changes nothing.

## What it does

| Step | Details |
|---|---|
| Restore point | Turns on System Protection if needed and creates a System Restore point so you can roll back. Stops if it can't. |
| Widgets, Copilot, Recall | Uninstalls them and sets policies so Windows updates don't bring them back. |
| Bloat apps | Removes Clipchamp, Bing News/Weather, Solitaire, Teams, Mail and Calendar, Outlook, Maps, Tips, Feedback Hub, Phone Link, Photos, Camera, Paint, Notepad, Calculator, Snipping Tool and more, for all users. In PC mode, Notepad, Calculator, Paint, Photos, Snipping Tool, Camera, Sound Recorder, Sticky Notes and Clock are kept. |
| OneDrive | Uninstalls OneDrive. Files already in your OneDrive folder stay where they are. |
| Telemetry and ads | Sets telemetry to the minimum. Turns off the advertising ID, activity history, Start and lock screen ads, tips, suggested apps and Bing results in Start search. |
| Background apps | Stops Store apps running in the background, which saves battery. |
| Services and tasks | Disables telemetry, Maps, error reporting, demo mode and other unneeded services and scheduled tasks. |
| Startup bloat | Stops Edge Startup Boost and Edge running in the background, and removes Teams, OneDrive and Edge auto-start entries. Game launchers are left alone. |
| Gaming tweaks | Turns on Game Mode, hardware-accelerated GPU scheduling and optimizations for windowed games. Turns off Game Bar background recording. Gives games higher CPU/GPU priority, turns off mouse acceleration, and stops the Sticky Keys pop-ups. Memory Integrity is not changed. |
| Auto turn-off | Handheld only. On battery, the Ally turns off (hibernates) after 15 minutes idle. Your games and apps are saved and come back when you press power. Nothing changes when it's plugged in. |
| Storage Sense | Cleans temp files and old Recycle Bin items automatically every month. Downloads is never touched. |
| Xbox theme | Dark mode, Xbox-green (#107C10) accent on Start, the taskbar, title bars and Settings (automatic accent from the wallpaper is turned off), file extensions shown, and File Explorer opens to This PC. |
| Xbox full screen experience | Both modes. Installs the Xbox app and Gaming Services if missing. On anything other than an Xbox Ally (other handhelds, desktops, laptops, Intel/AMD or ARM) it also unlocks the full screen experience: marks the device as a handheld and turns on its Windows feature flags with ViVeTool. Then opens **Settings > Gaming** so you can set Xbox as the home app. To leave it out, put `set ALLY_FSE=0 && ` in front of the one-line command. |
| Chrome | Installs **Google Chrome** if it's missing. Your default browser isn't changed. |
| Xbox app | Installs the **Xbox app** and **Gaming Services** from the Microsoft Store if they're missing, and updates them if they're already there (the Xbox app won't open until a required update is installed), in both modes, even if you leave out the full screen experience. If winget can't install them, it repairs winget's Store source and tries again, then opens the Store page so you can click **Get** or **Update**. |
| Game runtimes | Installs Visual C++ 2015–2022 (x64 and x86), DirectX and .NET Desktop Runtime 8, which prevents "VCRUNTIME140.dll is missing" errors. |
| Disk cleanup | Deletes temp files, the Windows Update cache, crash dumps and the DirectX/AMD shader caches and empties the Recycle Bin. It doesn't run DISM. |
| Updates | Installs **every** Windows update: security, cumulative, optional and preview updates, ASUS/AMD drivers, and updates for other Microsoft products. Also updates Defender definitions and Microsoft Store apps (Xbox, Gaming Services), and upgrades apps through winget (Chrome and any others you installed). Then, after the restart and once Windows has no more restarts to do, opens **Armoury Crate SE** and starts its updates (BIOS, firmware, drivers): it presses **Update Center > Check for updates > Update all** for you. |
| Monthly updates | Schedules the updates to run automatically on the 1st of every month (see [Monthly updates](#monthly-updates)). |
| Summary | Shows a summary at the end: device, disk space freed, which apps are installed (including the Xbox app and Gaming Services), the next update run, and whether a restart is needed. |
| What was deleted | The very last thing shown, under a `========` line: how much was deleted in all, then each item (every removed app, OneDrive, and each cache or temp folder) with its size. The window's status line shows the total too. After the restart, the list also includes anything the finishing steps removed. |

### Never touched

- Xbox app, Xbox full screen experience, Game Bar, Gaming Services
- Microsoft Store and App Installer
- Armoury Crate SE and other ASUS software (controls, buttons, power settings, RGB)
- AMD drivers and software, audio, Wi-Fi, Bluetooth, touch
- Sleep and hibernate
- Your wallpaper and lock screen

## Files

| File | Purpose |
|---|---|
| `install.ps1` | The one-command installer: downloads this repo from GitHub and runs `Main.ps1`. |
| `AllyOptimizerGui.ps1` | The one-button window. |
| `docs/` | The download page and short installer at [luscypierson.github.io/AllyOptimizer](https://luscypierson.github.io/AllyOptimizer/) (GitHub Pages). |
| `Run AllyOptimizer.cmd` | Double-click this to start from a folder or USB drive (runs `start.ps1`). |
| `start.ps1` | Runs the latest version from GitHub, or the files on the drive when offline. |
| `make-usb.sh` | Copies AllyOptimizer onto a USB drive from a Mac. |
| `Main.ps1` | Asks for Administrator rights, confirms with you, runs every step, then restarts (asks first, or counts down 60 seconds when started by the one-line command). |
| `AllyOptimizer.ps1` | All the functions that do the work. |
| `xboxWallpaper.jpg` | Wallpaper for `Set-AllyWallpaper`, if you run it yourself. The main run doesn't change your wallpaper. |

## Running individual steps

Open PowerShell **as Administrator** in this folder:

```powershell
Set-ExecutionPolicy -Scope Process Bypass -Force
. .\AllyOptimizer.ps1
```

Then run any function. Add `-WhatIf` to see what it would do without changing anything.

| Function | What it does |
|---|---|
| `Invoke-AllyFinishSetup` | The steps that need a restart first (run by the window after the restart). |
| `Invoke-AllyOptimize` | Runs every step below, in order. Use `-Mode PC` or `-Mode Handheld` to choose the mode. |
| `Get-AllyDevice` | Shows whether this is an Ally or an Ally X. |
| `New-AllyRestorePoint` | Creates a restore point. |
| `Remove-AllyShellExtras` | Uninstalls Widgets, Copilot and Recall. |
| `Get-AllyBloatApps` | Lists the removable apps that are installed. |
| `Remove-AllyBloatApps` | Removes the bloat apps. |
| `Remove-AllyOneDrive` | Uninstalls OneDrive. |
| `Disable-AllyTelemetry` | Turns off telemetry and tracking. |
| `Disable-AllySuggestions` | Turns off ads, tips and suggested apps. |
| `Disable-AllyShellExtras` | Policy-only: hides Widgets, Copilot, Recall and Bing search. |
| `Disable-AllyBackgroundApps` | Stops Store apps running in the background. |
| `Disable-AllyServices` | Disables unneeded services. |
| `Disable-AllyScheduledTasks` | Disables telemetry scheduled tasks. |
| `Disable-AllyStartupBloat` | Stops Edge, Teams and OneDrive starting at sign-in. |
| `Set-AllyGamingTweaks` | Applies the gaming performance settings. |
| `Set-AllyAutoOff` | Turns off after 15 min idle on battery. Use `-Minutes` to change it. |
| `Enable-AllyStorageSense` | Turns on monthly automatic cleanup. |
| `Set-AllyAppearance` | Applies dark mode, the Xbox-green accent and File Explorer tweaks. |
| `Install-AllyRuntimes` | Installs Visual C++, DirectX and .NET runtimes. |
| `Show-AllySummary` | Shows the end-of-run summary. |
| `Enable-AllyFullScreenExperience` | Sets up the Xbox full screen experience. |
| `Disable-AllyFullScreenExperience` | Undoes the unlock on a non-Ally device (device type and feature flags). The Xbox app stays. |
| `Set-AllyWallpaper` | Sets the wallpaper everywhere. Use `-Path` for another image, `-NoEnforce` to let users change it. |
| `Reset-AllyWallpaper` | Unlocks the wallpaper so it can be changed in Settings again. |
| `Install-AllyChrome` | Installs Chrome. |
| `Install-AllyXboxApp` | Installs the Xbox app and Gaming Services if they're missing, and updates them. |
| `Clear-AllyTempFiles` | Runs the disk cleanup. |
| `Update-Ally` | Runs every update below. Use `-NoWait` to skip pausing for Armoury Crate. |
| `Update-AllyWindows` | Installs all Windows updates: optional and preview updates, drivers, and other Microsoft products. |
| `Enable-AllyMicrosoftUpdate` | Turns on updates for other Microsoft products and "Get the latest updates as soon as they're available". |
| `Update-AllyDefender` | Updates Defender virus definitions. |
| `Update-AllyStoreApps` | Updates Microsoft Store apps. |
| `Update-AllyApps` | Upgrades all apps through winget. |
| `Update-AllyArmouryCrate` | Opens Armoury Crate SE and starts its updates. Use `-AtNextSignIn` to do it after the next restart instead. |
| `Start-AllyArmouryCrateUpdate` | Opens Armoury Crate SE and presses Update Center > Check for updates > Update all. |
| `Register-AllyUpdateSchedule` | Schedules updates monthly. Use `-Day` (1–28) and `-Time` (`HH:mm`) to change when. |
| `Get-AllyUpdateSchedule` | Shows the monthly tasks and their last and next run. |
| `Unregister-AllyUpdateSchedule` | Removes the monthly tasks. |

Examples:

```powershell
Invoke-AllyOptimize -WhatIf            # preview the whole run
Invoke-AllyOptimize -Mode PC           # run for a regular PC
Remove-AllyBloatApps -Extra 'Some.App' # also remove another app
Set-AllyWallpaper -Path 'D:\halo.jpg'  # use a different wallpaper
```

## Running it again

Running AllyOptimizer again skips what's already done: removed apps, settings, services, runtimes, Chrome, the Xbox look, auto turn-off, and the monthly schedule (your chosen day and time are kept). These still run every time:

- Updates, unless they already ran in the last 24 hours. To check sooner, run `Update-Ally`.
- Disk cleanup, to clear what has built up since.
- The restore point, unless one was made in the last 24 hours.

## Monthly updates

Running AllyOptimizer creates two tasks in Task Scheduler, under **Task Scheduler Library > AllyOptimizer**:

| Task | When | What it does |
|---|---|---|
| Monthly Updates | 1st of the month, 3:00 AM | Runs in the background with no windows. Installs all Windows updates (optional, drivers, other Microsoft products), Defender definitions, Store app updates and winget app upgrades. |
| Armoury Crate Updates | 1st of the month, 12:00 PM | Opens Armoury Crate SE and starts its updates (BIOS, firmware, drivers). |

- If the Ally is asleep or off at those times, each task runs as soon as it's next on and connected to the internet.
- The monthly tasks **never** restart the device, so a game is never interrupted. Windows prompts you to restart when an update needs it.
- The scripts are copied to `C:\ProgramData\AllyOptimizer`, so the schedule keeps working if you delete this folder.

```powershell
Register-AllyUpdateSchedule -Day 15 -Time 04:00   # change the schedule
Get-AllyUpdateSchedule                            # check last/next run
Unregister-AllyUpdateSchedule                     # stop monthly updates
```

## Log

Every action is logged to:

```
C:\ProgramData\AllyOptimizer\AllyOptimizer.log
```

## Things to know

- **Handheld steps only run on the Ally.** Any other device gets PC mode unless you choose Handheld (see [Handheld or PC](#handheld-or-pc)).
- **Armoury Crate updates are started for you.** ASUS doesn't offer a command-line updater, so AllyOptimizer opens Armoury Crate SE and presses **Update Center > Check for updates > Update all** through Windows UI Automation. It runs only after Windows has finished its own restarts, so the two never fight. Keep the handheld plugged in for BIOS updates; Armoury Crate asks before the restart that flashes the BIOS. If a future Armoury Crate version renames those buttons, it's left open on screen and the log says which button to tap.
- **Auto turn-off timing.** The Ally goes to sleep after 15 idle minutes on battery and then hibernates (fully off). On some devices Windows counts the hibernate timer from when sleep starts, so it can take up to 30 minutes to fully power off. Change the time with `Set-AllyAutoOff -Minutes 10`.
- **Shader cache.** Games stutter briefly the first time you launch them after a cleanup, while the cache rebuilds.
- **Removed apps** like Notepad, Calculator, Paint and Photos can be reinstalled from the Microsoft Store.
- **Xbox full screen experience home app.** Windows doesn't let a script pick the home app, so the script opens the Settings page for you: set **Home app** to **Xbox** and turn on **Enter full screen experience on startup**. On anything other than the Xbox Ally, restart once before the option appears. Win+F11 opens it any time.
- **Xbox full screen experience background** can't be set by a script. Set it in the Xbox app under Settings > Personalization.

## Undo

- **Everything:** open **Create a restore point** > **System Restore** and pick the "AllyOptimizer - before changes" point.
- **Wallpaper lock only:** run `Reset-AllyWallpaper`.
- **Monthly updates:** run `Unregister-AllyUpdateSchedule`.
- **Xbox full screen experience unlock (non-Ally devices):** run `Disable-AllyFullScreenExperience`, then restart.
- **An app:** reinstall it from the Microsoft Store.
