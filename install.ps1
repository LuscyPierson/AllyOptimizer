<#
.SYNOPSIS
    One-line installer for AllyOptimizer. Downloads the latest version from GitHub and runs it.

.DESCRIPTION
    On the handheld, open cmd (or PowerShell) and paste:

        powershell -NoProfile -ExecutionPolicy Bypass -Command "irm https://raw.githubusercontent.com/LuscyPierson/AllyOptimizer/main/install.ps1 | iex"

    It downloads the repository, then starts Main.ps1 as Administrator (accept the UAC prompt)
    and runs every step right away, including the Xbox full screen experience setup.

    It picks the mode on its own: Handheld on a ROG Xbox Ally / Ally X, PC on anything else.
    To choose, set ALLY_MODE first (PC or Handheld), for example on another handheld:

        set ALLY_MODE=Handheld && powershell -NoProfile -ExecutionPolicy Bypass -Command "irm https://raw.githubusercontent.com/LuscyPierson/AllyOptimizer/main/install.ps1 | iex"

    To leave out the Xbox full screen experience, put "set ALLY_FSE=0 && " in front instead.
#>

$ErrorActionPreference = 'Stop'
$repo   = 'LuscyPierson/AllyOptimizer'
$branch = 'main'

[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12

# Not in %TEMP%: AllyOptimizer's disk cleanup empties %TEMP% while it runs.
$dest = Join-Path $env:LOCALAPPDATA 'AllyOptimizer'
$zip  = Join-Path $env:LOCALAPPDATA 'AllyOptimizer.zip'

Write-Host "Downloading AllyOptimizer from github.com/$repo ..." -ForegroundColor Cyan
Invoke-WebRequest -Uri "https://github.com/$repo/archive/refs/heads/$branch.zip" -OutFile $zip -UseBasicParsing

if (Test-Path $dest) { Remove-Item $dest -Recurse -Force }
Expand-Archive -Path $zip -DestinationPath $dest -Force
Remove-Item $zip -Force

$main = Get-ChildItem -Path $dest -Filter 'Main.ps1' -Recurse | Select-Object -First 1
if (-not $main) { throw 'Main.ps1 was not found in the download.' }
Get-ChildItem -Path $main.DirectoryName -File | Unblock-File -ErrorAction SilentlyContinue

$runArgs = @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', "`"$($main.FullName)`"", '-Yes')
$mode = "$env:ALLY_MODE".Trim()
if ($mode -match '^(pc|handheld)$') { $runArgs += @('-Mode', $mode) }
elseif ($env:ALLY_FORCE -match '^(1|true|yes)') { $runArgs += '-Force' }
if ("$env:ALLY_FSE".Trim() -match '^(0|false|no)$') { $runArgs += '-NoFullScreenExperience' }

Write-Host 'Starting AllyOptimizer. Click Yes on the Administrator prompt.' -ForegroundColor Green
Start-Process -FilePath 'powershell.exe' -Verb RunAs -ArgumentList $runArgs
