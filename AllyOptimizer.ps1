<#
.SYNOPSIS
    AllyOptimizer - debloat functions for the ROG Xbox Ally and ROG Xbox Ally X, and regular PCs (-Mode PC).

.DESCRIPTION
    A sheet of PowerShell functions that removes or disables things a Windows 11
    gaming handheld doesn't need: preinstalled consumer apps, telemetry, ads and
    suggestions, Widgets/Copilot/Recall, unneeded services and scheduled tasks,
    and leftover temp/cache files.

    Anything the handheld relies on is protected and never removed:
      - Xbox app, Xbox full screen experience, Game Bar, Gaming Services, Xbox Identity
      - Microsoft Store and App Installer (needed for updates/games)
      - Armoury Crate SE and ASUS components (controller, buttons, TDP, RGB)
      - AMD drivers/software, audio, touch, Bluetooth, Wi-Fi
      - Hibernate/modern standby (sleep/resume on a handheld depends on it)

.USAGE
    Run from an elevated (Administrator) PowerShell:

        Set-ExecutionPolicy -Scope Process Bypass -Force
        . .\AllyOptimizer.ps1            # dot-source to load the functions

        Invoke-AllyOptimize -WhatIf      # preview everything, change nothing
        Invoke-AllyOptimize              # remove and disable everything

    Every function supports -WhatIf and -Confirm. A log is written to
    $env:ProgramData\AllyOptimizer\AllyOptimizer.log
#>

#Requires -Version 5.1

# ---------------------------------------------------------------------------
# Configuration
# ---------------------------------------------------------------------------

$script:AllyLogDir  = Join-Path $env:ProgramData 'AllyOptimizer'
$script:AllyStateKey = 'HKLM:\SOFTWARE\AllyOptimizer'
$script:AllyQuiet = $false   # true when run from the one-button window: no Settings/Store pop-ups
$script:AllyLogFile = Join-Path $script:AllyLogDir 'AllyOptimizer.log'

# Apps that are safe to remove on a gaming handheld.
$script:AllyBloatApps = @(
    'Clipchamp.Clipchamp'
    'Microsoft.BingNews'
    'Microsoft.BingWeather'
    'Microsoft.BingSearch'
    'Microsoft.GetHelp'
    'Microsoft.Getstarted'                    # Tips
    'Microsoft.MicrosoftOfficeHub'
    'Microsoft.MicrosoftSolitaireCollection'
    'Microsoft.MicrosoftStickyNotes'
    'Microsoft.People'
    'Microsoft.PowerAutomateDesktop'
    'Microsoft.Todos'
    'Microsoft.WindowsFeedbackHub'
    'Microsoft.WindowsMaps'
    'Microsoft.WindowsAlarms'
    'Microsoft.ZuneMusic'                     # Media Player (legacy Groove)
    'Microsoft.ZuneVideo'                     # Movies & TV
    'Microsoft.549981C3F5F10'                 # Cortana
    'Microsoft.Copilot'
    'Microsoft.Windows.DevHome'
    'Microsoft.OutlookForWindows'
    'microsoft.windowscommunicationsapps'     # Mail and Calendar
    'MicrosoftCorporationII.MicrosoftFamily'
    'MicrosoftCorporationII.QuickAssist'
    'MicrosoftTeams'
    'MSTeams'
    'Microsoft.MicrosoftJournal'
    'Microsoft.Office.OneNote'
    'Microsoft.SkypeApp'
    'Microsoft.MixedReality.Portal'
    'Microsoft.Wallet'
    'Microsoft.YourPhone'                     # Phone Link
    'Microsoft.WindowsSoundRecorder'
    'Microsoft.WindowsCamera'
    'Microsoft.Windows.Photos'
    'Microsoft.ScreenSketch'                  # Snipping Tool
    'Microsoft.Paint'
    'Microsoft.WindowsCalculator'
    'Microsoft.WindowsNotepad'
)

# Everyday tools kept on a regular PC (PC mode). On a handheld they are removed.
$script:AllyPcKeepApps = @(
    'Microsoft.WindowsNotepad'
    'Microsoft.WindowsCalculator'
    'Microsoft.Paint'
    'Microsoft.Windows.Photos'
    'Microsoft.ScreenSketch'                  # Snipping Tool
    'Microsoft.WindowsCamera'
    'Microsoft.WindowsSoundRecorder'
    'Microsoft.MicrosoftStickyNotes'
    'Microsoft.WindowsAlarms'                 # Clock
)

# Widgets, Copilot and AI components - fully uninstalled by Remove-AllyShellExtras.
$script:AllyShellExtraApps = @(
    'MicrosoftWindows.Client.WebExperience'   # Widgets board + News and Interests
    'Microsoft.WidgetsPlatformRuntime'        # Widgets runtime
    'Microsoft.StartExperiencesApp'           # Widgets/Start feed host
    'Microsoft.Copilot'                       # Copilot app
    'Microsoft.Windows.Ai.Copilot.Provider'   # Copilot shell integration
    'Microsoft.MicrosoftOfficeHub'            # Microsoft 365 Copilot app
    'Microsoft.BingSearch'                    # Bing search provider used by Copilot/Start
)

# Never touched, even if a name pattern would match.
$script:AllyProtectedPatterns = @(
    '*Xbox*'
    '*Gaming*'
    '*GamingApp*'
    'Microsoft.WindowsStore'
    'Microsoft.StorePurchaseApp'
    'Microsoft.DesktopAppInstaller'
    'Microsoft.VCLibs*'
    'Microsoft.UI.Xaml*'
    'Microsoft.NET*'
    'Microsoft.WindowsAppRuntime*'
    'Microsoft.SecHealthUI'
    '*ASUS*'
    '*ArmouryCrate*'
    'B9ECED6F.*'                              # ASUS publisher ID
    '*AMD*'
    'AdvancedMicroDevicesInc*'
    '*Realtek*'
    '*Dolby*'
)

# Services that are safe to disable on a handheld.
$script:AllyServices = @(
    'DiagTrack'           # Connected User Experiences and Telemetry
    'dmwappushservice'    # WAP push message routing (telemetry)
    'MapsBroker'          # Downloaded Maps Manager
    'lfsvc'               # Geolocation (re-enable if you want location)
    'RetailDemo'          # Retail demo mode
    'Fax'
    'WMPNetworkSvc'       # Windows Media Player network sharing
    'WpcMonSvc'           # Parental controls
    'PhoneSvc'            # Telephony state
    'RemoteRegistry'
    'WerSvc'              # Windows Error Reporting
    'wisvc'               # Windows Insider
)

# Telemetry / CEIP scheduled tasks.
$script:AllyScheduledTasks = @(
    '\Microsoft\Windows\Application Experience\Microsoft Compatibility Appraiser'
    '\Microsoft\Windows\Application Experience\ProgramDataUpdater'
    '\Microsoft\Windows\Application Experience\StartupAppTask'
    '\Microsoft\Windows\Autochk\Proxy'
    '\Microsoft\Windows\Customer Experience Improvement Program\Consolidator'
    '\Microsoft\Windows\Customer Experience Improvement Program\UsbCeip'
    '\Microsoft\Windows\DiskDiagnostic\Microsoft-Windows-DiskDiagnosticDataCollector'
    '\Microsoft\Windows\Feedback\Siuf\DmClient'
    '\Microsoft\Windows\Feedback\Siuf\DmClientOnScenarioDownload'
    '\Microsoft\Windows\Maps\MapsToastTask'
    '\Microsoft\Windows\Maps\MapsUpdateTask'
    '\Microsoft\Windows\Windows Error Reporting\QueueReporting'
)

# ---------------------------------------------------------------------------
# Helpers
# ---------------------------------------------------------------------------

function Write-AllyLog {
    <# .SYNOPSIS Writes a message to the console and the log file. #>
    param(
        [Parameter(Mandatory)] [string] $Message,
        [ValidateSet('Info', 'OK', 'Skip', 'Warn', 'Error')] [string] $Level = 'Info'
    )
    $colors = @{ Info = 'Cyan'; OK = 'Green'; Skip = 'DarkGray'; Warn = 'Yellow'; Error = 'Red' }
    $line = '[{0}] [{1,-5}] {2}' -f (Get-Date -Format 'yyyy-MM-dd HH:mm:ss'), $Level, $Message
    Write-Host $line -ForegroundColor $colors[$Level]
    try {
        if (-not (Test-Path $script:AllyLogDir)) { New-Item -ItemType Directory -Path $script:AllyLogDir -Force | Out-Null }
        Add-Content -Path $script:AllyLogFile -Value $line -ErrorAction Stop
    } catch { }
}

# --- What was deleted (shown at the end of a run) -----------------------------
$script:AllyDeletedFile = Join-Path $script:AllyLogDir 'Deleted.json'

function Get-AllyFolderBytes {
    <# .SYNOPSIS Total size of the files in a folder, in bytes (0 if it doesn't exist). #>
    param([string] $Path)
    if (-not $Path -or -not (Test-Path -LiteralPath $Path)) { return [double]0 }
    $sum = (Get-ChildItem -LiteralPath $Path -Recurse -Force -File -ErrorAction SilentlyContinue |
            Measure-Object -Property Length -Sum).Sum
    return [double]$(if ($sum) { $sum } else { 0 })
}

function Get-AllyDeleted {
    <# .SYNOPSIS Lists what this run deleted (What, Bytes). #>
    if (-not (Test-Path $script:AllyDeletedFile)) { return @() }
    try {
        # Assign first: Windows PowerShell 5.1 sends a JSON array down the pipeline as one object.
        $list = Get-Content $script:AllyDeletedFile -Raw -ErrorAction Stop | ConvertFrom-Json
        return @($list)
    } catch { return @() }
}

function Add-AllyDeleted {
    <# .SYNOPSIS Records something that was deleted, for the list at the end. #>
    param([Parameter(Mandatory)] [string] $What, [double] $Bytes = 0)
    $list = @(Get-AllyDeleted) + [PSCustomObject]@{ What = $What; Bytes = [math]::Max([double]0, $Bytes) }
    try {
        if (-not (Test-Path $script:AllyLogDir)) { New-Item -ItemType Directory -Path $script:AllyLogDir -Force | Out-Null }
        ConvertTo-Json -InputObject @($list) -Depth 3 | Set-Content -Path $script:AllyDeletedFile -Encoding UTF8
    } catch { }
}

function Reset-AllyDeleted {
    <# .SYNOPSIS Starts a new list of deleted items. #>
    Remove-Item $script:AllyDeletedFile -Force -ErrorAction SilentlyContinue
}

function Format-AllySize {
    param([double] $Bytes)
    if ($Bytes -ge 1GB) { return '{0:N2} GB' -f ($Bytes / 1GB) }
    if ($Bytes -ge 1MB) { return '{0:N0} MB' -f ($Bytes / 1MB) }
    if ($Bytes -gt 0)   { return 'under 1 MB' }
    return ''
}

function Get-AllyDeletedTotal {
    <# .SYNOPSIS Total size of everything this run deleted, as text (for example "3.42 GB"). #>
    $total = (@(Get-AllyDeleted) | Measure-Object -Property Bytes -Sum).Sum
    $text = Format-AllySize ([double]$(if ($total) { $total } else { 0 }))
    if ($text) { $text } else { '0 MB' }
}

function Show-AllyDeleted {
    <# .SYNOPSIS Prints how much was deleted and what, under a ======== line. #>
    $items = @(Get-AllyDeleted)
    $lines = @('', '========', "Deleted $(Get-AllyDeletedTotal) in all")
    if ($items.Count -eq 0) {
        $lines += '  Nothing needed deleting.'
    } else {
        foreach ($i in $items) {
            $size = Format-AllySize $i.Bytes
            $lines += if ($size) { "  - $($i.What) ($size)" } else { "  - $($i.What)" }
        }
    }
    $lines += ''
    foreach ($l in $lines) { Write-Host $l -ForegroundColor Green }
    try { Add-Content -Path $script:AllyLogFile -Value $lines -ErrorAction Stop } catch { }
}

function Test-AllyAdmin {
    <# .SYNOPSIS Returns $true if the session is elevated. #>
    $id = [Security.Principal.WindowsIdentity]::GetCurrent()
    ([Security.Principal.WindowsPrincipal]$id).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
}

function Assert-AllyAdmin {
    <# .SYNOPSIS Throws if the session is not elevated. #>
    if (-not (Test-AllyAdmin)) {
        throw 'AllyOptimizer must be run from an elevated PowerShell (Run as Administrator).'
    }
}

function Test-AllyProtected {
    <# .SYNOPSIS Returns $true if a package name matches a protected pattern. #>
    param([Parameter(Mandatory)] [string] $Name)
    foreach ($pattern in $script:AllyProtectedPatterns) {
        if ($Name -like $pattern) { return $true }
    }
    return $false
}

$script:AllyRegistryChanges = 0   # how many values needed changing so far

function Test-AllyRegistryValue {
    <# .SYNOPSIS Returns $true if a registry value already has this type and content. #>
    param([string] $Path, [string] $Name, $Value, [string] $Type = 'DWord')
    try {
        $key = Get-Item -Path $Path -ErrorAction Stop
        if ($key.GetValueNames() -notcontains $Name) { return $false }
        if ("$($key.GetValueKind($Name))" -ne $Type) { return $false }
        return (($key.GetValue($Name) -join ',') -ceq ($Value -join ','))
    } catch { return $false }
}

function Set-AllyRegistryValue {
    <# .SYNOPSIS Creates the key if needed and sets a registry value. Skips it if it's already set. #>
    [CmdletBinding(SupportsShouldProcess)]
    param(
        [Parameter(Mandatory)] [string] $Path,
        [Parameter(Mandatory)] [string] $Name,
        [Parameter(Mandatory)] $Value,
        [ValidateSet('DWord', 'QWord', 'String', 'ExpandString', 'Binary', 'MultiString')]
        [string] $Type = 'DWord'
    )
    if (Test-AllyRegistryValue -Path $Path -Name $Name -Value $Value -Type $Type) {
        Write-AllyLog "Already set: $Path\$Name" 'Skip'
        return
    }
    $script:AllyRegistryChanges++
    if ($PSCmdlet.ShouldProcess("$Path\$Name", "Set to $Value")) {
        try {
            if (-not (Test-Path $Path)) { New-Item -Path $Path -Force -ErrorAction Stop | Out-Null }
            New-ItemProperty -Path $Path -Name $Name -Value $Value -PropertyType $Type -Force -ErrorAction Stop | Out-Null
            Write-AllyLog "Registry: $Path\$Name = $Value" 'OK'
        } catch {
            Write-AllyLog "Registry: failed to set $Path\$Name - $($_.Exception.Message)" 'Error'
        }
    }
}

function Get-AllyDevice {
    <#
    .SYNOPSIS Detects whether this is a ROG Xbox Ally or ROG Xbox Ally X.
    .OUTPUTS PSCustomObject with Manufacturer, Model, Variant, IsAlly.
    #>
    $cs = Get-CimInstance -ClassName Win32_ComputerSystem
    $model = "$($cs.Model)"
    $variant = switch -Wildcard ($model) {
        '*Xbox Ally X*' { 'ROG Xbox Ally X'; break }
        '*Xbox Ally*'   { 'ROG Xbox Ally';   break }
        'RC73X*'        { 'ROG Xbox Ally X'; break }
        'RC73Y*'        { 'ROG Xbox Ally';   break }
        default         { 'Unknown' }
    }
    [PSCustomObject]@{
        Manufacturer = $cs.Manufacturer
        Model        = $model
        Variant      = $variant
        IsAlly       = ($variant -ne 'Unknown')
        RamGB        = [math]::Round($cs.TotalPhysicalMemory / 1GB, 1)
    }
}

# ---------------------------------------------------------------------------
# Safety
# ---------------------------------------------------------------------------

function New-AllyRestorePoint {
    <#
    .SYNOPSIS Creates a System Restore point before changes are made, and checks it exists.
    .DESCRIPTION Turns on System Protection for the system drive if it's off (common on desktop PCs),
                 gives it disk space, lifts Windows' one-per-24-hours limit, creates the restore
                 point, then confirms it's in the list. Retries once if it isn't.
    .OUTPUTS $true if a restore point exists, $false if it couldn't be created.
    #>
    [CmdletBinding(SupportsShouldProcess)]
    param([string] $Description = 'AllyOptimizer - before changes')

    Assert-AllyAdmin
    if (-not $PSCmdlet.ShouldProcess('System', "Create restore point '$Description'")) { return $true }

    # Running again soon after: the restore point from before the first run is the useful one.
    $recent = Get-ComputerRestorePoint -ErrorAction SilentlyContinue |
        Where-Object { $_.Description -eq $Description -and $_.ConvertToDateTime($_.CreationTime) -ge (Get-Date).AddHours(-24) }
    if ($recent) {
        Write-AllyLog 'A restore point from the last 24 hours already exists.' 'Skip'
        return $true
    }

    $drive = "$env:SystemDrive\"
    $started = (Get-Date).AddMinutes(-1)
    try {
        Enable-ComputerRestore -Drive $drive -ErrorAction Stop
        # Make sure restore points have room (System Protection can be on with 0 bytes allowed).
        & vssadmin.exe resize shadowstorage /for=$env:SystemDrive /on=$env:SystemDrive /maxsize=5% 2>&1 | Out-Null
        # Windows only allows one restore point per 24h by default; lift that.
        $key = 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\SystemRestore'
        Set-ItemProperty -Path $key -Name 'SystemRestorePointCreationFrequency' -Value 0 -Type DWord -ErrorAction SilentlyContinue
    } catch {
        Write-AllyLog "Could not turn on System Protection for $drive - $($_.Exception.Message)" 'Warn'
    }

    foreach ($attempt in 1, 2) {
        try {
            Checkpoint-Computer -Description $Description -RestorePointType 'MODIFY_SETTINGS' -ErrorAction Stop
        } catch {
            Write-AllyLog "Restore point attempt $attempt failed - $($_.Exception.Message)" 'Warn'
        }
        $made = Get-ComputerRestorePoint -ErrorAction SilentlyContinue |
            Where-Object { $_.Description -eq $Description -and $_.ConvertToDateTime($_.CreationTime) -ge $started }
        if ($made) {
            Write-AllyLog "Restore point created: $Description" 'OK'
            return $true
        }
        if ($attempt -eq 1) {
            Start-Service -Name 'VSS' -ErrorAction SilentlyContinue
            Start-Sleep -Seconds 5
        }
    }
    Write-AllyLog 'Could not create a restore point.' 'Error'
    return $false
}

# ---------------------------------------------------------------------------
# Apps
# ---------------------------------------------------------------------------

function Get-AllyBloatApps {
    <# .SYNOPSIS Lists which removable apps are currently installed. #>
    param()

    $targets = $script:AllyBloatApps + $script:AllyShellExtraApps | Select-Object -Unique

    $installed = Get-AppxPackage -AllUsers -ErrorAction SilentlyContinue
    foreach ($name in $targets) {
        $installed | Where-Object { $_.Name -eq $name } |
            Select-Object Name, Version, PackageFullName -Unique
    }
}

function Remove-AllyAppxPackage {
    <#
    .SYNOPSIS Removes one app for all users, giving up after a time limit so a stuck removal
              can't freeze the whole run.
    .DESCRIPTION Closes the app first, then removes it in a separate PowerShell process. If that
                 process is still running after the time limit it is killed (a stuck job can't
                 be stopped reliably, a process can).
    .OUTPUTS 'OK', 'Timeout', or the error message.
    #>
    param(
        [Parameter(Mandatory)] [string] $FullName,
        [int] $TimeoutSeconds = 180
    )

    # A running app (e.g. Snipping Tool in the background) blocks its own removal.
    $pkg = Get-AppxPackage -AllUsers -ErrorAction SilentlyContinue | Where-Object { $_.PackageFullName -eq $FullName } | Select-Object -First 1
    if ($pkg -and $pkg.InstallLocation) {
        Get-Process -ErrorAction SilentlyContinue |
            Where-Object { $_.Path -and $_.Path.StartsWith($pkg.InstallLocation, [StringComparison]::OrdinalIgnoreCase) } |
            Stop-Process -Force -ErrorAction SilentlyContinue
    }

    $errFile = Join-Path $env:TEMP "AllyOptimizer-remove-$PID.txt"
    Remove-Item $errFile -Force -ErrorAction SilentlyContinue
    $cmd = "try { Remove-AppxPackage -Package '$FullName' -AllUsers -ErrorAction Stop; exit 0 } " +
           "catch { Set-Content -Path '$errFile' -Value `$_.Exception.Message; exit 1 }"
    $proc = Start-Process -FilePath 'powershell.exe' -WindowStyle Hidden -PassThru `
        -ArgumentList @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-Command', $cmd)

    $null = $proc.Handle   # keeps ExitCode readable in Windows PowerShell 5.1
    if (-not $proc.WaitForExit($TimeoutSeconds * 1000)) {
        try { $proc.Kill() } catch { }
        return 'Timeout'
    }
    if ($proc.ExitCode -eq 0) { return 'OK' }
    $msg = Get-Content -Path $errFile -Raw -ErrorAction SilentlyContinue
    Remove-Item $errFile -Force -ErrorAction SilentlyContinue
    if ($msg) { return $msg.Trim() } else { return "exit code $($proc.ExitCode)" }
}

function Remove-AllyBloatApps {
    <#
    .SYNOPSIS Removes preinstalled consumer apps for all users and stops them reinstalling.
    .PARAMETER Extra Additional package names to remove.
    .PARAMETER Only Remove only these package names instead of the built-in list.
    .PARAMETER Keep Package names to leave installed (PC mode keeps Notepad, Calculator, Paint and other everyday tools).
    #>
    [CmdletBinding(SupportsShouldProcess)]
    param(
        [string[]] $Extra,
        [string[]] $Only,
        [string[]] $Keep
    )

    Assert-AllyAdmin
    if ($Only) {
        $targets = @($Only)
    } else {
        $targets = @($script:AllyBloatApps)
        if ($Extra) { $targets += $Extra }
    }
    $targets = $targets | Select-Object -Unique | Where-Object { $_ -notin $Keep }

    Write-AllyLog "Removing $($targets.Count) app(s)..."
    $installed    = Get-AppxPackage -AllUsers -ErrorAction SilentlyContinue
    $provisioned  = Get-AppxProvisionedPackage -Online -ErrorAction SilentlyContinue

    $appxStuck = $false
    foreach ($name in $targets) {
        if ($appxStuck) {
            Write-AllyLog "Skipped $name (Windows' app installer is stuck; restart and run again to finish)." 'Skip'
            continue
        }
        if (Test-AllyProtected $name) {
            Write-AllyLog "Protected, skipping: $name" 'Skip'
            continue
        }

        $pkgs = $installed | Where-Object { $_.Name -eq $name }
        $prov = $provisioned | Where-Object { $_.DisplayName -eq $name }

        if (-not $pkgs -and -not $prov) {
            Write-AllyLog "Not installed: $name" 'Skip'
            continue
        }

        if ($PSCmdlet.ShouldProcess($name, 'Remove app')) {
            $appBytes = [double]0; $appRemoved = $false; $seen = @{}
            foreach ($p in $pkgs) {
                Write-AllyLog "Removing $name..."
                $loc = $p.InstallLocation
                $size = if ($loc -and -not $seen.ContainsKey($loc)) { $seen[$loc] = $true; Get-AllyFolderBytes $loc } else { 0 }
                $result = Remove-AllyAppxPackage -FullName $p.PackageFullName
                switch ($result) {
                    'OK'      { Write-AllyLog "Removed: $name" 'OK'; $appRemoved = $true; $appBytes += $size }
                    'Timeout' {
                        Write-AllyLog "Removing $name took over 3 minutes, so Windows' app installer is stuck. Skipping the rest of the app removals; restart and run AllyOptimizer again to finish them." 'Warn'
                        $appxStuck = $true
                    }
                    default   { Write-AllyLog "Failed to remove $name - $result" 'Error' }
                }
            }
            if ($appRemoved) { Add-AllyDeleted -What "App: $name" -Bytes $appBytes }
            if ($appxStuck) { continue }
            # De-provision so new user profiles / feature updates don't bring it back.
            foreach ($pp in $prov) {
                $done = $false
                try {
                    Remove-AppxProvisionedPackage -Online -PackageName $pp.PackageName -ErrorAction Stop | Out-Null
                    $done = $true
                } catch {
                    # Often "The system cannot find the path specified": Windows' copy of the
                    # package is already gone. Check whether it's still listed.
                    $done = -not (Get-AppxProvisionedPackage -Online -ErrorAction SilentlyContinue |
                                  Where-Object { $_.PackageName -eq $pp.PackageName })
                }
                if ($done) {
                    Write-AllyLog "De-provisioned: $name" 'OK'
                } else {
                    Write-AllyLog "Could not de-provision $name; blocking it from coming back instead." 'Info'
                }
            }
            # Tell Windows not to reinstall it with updates or for new users. This works even
            # when de-provisioning fails.
            $families = @($pkgs | ForEach-Object { $_.PackageFamilyName }) +
                        @($prov | ForEach-Object { $parts = $_.PackageName -split '_'; "$($parts[0])_$($parts[-1])" }) |
                        Where-Object { $_ } | Select-Object -Unique
            foreach ($family in $families) {
                $key = "HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Appx\AppxAllUserStore\Deprovisioned\$family"
                try {
                    if (-not (Test-Path $key)) { New-Item -Path $key -Force -ErrorAction Stop | Out-Null }
                } catch {
                    Write-AllyLog "Could not block $family from coming back - $($_.Exception.Message)" 'Warn'
                }
            }
        }
    }
}

function Remove-AllyOneDrive {
    <# .SYNOPSIS Uninstalls OneDrive. Files already in your OneDrive folder are left alone. #>
    [CmdletBinding(SupportsShouldProcess)]
    param()

    Assert-AllyAdmin
    if (-not $PSCmdlet.ShouldProcess('OneDrive', 'Uninstall')) { return }

    Get-Process OneDrive -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue

    $setup = @(
        "$env:SystemRoot\System32\OneDriveSetup.exe"
        "$env:SystemRoot\SysWOW64\OneDriveSetup.exe"
    ) | Where-Object { Test-Path $_ } | Select-Object -First 1

    $odDirs = @("$env:LOCALAPPDATA\Microsoft\OneDrive", "$env:ProgramFiles\Microsoft OneDrive", "${env:ProgramFiles(x86)}\Microsoft OneDrive")
    # Windows keeps OneDriveSetup.exe after an uninstall, so look for the app itself.
    if (-not ($odDirs | Where-Object { Test-Path (Join-Path $_ 'OneDrive.exe') })) {
        Write-AllyLog 'OneDrive is already removed.' 'Skip'
        Set-AllyRegistryValue -Path 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\OneDrive' -Name 'DisableFileSyncNGSC' -Value 1
        return
    }
    $odBefore = [double]0; foreach ($d in $odDirs) { $odBefore += Get-AllyFolderBytes $d }

    if ($setup) {
        Write-AllyLog 'Uninstalling OneDrive...'
        $proc = Start-Process $setup -ArgumentList '/uninstall' -PassThru -NoNewWindow
        if ($proc.WaitForExit(300000)) {
            Write-AllyLog 'OneDrive uninstalled.' 'OK'
            $odAfter = [double]0; foreach ($d in $odDirs) { $odAfter += Get-AllyFolderBytes $d }
            if ($odBefore -gt 0) { Add-AllyDeleted -What 'OneDrive app' -Bytes ($odBefore - $odAfter) }
        } else {
            Write-AllyLog 'OneDrive uninstall took over 5 minutes; continuing. It may finish in the background.' 'Warn'
        }
    } else {
        $winget = Get-Command winget -ErrorAction SilentlyContinue
        if ($winget) {
            & winget uninstall --id Microsoft.OneDrive --silent --accept-source-agreements --disable-interactivity | Out-Null
            Write-AllyLog 'OneDrive uninstall requested via winget.' 'OK'
        } else {
            Write-AllyLog 'OneDrive installer not found; it may already be removed.' 'Skip'
        }
    }

    # Stop it from being reinstalled for new users.
    Set-AllyRegistryValue -Path 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\OneDrive' -Name 'DisableFileSyncNGSC' -Value 1
}

# ---------------------------------------------------------------------------
# Privacy, ads and shell clutter
# ---------------------------------------------------------------------------

function Disable-AllyTelemetry {
    <# .SYNOPSIS Sets telemetry to the minimum and turns off advertising ID and activity tracking. #>
    [CmdletBinding(SupportsShouldProcess)]
    param()

    Assert-AllyAdmin
    Write-AllyLog 'Disabling telemetry...'

    $dc = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\DataCollection'
    Set-AllyRegistryValue -Path $dc -Name 'AllowTelemetry'                  -Value 0
    Set-AllyRegistryValue -Path $dc -Name 'DoNotShowFeedbackNotifications'  -Value 1
    Set-AllyRegistryValue -Path $dc -Name 'AllowDeviceNameInTelemetry'      -Value 0

    Set-AllyRegistryValue -Path 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\AdvertisingInfo' -Name 'DisabledByGroupPolicy' -Value 1
    Set-AllyRegistryValue -Path 'HKCU:\Software\Microsoft\Windows\CurrentVersion\AdvertisingInfo' -Name 'Enabled' -Value 0

    $sys = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\System'
    Set-AllyRegistryValue -Path $sys -Name 'EnableActivityFeed'    -Value 0
    Set-AllyRegistryValue -Path $sys -Name 'PublishUserActivities' -Value 0
    Set-AllyRegistryValue -Path $sys -Name 'UploadUserActivities'  -Value 0

    Set-AllyRegistryValue -Path 'HKCU:\Software\Microsoft\Siuf\Rules' -Name 'NumberOfSIUFInPeriod' -Value 0
    Set-AllyRegistryValue -Path 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\AppCompat' -Name 'AITEnable' -Value 0
    Set-AllyRegistryValue -Path 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\AppCompat' -Name 'DisableInventory' -Value 1
    Set-AllyRegistryValue -Path 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\Windows Error Reporting' -Name 'Disabled' -Value 1
}

function Disable-AllySuggestions {
    <# .SYNOPSIS Turns off Start/lock-screen ads, tips, suggested apps and auto-installed sponsored apps. #>
    [CmdletBinding(SupportsShouldProcess)]
    param()

    Write-AllyLog 'Disabling ads, tips and suggestions...'

    $cdm = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager'
    foreach ($v in @(
        'ContentDeliveryAllowed', 'OemPreInstalledAppsEnabled', 'PreInstalledAppsEnabled',
        'PreInstalledAppsEverEnabled', 'SilentInstalledAppsEnabled', 'SystemPaneSuggestionsEnabled',
        'SoftLandingEnabled', 'RotatingLockScreenOverlayEnabled', 'SubscribedContent-310093Enabled',
        'SubscribedContent-338387Enabled', 'SubscribedContent-338388Enabled',
        'SubscribedContent-338389Enabled', 'SubscribedContent-338393Enabled',
        'SubscribedContent-353694Enabled', 'SubscribedContent-353696Enabled',
        'SubscribedContent-353698Enabled'
    )) {
        Set-AllyRegistryValue -Path $cdm -Name $v -Value 0
    }

    # Stop Windows auto-installing "consumer experience" apps (Candy Crush etc.).
    Set-AllyRegistryValue -Path 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\CloudContent' -Name 'DisableWindowsConsumerFeatures' -Value 1
    Set-AllyRegistryValue -Path 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\CloudContent' -Name 'DisableSoftLanding' -Value 1
    Set-AllyRegistryValue -Path 'HKCU:\Software\Policies\Microsoft\Windows\CloudContent' -Name 'DisableTailoredExperiencesWithDiagnosticData' -Value 1

    # "Finish setting up your device" nag and Start recommendations.
    Set-AllyRegistryValue -Path 'HKCU:\Software\Microsoft\Windows\CurrentVersion\UserProfileEngagement' -Name 'ScoobeSystemSettingEnabled' -Value 0
    Set-AllyRegistryValue -Path 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced' -Name 'Start_IrisRecommendations' -Value 0
    Set-AllyRegistryValue -Path 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced' -Name 'Start_AccountNotifications' -Value 0
}

function Disable-AllyShellExtras {
    <# .SYNOPSIS Disables Widgets, Copilot, Recall, web results in Start search and Task View. #>
    [CmdletBinding(SupportsShouldProcess)]
    param()

    Assert-AllyAdmin
    Write-AllyLog 'Disabling Widgets, Copilot, Recall and Bing in Start...'

    # Widgets (and the News and Interests feed behind it)
    Set-AllyRegistryValue -Path 'HKLM:\SOFTWARE\Policies\Microsoft\Dsh' -Name 'AllowNewsAndInterests' -Value 0

    # Copilot
    Set-AllyRegistryValue -Path 'HKCU:\Software\Policies\Microsoft\Windows\WindowsCopilot' -Name 'TurnOffWindowsCopilot' -Value 1
    Set-AllyRegistryValue -Path 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsCopilot' -Name 'TurnOffWindowsCopilot' -Value 1
    Set-AllyRegistryValue -Path 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced' -Name 'ShowCopilotButton' -Value 0

    # Recall / AI snapshots
    Set-AllyRegistryValue -Path 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsAI' -Name 'DisableAIDataAnalysis' -Value 1
    Set-AllyRegistryValue -Path 'HKCU:\Software\Policies\Microsoft\Windows\WindowsAI' -Name 'DisableAIDataAnalysis' -Value 1

    # Bing / web results in Start search
    Set-AllyRegistryValue -Path 'HKCU:\Software\Policies\Microsoft\Windows\Explorer' -Name 'DisableSearchBoxSuggestions' -Value 1
    Set-AllyRegistryValue -Path 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Search' -Name 'BingSearchEnabled' -Value 0

    # Taskbar clutter
    Set-AllyRegistryValue -Path 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced' -Name 'ShowTaskViewButton' -Value 0
    Set-AllyRegistryValue -Path 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Search' -Name 'SearchboxTaskbarMode' -Value 1  # icon only
}

function Remove-AllyShellExtras {
    <#
    .SYNOPSIS Uninstalls Widgets, Copilot and Recall entirely (not just hides them).
    .DESCRIPTION
        - Removes the Widgets (Web Experience Pack), Copilot and Microsoft 365 Copilot apps
          for all users and de-provisions them so they don't return for new profiles.
        - Removes the Recall optional feature and its payload (if this build has it).
        - Applies the matching policies so Windows Update doesn't reinstall or re-enable them.
        Xbox Game Bar widgets are a separate app and are NOT affected.
    #>
    [CmdletBinding(SupportsShouldProcess)]
    param()

    Assert-AllyAdmin
    Write-AllyLog 'Removing Widgets, Copilot and Recall...'

    # Widgets keeps processes running that lock the package.
    if ($PSCmdlet.ShouldProcess('Widgets processes', 'Stop')) {
        Get-Process -Name 'Widgets', 'WidgetService', 'msedgewebview2' -ErrorAction SilentlyContinue |
            Where-Object { $_.Name -ne 'msedgewebview2' -or $_.Path -like '*WebExperience*' } |
            Stop-Process -Force -ErrorAction SilentlyContinue
    }

    # 1. Uninstall the packages.
    Remove-AllyBloatApps -Only $script:AllyShellExtraApps

    # Fallback: if Widgets survived Remove-AppxPackage, try winget (Store ID for Web Experience Pack).
    if (Get-AppxPackage -AllUsers -Name 'MicrosoftWindows.Client.WebExperience' -ErrorAction SilentlyContinue) {
        $winget = Get-Command winget -ErrorAction SilentlyContinue
        if ($winget -and $PSCmdlet.ShouldProcess('Windows Web Experience Pack', 'Uninstall via winget')) {
            & winget uninstall --id 9MSSGKG348SP --silent --accept-source-agreements | Out-Null
            if (Get-AppxPackage -AllUsers -Name 'MicrosoftWindows.Client.WebExperience' -ErrorAction SilentlyContinue) {
                Write-AllyLog 'Widgets package is still present; the policies below keep it disabled.' 'Warn'
            } else {
                Write-AllyLog 'Removed: Widgets (via winget)' 'OK'
            }
        }
    }

    # 2. Remove the Recall optional feature and its files.
    $recall = Get-WindowsOptionalFeature -Online -FeatureName 'Recall' -ErrorAction SilentlyContinue
    if (-not $recall) {
        Write-AllyLog 'Recall feature not present on this build.' 'Skip'
    } elseif ($recall.State -in 'Disabled', 'DisabledWithPayloadRemoved') {
        Write-AllyLog "Recall already $($recall.State)." 'Skip'
    } elseif ($PSCmdlet.ShouldProcess('Recall', 'Remove optional feature and payload')) {
        try {
            Disable-WindowsOptionalFeature -Online -FeatureName 'Recall' -Remove -NoRestart -ErrorAction Stop | Out-Null
            Write-AllyLog 'Removed: Recall (restart required)' 'OK'
        } catch {
            Write-AllyLog "Failed to remove Recall - $($_.Exception.Message)" 'Error'
        }
    }

    # 3. Policies so they stay gone / disabled after updates.
    Disable-AllyShellExtras
    Set-AllyRegistryValue -Path 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsAI' -Name 'AllowRecallEnablement' -Value 0
    Set-AllyRegistryValue -Path 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsAI' -Name 'DisableClickToDo' -Value 1
    Set-AllyRegistryValue -Path 'HKCU:\Software\Policies\Microsoft\Windows\WindowsAI' -Name 'DisableClickToDo' -Value 1
    # Widgets taskbar button. Newer Windows 11 builds protect this value from scripts; the
    # AllowNewsAndInterests policy above hides the button anyway, so a refusal is fine.
    $adv = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'
    try {
        if (Test-AllyRegistryValue -Path $adv -Name 'TaskbarDa' -Value 0) {
            Write-AllyLog 'Widgets taskbar button is already hidden.' 'Skip'
        } else {
            New-ItemProperty -Path $adv -Name 'TaskbarDa' -Value 0 -PropertyType DWord -Force -ErrorAction Stop | Out-Null
            Write-AllyLog 'Widgets taskbar button hidden.' 'OK'
        }
    } catch {
        Write-AllyLog 'Windows protects the Widgets button setting; the Widgets policy hides it instead.' 'Skip'
    }
    Set-AllyRegistryValue -Path 'HKLM:\SOFTWARE\Policies\Microsoft\Edge' -Name 'HubsSidebarEnabled' -Value 0               # Copilot sidebar in Edge
}

function Disable-AllyBackgroundApps {
    <# .SYNOPSIS Stops Store apps from running in the background (saves battery). #>
    [CmdletBinding(SupportsShouldProcess)]
    param()

    Write-AllyLog 'Disabling background Store apps...'
    Set-AllyRegistryValue -Path 'HKCU:\Software\Microsoft\Windows\CurrentVersion\BackgroundAccessApplications' -Name 'GlobalUserDisabled' -Value 1
    Set-AllyRegistryValue -Path 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Search' -Name 'BackgroundAppGlobalToggle' -Value 0
    Write-AllyLog 'Note: Xbox/Armoury Crate run as services or startup apps and are not affected.' 'Info'
}

# ---------------------------------------------------------------------------
# Services and scheduled tasks
# ---------------------------------------------------------------------------

function Disable-AllyServices {
    <# .SYNOPSIS Stops and disables services a handheld doesn't need. #>
    [CmdletBinding(SupportsShouldProcess)]
    param([string[]] $Extra)

    Assert-AllyAdmin
    $targets = @($script:AllyServices)
    if ($Extra) { $targets += $Extra }

    Write-AllyLog "Disabling $($targets.Count) service(s)..."
    foreach ($name in $targets) {
        $svc = Get-Service -Name $name -ErrorAction SilentlyContinue
        if (-not $svc) { Write-AllyLog "Service not present: $name" 'Skip'; continue }
        if ($svc.StartType -eq 'Disabled') { Write-AllyLog "Already disabled: $name" 'Skip'; continue }

        if ($PSCmdlet.ShouldProcess("$name ($($svc.DisplayName))", 'Stop and disable service')) {
            try {
                if ($svc.Status -ne 'Stopped') { Stop-Service -Name $name -Force -ErrorAction Stop }
                Set-Service -Name $name -StartupType Disabled -ErrorAction Stop
                Write-AllyLog "Disabled service: $name" 'OK'
            } catch {
                Write-AllyLog "Failed to disable $name - $($_.Exception.Message)" 'Error'
            }
        }
    }
}

function Disable-AllyScheduledTasks {
    <# .SYNOPSIS Disables telemetry and CEIP scheduled tasks. #>
    [CmdletBinding(SupportsShouldProcess)]
    param()

    Assert-AllyAdmin
    Write-AllyLog 'Disabling telemetry scheduled tasks...'
    foreach ($full in $script:AllyScheduledTasks) {
        $taskPath = ($full.Substring(0, $full.LastIndexOf('\') + 1))
        $taskName = ($full.Substring($full.LastIndexOf('\') + 1))
        $task = Get-ScheduledTask -TaskPath $taskPath -TaskName $taskName -ErrorAction SilentlyContinue
        if (-not $task) { Write-AllyLog "Task not present: $full" 'Skip'; continue }
        if ($task.State -eq 'Disabled') { Write-AllyLog "Already disabled: $full" 'Skip'; continue }

        if ($PSCmdlet.ShouldProcess($full, 'Disable scheduled task')) {
            try {
                Disable-ScheduledTask -TaskPath $taskPath -TaskName $taskName -ErrorAction Stop | Out-Null
                Write-AllyLog "Disabled task: $full" 'OK'
            } catch {
                Write-AllyLog "Failed to disable $full - $($_.Exception.Message)" 'Error'
            }
        }
    }
}

# ---------------------------------------------------------------------------
# Gaming, appearance and quality of life
# ---------------------------------------------------------------------------

function Set-AllyGamingTweaks {
    <#
    .SYNOPSIS Applies gaming performance settings for a handheld.
    .DESCRIPTION
        - Game Mode on
        - Hardware-accelerated GPU scheduling on
        - Optimizations for windowed games on (lower latency, enables Auto HDR / VRR in windowed games)
        - Game Bar background recording off (saves performance and battery; Game Bar capture still works)
        - Games get higher CPU/GPU scheduling priority
        - Mouse acceleration off (consistent aim with mouse or touchpad-as-mouse)
        - Sticky Keys / Filter Keys / Toggle Keys pop-ups off (no "press Shift 5 times" interruptions)
        Memory Integrity / VBS is NOT changed (it's a security feature).
    #>
    [CmdletBinding(SupportsShouldProcess)]
    param()

    Assert-AllyAdmin
    Write-AllyLog 'Applying gaming tweaks...'

    # Game Mode
    Set-AllyRegistryValue -Path 'HKCU:\Software\Microsoft\GameBar' -Name 'AutoGameModeEnabled' -Value 1
    Set-AllyRegistryValue -Path 'HKCU:\Software\Microsoft\GameBar' -Name 'AllowAutoGameMode'   -Value 1

    # Hardware-accelerated GPU scheduling (takes effect after restart)
    Set-AllyRegistryValue -Path 'HKLM:\SYSTEM\CurrentControlSet\Control\GraphicsDrivers' -Name 'HwSchMode' -Value 2

    # Optimizations for windowed games
    Set-AllyRegistryValue -Path 'HKCU:\Software\Microsoft\DirectX\UserGpuPreferences' -Name 'DirectXUserGlobalSettings' `
        -Value 'SwapEffectUpgradeEnable=1;' -Type String

    # Background recording off (keeps Game Bar and manual capture)
    Set-AllyRegistryValue -Path 'HKCU:\Software\Microsoft\Windows\CurrentVersion\GameDVR' -Name 'HistoricalCaptureEnabled' -Value 0
    Set-AllyRegistryValue -Path 'HKCU:\System\GameConfigStore' -Name 'GameDVR_FSEBehaviorMode' -Value 2

    # Scheduling priority for games
    $mm = 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile'
    Set-AllyRegistryValue -Path $mm -Name 'SystemResponsiveness' -Value 10
    Set-AllyRegistryValue -Path "$mm\Tasks\Games" -Name 'GPU Priority'        -Value 8
    Set-AllyRegistryValue -Path "$mm\Tasks\Games" -Name 'Priority'            -Value 6
    Set-AllyRegistryValue -Path "$mm\Tasks\Games" -Name 'Scheduling Category' -Value 'High' -Type String
    Set-AllyRegistryValue -Path "$mm\Tasks\Games" -Name 'SFIO Priority'       -Value 'High' -Type String

    # Mouse acceleration off
    Set-AllyRegistryValue -Path 'HKCU:\Control Panel\Mouse' -Name 'MouseSpeed'      -Value '0' -Type String
    Set-AllyRegistryValue -Path 'HKCU:\Control Panel\Mouse' -Name 'MouseThreshold1' -Value '0' -Type String
    Set-AllyRegistryValue -Path 'HKCU:\Control Panel\Mouse' -Name 'MouseThreshold2' -Value '0' -Type String

    # Accessibility shortcut pop-ups off
    Set-AllyRegistryValue -Path 'HKCU:\Control Panel\Accessibility\StickyKeys'        -Name 'Flags' -Value '506' -Type String
    Set-AllyRegistryValue -Path 'HKCU:\Control Panel\Accessibility\Keyboard Response' -Name 'Flags' -Value '122' -Type String
    Set-AllyRegistryValue -Path 'HKCU:\Control Panel\Accessibility\ToggleKeys'        -Name 'Flags' -Value '58'  -Type String
}

function Set-AllyAutoOff {
    <#
    .SYNOPSIS On battery, turns the Ally off after it has been idle for 15 minutes.
    .DESCRIPTION
        "Off" means hibernate: the device powers down completely and uses no battery,
        but your open game/apps are saved and come back when you press the power button.
        - Only applies on battery. When plugged in, nothing changes.
        - Windows' idle timer respects games and videos that keep the screen on, so it
          won't turn off in the middle of playing or watching something.
        Applied to every power plan so it still works when Armoury Crate switches modes.
    .PARAMETER Minutes Idle minutes before turning off. Default 15.
    #>
    [CmdletBinding(SupportsShouldProcess)]
    param([ValidateRange(1, 600)] [int] $Minutes = 15)

    Assert-AllyAdmin
    $seconds = $Minutes * 60
    $sub      = '238c9fa8-0aad-41ed-83f4-97be242c8f20'   # Sleep
    $sleepId  = '29f6c1db-86da-48c5-9fdb-f2b67b1f44da'   # Sleep after
    $hibId    = '9d7815a6-7ee4-497e-8888-515a05f02364'   # Hibernate after

    $plans = @(& powercfg.exe /list | Select-String -Pattern '([0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12})' |
        ForEach-Object { $_.Matches[0].Value } | Select-Object -Unique)

    # Already set on every plan? The last hex number powercfg prints for a setting is its battery value.
    $done = $plans.Count -gt 0 -and
        (Test-AllyRegistryValue -Path 'HKLM:\SYSTEM\CurrentControlSet\Control\Power' -Name 'HibernateEnabled' -Value 1)
    foreach ($plan in $plans) {
        foreach ($id in $sleepId, $hibId) {
            if (-not $done) { break }
            # The text from this setting's GUID up to the next GUID.
            $text = [regex]::Match((& powercfg.exe /qh $plan $sub 2>$null | Out-String), "$id(?:(?![0-9a-f]{8}-[0-9a-f]{4}-)[\s\S])*").Value
            $hex = [regex]::Matches($text, '0x[0-9a-fA-F]{8}')
            $done = $hex.Count -gt 0 -and [Convert]::ToInt64($hex[$hex.Count - 1].Value, 16) -eq $seconds
        }
    }
    if ($done) { Write-AllyLog "Auto turn-off is already set to $Minutes minutes on battery." 'Skip'; return }

    if (-not $PSCmdlet.ShouldProcess("All power plans (battery)", "Turn off after $Minutes min idle")) { return }

    Write-AllyLog "Setting auto turn-off: $Minutes min idle on battery..."
    & powercfg.exe /hibernate on 2>&1 | Out-Null
    if ($LASTEXITCODE -ne 0) { Write-AllyLog 'Could not enable hibernate; the device will sleep instead of turning off.' 'Warn' }

    foreach ($plan in $plans) {
        & powercfg.exe /setdcvalueindex $plan $sub $sleepId $seconds | Out-Null   # sleep after N min idle
        & powercfg.exe /setdcvalueindex $plan $sub $hibId   $seconds | Out-Null   # then hibernate (fully off)
    }
    & powercfg.exe /setactive SCHEME_CURRENT | Out-Null
    Write-AllyLog "On battery the Ally now turns off (hibernates) after $Minutes minutes idle. Plugged in: unchanged." 'OK'
}

function Send-AllyColorChange {
    <# .SYNOPSIS Tells open windows, Start and the taskbar that the theme colors changed, so the accent applies now. #>
    try {
        if (-not ('AllyColor' -as [type])) {
            Add-Type -TypeDefinition @'
using System;
using System.Runtime.InteropServices;
public static class AllyColor {
    [DllImport("user32.dll", CharSet = CharSet.Unicode, SetLastError = true)]
    public static extern IntPtr SendMessageTimeout(IntPtr hWnd, uint Msg, UIntPtr wParam, string lParam, uint fuFlags, uint uTimeout, out UIntPtr lpdwResult);
}
'@
        }
        $r = [UIntPtr]::Zero
        foreach ($area in 'ImmersiveColorSet', 'WindowsThemeElement') {
            [void][AllyColor]::SendMessageTimeout([IntPtr]0xffff, 0x1A, [UIntPtr]::Zero, $area, 2, 3000, [ref]$r)
        }
    } catch { }
}

function Set-AllyAppearance {
    <#
    .SYNOPSIS Xbox look: dark mode, Xbox-green accent color, and a cleaner File Explorer.
    #>
    [CmdletBinding(SupportsShouldProcess)]
    param()

    Write-AllyLog 'Applying Xbox appearance...'
    $changesBefore = $script:AllyRegistryChanges

    # Dark mode for apps and Windows
    $theme = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize'
    Set-AllyRegistryValue -Path $theme -Name 'AppsUseLightTheme'   -Value 0
    Set-AllyRegistryValue -Path $theme -Name 'SystemUsesLightTheme' -Value 0
    Set-AllyRegistryValue -Path $theme -Name 'EnableTransparency'  -Value 1
    Set-AllyRegistryValue -Path $theme -Name 'ColorPrevalence'     -Value 1   # accent on Start and taskbar

    # Xbox green accent (#107C10). Stored as ABGR.
    $green = 0xFF107C10   # R=10 G=7C B=10, so ABGR == ARGB here
    Set-AllyRegistryValue -Path 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Accent' -Name 'AccentColorMenu' -Value $green
    Set-AllyRegistryValue -Path 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Accent' -Name 'StartColorMenu'  -Value $green
    Set-AllyRegistryValue -Path 'HKCU:\Software\Microsoft\Windows\DWM' -Name 'AccentColor'       -Value $green
    Set-AllyRegistryValue -Path 'HKCU:\Software\Microsoft\Windows\DWM' -Name 'ColorizationColor' -Value $green
    Set-AllyRegistryValue -Path 'HKCU:\Software\Microsoft\Windows\DWM' -Name 'ColorPrevalence'   -Value 1   # accent on title bars
    Set-AllyRegistryValue -Path 'HKCU:\Control Panel\Desktop' -Name 'AutoColorization' -Value '0' -Type String
    # Windows 11 builds the accent from this 8-shade palette (R, G, B, 0 each), lightest to darkest.
    # Without it, Settings and Start keep the old color.
    [byte[]]$palette = @(
        0xB4,0xF0,0xA8,0x00,  0x7C,0xD8,0x6C,0x00,  0x3F,0xA8,0x3A,0x00,  0x10,0x7C,0x10,0x00,
        0x0B,0x5A,0x0B,0x00,  0x08,0x45,0x08,0x00,  0x06,0x38,0x06,0x00,  0x10,0x7C,0x10,0x00)
    Set-AllyRegistryValue -Path 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Accent' -Name 'AccentPalette' -Value $palette -Type Binary
    Set-AllyRegistryValue -Path 'HKCU:\Software\Microsoft\Windows\DWM' -Name 'ColorizationAfterglow' -Value $green
    Set-AllyRegistryValue -Path 'HKCU:\Software\Microsoft\Windows\DWM' -Name 'EnableWindowColorization' -Value 1

    # File Explorer: show file extensions, open to This PC, no ads/sync nags
    $adv = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'
    Set-AllyRegistryValue -Path $adv -Name 'HideFileExt'             -Value 0
    Set-AllyRegistryValue -Path $adv -Name 'LaunchTo'                -Value 1
    Set-AllyRegistryValue -Path $adv -Name 'ShowSyncProviderNotifications' -Value 0

    if ($script:AllyRegistryChanges -eq $changesBefore) {
        Write-AllyLog 'The Xbox look is already applied.' 'Skip'
        return
    }

    # Restart Explorer so the theme applies now.
    if (-not $WhatIfPreference) { Send-AllyColorChange }
    if ($PSCmdlet.ShouldProcess('Explorer', 'Restart to apply theme')) {
        Get-Process explorer -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue
        Start-Sleep -Seconds 2
        if (-not (Get-Process explorer -ErrorAction SilentlyContinue)) { Start-Process explorer.exe }
        Write-AllyLog 'Explorer restarted. Some colors finish applying after the next restart.' 'OK'
    }
}

# Windows feature IDs that unlock the Xbox full screen experience on handhelds that don't ship with it.
$script:AllyFseFeatureIds = @(52580392, 50902630)

function Get-AllyViVeTool {
    <# .SYNOPSIS Downloads ViVeTool (Intel/AMD or ARM64 build to match this PC) and returns its path. #>
    $arm = ($env:PROCESSOR_ARCHITECTURE, $env:PROCESSOR_ARCHITEW6432) -contains 'ARM64'
    $viveDir = Join-Path $script:AllyLogDir $(if ($arm) { 'ViVeTool-ARM64' } else { 'ViVeTool' })
    $vive = Get-ChildItem -Path $viveDir -Filter 'ViVeTool.exe' -Recurse -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($vive) { return $vive.FullName }

    [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
    $release = Invoke-RestMethod -Uri 'https://api.github.com/repos/thebookisclosed/ViVe/releases/latest' -UseBasicParsing -ErrorAction Stop
    $pattern = if ($arm) { '*Arm64*.zip' } else { '*IntelAmd*.zip' }
    $asset = $release.assets | Where-Object { $_.name -like $pattern } | Select-Object -First 1
    if (-not $asset) { throw "ViVeTool download ($pattern) not found in the latest release." }
    $zip = Join-Path $env:TEMP $asset.name
    Invoke-WebRequest -Uri $asset.browser_download_url -OutFile $zip -UseBasicParsing -ErrorAction Stop
    Expand-Archive -Path $zip -DestinationPath $viveDir -Force
    Remove-Item $zip -Force -ErrorAction SilentlyContinue
    Write-AllyLog "Downloaded ViVeTool ($($asset.name))." 'OK'
    (Get-ChildItem -Path $viveDir -Filter 'ViVeTool.exe' -Recurse | Select-Object -First 1).FullName
}

$script:AllyXboxApps = @(
    [PSCustomObject]@{ Name = 'Xbox app';        Appx = 'Microsoft.GamingApp';      StoreId = '9MV0B5HZVK9Z' }
    [PSCustomObject]@{ Name = 'Gaming Services'; Appx = 'Microsoft.GamingServices'; StoreId = '9MWPM2CQNLHN' }
)

function Install-AllyXboxApp {
    <#
    .SYNOPSIS Installs the Xbox app and Gaming Services from the Microsoft Store if they're missing,
              and updates them if they're already there (the Xbox app won't open until a required
              update is installed).
    .DESCRIPTION Tries winget (Microsoft Store source), repairs winget's sources and tries again,
                 and as a last resort opens the app's Store page so you can click Get / Update.
    #>
    [CmdletBinding(SupportsShouldProcess)]
    param()

    Assert-AllyAdmin
    $winget = Get-AllyWinget
    $repaired = $false

    foreach ($app in $script:AllyXboxApps) {
        $existing = Get-AppxPackage -AllUsers -Name $app.Appx -ErrorAction SilentlyContinue |
            Sort-Object Version -Descending | Select-Object -First 1
        if ($existing) {
            if ($script:AllySkipUpdates) {
                Write-AllyLog "$($app.Name) is installed; updates already ran in the last 24 hours." 'Skip'
                continue
            }
            if (-not $PSCmdlet.ShouldProcess($app.Name, 'Update from Microsoft Store')) { continue }
            Write-AllyLog "Updating $($app.Name) (installed: $($existing.Version))..."
            # Close it so the update can replace it.
            Get-Process -ErrorAction SilentlyContinue |
                Where-Object { $_.Path -and $existing.InstallLocation -and $_.Path.StartsWith($existing.InstallLocation, [StringComparison]::OrdinalIgnoreCase) } |
                Stop-Process -Force -ErrorAction SilentlyContinue
            if ($winget) {
                & $winget upgrade --id $app.StoreId --source msstore --exact --accept-package-agreements `
                    --accept-source-agreements --silent --disable-interactivity 2>&1 | Out-Null
                $code = $LASTEXITCODE
            } else { $code = 'no winget' }
            $after = Get-AppxPackage -AllUsers -Name $app.Appx -ErrorAction SilentlyContinue |
                Sort-Object Version -Descending | Select-Object -First 1
            if ($after -and [version]$after.Version -gt [version]$existing.Version) {
                Write-AllyLog "$($app.Name) updated to $($after.Version)." 'OK'
            } elseif ($code -eq 0 -or $code -eq -1978335189) {
                # -1978335189 = 0x8A15002B: no newer version available.
                Write-AllyLog "$($app.Name) is up to date ($($existing.Version))." 'OK'
            } else {
                Write-AllyLog "Couldn't update $($app.Name) automatically (winget exit $code); opening its Store page - click Update." 'Warn'
                if (-not $script:AllyQuiet) { Start-Process "ms-windows-store://pdp/?ProductId=$($app.StoreId)" -ErrorAction SilentlyContinue }
            }
            continue
        }
        if (-not $PSCmdlet.ShouldProcess($app.Name, 'Install from Microsoft Store')) { continue }
        Write-AllyLog "$($app.Name) not found - installing..."

        $installed = $false
        if ($winget) {
            for ($try = 1; $try -le 2 -and -not $installed; $try++) {
                & $winget install --id $app.StoreId --source msstore --exact --accept-package-agreements `
                    --accept-source-agreements --silent --disable-interactivity 2>&1 | Out-Null
                $code = $LASTEXITCODE
                $installed = [bool](Get-AppxPackage -AllUsers -Name $app.Appx -ErrorAction SilentlyContinue)
                if (-not $installed -and $try -eq 1) {
                    Write-AllyLog "winget couldn't install $($app.Name) (exit $code); repairing winget's Store source and trying again." 'Warn'
                    if (-not $repaired) {
                        & $winget source reset --force --disable-interactivity 2>&1 | Out-Null
                        & $winget source update --disable-interactivity 2>&1 | Out-Null
                        $repaired = $true
                    }
                    Start-Sleep -Seconds 5
                }
            }
        } else {
            Write-AllyLog 'winget not found; update "App Installer" from the Microsoft Store to enable automatic installs.' 'Warn'
        }

        if ($installed) {
            Write-AllyLog "$($app.Name) installed." 'OK'
        } else {
            Write-AllyLog "$($app.Name) didn't install automatically; opening its Microsoft Store page - click Get." 'Warn'
            if (-not $script:AllyQuiet) { Start-Process "ms-windows-store://pdp/?ProductId=$($app.StoreId)" -ErrorAction SilentlyContinue }
        }
    }
}

function Enable-AllyFullScreenExperience {
    <#
    .SYNOPSIS Sets up the Xbox full screen experience (FSE): the console-style Xbox home that
              replaces the desktop.
    .DESCRIPTION
        - Installs the Xbox app and Gaming Services if they are missing.
        - On the ROG Xbox Ally / Ally X, FSE is built in, so nothing else needs unlocking.
        - On any other handheld or PC (Intel, AMD or ARM), marks the device as a handheld
          (DeviceForm = 0x2E) and turns on the FSE feature flags with ViVeTool (downloaded
          from its GitHub releases). Undo with Disable-AllyFullScreenExperience.
        - Opens Settings > Gaming > Full screen experience so you can pick Xbox as the home app
          and turn on "Enter full screen experience on startup" (Windows has no setting for this
          that a script can change).
    .PARAMETER NoOpenSettings Don't open the Settings page at the end.
    #>
    [CmdletBinding(SupportsShouldProcess)]
    param([switch] $NoOpenSettings)

    Assert-AllyAdmin
    Write-AllyLog 'Setting up the Xbox full screen experience...'

    # 1. Xbox app + Gaming Services.
    Install-AllyXboxApp

    # 2. Unlock on devices that don't ship with it.
    if ((Get-AllyDevice).IsAlly) {
        Write-AllyLog 'ROG Xbox Ally detected: the full screen experience is built in.' 'Skip'
    } else {
        # Remember the original value so Disable-AllyFullScreenExperience can put it back.
        $oem = 'HKLM:\SYSTEM\CurrentControlSet\Control\OEM'
        $saved = 'HKLM:\SOFTWARE\AllyOptimizer'
        if (-not (Get-ItemProperty -Path $saved -Name 'OriginalDeviceForm' -ErrorAction SilentlyContinue)) {
            $orig = (Get-ItemProperty -Path $oem -Name 'DeviceForm' -ErrorAction SilentlyContinue).DeviceForm
            Set-AllyRegistryValue -Path $saved -Name 'OriginalDeviceForm' -Value $(if ($null -ne $orig) { "$orig" } else { 'none' }) -Type String
        }
        Set-AllyRegistryValue -Path $oem -Name 'DeviceForm' -Value 0x2E

        # A new Windows build can reset the flags, so "done" only counts for the same build.
        $flags = "$($script:AllyFseFeatureIds -join ',')@$([Environment]::OSVersion.Version.Build)"
        if (Test-AllyRegistryValue -Path $saved -Name 'FseFlags' -Value $flags -Type String) {
            Write-AllyLog 'Full screen experience feature flags are already on.' 'Skip'
        } elseif ($PSCmdlet.ShouldProcess("Feature IDs $($script:AllyFseFeatureIds -join ', ')", 'Enable with ViVeTool')) {
            try {
                $vive = Get-AllyViVeTool
                & $vive /enable "/id:$($script:AllyFseFeatureIds -join ',')" 2>&1 | ForEach-Object { Write-AllyLog "ViVeTool: $_" }
                if ($LASTEXITCODE -ne 0) { throw "ViVeTool exited with $LASTEXITCODE" }
                Set-AllyRegistryValue -Path $saved -Name 'FseFlags' -Value $flags -Type String
                Write-AllyLog 'Full screen experience feature flags turned on. Restart to see it.' 'OK'
            } catch {
                Write-AllyLog "Couldn't turn on the feature flags - $($_.Exception.Message)" 'Error'
            }
        }
    }

    # 3. Home app choice lives in Settings.
    Write-AllyLog 'After restarting, go to Settings > Gaming > Full screen experience: set Home app to Xbox and turn on "Enter full screen experience on startup". Open it any time with Win+F11.' 'Info'
    if (-not $NoOpenSettings -and -not $script:AllyQuiet -and $PSCmdlet.ShouldProcess('Settings > Gaming', 'Open')) {
        Start-Process 'ms-settings:gaming' -ErrorAction SilentlyContinue
    }
}

function Disable-AllyFullScreenExperience {
    <#
    .SYNOPSIS Undoes the full screen experience unlock on a non-Ally device: puts DeviceForm back
              and turns the feature flags off. The Xbox app is left installed.
    #>
    [CmdletBinding(SupportsShouldProcess)]
    param()

    Assert-AllyAdmin
    if ((Get-AllyDevice).IsAlly) { Write-AllyLog 'ROG Xbox Ally: the full screen experience is built in; nothing to undo.' 'Skip'; return }

    $oem = 'HKLM:\SYSTEM\CurrentControlSet\Control\OEM'
    $saved = 'HKLM:\SOFTWARE\AllyOptimizer'
    $orig = (Get-ItemProperty -Path $saved -Name 'OriginalDeviceForm' -ErrorAction SilentlyContinue).OriginalDeviceForm
    if ($PSCmdlet.ShouldProcess("$oem\DeviceForm", 'Restore')) {
        if ($orig -and $orig -ne 'none') {
            Set-AllyRegistryValue -Path $oem -Name 'DeviceForm' -Value ([int]$orig)
        } else {
            Remove-ItemProperty -Path $oem -Name 'DeviceForm' -ErrorAction SilentlyContinue
            Write-AllyLog 'Removed DeviceForm (device type is back to normal).' 'OK'
        }
        Remove-ItemProperty -Path $saved -Name 'OriginalDeviceForm', 'FseFlags' -ErrorAction SilentlyContinue
    }
    if ($PSCmdlet.ShouldProcess("Feature IDs $($script:AllyFseFeatureIds -join ', ')", 'Reset with ViVeTool')) {
        try {
            $vive = Get-AllyViVeTool
            & $vive /reset "/id:$($script:AllyFseFeatureIds -join ',')" 2>&1 | ForEach-Object { Write-AllyLog "ViVeTool: $_" }
            Write-AllyLog 'Full screen experience feature flags reset. Restart to finish.' 'OK'
        } catch {
            Write-AllyLog "Couldn't reset the feature flags - $($_.Exception.Message)" 'Error'
        }
    }
}

function Disable-AllyStartupBloat {
    <#
    .SYNOPSIS Stops Edge, Teams and other Microsoft apps launching or running in the background at sign-in.
    .DESCRIPTION Frees RAM and battery. Game launchers you installed are left as they are.
    #>
    [CmdletBinding(SupportsShouldProcess)]
    param()

    Assert-AllyAdmin
    Write-AllyLog 'Disabling startup bloat...'

    # Edge: no Startup Boost, no running in the background after closing, no first-run pages.
    $edge = 'HKLM:\SOFTWARE\Policies\Microsoft\Edge'
    Set-AllyRegistryValue -Path $edge -Name 'StartupBoostEnabled'    -Value 0
    Set-AllyRegistryValue -Path $edge -Name 'BackgroundModeEnabled'  -Value 0
    Set-AllyRegistryValue -Path $edge -Name 'HideFirstRunExperience' -Value 1

    # Remove Microsoft auto-start entries from the Run keys.
    $patterns = 'MicrosoftEdgeAutoLaunch*', 'com.squirrel.Teams.Teams', 'MicrosoftTeams*', 'OneDrive*', 'Cortana*', 'Microsoft.Lists*'
    $runKeys  = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Run', 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Run'
    foreach ($key in $runKeys) {
        if (-not (Test-Path $key)) { continue }
        $props = (Get-Item $key).Property
        foreach ($name in $props) {
            if (-not ($patterns | Where-Object { $name -like $_ })) { continue }
            if ($PSCmdlet.ShouldProcess("$key\$name", 'Remove startup entry')) {
                Remove-ItemProperty -Path $key -Name $name -ErrorAction SilentlyContinue
                Write-AllyLog "Removed startup entry: $name" 'OK'
            }
        }
    }
}

function Enable-AllyStorageSense {
    <#
    .SYNOPSIS Turns on Storage Sense so temp files and the Recycle Bin are cleaned automatically every month.
    .DESCRIPTION The Downloads folder is never touched.
    #>
    [CmdletBinding(SupportsShouldProcess)]
    param()

    Write-AllyLog 'Enabling Storage Sense...'
    $ss = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\StorageSense\Parameters\StoragePolicy'
    Set-AllyRegistryValue -Path $ss -Name '01'   -Value 1    # Storage Sense on
    Set-AllyRegistryValue -Path $ss -Name '2048' -Value 30   # run every month
    Set-AllyRegistryValue -Path $ss -Name '04'   -Value 1    # delete temp files apps aren't using
    Set-AllyRegistryValue -Path $ss -Name '08'   -Value 1    # empty Recycle Bin...
    Set-AllyRegistryValue -Path $ss -Name '256'  -Value 30   # ...items older than 30 days
    Set-AllyRegistryValue -Path $ss -Name '32'   -Value 0    # never delete from Downloads
    Set-AllyRegistryValue -Path $ss -Name '512'  -Value 0
}

# ---------------------------------------------------------------------------
# Game runtimes
# ---------------------------------------------------------------------------

$script:AllyRuntimes = @(
    [PSCustomObject]@{ Name = 'Visual C++ 2015-2022 (x64)'; WingetId = 'Microsoft.VCRedist.2015+.x64'
                       Url = 'https://aka.ms/vs/17/release/vc_redist.x64.exe'; File = 'vc_redist.x64.exe'; Args = '/install /quiet /norestart' }
    [PSCustomObject]@{ Name = 'Visual C++ 2015-2022 (x86)'; WingetId = 'Microsoft.VCRedist.2015+.x86'
                       Url = 'https://aka.ms/vs/17/release/vc_redist.x86.exe'; File = 'vc_redist.x86.exe'; Args = '/install /quiet /norestart' }
    [PSCustomObject]@{ Name = 'DirectX End-User Runtime'; WingetId = 'Microsoft.DirectX'
                       Url = 'https://download.microsoft.com/download/1/7/1/1718CCC4-6315-4D8E-9543-8E28A4E18C4C/dxwebsetup.exe'; File = 'dxwebsetup.exe'; Args = '/Q'
                       # Not listed in installed apps, so look for its files (64-bit and 32-bit).
                       Files = @("$env:SystemRoot\System32\d3dx9_43.dll", "$env:SystemRoot\SysWOW64\d3dx9_43.dll") }
    [PSCustomObject]@{ Name = '.NET Desktop Runtime 8'; WingetId = 'Microsoft.DotNet.DesktopRuntime.8'
                       Url = $null; File = $null; Args = $null }
)

function Install-AllyRuntimes {
    <#
    .SYNOPSIS Installs the runtimes most PC games need: Visual C++ 2015-2022 (x64 + x86), DirectX, .NET 8.
    .DESCRIPTION Prevents "VCRUNTIME140.dll / d3dx9_43.dll is missing" errors when launching games.
    #>
    [CmdletBinding(SupportsShouldProcess)]
    param()

    Assert-AllyAdmin
    [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
    $winget = Get-AllyWinget
    $downloadDir = Join-Path $script:AllyLogDir 'Downloads'

    foreach ($r in $script:AllyRuntimes) {
        if ($r.Files -and -not ($r.Files | Where-Object { -not (Test-Path $_) })) {
            Write-AllyLog "$($r.Name) is already installed." 'Skip'; continue
        }
        if ($winget) {
            & $winget list --id $r.WingetId --exact --accept-source-agreements --disable-interactivity | Out-Null
            if ($LASTEXITCODE -eq 0) { Write-AllyLog "$($r.Name) is already installed." 'Skip'; continue }
        }
        if (-not $PSCmdlet.ShouldProcess($r.Name, 'Install runtime')) { continue }

        if ($winget) {
            & $winget install --id $r.WingetId --exact --silent --accept-package-agreements --accept-source-agreements --disable-interactivity | Out-Null
            if ($LASTEXITCODE -eq 0) { Write-AllyLog "Installed $($r.Name)." 'OK'; continue }
        }
        if (-not $r.Url) { Write-AllyLog "Could not install $($r.Name) (needs winget)." 'Warn'; continue }

        try {
            if (-not (Test-Path $downloadDir)) { New-Item -ItemType Directory -Path $downloadDir -Force | Out-Null }
            $file = Join-Path $downloadDir $r.File
            $old = $ProgressPreference; $ProgressPreference = 'SilentlyContinue'
            Invoke-WebRequest -Uri $r.Url -OutFile $file -UseBasicParsing -ErrorAction Stop
            $ProgressPreference = $old
            $p = Start-Process $file -ArgumentList $r.Args -Wait -PassThru
            Remove-Item $file -Force -ErrorAction SilentlyContinue
            # 0 = OK, 1638 = newer version already installed, 3010 = OK, restart needed
            if ($p.ExitCode -in 0, 1638, 3010) { Write-AllyLog "Installed $($r.Name) (direct download)." 'OK' }
            else { Write-AllyLog "$($r.Name) installer exited with $($p.ExitCode)." 'Warn' }
        } catch {
            Write-AllyLog "Failed to install $($r.Name) - $($_.Exception.Message)" 'Error'
        }
    }
}

# ---------------------------------------------------------------------------
# Summary
# ---------------------------------------------------------------------------

function Test-AllyRebootPending {
    <# .SYNOPSIS Returns $true if Windows is waiting for a restart. #>
    (Test-Path 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\WindowsUpdate\Auto Update\RebootRequired') -or
    (Test-Path 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Component Based Servicing\RebootPending')
}

function Show-AllySummary {
    <# .SYNOPSIS Prints an end-of-run summary: device, disk space, installed apps, schedule, restart status. #>
    param([double] $FreeGBBefore)

    $device = Get-AllyDevice
    $freeNow = [math]::Round((Get-PSDrive -Name $env:SystemDrive.TrimEnd(':')).Free / 1GB, 1)
    $next = (Get-AllyUpdateSchedule | Where-Object Task -eq 'Monthly Updates').NextRun

    $rows = [ordered]@{
        'Device'          = "$(if ($device.IsAlly) { $device.Variant } else { "$($device.Manufacturer) $($device.Model)".Trim() }) ($($device.RamGB) GB RAM)"
        'Free space'      = if ($FreeGBBefore) { "$freeNow GB (was $FreeGBBefore GB)" } else { "$freeNow GB" }
    }
    foreach ($x in $script:AllyXboxApps) {
        $rows[$x.Name] = if (Get-AppxPackage -AllUsers -Name $x.Appx -ErrorAction SilentlyContinue) { 'Installed' } else { 'NOT installed' }
    }
    foreach ($l in @($script:AllyChrome)) {
        $rows[$l.Name] = if (Test-AllyLauncherInstalled $l) { 'Installed' } else { 'NOT installed' }
    }
    $rows['Monthly updates'] = if ($next) { "Next run $next" } else { 'Not scheduled' }
    $rows['Restart needed']  = if (Test-AllyRebootPending) { 'Yes' } else { 'Recommended' }

    Write-Host ''
    Write-Host '------------------- Summary -------------------' -ForegroundColor Green
    foreach ($k in $rows.Keys) {
        $color = if ($rows[$k] -like 'NOT*' -or $rows[$k] -eq 'Not scheduled') { 'Yellow' } else { 'White' }
        Write-Host ('  {0,-22} {1}' -f $k, $rows[$k]) -ForegroundColor $color
    }
    Write-Host '-----------------------------------------------' -ForegroundColor Green
    Write-Host ''
    $rows.GetEnumerator() | ForEach-Object { Write-AllyLog "Summary: $($_.Key) = $($_.Value)" }
}

# ---------------------------------------------------------------------------
# App installs (Chrome)
# ---------------------------------------------------------------------------

function Test-AllyLauncherInstalled {
    <# .SYNOPSIS Returns $true if a launcher is installed (checks known paths and Add/Remove Programs). #>
    param([Parameter(Mandatory)] $Launcher)

    foreach ($exe in $Launcher.ExePaths) {
        if (Test-Path $exe) { return $true }
    }
    $uninstallKeys = @(
        'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*'
        'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*'
        'HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall\*'
    )
    $found = Get-ItemProperty -Path $uninstallKeys -ErrorAction SilentlyContinue |
        Where-Object { $_.DisplayName -eq $Launcher.DisplayName }
    return [bool]$found
}

function Wait-AllyInstaller {
    <#
    .SYNOPSIS Waits for an installer process, with a time limit, and returns its exit code ($null if it was stopped).
    .DESCRIPTION An installer still running at the time limit is closed with its child processes.
    #>
    param(
        [Parameter(Mandatory)] [System.Diagnostics.Process] $Process,
        [Parameter(Mandatory)] $App,
        [int] $TimeoutSec = 1200
    )
    $null = $Process.Handle   # keeps ExitCode readable in Windows PowerShell 5.1
    $sw = [Diagnostics.Stopwatch]::StartNew()
    while (-not $Process.HasExited) {
        if ($sw.Elapsed.TotalSeconds -ge $TimeoutSec) {
            Write-AllyLog "$($App.Name) installer was still running after $([int]($TimeoutSec / 60)) minutes; stopping it." 'Warn'
            break
        }
        Start-Sleep -Seconds 3
    }
    if (-not $Process.HasExited) {
        & taskkill.exe /PID $Process.Id /T /F 2>&1 | Out-Null
        return $null
    }
    return $Process.ExitCode
}

function Install-AllyPackage {
    <#
    .SYNOPSIS Installs one app (Chrome) if it isn't already installed.
    .DESCRIPTION Uses winget first; if winget is missing or fails, downloads the official
                 installer from the vendor and runs it silently.
    .OUTPUTS $true if the app is installed when the function finishes.
    #>
    [CmdletBinding(SupportsShouldProcess)]
    param([Parameter(Mandatory)] $App)

    if (Test-AllyLauncherInstalled $App) {
        Write-AllyLog "$($App.Name) is already installed." 'Skip'
        return $true
    }
    if (-not $PSCmdlet.ShouldProcess($App.Name, 'Download and install')) { return $false }

    Write-AllyLog "$($App.Name) not found - installing..."
    [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12

    # 1. winget
    $winget = Get-AllyWinget
    if ($winget) {
        $wgArgs = "install --id $($App.WingetId) --exact --silent --accept-package-agreements --accept-source-agreements --disable-interactivity"
        $wp = Start-Process -FilePath $winget -ArgumentList $wgArgs -WindowStyle Hidden -PassThru
        $wgExit = Wait-AllyInstaller -Process $wp -App $App -TimeoutSec 900
        if (Test-AllyLauncherInstalled $App) {
            Write-AllyLog "Installed $($App.Name) (winget)." 'OK'
            return $true
        }
        Write-AllyLog "winget couldn't install $($App.Name) (exit $wgExit); downloading installer directly." 'Warn'
    }

    # 2. Direct download from the vendor
    $downloadDir = Join-Path $script:AllyLogDir 'Downloads'
    $oldPref = $ProgressPreference
    try {
        if (-not (Test-Path $downloadDir)) { New-Item -ItemType Directory -Path $downloadDir -Force | Out-Null }
        $installer = Join-Path $downloadDir $App.File
        $ProgressPreference = 'SilentlyContinue'   # much faster downloads
        Invoke-WebRequest -Uri $App.Url -OutFile $installer -UseBasicParsing -ErrorAction Stop
        $ProgressPreference = $oldPref
        Write-AllyLog "Downloaded $($App.File)." 'OK'

        if ($installer -like '*.msi') {
            $p = Start-Process msiexec.exe -ArgumentList "/i `"$installer`" $($App.Args)" -PassThru
        } else {
            $p = Start-Process $installer -ArgumentList $App.Args -PassThru
        }
        $exit = Wait-AllyInstaller -Process $p -App $App -TimeoutSec 1200
        Remove-Item $installer -Force -ErrorAction SilentlyContinue

        if (Test-AllyLauncherInstalled $App) {
            Write-AllyLog "Installed $($App.Name) (direct download)." 'OK'
            return $true
        }
        Write-AllyLog "$($App.Name) installer finished (exit $exit) but it wasn't detected. Install it later from its website if you need it." 'Warn'
    } catch {
        $ProgressPreference = $oldPref
        Write-AllyLog "Failed to install $($App.Name) - $($_.Exception.Message)" 'Error'
    }
    return $false
}

# ---------------------------------------------------------------------------
# Browser
# ---------------------------------------------------------------------------

$script:AllyChrome = [PSCustomObject]@{
    Name        = 'Google Chrome'
    WingetId    = 'Google.Chrome'
    DisplayName = 'Google Chrome'
    ExePaths    = @("$env:ProgramFiles\Google\Chrome\Application\chrome.exe",
                    "${env:ProgramFiles(x86)}\Google\Chrome\Application\chrome.exe")
    Url         = 'https://dl.google.com/chrome/install/googlechromestandaloneenterprise64.msi'
    File        = 'googlechromestandaloneenterprise64.msi'
    Args        = '/qn /norestart'
}

function Install-AllyChrome {
    <#
    .SYNOPSIS Installs Google Chrome if it's missing. Doesn't touch the default browser.
    #>
    [CmdletBinding(SupportsShouldProcess)]
    param()

    Assert-AllyAdmin
    [void](Install-AllyPackage -App $script:AllyChrome)
    # Skip Edge's first-run setup pages.
    Set-AllyRegistryValue -Path 'HKLM:\SOFTWARE\Policies\Microsoft\Edge' -Name 'HideFirstRunExperience' -Value 1
}

# ---------------------------------------------------------------------------
# Wallpaper
# ---------------------------------------------------------------------------

function Set-AllyWallpaper {
    <#
    .SYNOPSIS Sets one image as the desktop, lock screen and sign-in background for every user.
    .DESCRIPTION
        - Copies the image to C:\ProgramData\AllyOptimizer\wallpaper.jpg (a path every user can read).
        - Desktop: applied immediately for the current user (Fill) and enforced for all users.
        - Lock screen + sign-in screen: same image, Windows Spotlight and blur turned off.
        By default it uses xboxWallpaper.jpg (or .png/.webp) next to this script.
    .PARAMETER Path Image to use. Defaults to xboxWallpaper.* beside the script.
    .PARAMETER NoEnforce Only set the current user's desktop and lock screen; don't lock it in
              for all users (users can then change it in Settings).
    .EXAMPLE Set-AllyWallpaper
    .EXAMPLE Set-AllyWallpaper -Path 'D:\Pictures\halo.jpg'
    #>
    [CmdletBinding(SupportsShouldProcess)]
    param(
        [string] $Path,
        [switch] $NoEnforce
    )

    Assert-AllyAdmin

    if (-not $Path) {
        $Path = 'jpg', 'jpeg', 'png', 'webp' |
            ForEach-Object { Join-Path $PSScriptRoot "xboxWallpaper.$_" } |
            Where-Object { Test-Path $_ } |
            Select-Object -First 1
    }
    if (-not $Path -or -not (Test-Path $Path)) {
        Write-AllyLog 'Wallpaper image not found. Put xboxWallpaper.jpg next to the script or pass -Path.' 'Error'
        return
    }
    $Path = (Resolve-Path $Path).Path
    Write-AllyLog "Applying wallpaper: $Path"

    # 1. Copy to a stable, all-users location. WebP is converted to JPG because the
    #    lock screen / sign-in screen don't reliably accept WebP.
    $dest = Join-Path $script:AllyLogDir 'wallpaper.jpg'
    if ($PSCmdlet.ShouldProcess($dest, 'Copy wallpaper image')) {
        if (-not (Test-Path $script:AllyLogDir)) { New-Item -ItemType Directory -Path $script:AllyLogDir -Force | Out-Null }
        if ([IO.Path]::GetExtension($Path) -eq '.webp') {
            try {
                Add-Type -AssemblyName PresentationCore
                $in  = [IO.File]::OpenRead($Path)
                $dec = [Windows.Media.Imaging.BitmapDecoder]::Create($in, 'None', 'OnLoad')
                $enc = New-Object Windows.Media.Imaging.JpegBitmapEncoder
                $enc.QualityLevel = 95
                $enc.Frames.Add($dec.Frames[0])
                $out = [IO.File]::Create($dest)
                $enc.Save($out)
                $out.Close(); $in.Close()
            } catch {
                Write-AllyLog "Could not convert WebP (install 'Webp Image Extensions' from the Store, or use the .jpg) - $($_.Exception.Message)" 'Error'
                return
            }
        } else {
            Copy-Item -Path $Path -Destination $dest -Force
        }
        # Let every user read it.
        & icacls.exe $dest /grant '*S-1-5-32-545:(R)' | Out-Null
        Write-AllyLog "Wallpaper copied to $dest" 'OK'
    }

    # 2. Turn off Windows Spotlight (daily photos) on the desktop and lock screen first,
    #    otherwise it replaces the wallpaper with its own picture.
    $cdm = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager'
    Set-AllyRegistryValue -Path $cdm -Name 'RotatingLockScreenEnabled'        -Value 0
    Set-AllyRegistryValue -Path $cdm -Name 'RotatingLockScreenOverlayEnabled' -Value 0
    Set-AllyRegistryValue -Path $cdm -Name 'SubscribedContent-338387Enabled'  -Value 0
    $cloud = 'HKCU:\Software\Policies\Microsoft\Windows\CloudContent'
    Set-AllyRegistryValue -Path $cloud -Name 'DisableWindowsSpotlightFeatures'     -Value 1
    Set-AllyRegistryValue -Path $cloud -Name 'DisableWindowsSpotlightOnLockScreen' -Value 1
    Set-AllyRegistryValue -Path $cloud -Name 'DisableSpotlightCollectionOnDesktop' -Value 1
    Set-AllyRegistryValue -Path 'HKCU:\Software\Microsoft\Windows\CurrentVersion\DesktopSpotlight\Settings' -Name 'EnabledState' -Value 0
    # Background type: 0 = Picture (1 = solid color, 2 = slideshow, 3 = Spotlight).
    Set-AllyRegistryValue -Path 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Wallpapers' -Name 'BackgroundType' -Value 0
    if ($PSCmdlet.ShouldProcess('Windows Spotlight', 'Stop')) {
        Get-Process -Name 'WindowsSpotlight*', 'SpotlightDesktop*' -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue
    }

    # 3. Desktop, current user - applies instantly.
    if ($PSCmdlet.ShouldProcess('Current user desktop', 'Set wallpaper')) {
        $desk = 'HKCU:\Control Panel\Desktop'
        Set-ItemProperty -Path $desk -Name 'WallpaperStyle' -Value '10'   # Fill
        Set-ItemProperty -Path $desk -Name 'TileWallpaper'  -Value '0'
        if (-not ('AllyWallpaper' -as [type])) {
            Add-Type -TypeDefinition @'
using System.Runtime.InteropServices;
public static class AllyWallpaper {
    [DllImport("user32.dll", CharSet = CharSet.Unicode, SetLastError = true)]
    public static extern bool SystemParametersInfo(int uiAction, int uiParam, string pvParam, int fWinIni);
}
'@
        }
        # SPI_SETDESKWALLPAPER = 0x14, SPIF_UPDATEINIFILE | SPIF_SENDCHANGE = 0x3
        $set = [AllyWallpaper]::SystemParametersInfo(0x14, 0, $dest, 0x3)
        $now = (Get-ItemProperty -Path $desk -Name 'WallPaper' -ErrorAction SilentlyContinue).WallPaper
        if ($set -and $now -eq $dest) {
            Write-AllyLog 'Desktop wallpaper set.' 'OK'
        } else {
            Write-AllyLog "Desktop wallpaper didn't stick (Windows reports: '$now'). It's enforced for sign-in, so it applies after a restart." 'Warn'
        }
    }

    # 4. Lock screen + sign-in screen (and desktop for all users) via PersonalizationCSP.
    $csp = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\PersonalizationCSP'
    Set-AllyRegistryValue -Path $csp -Name 'LockScreenImagePath'   -Value $dest -Type String
    Set-AllyRegistryValue -Path $csp -Name 'LockScreenImageUrl'    -Value $dest -Type String
    Set-AllyRegistryValue -Path $csp -Name 'LockScreenImageStatus' -Value 1
    if (-not $NoEnforce) {
        Set-AllyRegistryValue -Path $csp -Name 'DesktopImagePath'   -Value $dest -Type String
        Set-AllyRegistryValue -Path $csp -Name 'DesktopImageUrl'    -Value $dest -Type String
        Set-AllyRegistryValue -Path $csp -Name 'DesktopImageStatus' -Value 1
    }

    # Show the lock-screen image on the sign-in screen, without the blur.
    $sys = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\System'
    Set-AllyRegistryValue -Path $sys -Name 'DisableLogonBackgroundImage'     -Value 0
    Set-AllyRegistryValue -Path $sys -Name 'DisableAcrylicBackgroundOnLogon' -Value 1

    Write-AllyLog 'Wallpaper applied to desktop, lock screen and sign-in screen. Lock (Win+L) or restart to see it everywhere.' 'OK'
    Write-AllyLog 'The Xbox full screen experience background is set in the Xbox app under Settings > Personalization.' 'Info'
}

function Reset-AllyWallpaper {
    <# .SYNOPSIS Removes the enforced wallpaper so users can pick their own again. #>
    [CmdletBinding(SupportsShouldProcess)]
    param()

    Assert-AllyAdmin
    $csp = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\PersonalizationCSP'
    if ((Test-Path $csp) -and $PSCmdlet.ShouldProcess($csp, 'Remove enforced wallpaper')) {
        Remove-Item -Path $csp -Recurse -Force
        Write-AllyLog 'Enforced desktop/lock-screen wallpaper removed.' 'OK'
    }
    Set-AllyRegistryValue -Path 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\System' -Name 'DisableAcrylicBackgroundOnLogon' -Value 0
}

# ---------------------------------------------------------------------------
# Updates
# ---------------------------------------------------------------------------

$script:AllyMicrosoftUpdateId = '7971f918-a847-4430-9279-4a52d1efe18d'   # "Microsoft Update" (other MS products)

$script:AllySkipUpdates = $false    # true while a run skips updates because they ran in the last 24 hours
$script:AllyUpdateFailed = $false   # true if the last Windows Update check or install failed

function Test-AllyUpdatedRecently {
    <# .SYNOPSIS Returns $true if updates ran in the last 24 hours. #>
    $last = (Get-ItemProperty -Path $script:AllyStateKey -Name 'LastUpdate' -ErrorAction SilentlyContinue).LastUpdate
    if (-not $last) { return $false }
    try { $when = [datetime]::Parse($last, [Globalization.CultureInfo]::InvariantCulture, 'RoundtripKind') } catch { return $false }
    $hours = ([datetime]::UtcNow - $when.ToUniversalTime()).TotalHours
    return ($hours -ge 0 -and $hours -lt 24)
}

function Save-AllyUpdateTime {
    <#
    .SYNOPSIS Remembers that updates just ran. Not saved if Windows Update failed, so the next run tries again.
    .PARAMETER Pending Updates still have steps to finish after a restart.
    #>
    [CmdletBinding(SupportsShouldProcess)]
    param([switch] $Pending)
    if (-not $PSCmdlet.ShouldProcess($script:AllyStateKey, 'Save when updates ran')) { return }
    try {
        if (-not (Test-Path $script:AllyStateKey)) { New-Item -Path $script:AllyStateKey -Force -ErrorAction Stop | Out-Null }
        Set-ItemProperty -Path $script:AllyStateKey -Name 'UpdatesPending' -Value ([int][bool]$Pending) -ErrorAction Stop
        if ($script:AllyUpdateFailed) {
            Remove-ItemProperty -Path $script:AllyStateKey -Name 'LastUpdate' -ErrorAction SilentlyContinue
        } else {
            Set-ItemProperty -Path $script:AllyStateKey -Name 'LastUpdate' -Value ([datetime]::UtcNow.ToString('o')) -ErrorAction Stop
        }
    } catch { Write-AllyLog "Could not save when updates ran - $($_.Exception.Message)" 'Warn' }
}

function Wait-AllyInternet {
    <#
    .SYNOPSIS Waits until the internet is reachable (DNS works), up to a time limit.
    .OUTPUTS $true when online, $false if it gave up.
    #>
    param([int] $TimeoutSeconds = 120)
    $deadline = (Get-Date).AddSeconds($TimeoutSeconds)
    $warned = $false
    while ($true) {
        foreach ($h in 'github.com', 'www.microsoft.com') {
            try {
                [void][Net.Dns]::GetHostAddresses($h)
                if ($warned) { Write-AllyLog 'Internet is back.' 'OK' }
                return $true
            } catch { }
        }
        if ((Get-Date) -ge $deadline) {
            Write-AllyLog "No internet connection after $TimeoutSeconds seconds; downloads in this step will fail. Run AllyOptimizer again once you're online." 'Warn'
            return $false
        }
        if (-not $warned) { Write-AllyLog 'No internet connection - waiting up to 2 minutes for it to come back...' 'Warn'; $warned = $true }
        Start-Sleep -Seconds 5
    }
}

function Get-AllyWinget {
    <# .SYNOPSIS Returns the path to winget.exe, even when running as SYSTEM (scheduled task). #>
    $cmd = Get-Command winget -ErrorAction SilentlyContinue
    if ($cmd) { return $cmd.Source }
    Get-ChildItem -Path "$env:ProgramFiles\WindowsApps\Microsoft.DesktopAppInstaller_*_x64__8wekyb3d8bbwe\winget.exe" -ErrorAction SilentlyContinue |
        Sort-Object LastWriteTime -Descending |
        Select-Object -First 1 -ExpandProperty FullName
}

function Enable-AllyMicrosoftUpdate {
    <#
    .SYNOPSIS Turns on "Receive updates for other Microsoft products" and "Get the latest updates as soon as they're available".
    #>
    [CmdletBinding(SupportsShouldProcess)]
    param()

    Assert-AllyAdmin
    $ux = 'HKLM:\SOFTWARE\Microsoft\WindowsUpdate\UX\Settings'
    Set-AllyRegistryValue -Path $ux -Name 'AllowMUUpdateService'          -Value 1
    Set-AllyRegistryValue -Path $ux -Name 'IsContinuousInnovationOptedIn' -Value 1

    if ($PSCmdlet.ShouldProcess('Microsoft Update service', 'Register')) {
        try {
            $sm = New-Object -ComObject Microsoft.Update.ServiceManager
            $sm.ClientApplicationID = 'AllyOptimizer'
            $sm.AddService2($script:AllyMicrosoftUpdateId, 7, '') | Out-Null
            Write-AllyLog 'Microsoft Update (other Microsoft products) enabled.' 'OK'
        } catch {
            Write-AllyLog "Could not register Microsoft Update - $($_.Exception.Message)" 'Warn'
        }
    }
}

function Update-AllyWindows {
    <#
    .SYNOPSIS Installs ALL available Windows updates: security, cumulative, optional/preview,
              driver (ASUS/AMD) and updates for other Microsoft products.
    .DESCRIPTION Uses the built-in Windows Update API (no extra modules). Repeats the scan up to
                 3 times, because some updates only appear after others are installed.
    .OUTPUTS $true if a restart is required.
    #>
    [CmdletBinding(SupportsShouldProcess)]
    param()

    Assert-AllyAdmin
    $script:AllyUpdateFailed = $false
    Enable-AllyMicrosoftUpdate

    # Regular updates plus the ones Settings lists under "Optional updates" (drivers, preview
    # cumulative updates, feature enablement packages), which a plain search leaves out.
    $criteria = "IsInstalled=0 and IsHidden=0 and DeploymentAction='Installation' or " +
                "IsInstalled=0 and IsHidden=0 and DeploymentAction='OptionalInstallation'"

    $rebootRequired = $false
    for ($pass = 1; $pass -le 3; $pass++) {
        Write-AllyLog "Checking Windows Update (pass $pass, this can take a few minutes)..."
        try {
            $session  = New-Object -ComObject Microsoft.Update.Session
            $session.ClientApplicationID = 'AllyOptimizer'
            $searcher = $session.CreateUpdateSearcher()
            $searcher.ServerSelection = 3                         # use a specific service:
            $searcher.ServiceID = $script:AllyMicrosoftUpdateId   # Microsoft Update = Windows + drivers + other MS products
            $result = $searcher.Search($criteria)
        } catch {
            Write-AllyLog "Microsoft Update search failed ($($_.Exception.Message)); falling back to Windows Update." 'Warn'
            try {
                $searcher = $session.CreateUpdateSearcher()
                $result = $searcher.Search($criteria)
            } catch {
                $script:AllyUpdateFailed = $true
                Write-AllyLog "Windows Update search failed - $($_.Exception.Message)" 'Error'
                return $rebootRequired
            }
        }

        $toInstall = New-Object -ComObject Microsoft.Update.UpdateColl
        foreach ($u in $result.Updates) {
            if ($u.InstallationBehavior.CanRequestUserInput) { Write-AllyLog "Skipping (needs on-screen input): $($u.Title)" 'Skip'; continue }
            if (-not $u.EulaAccepted -and -not $WhatIfPreference) { $u.AcceptEula() }
            $toInstall.Add($u) | Out-Null
            $kind = if ($u.Type -eq 2) { 'driver' } elseif ($u.BrowseOnly -or $u.DeploymentAction -eq 4) { 'optional' } else { 'update' }
            Write-AllyLog "Found ($kind): $($u.Title)"
        }

        if ($toInstall.Count -eq 0) {
            Write-AllyLog 'Windows is up to date.' 'OK'
            break
        }
        if (-not $PSCmdlet.ShouldProcess("$($toInstall.Count) Windows update(s)", 'Download and install')) { break }

        try {
            Write-AllyLog "Downloading $($toInstall.Count) update(s)..."
            $downloader = $session.CreateUpdateDownloader()
            $downloader.Updates = $toInstall
            $downloader.Download() | Out-Null

            Write-AllyLog 'Installing updates...'
            $installer = $session.CreateUpdateInstaller()
            $installer.Updates = $toInstall
            $install = $installer.Install()

            for ($i = 0; $i -lt $toInstall.Count; $i++) {
                $code = $install.GetUpdateResult($i).ResultCode   # 2 = succeeded, 3 = succeeded with errors
                if ($code -in 2, 3) { Write-AllyLog "Installed: $($toInstall.Item($i).Title)" 'OK' }
                else                { Write-AllyLog "Failed: $($toInstall.Item($i).Title)" 'Error' }
            }
            if ($install.RebootRequired) {
                $rebootRequired = $true
                Write-AllyLog 'Windows Update needs a restart to finish; remaining updates install after it.' 'Warn'
                break
            }
        } catch {
            $script:AllyUpdateFailed = $true
            Write-AllyLog "Windows Update install failed - $($_.Exception.Message)" 'Error'
            break
        }
    }
    return $rebootRequired
}

function Update-AllyDefender {
    <# .SYNOPSIS Updates Microsoft Defender security intelligence (virus definitions). #>
    [CmdletBinding(SupportsShouldProcess)]
    param()

    if (-not $PSCmdlet.ShouldProcess('Microsoft Defender', 'Update definitions')) { return }
    try {
        Update-MpSignature -ErrorAction Stop
        Write-AllyLog 'Defender definitions updated.' 'OK'
    } catch {
        Write-AllyLog "Defender definitions not updated - $($_.Exception.Message)" 'Warn'
    }
}

function Update-AllyStoreApps {
    <# .SYNOPSIS Tells the Microsoft Store to update all Store apps (Xbox, Gaming Services, etc.). #>
    [CmdletBinding(SupportsShouldProcess)]
    param([switch] $Unattended)

    Assert-AllyAdmin
    if (-not $PSCmdlet.ShouldProcess('Microsoft Store apps', 'Check for and install updates')) { return }

    Write-AllyLog 'Requesting Microsoft Store app updates...'
    try {
        Get-CimInstance -Namespace 'root\cimv2\mdm\dmmap' -ClassName 'MDM_EnterpriseModernAppManagement_AppManagement01' -ErrorAction Stop |
            Invoke-CimMethod -MethodName UpdateScanMethod -ErrorAction Stop | Out-Null
        Write-AllyLog 'Store update scan started; apps update in the background.' 'OK'
    } catch {
        if ($Unattended) {
            Write-AllyLog 'Store update scan not available; Store apps will update on their own.' 'Warn'
        } else {
            Write-AllyLog 'Store update scan not available here; opening the Store Downloads page instead.' 'Warn'
            Start-Process 'ms-windows-store://downloadsandupdates' -ErrorAction SilentlyContinue
        }
    }
}

function Update-AllyApps {
    <# .SYNOPSIS Upgrades every winget-managed app (Chrome and any others you installed). #>
    [CmdletBinding(SupportsShouldProcess)]
    param()

    Assert-AllyAdmin
    $winget = Get-AllyWinget
    if (-not $winget) {
        Write-AllyLog 'winget not found; skipping app upgrades (Chrome updates itself).' 'Skip'
        return
    }
    if (-not $PSCmdlet.ShouldProcess('All winget apps', 'Upgrade')) { return }

    Write-AllyLog 'Upgrading installed apps with winget...'
    & $winget source update --disable-interactivity | Out-Null
    & $winget upgrade --all --silent --accept-package-agreements --accept-source-agreements --disable-interactivity
    if ($LASTEXITCODE -eq 0) { Write-AllyLog 'App upgrades finished.' 'OK' }
    else { Write-AllyLog "winget upgrade finished with code $LASTEXITCODE (some apps may not have updated)." 'Warn' }
}

function Get-AllyArmouryCrateAppId {
    <# .SYNOPSIS Returns the Start-menu AppID for Armoury Crate SE, or $null. #>
    Get-StartApps -ErrorAction SilentlyContinue |
        Where-Object { $_.Name -like '*Armoury Crate*' } |
        Select-Object -First 1 -ExpandProperty AppID
}

function Find-AllyUiElement {
    <# .SYNOPSIS Waits for a control in a window whose name matches one of the patterns (UI Automation). #>
    param($Root, [string[]] $Pattern, [int] $TimeoutSec = 30)
    $sw = [Diagnostics.Stopwatch]::StartNew()
    do {
        try {
            $all = $Root.FindAll([Windows.Automation.TreeScope]::Descendants, [Windows.Automation.Condition]::TrueCondition)
            foreach ($p in $Pattern) {
                foreach ($el in $all) {
                    $n = $el.Current.Name
                    if ($n -and $n.Trim() -match $p -and $el.Current.IsEnabled -and -not $el.Current.IsOffscreen) { return $el }
                }
            }
        } catch { }
        Start-Sleep -Seconds 2
    } while ($sw.Elapsed.TotalSeconds -lt $TimeoutSec)
    return $null
}

function Invoke-AllyUiElement {
    <# .SYNOPSIS Presses a button, tab or menu item found with Find-AllyUiElement. #>
    param($Element)
    foreach ($pat in [Windows.Automation.InvokePattern]::Pattern,
                     [Windows.Automation.SelectionItemPattern]::Pattern,
                     [Windows.Automation.TogglePattern]::Pattern,
                     [Windows.Automation.ExpandCollapsePattern]::Pattern) {
        $obj = $null
        if ($Element.TryGetCurrentPattern($pat, [ref] $obj)) {
            try {
                switch ($pat.ProgrammaticName) {
                    { $_ -like 'Invoke*' }         { $obj.Invoke() }
                    { $_ -like 'SelectionItem*' }  { $obj.Select() }
                    { $_ -like 'Toggle*' }         { $obj.Toggle() }
                    { $_ -like 'ExpandCollapse*' } { $obj.Expand() }
                }
                return $true
            } catch { }
        }
    }
    # Last resort: click the middle of it.
    try {
        $r = $Element.Current.BoundingRectangle
        if ($r.Width -le 0) { return $false }
        if (-not ('AllyMouse' -as [type])) {
            Add-Type -TypeDefinition @'
using System.Runtime.InteropServices;
public static class AllyMouse {
    [DllImport("user32.dll")] public static extern bool SetCursorPos(int x, int y);
    [DllImport("user32.dll")] public static extern void mouse_event(int f, int x, int y, int d, int e);
}
'@
        }
        [void][AllyMouse]::SetCursorPos([int]($r.X + $r.Width / 2), [int]($r.Y + $r.Height / 2))
        [AllyMouse]::mouse_event(0x2, 0, 0, 0, 0); [AllyMouse]::mouse_event(0x4, 0, 0, 0, 0)
        return $true
    } catch { return $false }
}

function Start-AllyArmouryCrateUpdate {
    <#
    .SYNOPSIS Opens Armoury Crate SE and starts its updates: Update Center > Check for updates > Update all.
    .DESCRIPTION ASUS has no command-line updater, so this presses the buttons in the app with
                 Windows UI Automation. BIOS updates finish with a restart, which Armoury Crate asks for.
                 If a button can't be found, Armoury Crate SE is left open so you can tap it yourself.
    .OUTPUTS 'Updating', 'UpToDate', 'Checked' or 'Manual'.
    #>
    [CmdletBinding(SupportsShouldProcess)]
    param([int] $CheckTimeoutSec = 240)

    $appId = Get-AllyArmouryCrateAppId
    if (-not $appId) { Write-AllyLog 'Armoury Crate SE not found; skipping its updates.' 'Skip'; return 'Manual' }
    if (-not $PSCmdlet.ShouldProcess('Armoury Crate SE', 'Check for and install updates')) { return 'Manual' }

    Write-AllyLog 'Opening Armoury Crate SE to check for ASUS updates (BIOS, firmware, drivers)...'
    Start-Process "shell:AppsFolder\$appId"
    $manual = 'Armoury Crate SE is open: go to Update Center > Check for updates > Update all.'
    try {
        Add-Type -AssemblyName UIAutomationClient, UIAutomationTypes -ErrorAction Stop
        $desktop = [Windows.Automation.AutomationElement]::RootElement
        $win = $null
        $sw = [Diagnostics.Stopwatch]::StartNew()
        while (-not $win -and $sw.Elapsed.TotalSeconds -lt 90) {
            Start-Sleep -Seconds 2
            $win = $desktop.FindAll([Windows.Automation.TreeScope]::Children, [Windows.Automation.Condition]::TrueCondition) |
                Where-Object { $_.Current.Name -like '*Armoury Crate*' } | Select-Object -First 1
        }
        if (-not $win) { Write-AllyLog "Armoury Crate SE didn't open in time. $manual" 'Warn'; return 'Manual' }
        Start-Sleep -Seconds 5   # let it finish loading

        $center = Find-AllyUiElement $win '^Update Center$', 'Update Center', '^Update$' 45
        if (-not $center -or -not (Invoke-AllyUiElement $center)) { Write-AllyLog "Couldn't find Update Center. $manual" 'Warn'; return 'Manual' }
        Start-Sleep -Seconds 4

        $check = Find-AllyUiElement $win '^Check for updates?$', 'Check for update', '^Check now$' 30
        if ($check -and (Invoke-AllyUiElement $check)) { Write-AllyLog 'Armoury Crate SE is checking for updates...' }
        else { Write-AllyLog "Couldn't find Check for updates; looking for updates it already found." 'Info' }

        # Wait for the check: either an Update all button or an up-to-date message.
        $sw = [Diagnostics.Stopwatch]::StartNew()
        while ($sw.Elapsed.TotalSeconds -lt $CheckTimeoutSec) {
            $all = Find-AllyUiElement $win '^Update all$', '^Update All$', 'Update all', '^Install all$' 5
            if ($all) {
                if (Invoke-AllyUiElement $all) {
                    Write-AllyLog 'Armoury Crate SE is installing ASUS updates. Keep the device plugged in; BIOS updates finish with a restart that Armoury Crate asks for.' 'OK'
                    return 'Updating'
                }
            }
            $done = Find-AllyUiElement $win 'up to date', 'latest version', 'No updates', 'no new update' 2
            if ($done) { Write-AllyLog 'Armoury Crate SE: everything is up to date.' 'OK'; return 'UpToDate' }
        }
        Write-AllyLog "Armoury Crate SE checked for updates but showed no Update all button. $manual" 'Info'
        return 'Checked'
    } catch {
        Write-AllyLog "Couldn't drive Armoury Crate SE automatically - $($_.Exception.Message). $manual" 'Warn'
        return 'Manual'
    }
}

function Update-AllyArmouryCrate {
    <#
    .SYNOPSIS Opens Armoury Crate SE so you can install ASUS BIOS, firmware and driver updates.
    .DESCRIPTION ASUS doesn't provide a command-line updater for Armoury Crate SE, so this opens
                 the app and waits while you run its Update Center. BIOS updates restart the device.
    .PARAMETER NoWait       Open Armoury Crate SE and continue without waiting.
    .PARAMETER AtNextSignIn Don't open it now; open it once at the next sign-in (after a restart).
    #>
    [CmdletBinding(SupportsShouldProcess)]
    param(
        [switch] $NoWait,
        [switch] $AtNextSignIn
    )

    $appId = Get-AllyArmouryCrateAppId
    $exe = $null
    if (-not $appId) {
        $exe = Get-ChildItem -Path "$env:ProgramFiles\ASUS", "${env:ProgramFiles(x86)}\ASUS" -Filter 'ArmouryCrate*.exe' -Recurse -ErrorAction SilentlyContinue |
            Select-Object -First 1
        if (-not $exe) {
            Write-AllyLog 'Armoury Crate SE not found. Reinstall it from the ASUS support site for the ROG Xbox Ally.' 'Error'
            return
        }
    }

    if ($AtNextSignIn) {
        if (-not $PSCmdlet.ShouldProcess('Armoury Crate SE', 'Open once at next sign-in')) { return }
        $core = Join-Path $script:AllyLogDir 'AllyOptimizer.ps1'
        if ($appId -and (Test-Path $core)) {
            # Opens Armoury Crate SE and presses Update Center > Check for updates > Update all.
            $cmd = "powershell.exe -NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -Command `". '$core'; Start-AllyArmouryCrateUpdate`""
            $msg = 'After the restart, Armoury Crate SE opens and starts its updates by itself (Update Center > Check for updates > Update all).'
        } else {
            $cmd = if ($appId) { "explorer.exe shell:AppsFolder\$appId" } else { "`"$($exe.FullName)`"" }
            $msg = 'Armoury Crate SE will open after the restart. Go to Update Center > Check for updates > Update all.'
        }
        Set-AllyRegistryValue -Path 'HKCU:\Software\Microsoft\Windows\CurrentVersion\RunOnce' -Name 'AllyOptimizer Armoury Crate' -Value $cmd -Type String
        Write-AllyLog $msg 'OK'
        return
    }

    if (-not $PSCmdlet.ShouldProcess('Armoury Crate SE', 'Open for ASUS updates')) { return }
    if ($appId) {
        [void](Start-AllyArmouryCrateUpdate)
    } else {
        Start-Process $exe.FullName
        Write-AllyLog 'Armoury Crate SE opened. Go to Update Center > Check for updates > Update all.' 'Info'
    }
    if (-not $NoWait) {
        Read-Host 'Press Enter here once Armoury Crate updates are finished (BIOS updates will restart the device)'
    }
}

function Update-Ally {
    <#
    .SYNOPSIS Runs every update: Windows (incl. optional, drivers, other Microsoft products), Defender,
              Store apps, winget apps, then Armoury Crate SE.
    .PARAMETER NoWait     Don't pause for Armoury Crate SE updates.
    .PARAMETER Unattended For the monthly scheduled task: no prompts, skips Armoury Crate
                          (a separate task opens it for the signed-in user).
    .PARAMETER SkipArmouryCrate Don't open Armoury Crate SE (run Update-AllyArmouryCrate yourself).
    #>
    [CmdletBinding(SupportsShouldProcess)]
    param(
        [switch] $NoWait,
        [switch] $Unattended,
        [switch] $SkipArmouryCrate
    )

    Assert-AllyAdmin
    Write-AllyLog "Starting updates$(if ($Unattended) { ' (scheduled)' })..."
    $reboot = Update-AllyWindows
    Update-AllyDefender
    Update-AllyStoreApps -Unattended:$Unattended
    Update-AllyApps
    Save-AllyUpdateTime -Pending:(-not $Unattended -or $script:AllyQuiet)   # the monthly task has no finishing steps
    if (-not $Unattended -and -not $SkipArmouryCrate) {
        Update-AllyArmouryCrate -NoWait:$NoWait     # last: BIOS updates restart the device
    }
    if ($reboot) { Write-AllyLog 'Restart required to finish updates.' 'Warn' }
    Write-AllyLog 'Updates finished.' 'OK'
}

# ---------------------------------------------------------------------------
# Monthly update schedule
# ---------------------------------------------------------------------------

function New-AllyMonthlyTaskXml {
    <# .SYNOPSIS Builds Task Scheduler XML for a task that runs once a month. #>
    param(
        [Parameter(Mandatory)] [string] $Description,
        [Parameter(Mandatory)] [string] $Command,
        [Parameter(Mandatory)] [string] $Arguments,
        [Parameter(Mandatory)] [int] $Day,
        [Parameter(Mandatory)] [string] $Time,          # HH:mm
        [switch] $AsSystem                             # else: runs as the signed-in user
    )
    $esc = { param($s) [Security.SecurityElement]::Escape($s) }
    $start = (Get-Date).Date.AddDays(1).ToString('yyyy-MM-dd') + "T$Time`:00"
    $months = ('January', 'February', 'March', 'April', 'May', 'June', 'July', 'August',
               'September', 'October', 'November', 'December' | ForEach-Object { "<$_ />" }) -join ''
    $principal = if ($AsSystem) {
        '<UserId>S-1-5-18</UserId><RunLevel>HighestAvailable</RunLevel>'
    } else {
        '<GroupId>S-1-5-32-545</GroupId><RunLevel>LeastPrivilege</RunLevel>'
    }
@"
<?xml version="1.0" encoding="UTF-16"?>
<Task version="1.4" xmlns="http://schemas.microsoft.com/windows/2004/02/mit/task">
  <RegistrationInfo>
    <Author>AllyOptimizer</Author>
    <Description>$(& $esc $Description)</Description>
  </RegistrationInfo>
  <Triggers>
    <CalendarTrigger>
      <StartBoundary>$start</StartBoundary>
      <Enabled>true</Enabled>
      <ScheduleByMonth>
        <DaysOfMonth><Day>$Day</Day></DaysOfMonth>
        <Months>$months</Months>
      </ScheduleByMonth>
    </CalendarTrigger>
  </Triggers>
  <Principals>
    <Principal id="Author">$principal</Principal>
  </Principals>
  <Settings>
    <MultipleInstancesPolicy>IgnoreNew</MultipleInstancesPolicy>
    <DisallowStartIfOnBatteries>false</DisallowStartIfOnBatteries>
    <StopIfGoingOnBatteries>false</StopIfGoingOnBatteries>
    <StartWhenAvailable>true</StartWhenAvailable>
    <RunOnlyIfNetworkAvailable>true</RunOnlyIfNetworkAvailable>
    <ExecutionTimeLimit>PT4H</ExecutionTimeLimit>
    <Enabled>true</Enabled>
  </Settings>
  <Actions Context="Author">
    <Exec>
      <Command>$(& $esc $Command)</Command>
      <Arguments>$(& $esc $Arguments)</Arguments>
    </Exec>
  </Actions>
</Task>
"@
}

function Register-AllyUpdateSchedule {
    <#
    .SYNOPSIS Schedules all updates to run automatically once a month.
    .DESCRIPTION Creates two tasks in Task Scheduler under \AllyOptimizer\:
        - "Monthly Updates": runs as SYSTEM in the background and installs Windows (incl.
          optional + drivers + other Microsoft products), Defender, Store and winget app updates.
          If the device is asleep/off at that time, it runs as soon as it's next on.
        - "Armoury Crate Updates": later the same day, opens Armoury Crate SE for the signed-in
          user and starts its updates (Update Center > Check for updates > Update all).
        The scripts are copied to C:\ProgramData\AllyOptimizer so the tasks keep working after
        this folder is deleted or moved.
    .PARAMETER Day  Day of the month (1-28). Default 1.
    .PARAMETER Time Time for the background updates (24h, HH:mm). Default 03:00.
    .PARAMETER KeepExisting Leave tasks that are already set up alone, with the day and time you chose.
    #>
    [CmdletBinding(SupportsShouldProcess)]
    param(
        [ValidateRange(1, 28)] [int] $Day = 1,
        [ValidatePattern('^([01]\d|2[0-3]):[0-5]\d$')] [string] $Time = '03:00',
        [switch] $KeepExisting
    )

    Assert-AllyAdmin
    $taskPath = '\AllyOptimizer\'

    # Copy the function sheet to a permanent location and write the task script.
    $coreDest = Join-Path $script:AllyLogDir 'AllyOptimizer.ps1'
    $runner   = Join-Path $script:AllyLogDir 'MonthlyUpdate.ps1'
    if ($PSCmdlet.ShouldProcess($script:AllyLogDir, 'Copy update scripts')) {
        if (-not (Test-Path $script:AllyLogDir)) { New-Item -ItemType Directory -Path $script:AllyLogDir -Force | Out-Null }
        $source = $MyInvocation.MyCommand.ScriptBlock.File
        if (-not $source) { $source = Join-Path $PSScriptRoot 'AllyOptimizer.ps1' }
        if ((Resolve-Path $source).Path -ne $coreDest) { Copy-Item -Path $source -Destination $coreDest -Force }
        Set-Content -Path $runner -Encoding UTF8 -Value @"
# Run monthly by Task Scheduler (\AllyOptimizer\Monthly Updates). Created by AllyOptimizer.
`$ErrorActionPreference = 'Continue'
. '$coreDest'
Update-Ally -Unattended
"@
        Write-AllyLog "Update scripts copied to $script:AllyLogDir" 'OK'
    }

    # A task counts as already set up if it runs the same command (older versions ran a different one).
    $isSetUp = {
        param($name, $arguments)
        $t = Get-ScheduledTask -TaskPath $taskPath -TaskName $name -ErrorAction SilentlyContinue
        [bool]($t -and @($t.Actions)[0].Arguments -eq $arguments)
    }

    # 1. Background updates as SYSTEM.
    $monthlyArgs = "-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File `"$runner`""
    $xml = New-AllyMonthlyTaskXml -AsSystem -Day $Day -Time $Time `
        -Description 'AllyOptimizer: installs Windows (incl. optional and driver), Defender, Microsoft Store and app updates once a month.' `
        -Command 'powershell.exe' `
        -Arguments $monthlyArgs
    if ($KeepExisting -and (& $isSetUp 'Monthly Updates' $monthlyArgs)) {
        Write-AllyLog "'Monthly Updates' is already scheduled." 'Skip'
    } elseif ($PSCmdlet.ShouldProcess("$taskPath`Monthly Updates", "Schedule on day $Day at $Time")) {
        try {
            Register-ScheduledTask -TaskPath $taskPath -TaskName 'Monthly Updates' -Xml $xml -Force -ErrorAction Stop | Out-Null
            Write-AllyLog "Scheduled 'Monthly Updates' on day $Day of every month at $Time." 'OK'
        } catch {
            Write-AllyLog "Failed to schedule monthly updates - $($_.Exception.Message)" 'Error'
        }
    }

    # 2. Armoury Crate SE for the signed-in user, a few hours later.
    $appId = Get-AllyArmouryCrateAppId
    if (-not $appId) {
        Write-AllyLog 'Armoury Crate SE not found; skipping its monthly reminder task.' $(if ((Get-AllyDevice).IsAlly) { 'Warn' } else { 'Skip' })
        return
    }
    $acArgs = "-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -Command `". '$coreDest'; Start-AllyArmouryCrateUpdate`""
    $acTime = '{0:HH:mm}' -f ([datetime]::ParseExact($Time, 'HH:mm', $null).AddHours(9))
    $xml = New-AllyMonthlyTaskXml -Day $Day -Time $acTime `
        -Description 'AllyOptimizer: opens Armoury Crate SE once a month and starts its updates (Update Center > Check for updates > Update all).' `
        -Command 'powershell.exe' `
        -Arguments $acArgs
    if ($KeepExisting -and (& $isSetUp 'Armoury Crate Updates' $acArgs)) {
        Write-AllyLog "'Armoury Crate Updates' is already scheduled." 'Skip'
    } elseif ($PSCmdlet.ShouldProcess("$taskPath`Armoury Crate Updates", "Schedule on day $Day at $acTime")) {
        try {
            Register-ScheduledTask -TaskPath $taskPath -TaskName 'Armoury Crate Updates' -Xml $xml -Force -ErrorAction Stop | Out-Null
            Write-AllyLog "Scheduled 'Armoury Crate Updates' on day $Day of every month at $acTime." 'OK'
        } catch {
            Write-AllyLog "Failed to schedule Armoury Crate reminder - $($_.Exception.Message)" 'Error'
        }
    }
}

function Unregister-AllyUpdateSchedule {
    <# .SYNOPSIS Removes the monthly update tasks. #>
    [CmdletBinding(SupportsShouldProcess)]
    param()

    Assert-AllyAdmin
    foreach ($name in 'Monthly Updates', 'Armoury Crate Updates') {
        $task = Get-ScheduledTask -TaskPath '\AllyOptimizer\' -TaskName $name -ErrorAction SilentlyContinue
        if (-not $task) { Write-AllyLog "Task not found: $name" 'Skip'; continue }
        if ($PSCmdlet.ShouldProcess("\AllyOptimizer\$name", 'Remove scheduled task')) {
            Unregister-ScheduledTask -TaskPath '\AllyOptimizer\' -TaskName $name -Confirm:$false
            Write-AllyLog "Removed scheduled task: $name" 'OK'
        }
    }
}

function Get-AllyUpdateSchedule {
    <# .SYNOPSIS Shows the monthly update tasks and when they last/next run. #>
    Get-ScheduledTask -TaskPath '\AllyOptimizer\' -ErrorAction SilentlyContinue | ForEach-Object {
        $info = $_ | Get-ScheduledTaskInfo
        [PSCustomObject]@{
            Task       = $_.TaskName
            State      = $_.State
            LastRun    = $info.LastRunTime
            LastResult = $info.LastTaskResult
            NextRun    = $info.NextRunTime
        }
    }
}

# ---------------------------------------------------------------------------
# Disk cleanup
# ---------------------------------------------------------------------------

function Clear-AllyTempFiles {
    <#
    .SYNOPSIS Deletes temp files, Windows Update cache, Delivery Optimization cache, crash dumps,
              and DirectX/AMD shader caches. Does not run DISM.
    .NOTES    Games stutter briefly on first launch while the shader cache rebuilds.
    #>
    [CmdletBinding(SupportsShouldProcess)]
    param()

    Assert-AllyAdmin
    $before = (Get-PSDrive -Name $env:SystemDrive.TrimEnd(':')).Free

    # Folder -> name shown in the list of what was deleted.
    $paths = [ordered]@{}
    foreach ($pair in @(
        @($env:TEMP, 'Your temp files'),
        @("$env:SystemRoot\Temp", 'Windows temp files'),
        @("$env:SystemRoot\Prefetch", 'Prefetch files'),
        @("$env:SystemRoot\SoftwareDistribution\Download", 'Windows Update downloads'),
        @("$env:SystemRoot\Minidump", 'Crash dumps (Windows)'),
        @("$env:ProgramData\Microsoft\Windows\WER\ReportArchive", 'Error reports'),
        @("$env:ProgramData\Microsoft\Windows\WER\ReportQueue", 'Queued error reports'),
        @("$env:LOCALAPPDATA\CrashDumps", 'Crash dumps (apps)'),
        @("$env:LOCALAPPDATA\Microsoft\Windows\INetCache", 'Internet cache'),
        @("$env:LOCALAPPDATA\D3DSCache", 'DirectX shader cache'),
        @("$env:LOCALAPPDATA\AMD\DxCache", 'AMD DirectX shader cache'),
        @("$env:LOCALAPPDATA\AMD\DxcCache", 'AMD DXC shader cache'),
        @("$env:LOCALAPPDATA\AMD\VkCache", 'AMD Vulkan shader cache')
    )) {
        if (-not $paths.Contains($pair[0])) { $paths[$pair[0]] = $pair[1] }
    }

    # Windows Update cache is locked while wuauserv runs.
    $wu = Get-Service wuauserv -ErrorAction SilentlyContinue
    $wuWasRunning = $wu -and $wu.Status -eq 'Running'
    if ($wuWasRunning -and $PSCmdlet.ShouldProcess('wuauserv', 'Stop temporarily')) {
        Stop-Service wuauserv -Force -ErrorAction SilentlyContinue
    }

    # Never delete AllyOptimizer's own files or the folder this window is running from.
    $keep = @($PSScriptRoot, (Get-Location).ProviderPath) | Where-Object { $_ }
    foreach ($p in @($paths.Keys)) {
        if (-not (Test-Path $p)) { continue }
        if ($PSCmdlet.ShouldProcess($p, 'Delete contents')) {
            $sizeBefore = Get-AllyFolderBytes $p
            Get-ChildItem -Path $p -Force -ErrorAction SilentlyContinue |
                Where-Object {
                    $item = $_.FullName.TrimEnd('\') + '\'
                    $_.Name -notlike 'AllyOptimizer*' -and
                    -not ($keep | Where-Object { ($_.TrimEnd('\') + '\').StartsWith($item, [StringComparison]::OrdinalIgnoreCase) })
                } |
                Remove-Item -Recurse -Force -ErrorAction SilentlyContinue
            $gone = $sizeBefore - (Get-AllyFolderBytes $p)
            if ($gone -ge 1MB) { Add-AllyDeleted -What $paths[$p] -Bytes $gone }
            Write-AllyLog "Cleared: $p" 'OK'
        }
    }

    if ($wuWasRunning) { Start-Service wuauserv -ErrorAction SilentlyContinue }

    if ($PSCmdlet.ShouldProcess('Delivery Optimization cache', 'Delete')) {
        $f0 = (Get-PSDrive -Name $env:SystemDrive.TrimEnd(':')).Free
        try {
            Delete-DeliveryOptimizationCache -Force -ErrorAction Stop; Write-AllyLog 'Cleared Delivery Optimization cache.' 'OK'
            $gone = (Get-PSDrive -Name $env:SystemDrive.TrimEnd(':')).Free - $f0
            if ($gone -ge 1MB) { Add-AllyDeleted -What 'Delivery Optimization cache' -Bytes $gone }
        }
        catch { Write-AllyLog 'Delivery Optimization cache not cleared (cmdlet unavailable).' 'Skip' }
    }

    if ($PSCmdlet.ShouldProcess('Recycle Bin', 'Empty')) {
        $f0 = (Get-PSDrive -Name $env:SystemDrive.TrimEnd(':')).Free
        Clear-RecycleBin -Force -ErrorAction SilentlyContinue
        $gone = (Get-PSDrive -Name $env:SystemDrive.TrimEnd(':')).Free - $f0
        if ($gone -ge 1MB) { Add-AllyDeleted -What 'Recycle Bin' -Bytes $gone }
        Write-AllyLog 'Emptied Recycle Bin.' 'OK'
    }

    $after = (Get-PSDrive -Name $env:SystemDrive.TrimEnd(':')).Free
    $freed = [math]::Round(($after - $before) / 1GB, 2)
    Write-AllyLog "Disk cleanup done. Freed about $freed GB." 'OK'
}

# ---------------------------------------------------------------------------
# One-shot runner
# ---------------------------------------------------------------------------

function Invoke-AllyOptimize {
    <#
    .SYNOPSIS Runs the full debloat for the ROG Xbox Ally / Ally X. Everything runs; nothing is optional.
    .PARAMETER Mode   Auto (default): Handheld on a ROG Xbox Ally / Ally X, PC on anything else.
                      Handheld: everything, including auto turn-off on battery and Armoury Crate SE.
                      PC: a regular desktop or laptop. Skips the handheld-only steps and keeps
                          Notepad, Calculator, Paint, Photos, Snipping Tool and other everyday apps.
                      The Xbox full screen experience is set up in both modes.
    .PARAMETER NoFullScreenExperience Don't set up the Xbox full screen experience.
    .PARAMETER Quiet  Don't open Settings or Store pages (used by the one-button window).
    .PARAMETER Force  Same as -Mode Handheld (for handhelds that aren't detected as an Xbox Ally).
    .PARAMETER WaitForArmouryCrate Open Armoury Crate SE now and wait for its updates, instead of
                                   opening it after the restart.
    .EXAMPLE Invoke-AllyOptimize -WhatIf
    .EXAMPLE Invoke-AllyOptimize
    .EXAMPLE Invoke-AllyOptimize -Mode PC
    #>
    [CmdletBinding(SupportsShouldProcess)]
    param(
        [ValidateSet('Auto', 'Handheld', 'PC')] [string] $Mode = 'Auto',
        [switch] $Force,
        [switch] $WaitForArmouryCrate,
        [switch] $NoFullScreenExperience,
        [switch] $Quiet,
        [switch] $ArmouryCrateAfterRestart   # the window: its finishing steps run Armoury Crate updates
    )

    Assert-AllyAdmin
    $script:AllyQuiet = [bool]$Quiet

    $device = Get-AllyDevice
    if ($Force -and $Mode -eq 'Auto') { $Mode = 'Handheld' }
    if ($Mode -eq 'Auto') { $Mode = if ($device.IsAlly) { 'Handheld' } else { 'PC' } }
    $handheld = $Mode -eq 'Handheld'
    Set-AllyRegistryValue -Path $script:AllyStateKey -Name 'Mode' -Value $Mode -Type String
    Write-AllyLog "Device: $($device.Manufacturer) $($device.Model) -> $($device.Variant) ($($device.RamGB) GB RAM). Mode: $Mode"

    $freeBefore = [math]::Round((Get-PSDrive -Name $env:SystemDrive.TrimEnd(':')).Free / 1GB, 1)
    Reset-AllyDeleted
    if (-not (New-AllyRestorePoint)) {
        throw 'No restore point could be made, so nothing was changed. Turn on System Protection in "Create a restore point" (Control Panel) and run AllyOptimizer again.'
    }

    $script:AllySkipUpdates = Test-AllyUpdatedRecently

    Remove-AllyShellExtras          # uninstalls Widgets, Copilot, Recall (+ policies)
    if ($handheld) { Remove-AllyBloatApps } else { Remove-AllyBloatApps -Keep $script:AllyPcKeepApps }
    Remove-AllyOneDrive

    Disable-AllyTelemetry
    Disable-AllySuggestions
    Disable-AllyBackgroundApps
    Disable-AllyServices
    Disable-AllyScheduledTasks
    Disable-AllyStartupBloat

    Set-AllyGamingTweaks
    if ($handheld) { Set-AllyAutoOff }   # on battery: turn off after 15 min idle
    Enable-AllyStorageSense
    Set-AllyAppearance      # the wallpaper is left as it is
    if ($NoFullScreenExperience) {
        Write-AllyLog 'Xbox full screen experience skipped (-NoFullScreenExperience).' 'Skip'
    } else {
        [void](Wait-AllyInternet); Enable-AllyFullScreenExperience
    }

    [void](Wait-AllyInternet); Install-AllyChrome
    if ($NoFullScreenExperience) { [void](Wait-AllyInternet); Install-AllyXboxApp }   # else the step above did it
    [void](Wait-AllyInternet); Install-AllyRuntimes

    Clear-AllyTempFiles

    Register-AllyUpdateSchedule -KeepExisting   # run all updates automatically once a month
    if ($script:AllySkipUpdates) {
        Write-AllyLog 'Updates already ran in the last 24 hours; not checking again.' 'Skip'
    } else {
        [void](Wait-AllyInternet); Update-Ally -SkipArmouryCrate -Unattended:$Quiet
    }
    Show-AllySummary -FreeGBBefore $freeBefore
    if (-not $handheld -or -not (Get-AllyArmouryCrateAppId)) {
        Write-AllyLog 'Armoury Crate SE step skipped (not installed or PC mode).' 'Skip'
    } elseif ($script:AllySkipUpdates -and -not $WaitForArmouryCrate) {
        # Nothing new to start. Finishing steps left from an earlier run still do theirs.
        Write-AllyLog 'Armoury Crate SE updates skipped; updates already ran in the last 24 hours.' 'Skip'
    } elseif ($ArmouryCrateAfterRestart) {
        Write-AllyLog 'Armoury Crate SE updates run after the restart, once Windows updates are done.' 'Info'
    } elseif ($WaitForArmouryCrate) {
        Update-AllyArmouryCrate     # last: ASUS BIOS updates restart the device
    } else {
        Update-AllyArmouryCrate -AtNextSignIn   # no pause: opens after the restart
    }

    $script:AllySkipUpdates = $false
    Write-AllyLog "All done. Restart the device to finish applying changes. Log: $script:AllyLogFile" 'OK'
    Show-AllyDeleted                # last: how much was deleted and what
}

# ---------------------------------------------------------------------------
# Finish setup after a restart
# ---------------------------------------------------------------------------

function Register-AllyResume {
    <#
    .SYNOPSIS Makes AllyOptimizer finish setting up by itself after the next sign-in: retries
              stuck app removals, installs/updates the Xbox app and Gaming Services, and installs
              the Windows updates that only appear after a restart. Removes itself when done.
    .PARAMETER GuiPath Path to AllyOptimizerGui.ps1, which runs the finishing steps in its window.
    #>
    [CmdletBinding(SupportsShouldProcess)]
    param([Parameter(Mandatory)] [string] $GuiPath)

    Assert-AllyAdmin
    if (-not $PSCmdlet.ShouldProcess('\AllyOptimizer\Finish setup', 'Run once at next sign-in')) { return }
    $user = [Security.Principal.WindowsIdentity]::GetCurrent().Name
    try {
        $action    = New-ScheduledTaskAction -Execute 'powershell.exe' `
                        -Argument "-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File `"$GuiPath`" -Resume"
        $trigger   = New-ScheduledTaskTrigger -AtLogOn -User $user
        $principal = New-ScheduledTaskPrincipal -UserId $user -LogonType Interactive -RunLevel Highest
        $settings  = New-ScheduledTaskSettingsSet -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries `
                        -ExecutionTimeLimit (New-TimeSpan -Hours 4)
        Register-ScheduledTask -TaskPath '\AllyOptimizer\' -TaskName 'Finish setup' -Action $action -Trigger $trigger `
            -Principal $principal -Settings $settings -Force -ErrorAction Stop | Out-Null
        # Start counting restarts from zero, even if an earlier run stopped partway.
        Remove-ItemProperty -Path $script:AllyStateKey -Name 'ResumeCount' -ErrorAction SilentlyContinue
        Write-AllyLog 'After the restart, AllyOptimizer finishes the remaining steps by itself.' 'OK'
    } catch {
        Write-AllyLog "Couldn't schedule the finishing steps - $($_.Exception.Message)" 'Warn'
    }
}

function Unregister-AllyResume {
    <# .SYNOPSIS Removes the "Finish setup" task. #>
    [CmdletBinding(SupportsShouldProcess)]
    param()
    if (Get-ScheduledTask -TaskPath '\AllyOptimizer\' -TaskName 'Finish setup' -ErrorAction SilentlyContinue) {
        if ($PSCmdlet.ShouldProcess('\AllyOptimizer\Finish setup', 'Remove')) {
            Unregister-ScheduledTask -TaskPath '\AllyOptimizer\' -TaskName 'Finish setup' -Confirm:$false
        }
    }
}

function Invoke-AllyFinishSetup {
    <#
    .SYNOPSIS The steps that need a restart first. Run automatically at sign-in after Invoke-AllyOptimize.
    .OUTPUTS $true if Windows Update needs another restart.
    #>
    [CmdletBinding(SupportsShouldProcess)]
    param([switch] $Quiet)

    Assert-AllyAdmin
    $script:AllyQuiet = [bool]$Quiet
    $mode = (Get-ItemProperty -Path $script:AllyStateKey -Name 'Mode' -ErrorAction SilentlyContinue).Mode
    if ($mode -notin 'Handheld', 'PC') { $mode = if ((Get-AllyDevice).IsAlly) { 'Handheld' } else { 'PC' } }
    Write-AllyLog "Finishing setup after the restart (mode: $mode)..."

    [void](Wait-AllyInternet -TimeoutSeconds 300)
    # Removals that got stuck before the restart.
    if ($mode -eq 'Handheld') { Remove-AllyBloatApps } else { Remove-AllyBloatApps -Keep $script:AllyPcKeepApps }
    # Updates, unless they're all finished and ran in the last 24 hours. Right after a run that
    # installed updates they're still pending: some only appear after the restart.
    $pending = (Get-ItemProperty -Path $script:AllyStateKey -Name 'UpdatesPending' -ErrorAction SilentlyContinue).UpdatesPending
    $script:AllySkipUpdates = $pending -ne 1 -and (Test-AllyUpdatedRecently)
    Install-AllyXboxApp
    $reboot = $false
    if ($script:AllySkipUpdates) {
        Write-AllyLog 'Updates already ran in the last 24 hours; not checking again.' 'Skip'
    } else {
        $reboot = Update-AllyWindows
        Update-AllyStoreApps -Unattended
        Update-AllyApps | Out-Null  # winget's text would otherwise become part of this function's result
    }
    # Armoury Crate last, and only on the final pass: its BIOS updates restart the device, so it
    # must not run while Windows still needs a restart of its own.
    $pass = [int](Get-ItemProperty -Path $script:AllyStateKey -Name 'ResumeCount' -ErrorAction SilentlyContinue).ResumeCount + 1
    if (-not $script:AllySkipUpdates) { Save-AllyUpdateTime -Pending:($reboot -and $pass -lt 3) }
    if ($mode -eq 'Handheld' -and -not $script:AllySkipUpdates -and (Get-AllyArmouryCrateAppId)) {
        if ($reboot -and $pass -lt 3) {
            Write-AllyLog 'Armoury Crate SE updates run after the next restart, once Windows updates are done.' 'Info'
        } else {
            [void](Start-AllyArmouryCrateUpdate)
        }
    }
    $script:AllySkipUpdates = $false
    Write-AllyLog 'Finishing steps done.' 'OK'
    Show-AllyDeleted                # totals include the first run
    return [bool]$reboot
}

# ---------------------------------------------------------------------------
# Loaded banner
# ---------------------------------------------------------------------------

if ($MyInvocation.InvocationName -eq '.') {
    Write-Host ''
    Write-Host 'AllyOptimizer loaded. Functions:' -ForegroundColor Cyan
    Get-Command -CommandType Function -Name '*-Ally*' |
        Where-Object { $_.Name -notin 'Write-AllyLog', 'Test-AllyProtected', 'Set-AllyRegistryValue', 'Test-AllyRegistryValue', 'Assert-AllyAdmin', 'Test-AllyLauncherInstalled',
                                   'New-AllyMonthlyTaskXml', 'Get-AllyWinget', 'Get-AllyArmouryCrateAppId',
                                   'Remove-AllyAppxPackage', 'Wait-AllyInternet', 'Get-AllyViVeTool',
                                   'Get-AllyFolderBytes', 'Add-AllyDeleted', 'Reset-AllyDeleted', 'Format-AllySize',
                                   'Find-AllyUiElement', 'Invoke-AllyUiElement', 'Test-AllyUpdatedRecently', 'Save-AllyUpdateTime' } |
        Sort-Object Name |
        ForEach-Object { Write-Host "  $($_.Name)" }
    Write-Host ''
    Write-Host 'Start with:  Invoke-AllyOptimize -WhatIf' -ForegroundColor Yellow
    Write-Host ''
}
