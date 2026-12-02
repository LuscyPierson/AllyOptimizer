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
.PARAMETER Force Run even if the device isn't detected as a ROG Xbox Ally / Ally X.
#>
param(
    [switch] $Yes,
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
    try {
        Start-Process -FilePath 'powershell.exe' -Verb RunAs -ArgumentList $relaunch
    } catch {
        Write-Host 'Administrator rights were declined. AllyOptimizer needs them to run.' -ForegroundColor Red
        Read-Host 'Press Enter to close'
    }
    exit
}

$Host.UI.RawUI.WindowTitle = 'AllyOptimizer'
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
Write-Host '   AllyOptimizer - ROG Xbox Ally / Ally X'      -ForegroundColor Green
Write-Host '==============================================' -ForegroundColor Green
Write-Host ''
Write-Host 'This will:'
Write-Host '  - remove bloatware, Widgets, Copilot, Recall and OneDrive'
Write-Host '  - turn off telemetry, ads and startup/background bloat'
Write-Host '  - apply gaming tweaks, Xbox dark theme and wallpaper'
Write-Host '  - set up the Xbox full screen experience'
Write-Host '  - turn the Ally off after 15 min idle on battery'
Write-Host '  - install Steam, Epic, Battle.net, Chrome and game runtimes'
Write-Host '  - clean up disk space and turn on Storage Sense'
Write-Host '  - run all Windows, driver, Store and app updates'
Write-Host '  - open Armoury Crate SE after the restart for ASUS BIOS updates'
Write-Host '  - schedule updates to run every month'
Write-Host 'A restore point is made first.'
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
    if (-not $Force -and -not (Get-AllyDevice).IsAlly) {
        Write-Host ''
        Write-Host 'This does not look like a ROG Xbox Ally / Ally X, so nothing was changed.' -ForegroundColor Yellow
        Write-Host 'To run it anyway, run it again with -Force (or set ALLY_FORCE=1 before the one-line command).' -ForegroundColor Yellow
        Read-Host 'Press Enter to close'
        exit 1
    }
    Invoke-AllyOptimize -Force:$Force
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
    Write-Host 'Restart cancelled. Restart later to finish; Armoury Crate SE opens after the restart.' -ForegroundColor Yellow
    Read-Host 'Press Enter to close'
}
