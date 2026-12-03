<#
.SYNOPSIS
    Starts AllyOptimizer from this folder, for example from a USB drive.

.DESCRIPTION
    Run it with "Run AllyOptimizer.cmd" next to it. With internet, it runs the latest version
    from GitHub (same as the one-line command). Without internet, or if the download fails, it
    copies the files on this drive to the PC and runs them, so the drive can be unplugged and
    the steps after the restart still work.

.PARAMETER Console  The no-window version: starts straight away and asks nothing.
.PARAMETER Offline  Always use the files on this drive, even with internet.
#>
param([switch] $Console, [switch] $Offline)

$ErrorActionPreference = 'Stop'
$src  = $PSScriptRoot
$repo = 'LuscyPierson/AllyOptimizer'
$host.UI.RawUI.WindowTitle = 'AllyOptimizer'
if ($Console) { $env:ALLY_CONSOLE = '1' }

# 1. Online: latest version from GitHub.
if (-not $Offline) {
    try {
        [void][Net.Dns]::GetHostAddresses('raw.githubusercontent.com')
        [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
        Write-Host 'Getting the latest version from GitHub...' -ForegroundColor Cyan
        $installer = Join-Path $env:LOCALAPPDATA 'AllyOptimizer-install.ps1'
        Invoke-WebRequest -Uri "https://raw.githubusercontent.com/$repo/main/install.ps1" -OutFile $installer -UseBasicParsing
        & $installer
        Remove-Item $installer -Force -ErrorAction SilentlyContinue
        return
    } catch {
        Write-Host "No internet or the download failed; using the files on this drive." -ForegroundColor Yellow
    }
}

# 2. Offline: copy this drive's files to the PC and run them from there.
$dest = Join-Path $env:LOCALAPPDATA 'AllyOptimizer\local'
if ($src.TrimEnd('\') -ne $dest.TrimEnd('\')) {
    if (Test-Path $dest) { Remove-Item $dest -Recurse -Force }
    New-Item -ItemType Directory -Path $dest -Force | Out-Null
    Get-ChildItem -Path $src -File | Copy-Item -Destination $dest -Force
}
Get-ChildItem -Path $dest -File | Unblock-File -ErrorAction SilentlyContinue
if (-not (Test-Path (Join-Path $dest 'AllyOptimizerGui.ps1'))) {
    Write-Host "AllyOptimizer's files weren't found next to this script ($src)." -ForegroundColor Red
    Read-Host 'Press Enter to close'
    return
}

if ($Console) {
    Write-Host 'Starting AllyOptimizer. Click Yes on the Administrator prompt.' -ForegroundColor Green
    Start-Process -FilePath 'powershell.exe' -Verb RunAs -ArgumentList @(
        '-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', "`"$(Join-Path $dest 'Main.ps1')`"", '-Yes')
} else {
    Write-Host 'Opening AllyOptimizer. Click Yes on the Administrator prompt, then Optimize.' -ForegroundColor Green
    Start-Process -FilePath 'powershell.exe' -Verb RunAs -WindowStyle Hidden -ArgumentList @(
        '-NoProfile', '-ExecutionPolicy', 'Bypass', '-WindowStyle', 'Hidden', '-File', "`"$(Join-Path $dest 'AllyOptimizerGui.ps1')`"")
}
