<#
.SYNOPSIS
    One-line installer for AllyOptimizer. Downloads the latest version from GitHub and runs it.

.DESCRIPTION
    On the handheld, open cmd (or PowerShell) and paste:

        powershell -NoProfile -ExecutionPolicy Bypass -Command "irm https://raw.githubusercontent.com/LuscyPierson/AllyOptimizer/main/install.ps1 | iex"

    It downloads the repository, then starts Main.ps1 as Administrator (accept the UAC prompt)
    and runs every step right away, including the Xbox full screen experience setup.

    To run on a handheld that isn't a ROG Xbox Ally / Ally X, set ALLY_FORCE=1 first:

        set ALLY_FORCE=1 && powershell -NoProfile -ExecutionPolicy Bypass -Command "irm https://raw.githubusercontent.com/LuscyPierson/AllyOptimizer/main/install.ps1 | iex"
#>

$ErrorActionPreference = 'Stop'
$repo   = 'LuscyPierson/AllyOptimizer'
$branch = 'main'

[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12

$dest = Join-Path $env:TEMP 'AllyOptimizer'
$zip  = Join-Path $env:TEMP 'AllyOptimizer.zip'

Write-Host "Downloading AllyOptimizer from github.com/$repo ..." -ForegroundColor Cyan
Invoke-WebRequest -Uri "https://github.com/$repo/archive/refs/heads/$branch.zip" -OutFile $zip -UseBasicParsing

if (Test-Path $dest) { Remove-Item $dest -Recurse -Force }
Expand-Archive -Path $zip -DestinationPath $dest -Force
Remove-Item $zip -Force

$main = Get-ChildItem -Path $dest -Filter 'Main.ps1' -Recurse | Select-Object -First 1
if (-not $main) { throw 'Main.ps1 was not found in the download.' }
Get-ChildItem -Path $main.DirectoryName -File | Unblock-File -ErrorAction SilentlyContinue

$runArgs = @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', "`"$($main.FullName)`"", '-Yes')
if ($env:ALLY_FORCE -match '^(1|true|yes)') { $runArgs += '-Force' }

Write-Host 'Starting AllyOptimizer. Click Yes on the Administrator prompt.' -ForegroundColor Green
Start-Process -FilePath 'powershell.exe' -Verb RunAs -ArgumentList $runArgs
