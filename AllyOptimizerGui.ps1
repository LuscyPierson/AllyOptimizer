<#
.SYNOPSIS
    The one-button AllyOptimizer window.

.DESCRIPTION
    Shows the detected device and one big Optimize button. Clicking it runs every step
    (Invoke-AllyOptimize) with live progress, then restarts after a 60-second countdown.
    After the restart this window opens again by itself (-Resume) and finishes the steps that
    need a restart first: stuck app removals, Xbox app and Gaming Services updates, and the
    Windows updates that only appear after a restart. It repeats this (up to 3 restarts) until
    Windows Update has nothing left, then removes itself.

.PARAMETER Resume Run the finishing steps (used by the "Finish setup" task at sign-in).
#>
param([switch] $Resume)

$ErrorActionPreference = 'Stop'
$here = Split-Path -Parent $MyInvocation.MyCommand.Path
$core = Join-Path $here 'AllyOptimizer.ps1'
$guiPath = $MyInvocation.MyCommand.Path

# --- Administrator ---------------------------------------------------------
$principal = [Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()
if (-not $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    $relaunch = @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-WindowStyle', 'Hidden', '-File', "`"$($MyInvocation.MyCommand.Path)`"")
    if ($Resume) { $relaunch += '-Resume' }
    try { Start-Process -FilePath 'powershell.exe' -Verb RunAs -ArgumentList $relaunch } catch { }
    exit
}

Get-ChildItem -Path $here -File | Unblock-File -ErrorAction SilentlyContinue
. $core
$device = Get-AllyDevice
$autoMode = if ($device.IsAlly) { 'Handheld' } else { 'PC' }
$deviceName = if ($device.IsAlly) { $device.Variant } else { "$($device.Manufacturer) $($device.Model)".Trim() }

Add-Type -AssemblyName PresentationFramework, PresentationCore, WindowsBase

# --- Window ----------------------------------------------------------------
[xml] $xaml = @'
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"
        xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
        Title="AllyOptimizer" Width="720" Height="620" MinWidth="520" MinHeight="480"
        WindowStartupLocation="CenterScreen" Foreground="#F2F2F2"
        FontFamily="Segoe UI" FontSize="14">
  <Window.Background>
    <LinearGradientBrush StartPoint="0,0" EndPoint="1,1">
      <GradientStop Color="#107C10" Offset="0"/>
      <GradientStop Color="#0B5A0B" Offset="0.55"/>
      <GradientStop Color="#063806" Offset="1"/>
    </LinearGradientBrush>
  </Window.Background>
  <Grid Margin="24">
    <Grid.RowDefinitions>
      <RowDefinition Height="Auto"/>
      <RowDefinition Height="Auto"/>
      <RowDefinition Height="Auto"/>
      <RowDefinition Height="Auto"/>
      <RowDefinition Height="*"/>
      <RowDefinition Height="Auto"/>
    </Grid.RowDefinitions>

    <StackPanel Grid.Row="0">
      <TextBlock x:Name="Title" Text="AllyOptimizer" FontSize="28" FontWeight="SemiBold" Foreground="#9BF00B"/>
      <TextBlock x:Name="Device" Foreground="#CFEFCF" Margin="0,4,0,0"/>
    </StackPanel>

    <StackPanel x:Name="Options" Grid.Row="1" Orientation="Horizontal" Margin="0,18,0,0">
      <TextBlock Text="Mode" VerticalAlignment="Center" Margin="0,0,10,0" Foreground="#CFEFCF"/>
      <ComboBox x:Name="Mode" Width="150" VerticalAlignment="Center">
        <ComboBoxItem Content="Handheld"/>
        <ComboBoxItem Content="PC"/>
      </ComboBox>
      <CheckBox x:Name="Fse" Content="Xbox full screen experience" IsChecked="True"
                Foreground="#F2F2F2" VerticalAlignment="Center" Margin="24,0,0,0"/>
    </StackPanel>

    <Button x:Name="Go" Grid.Row="2" Content="Optimize" Height="64" Margin="0,18,0,0" IsDefault="True"
            FontSize="22" FontWeight="SemiBold" Foreground="#0B2A0B" Background="#9BF00B"
            BorderThickness="0" Cursor="Hand"/>

    <StackPanel Grid.Row="3" Margin="0,18,0,8">
      <TextBlock x:Name="Status" Text="One click does everything. A restore point is made first." TextWrapping="Wrap"/>
      <ProgressBar x:Name="Progress" Height="6" Margin="0,10,0,0" Foreground="#9BF00B"
                   Background="#063806" BorderThickness="0" Visibility="Hidden"/>
    </StackPanel>

    <TextBox x:Name="Log" Grid.Row="4" IsReadOnly="True" TextWrapping="NoWrap"
             VerticalScrollBarVisibility="Auto" HorizontalScrollBarVisibility="Auto"
             Background="#052A05" Foreground="#D6F5D6" BorderBrush="#9BF00B"
             FontFamily="Consolas" FontSize="12" Padding="8"/>

    <StackPanel x:Name="RestartRow" Grid.Row="5" Orientation="Horizontal" HorizontalAlignment="Right"
                Margin="0,14,0,0" Visibility="Collapsed">
      <Button x:Name="RestartNow" Content="Restart now" Width="140" Height="36" Margin="0,0,10,0"
              Foreground="#0B2A0B" Background="#9BF00B" BorderThickness="0"/>
      <Button x:Name="CancelRestart" Content="Not now" Width="110" Height="36"
              Foreground="#F2F2F2" Background="#063806" BorderThickness="0"/>
    </StackPanel>
  </Grid>
</Window>
'@

$window = [Windows.Markup.XamlReader]::Load((New-Object System.Xml.XmlNodeReader $xaml))
$ui = @{}
foreach ($name in 'Title', 'Device', 'Options', 'Mode', 'Fse', 'Go', 'Status', 'Progress', 'Log', 'RestartRow', 'RestartNow', 'CancelRestart') {
    $ui[$name] = $window.FindName($name)
}
$ui.Device.Text = "$deviceName  -  $($device.RamGB) GB RAM"
$ui.Mode.SelectedIndex = if ($autoMode -eq 'Handheld') { 0 } else { 1 }

# --- Handheld: full screen, bigger touch targets ------------------------------
$screenW = [Windows.SystemParameters]::PrimaryScreenWidth
if ($autoMode -eq 'Handheld' -or $screenW -lt 1400) {
    $window.WindowState = 'Maximized'
    $window.FontSize = 18
    $ui.Title.FontSize = 36
    $ui.Go.Height = 96
    $ui.Go.FontSize = 30
    $ui.Log.FontSize = 14
    foreach ($b in $ui.RestartNow, $ui.CancelRestart) { $b.Height = 56; $b.Width = 200; $b.FontSize = 18 }
}

# A white outline shows which button the controller has selected.
$white = (New-Object Windows.Media.BrushConverter).ConvertFromString('#FFFFFF')
foreach ($b in $ui.Go, $ui.RestartNow, $ui.CancelRestart) {
    $b.Add_GotKeyboardFocus({ param($s, $e) $s.BorderBrush = $white; $s.BorderThickness = 4 })
    $b.Add_LostKeyboardFocus({ param($s, $e) $s.BorderThickness = 0 })
}

# --- Controller (Xbox-style / XInput, e.g. the Ally's built-in controller) ------
# A = press the selected button, D-pad = move between buttons.
try {
    Add-Type -Namespace AllyOptimizer -Name XInput -MemberDefinition @'
[StructLayout(LayoutKind.Sequential)]
public struct State {
    public uint PacketNumber;
    public ushort Buttons;
    public byte LeftTrigger, RightTrigger;
    public short ThumbLX, ThumbLY, ThumbRX, ThumbRY;
}
[DllImport("xinput1_4.dll", EntryPoint = "XInputGetState")]
public static extern int GetState(int userIndex, out State state);
'@ -ErrorAction Stop
    $script:padReady = $true
} catch { $script:padReady = $false }
$script:padPrev = 0

function Invoke-FocusedButton {
    $el = [Windows.Input.Keyboard]::FocusedElement
    if ($el -is [Windows.Controls.Button] -and $el.IsEnabled -and $el.IsVisible) {
        $peer = New-Object Windows.Automation.Peers.ButtonAutomationPeer($el)
        $peer.GetPattern([Windows.Automation.Peers.PatternInterface]::Invoke).Invoke()
    } elseif ($ui.Go.IsEnabled) {
        $ui.Go.Focus() | Out-Null
    }
}

$padTimer = New-Object Windows.Threading.DispatcherTimer
$padTimer.Interval = [TimeSpan]::FromMilliseconds(80)
$padTimer.Add_Tick({
    if (-not $script:padReady -or -not $window.IsActive) { return }
    $buttons = 0
    for ($i = 0; $i -lt 4; $i++) {
        $st = New-Object AllyOptimizer.XInput+State
        if ([AllyOptimizer.XInput]::GetState($i, [ref] $st) -eq 0) { $buttons = $buttons -bor $st.Buttons }
    }
    $pressed = $buttons -band (-bnot $script:padPrev)
    $script:padPrev = $buttons
    if ($pressed -band 0x1000) { Invoke-FocusedButton }                      # A
    $dir = $null
    if ($pressed -band 0x0001) { $dir = 'Up' }                               # D-pad
    if ($pressed -band 0x0002) { $dir = 'Down' }
    if ($pressed -band 0x0004) { $dir = 'Left' }
    if ($pressed -band 0x0008) { $dir = 'Right' }
    if ($dir) {
        $el = [Windows.Input.Keyboard]::FocusedElement
        if ($el -is [Windows.UIElement]) {
            [void]$el.MoveFocus((New-Object Windows.Input.TraversalRequest([Windows.Input.FocusNavigationDirection]::$dir)))
        } else { [void]$ui.Go.Focus() }
    }
})
$padTimer.Start()
$window.Add_ContentRendered({ [void]$ui.Go.Focus() })

# --- Live log ----------------------------------------------------------------
$logFile = $script:AllyLogFile
$script:logPos = if (Test-Path $logFile) { (Get-Item $logFile).Length } else { 0 }

function Read-NewLog {
    if (-not (Test-Path $logFile)) { return }
    try {
        $fs = [IO.File]::Open($logFile, 'Open', 'Read', 'ReadWrite')
        try {
            if ($fs.Length -lt $script:logPos) { $script:logPos = 0 }
            [void]$fs.Seek($script:logPos, 'Begin')
            $reader = New-Object IO.StreamReader($fs)
            $text = $reader.ReadToEnd()
            $script:logPos = $fs.Position
        } finally { $fs.Dispose() }
    } catch { return }
    if (-not $text) { return }
    $ui.Log.AppendText($text)
    $ui.Log.ScrollToEnd()
    # Show the latest step in the status line (strip the time and level).
    $last = ($text.TrimEnd() -split "`r?`n")[-1]
    if ($last -match '^\[[^\]]+\] \[[^\]]+\] (.+)$') { $ui.Status.Text = $Matches[1] }
}

# --- Background work ----------------------------------------------------------
$work = {
    param($core, $mode, $noFse, $resume, $gui)
    $ErrorActionPreference = 'Continue'
    try {
        . $core
        if ($resume) {
            $reboot = Invoke-AllyFinishSetup -Quiet
            [PSCustomObject]@{ AllyResult = $true; Ok = $true; Reboot = [bool]$reboot; Error = $null }
        } else {
            Invoke-AllyOptimize -Mode $mode -NoFullScreenExperience:$noFse -Quiet -ArmouryCrateAfterRestart
            Register-AllyResume -GuiPath $gui
            [PSCustomObject]@{ AllyResult = $true; Ok = $true; Reboot = $true; Error = $null }
        }
    } catch {
        Write-AllyLog "AllyOptimizer stopped with an error: $($_.Exception.Message)" 'Error'
        [PSCustomObject]@{ AllyResult = $true; Ok = $false; Reboot = $false; Error = $_.Exception.Message }
    }
}

$script:job = $null
$script:countdown = 0
$timer = New-Object Windows.Threading.DispatcherTimer
$timer.Interval = [TimeSpan]::FromMilliseconds(500)

function Start-Work {
    $ui.Go.IsEnabled = $false
    $ui.Go.Content = 'Working...'
    $ui.Options.IsEnabled = $false
    $ui.Progress.Visibility = 'Visible'
    $ui.Progress.IsIndeterminate = $true
    $mode = if ($ui.Mode.SelectedIndex -eq 0) { 'Handheld' } else { 'PC' }
    if (-not $Resume) {
        if (-not (Test-Path $script:AllyStateKey)) { New-Item -Path $script:AllyStateKey -Force | Out-Null }
        Set-ItemProperty -Path $script:AllyStateKey -Name 'Fse' -Value ([int][bool]$ui.Fse.IsChecked)
    }

    $ps = [PowerShell]::Create()
    $noFse = -not $ui.Fse.IsChecked
    [void]$ps.AddScript($work)
    [void]$ps.AddArgument($core)
    [void]$ps.AddArgument($mode)
    [void]$ps.AddArgument($noFse)
    [void]$ps.AddArgument([bool]$Resume)
    [void]$ps.AddArgument($guiPath)
    $script:job = @{ PS = $ps; Handle = $ps.BeginInvoke() }
    $timer.Start()
}

# When the work is finished, the Optimize button becomes Close.
$script:finished = $false
function Set-CloseButton([switch] $Focus) {
    $script:finished = $true
    $ui.Go.Content = 'Close'
    $ui.Go.IsEnabled = $true
    if ($Focus) { [void]$ui.Go.Focus() }
}

function Start-RestartCountdown([string] $message) {
    $script:countdownMessage = $message
    $script:countdown = 60
    $ui.RestartRow.Visibility = 'Visible'
    [void]$ui.RestartNow.Focus()
    $ui.Status.Text = "$message Restarting in $($script:countdown) seconds."
}

function Complete-Work {
    $ui.Progress.IsIndeterminate = $false
    $ui.Progress.Value = 100
    $output = $null
    try { $output = $script:job.PS.EndInvoke($script:job.Handle) } catch { }
    $script:job.PS.Dispose()
    $script:job = $null
    Read-NewLog
    $result = @($output) | Where-Object { $_ -and $_.PSObject.Properties['AllyResult'] } | Select-Object -Last 1

    if (-not $result -or -not $result.Ok) {
        $err = if ($result) { $result.Error } else { 'unknown error' }
        Set-CloseButton -Focus
        $ui.Status.Text = "Stopped: $err  Log: $logFile"
        $ui.Status.Foreground = (New-Object Windows.Media.BrushConverter).ConvertFromString('#FF6B6B')
        if ($Resume) { Unregister-AllyResume }
        return
    }

    if (-not $Resume) {
        Set-CloseButton
        Start-RestartCountdown "Done. Deleted $(Get-AllyDeletedTotal) (list in the log above). After the restart this window finishes the last steps by itself."
        return
    }

    # Resume: restart again while Windows Update still has work, up to 3 times.
    $count = [int](Get-ItemProperty -Path $script:AllyStateKey -Name 'ResumeCount' -ErrorAction SilentlyContinue).ResumeCount + 1
    Set-ItemProperty -Path $script:AllyStateKey -Name 'ResumeCount' -Value $count -ErrorAction SilentlyContinue
    if ($result.Reboot -and $count -lt 3) {
        Set-CloseButton
        Start-RestartCountdown 'More updates need a restart; this window finishes them after it.'
        return
    }
    Unregister-AllyResume
    Remove-ItemProperty -Path $script:AllyStateKey -Name 'ResumeCount' -ErrorAction SilentlyContinue
    Set-CloseButton -Focus
    $note = "All done. Deleted $(Get-AllyDeletedTotal) in all (list in the log above)."
    if ($ui.Fse.IsChecked) {
        $note += ' Last step: Settings > Gaming > Full screen experience, set Home app to Xbox.'
    }
    if ($result.Reboot) { $note += ' Restart once more when convenient to finish the last updates.' }
    $ui.Status.Text = $note
}

$timer.Add_Tick({
    Read-NewLog
    if ($script:job -and $script:job.Handle.IsCompleted) { Complete-Work }
    if ($script:countdown -gt 0) {
        # The timer ticks every 0.5 s; count whole seconds.
        $script:half = -not $script:half
        if (-not $script:half) {
            $script:countdown--
            $ui.Status.Text = "$($script:countdownMessage) Restarting in $($script:countdown) seconds."
            if ($script:countdown -le 0) { Restart-Computer -Force }
        }
    }
})

$ui.Go.Add_Click({ if ($script:finished) { $window.Close() } else { Start-Work } })
$ui.RestartNow.Add_Click({ Restart-Computer -Force })
$ui.CancelRestart.Add_Click({
    $script:countdown = 0
    $ui.RestartRow.Visibility = 'Collapsed'
    $ui.Status.Text = 'Restart cancelled. Restart when you are ready; the last steps run after it.'
    [void]$ui.Go.Focus()
})
$window.Add_Closing({
    param($s, $e)
    if ($script:job) {
        $answer = [Windows.MessageBox]::Show('AllyOptimizer is still working. Close anyway?', 'AllyOptimizer', 'YesNo', 'Warning')
        if ($answer -ne 'Yes') { $e.Cancel = $true }
    }
})

if ($Resume) {
    $ui.Title.Text = 'AllyOptimizer - finishing setup'
    $saved = (Get-ItemProperty -Path $script:AllyStateKey -Name 'Mode' -ErrorAction SilentlyContinue).Mode
    if ($saved -eq 'Handheld') { $ui.Mode.SelectedIndex = 0 } elseif ($saved -eq 'PC') { $ui.Mode.SelectedIndex = 1 }
    $ui.Fse.IsChecked = (Get-ItemProperty -Path $script:AllyStateKey -Name 'Fse' -ErrorAction SilentlyContinue).Fse -ne 0
    $window.Add_ContentRendered({ Start-Work })
}
$timer.Start()
[void]$window.ShowDialog()
