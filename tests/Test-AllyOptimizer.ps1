<#
.SYNOPSIS
    Tests AllyOptimizer on a throwaway GitHub Windows machine (see .github/workflows/windows-test.yml).
.DESCRIPTION
    Changes real settings on the machine it runs on, so it refuses to run anywhere else.
    Not covered: real app removals, restore points, Windows Update, Armoury Crate and the Ally itself.
#>
if ($env:GITHUB_ACTIONS -ne 'true') { throw 'This test changes Windows settings; it only runs on GitHub Actions.' }

$ErrorActionPreference = 'Continue'
$root = Split-Path -Parent $PSScriptRoot
$script:failed = 0

function Test-That([string] $Name, [scriptblock] $Check) {
    try { $ok = & $Check; $why = "got: $ok" } catch { $ok = $false; $why = $_.Exception.Message }
    if ($ok -is [bool] -and $ok) { Write-Host "PASS  $Name" -ForegroundColor Green }
    else { Write-Host "FAIL  $Name ($why)" -ForegroundColor Red; $script:failed++ }
}

Write-Host "PowerShell $($PSVersionTable.PSVersion)"
Test-That 'Runs in Windows PowerShell 5.1' { $PSVersionTable.PSVersion.Major -eq 5 }

# --- Every script parses -------------------------------------------------------
foreach ($f in Get-ChildItem $root -Filter *.ps1) {
    $errs = $null
    [void][Management.Automation.Language.Parser]::ParseFile($f.FullName, [ref] $null, [ref] $errs)
    $errs | ForEach-Object { Write-Host "  $($f.Name):$($_.Extent.StartLineNumber) $($_.Message)" }
    $count = @($errs).Count
    Test-That "$($f.Name) has no syntax errors" { $count -eq 0 }
}

# --- The window loads ----------------------------------------------------------
Test-That 'The window layout loads' {
    Add-Type -AssemblyName PresentationFramework, PresentationCore, WindowsBase
    $gui = Get-Content (Join-Path $root 'AllyOptimizerGui.ps1') -Raw
    [xml] $xaml = [regex]::Match($gui, "(?s)\[xml\] \`$xaml = @'\r?\n(.*?)\r?\n'@").Groups[1].Value
    $w = [Windows.Markup.XamlReader]::Load((New-Object System.Xml.XmlNodeReader $xaml))
    $null -ne $w.FindName('Go')
}

. (Join-Path $root 'AllyOptimizer.ps1')

# --- Preview changes nothing ---------------------------------------------------
function Update-AllyWindows { return $false }   # searching Windows Update is slow
Test-That 'Invoke-AllyOptimize -WhatIf finishes and changes nothing' {
    Invoke-AllyOptimize -Mode Handheld -Quiet -WhatIf | Out-Null
    -not (Test-Path $script:AllyStateKey) -and -not (Get-ScheduledTask -TaskPath '\AllyOptimizer\' -ErrorAction SilentlyContinue)
}

# --- Deleted list --------------------------------------------------------------
Reset-AllyDeleted
Test-That 'Deleted list starts empty' { @(Get-AllyDeleted).Count -eq 0 }
Add-AllyDeleted -What 'One' -Bytes 1GB
Add-AllyDeleted -What 'Two' -Bytes 2GB
Add-AllyDeleted -What 'Three' -Bytes 0
Test-That 'Deleted list keeps every item' { (@(Get-AllyDeleted).What -join ',') -eq 'One,Two,Three' }
Test-That 'Deleted total adds up' { (Get-AllyDeletedTotal) -eq (Format-AllySize 3GB) }

# --- Registry values -----------------------------------------------------------
$key = 'HKCU:\Software\AllyOptimizerTest'
$cases = @(
    @{ Name = 'Number'; Value = 1; Type = 'DWord' }
    @{ Name = 'Green';  Value = 0xFF107C10; Type = 'DWord' }
    @{ Name = 'Text';   Value = 'High'; Type = 'String' }
    @{ Name = 'Bytes';  Value = [byte[]](0xB4, 0xF0, 0xA8, 0); Type = 'Binary' }
)
foreach ($c in $cases) {
    Set-AllyRegistryValue -Path $key @c
    Test-That "Registry $($c.Name): saved and recognised as already set" { Test-AllyRegistryValue -Path $key @c }
}
Test-That 'Registry: a different value is not "already set"' { -not (Test-AllyRegistryValue -Path $key -Name 'Number' -Value 2) }
Test-That 'Registry: a missing key is not "already set"' { -not (Test-AllyRegistryValue -Path "$key\None" -Name 'x' -Value 0) }

# --- Settings steps: the second run has nothing left to change ------------------
$steps = 'Disable-AllyTelemetry', 'Disable-AllySuggestions', 'Disable-AllyShellExtras', 'Disable-AllyBackgroundApps',
         'Set-AllyGamingTweaks', 'Enable-AllyStorageSense', 'Set-AllyAppearance', 'Disable-AllyStartupBloat'
foreach ($step in $steps) {
    & $step
    $before = $script:AllyRegistryChanges
    & $step
    $again = $script:AllyRegistryChanges - $before
    Test-That "${step}: second run changes nothing" { if ($again) { "$again value(s) changed again" } else { $true } }
}

# --- App removal result --------------------------------------------------------
Test-That 'A removal Windows refuses reports the error' {
    $system = Get-AppxPackage -AllUsers | Where-Object { $_.NonRemovable -and $_.SignatureKind -eq 'System' } | Select-Object -First 1
    $r = Remove-AllyAppxPackage -FullName $system.PackageFullName
    Write-Host "  $r"
    $r -ne 'OK' -and $r -ne 'Timeout' -and $r -notmatch '^exit code'
}
function Start-Process {   # stands in for a removal that works
    Microsoft.PowerShell.Management\Start-Process -FilePath 'powershell.exe' -WindowStyle Hidden -PassThru -ArgumentList '-NoProfile', '-Command', 'exit 0'
}
Test-That 'A removal that works reports OK' { (Remove-AllyAppxPackage -FullName 'Fake') -eq 'OK' }
Remove-Item function:Start-Process

# --- Monthly schedule ----------------------------------------------------------
Register-AllyUpdateSchedule -Day 15 -Time 04:00
Test-That 'Monthly task is created on the chosen day and time' {
    $x = Export-ScheduledTask -TaskPath '\AllyOptimizer\' -TaskName 'Monthly Updates'
    $x -match '<Day>15</Day>' -and $x -match 'T04:00:00'
}
Register-AllyUpdateSchedule -KeepExisting
Test-That 'Running again keeps the chosen day and time' {
    $x = Export-ScheduledTask -TaskPath '\AllyOptimizer\' -TaskName 'Monthly Updates'
    $x -match '<Day>15</Day>' -and $x -match 'T04:00:00'
}
Test-That 'Armoury Crate task definition is valid' {
    $x = New-AllyMonthlyTaskXml -Description 'Test & check' -Command 'powershell.exe' -Arguments '-Command "1"' -Day 1 -Time '12:00'
    [bool](Register-ScheduledTask -TaskPath '\AllyOptimizer\' -TaskName 'Armoury Crate Updates' -Xml $x -Force -ErrorAction Stop)
}
Test-That 'An impossible time is rejected' {
    try { Register-AllyUpdateSchedule -Time '99:99' -ErrorAction Stop; $false } catch { $true }
}
Unregister-AllyUpdateSchedule
Test-That 'The schedule can be removed' { -not (Get-ScheduledTask -TaskPath '\AllyOptimizer\' -ErrorAction SilentlyContinue) }

# --- Finishing steps after the restart ------------------------------------------
if (-not (Test-Path $script:AllyStateKey)) { New-Item $script:AllyStateKey -Force | Out-Null }
Set-ItemProperty $script:AllyStateKey -Name 'ResumeCount' -Value 2
Register-AllyResume -GuiPath (Join-Path $root 'AllyOptimizerGui.ps1')
Test-That 'The finish task is created and the restart counter starts over' {
    [bool](Get-ScheduledTask -TaskPath '\AllyOptimizer\' -TaskName 'Finish setup' -ErrorAction SilentlyContinue) -and
    $null -eq (Get-ItemProperty $script:AllyStateKey).ResumeCount
}
Unregister-AllyResume

function Remove-AllyBloatApps { }
function Install-AllyXboxApp { }
function Update-AllyStoreApps { }
function Update-AllyApps { 'winget text'; 'more winget text' }
Test-That 'Finishing steps: no restart when none is needed' {
    $r = @(Invoke-AllyFinishSetup -Quiet); $r.Count -eq 1 -and $r[0] -eq $false
}
function Update-AllyWindows { return $true }
Test-That 'Finishing steps: restart when Windows needs one' {
    $r = @(Invoke-AllyFinishSetup -Quiet); $r.Count -eq 1 -and $r[0] -eq $true
}

# --- Auto turn-off --------------------------------------------------------------
Set-AllyAutoOff
if (Test-AllyRegistryValue -Path 'HKLM:\SYSTEM\CurrentControlSet\Control\Power' -Name 'HibernateEnabled' -Value 1) {
    Set-AllyAutoOff
    Test-That 'Auto turn-off: second run is skipped' { (Get-Content $script:AllyLogFile -Tail 1) -match 'already set to 15 minutes' }
} else {
    Write-Host 'SKIP  Auto turn-off second run (this machine has no hibernate)' -ForegroundColor Yellow
}

Remove-Item $key -Recurse -Force -ErrorAction SilentlyContinue
Write-Host ''
if ($script:failed) { Write-Host "$script:failed test(s) failed." -ForegroundColor Red; exit 1 }
Write-Host 'All tests passed.' -ForegroundColor Green
exit 0
