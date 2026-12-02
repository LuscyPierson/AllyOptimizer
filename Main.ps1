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
        products) -> Defender -> Store app updates -> app upgrades -> Armoury Crate SE updates
    - Asks to restart when finished.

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
Write-Host '  - run all Windows, driver, Store, app and Armoury Crate updates'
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
$restart = Read-Host 'A restart is needed to finish. Restart now? (Y/N)'
if ($restart -match '^[Yy]') {
    Restart-Computer -Force
} else {
    Write-Host 'Remember to restart later.' -ForegroundColor Yellow
    Read-Host 'Press Enter to close'
}
