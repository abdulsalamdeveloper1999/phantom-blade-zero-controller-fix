<#
.SYNOPSIS
  Fixes PS4/PS5 controller problems in Phantom Blade Zero when playing through DS4Windows.

.DESCRIPTION
  1. Patches DS4Windows profiles so the touchpad is passed to the game as a touchpad
     (not as a mouse) and a touchpad press is sent as "Touchpad Click".
  2. Uses HidHide (if installed) to hide the real controller from games, so the game
     only sees the virtual controller DS4Windows creates.
  3. Restarts DS4Windows, because it does not re-read an edited profile while running.

  Every profile that is changed is first copied to <name>.xml.bak-before-touchpad-fix.

.EXAMPLE
  .\Apply-Fix.ps1
.EXAMPLE
  .\Apply-Fix.ps1 -ProfileName Default -WhatIf
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    # Full path to DS4Windows.exe. Found automatically if DS4Windows is running.
    [string]$DS4WindowsExe,
    # Folder holding the profile .xml files. Found automatically.
    [string]$ProfilesDir,
    # Patch only this profile (name without .xml). Default: every profile.
    [string]$ProfileName,
    [string]$HidHideCli = "$env:ProgramFiles\Nefarius Software Solutions\HidHide\x64\HidHideCLI.exe",
    # Only patch the profiles, leave HidHide alone.
    [switch]$SkipHidHide,
    # Do not stop/start DS4Windows (you must restart it yourself).
    [switch]$NoRestart
)
$ErrorActionPreference = 'Stop'
$touchButtons = 'TouchLeft', 'TouchUpper', 'TouchMulti', 'TouchRight'

# --- locate DS4Windows -------------------------------------------------------
$running = Get-Process DS4Windows -ErrorAction SilentlyContinue | Select-Object -First 1
if (-not $DS4WindowsExe -and $running) { $DS4WindowsExe = $running.Path }
if ($DS4WindowsExe -and -not (Test-Path $DS4WindowsExe)) { throw "DS4Windows.exe not found at $DS4WindowsExe" }

if (-not $ProfilesDir) {
    # Portable installs keep Profiles next to the exe, normal installs use %APPDATA%.
    $candidates = @()
    if ($DS4WindowsExe) { $candidates += Join-Path (Split-Path $DS4WindowsExe) 'Profiles' }
    $candidates += Join-Path $env:APPDATA 'DS4Windows\Profiles'
    $ProfilesDir = $candidates | Where-Object { Test-Path $_ } | Select-Object -First 1
}
if (-not $ProfilesDir -or -not (Test-Path $ProfilesDir)) {
    throw 'Could not find the DS4Windows Profiles folder. Start DS4Windows once, or pass -ProfilesDir.'
}
$needExe = -not ($NoRestart -and $SkipHidHide)
if ($needExe -and -not $DS4WindowsExe) {
    throw 'Could not find DS4Windows.exe. Start DS4Windows and run this again, or pass -DS4WindowsExe "C:\path\DS4Windows.exe".'
}

# --- stop DS4Windows (so the virtual controller is gone and the profile is not overwritten) ---
if (-not $NoRestart -and $running -and $PSCmdlet.ShouldProcess('DS4Windows', 'Shut down')) {
    & $DS4WindowsExe -command Shutdown
    $deadline = (Get-Date).AddSeconds(15)
    while ((Get-Process DS4Windows -ErrorAction SilentlyContinue) -and (Get-Date) -lt $deadline) { Start-Sleep -Milliseconds 300 }
    if (Get-Process DS4Windows -ErrorAction SilentlyContinue) { throw 'DS4Windows did not close. Close it from the tray icon and run this again.' }
}

# --- patch profiles ----------------------------------------------------------
$filter = if ($ProfileName) { "$ProfileName.xml" } else { '*.xml' }
$profiles = @(Get-ChildItem -Path $ProfilesDir -Filter $filter -File)
if (-not $profiles) { throw "No profile matching '$filter' in $ProfilesDir" }

foreach ($file in $profiles) {
    $xml = New-Object System.Xml.XmlDocument
    $xml.Load($file.FullName)
    $root = $xml.DocumentElement
    if ($root.Name -ne 'DS4Windows') { Write-Warning "$($file.Name): not a DS4Windows profile, skipped"; continue }
    $changes = @()

    $mode = $root.SelectSingleNode('TouchpadOutputMode')
    if (-not $mode) { $mode = $root.AppendChild($xml.CreateElement('TouchpadOutputMode')) }
    if ($mode.InnerText -ne 'Passthru') {
        $changes += "TouchpadOutputMode $($mode.InnerText) -> Passthru"
        $mode.InnerText = 'Passthru'
    }

    $control = $root.SelectSingleNode('Control')
    if (-not $control) { $control = $root.AppendChild($xml.CreateElement('Control')) }
    foreach ($name in $touchButtons) {
        # Leave alone anything the user already bound (as a button, key or macro).
        if ($control.SelectSingleNode("*/$name")) { continue }
        $button = $control.SelectSingleNode('Button')
        if (-not $button) { $button = $control.AppendChild($xml.CreateElement('Button')) }
        $node = $button.AppendChild($xml.CreateElement($name))
        $node.InnerText = 'Touchpad Click'
        $changes += "$name -> Touchpad Click"
    }

    if (-not $changes) { Write-Host "$($file.Name): already fixed"; continue }
    if ($PSCmdlet.ShouldProcess($file.FullName, ($changes -join '; '))) {
        $backup = "$($file.FullName).bak-before-touchpad-fix"
        if (-not (Test-Path $backup)) { Copy-Item $file.FullName $backup }
        $xml.Save($file.FullName)
        Write-Host "$($file.Name): $($changes -join '; ')"
    }
}

# --- hide the real controllers with HidHide ----------------------------------
function Test-VirtualPad($device) {
    # Virtual controllers made by DS4Windows hang off the ViGEm bus driver.
    try {
        $parent = (Get-PnpDeviceProperty -InstanceId $device.baseContainerDeviceInstancePath -KeyName DEVPKEY_Device_Parent -WhatIf:$false).Data
        return (Get-PnpDevice -InstanceId $parent -WhatIf:$false).Service -eq 'ViGEmBus'
    } catch { return $false }
}

if (-not $SkipHidHide) {
    if (-not (Test-Path $HidHideCli)) {
        Write-Warning 'HidHide is not installed, so the real controller is not hidden. If menus still jump between two inputs, install HidHide (https://github.com/nefarius/HidHide/releases) and run this again.'
    } else {
        $groups = (& $HidHideCli --dev-gaming | Out-String) | ConvertFrom-Json
        $pads = @($groups | ForEach-Object { $_.devices } | Where-Object {
                $_.present -and $_.deviceInstancePath -match 'VID(_|&0002)054C' -and -not (Test-VirtualPad $_)
            })
        if (-not $pads) {
            Write-Warning 'No connected Sony controller found. Connect the controller (USB or Bluetooth) and run this again to hide it.'
        } else {
            foreach ($pad in $pads) {
                if ($PSCmdlet.ShouldProcess("$($pad.product) [$($pad.deviceInstancePath)]", 'Hide from games')) {
                    & $HidHideCli --dev-hide $pad.deviceInstancePath
                    Write-Host "Hidden: $($pad.product)"
                }
            }
            if ($PSCmdlet.ShouldProcess($DS4WindowsExe, 'Allow to see hidden controllers and turn hiding on')) {
                & $HidHideCli --app-reg $DS4WindowsExe --cloak-on
            }
        }
    }
}

# --- start DS4Windows again --------------------------------------------------
if (-not $NoRestart -and $PSCmdlet.ShouldProcess('DS4Windows', 'Start')) {
    Start-Process -FilePath $DS4WindowsExe -ArgumentList '-m'
    Write-Host 'Done. DS4Windows restarted (minimised). Start the game and press the touchpad.'
} elseif ($NoRestart) {
    Write-Host 'Done. Fully close DS4Windows (tray icon > Exit) and start it again to load the change.'
}
