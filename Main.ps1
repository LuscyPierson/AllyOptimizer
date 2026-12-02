<#
.SYNOPSIS
    Main entry point for AllyOptimizer. Runs every function in AllyOptimizer.ps1.

.DESCRIPTION
    Double-click "Run AllyOptimizer.cmd" (next to this file) to start it.
    - Relaunches itself as Administrator if needed (accept the UAC prompt).
    - Loads AllyOptimizer.ps1 and runs Invoke-AllyOptimize, which calls every step:
        restore point -> remove Widgets/Copilot/Recall -> remove bloat apps -> remove OneDrive
        -> disable telemetry/ads/background apps/services/tasks/startup bloat
        -> gaming tweaks -> auto turn-off on battery -> Storage Sense -> Xbox theme -> wallpaper
        -> install Steam/Epic/Battle.net -> install Chrome + make default -> game runtimes -> disk cleanup
        -> schedule monthly updates -> Windows Update (incl. optional, drivers, other Microsoft
        products) -> Defender -> Store app updates -> app upgrades
        -> Armoury Crate SE set to open after the restart
    - Restarts when finished (with -Yes: after a 60-second countdown; otherwise asks).

.PARAMETER Yes   Start right away without the "Start now?" question (used by install.ps1).
.PARAMETER Mode  Auto (default): Handheld on a ROG Xbox Ally / Ally X, PC on anything else.
                 Handheld: every step. PC: skips the handheld-only steps (auto turn-off on battery,
                 Xbox full screen experience, Armoury Crate) and keeps everyday apps like Notepad.
.PARAMETER Force Same as -Mode Handheld, for handhelds that aren't detected as an Xbox Ally.
.PARAMETER NoFullScreenExperience Don't set up the Xbox full screen experience.
#>
param(
    [switch] $Yes,
    [switch] $NoFullScreenExperience,
    [ValidateSet('Auto', 'Handheld', 'PC')] [string] $Mode = 'Auto',
    [switch] $Force
)

$ErrorActionPreference = 'Stop'
$here = Split-Path -Parent $MyInvocation.MyCommand.Path

# --- Relaunch as Administrator --------------------------------------------
$principal = [Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()
if (-not $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    Write-Host 'Requesting Administrator rights...' -ForegroundColor Yellow
    $relaunch = @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', "`"$($MyInvocation.MyCommand.Path)`"")
    if ($Yes)   { $relaunch += '-Yes' }
    if ($Force) { $relaunch += '-Force' }
    if ($NoFullScreenExperience) { $relaunch += '-NoFullScreenExperience' }
    $relaunch += @('-Mode', $Mode)
    try {
        Start-Process -FilePath 'powershell.exe' -Verb RunAs -ArgumentList $relaunch
    } catch {
        Write-Host 'Administrator rights were declined. AllyOptimizer needs them to run.' -ForegroundColor Red
        Read-Host 'Press Enter to close'
    }
    exit
}

$Host.UI.RawUI.WindowTitle = 'AllyOptimizer'

# Turn off QuickEdit for this window. With it on, clicking or touching the window pauses
# the script (title shows "Select") until a key is pressed, which looks like a freeze.
try {
    Add-Type -Namespace AllyOptimizer -Name ConsoleMode -MemberDefinition @'
[DllImport("kernel32.dll")] public static extern IntPtr GetStdHandle(int nStdHandle);
[DllImport("kernel32.dll")] public static extern bool GetConsoleMode(IntPtr hConsoleHandle, out uint lpMode);
[DllImport("kernel32.dll")] public static extern bool SetConsoleMode(IntPtr hConsoleHandle, uint dwMode);
'@ -ErrorAction Stop
    $stdin = [AllyOptimizer.ConsoleMode]::GetStdHandle(-10)
    [uint32] $consoleMode = 0
    if ([AllyOptimizer.ConsoleMode]::GetConsoleMode($stdin, [ref] $consoleMode)) {
        $consoleMode = $consoleMode -bor 0x80                          # ENABLE_EXTENDED_FLAGS
        if ($consoleMode -band 0x40) { $consoleMode = $consoleMode - 0x40 }   # clear ENABLE_QUICK_EDIT_MODE
        [void][AllyOptimizer.ConsoleMode]::SetConsoleMode($stdin, $consoleMode)
    }
} catch { }
Set-Location $here

# Files copied from the internet / USB are often "blocked"; unblock ours so they load.
Get-ChildItem -Path $here -File | Unblock-File -ErrorAction SilentlyContinue

$core = Join-Path $here 'AllyOptimizer.ps1'
if (-not (Test-Path $core)) {
    Write-Host "AllyOptimizer.ps1 not found in $here" -ForegroundColor Red
    Read-Host 'Press Enter to close'
    exit 1
}

Write-Host ''
Write-Host '==============================================' -ForegroundColor Green
Write-Host '   AllyOptimizer - ROG Xbox Ally / Ally X / PC' -ForegroundColor Green
Write-Host '==============================================' -ForegroundColor Green
Write-Host ''
Write-Host 'This will:'
Write-Host '  - remove bloatware, Widgets, Copilot, Recall and OneDrive'
Write-Host '  - turn off telemetry, ads and startup/background bloat'
Write-Host '  - apply gaming tweaks, Xbox dark theme and wallpaper'
Write-Host '  - set up the Xbox full screen experience'
Write-Host '  - turn the Ally off after 15 min idle on battery (handheld only)'
Write-Host '  - install the Xbox app, Steam, Epic, Battle.net, Chrome and game runtimes'
Write-Host '  - clean up disk space and turn on Storage Sense'
Write-Host '  - run all Windows, driver, Store and app updates'
Write-Host '  - open Armoury Crate SE after the restart for ASUS BIOS updates (handheld only)'
Write-Host '  - schedule updates to run every month'
Write-Host 'A restore point is made first. If it cannot be made, nothing is changed.'
Write-Host ''
$answer = if ($Yes) { 'Y' } else { Read-Host 'Start now? (Y/N)' }
if ($answer -notmatch '^[Yy]') {
    Write-Host 'Cancelled. Nothing was changed.' -ForegroundColor Yellow
    Read-Host 'Press Enter to close'
    exit
}

$ErrorActionPreference = 'Continue'
$started = Get-Date
try {
    . $core
    $device = Get-AllyDevice
    $resolved = if ($Force -and $Mode -eq 'Auto') { 'Handheld' } elseif ($Mode -ne 'Auto') { $Mode } elseif ($device.IsAlly) { 'Handheld' } else { 'PC' }
    Write-Host "Mode: $resolved ($($device.Manufacturer) $($device.Model))" -ForegroundColor Cyan
    Invoke-AllyOptimize -Mode $resolved -NoFullScreenExperience:$NoFullScreenExperience
} catch {
    Write-Host ''
    Write-Host "AllyOptimizer stopped with an error: $($_.Exception.Message)" -ForegroundColor Red
    Write-Host "See the log: $env:ProgramData\AllyOptimizer\AllyOptimizer.log" -ForegroundColor Red
    Read-Host 'Press Enter to close'
    exit 1
}

$elapsed = (Get-Date) - $started
Write-Host ''
Write-Host ("Finished in {0:mm\:ss}." -f $elapsed) -ForegroundColor Green
Write-Host "Log: $env:ProgramData\AllyOptimizer\AllyOptimizer.log"
Write-Host ''
$restartNow = $false
if ($Yes) {
    # One-click mode: restart on its own after a countdown the user can cancel.
    Write-Host 'Restarting in 60 seconds to finish. Press any key to cancel.' -ForegroundColor Yellow
    $restartNow = $true
    try {
        for ($i = 60; $i -gt 0; $i--) {
            Write-Host ("`r  {0,2} " -f $i) -NoNewline
            if ([Console]::KeyAvailable) {
                [void][Console]::ReadKey($true)
                $restartNow = $false
                break
            }
            Start-Sleep -Seconds 1
        }
    } catch {
        Start-Sleep -Seconds 60
    }
    Write-Host ''
} else {
    $restart = Read-Host 'A restart is needed to finish. Restart now? (Y/N)'
    $restartNow = $restart -match '^[Yy]'
}

if ($restartNow) {
    Restart-Computer -Force
} else {
    Write-Host 'Restart cancelled. Restart later to finish.' -ForegroundColor Yellow
    Read-Host 'Press Enter to close'
}
