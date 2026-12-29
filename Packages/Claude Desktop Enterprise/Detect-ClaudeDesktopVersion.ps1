<#
.SYNOPSIS
    Intune Win32 app detection script for Claude Desktop (enterprise MSIX).

.DESCRIPTION
    Replaces the dummy .dat file detection. Reports the app as installed only when the provisioned
    Claude MSIX on the device is at least $MinVersion. Devices with an older version (or none) are
    reported as not installed, so Intune runs the install command again and brings them up to date.

    Intune detection rules for scripts:
      Detected     = exit code 0 AND something written to STDOUT
      Not detected = anything else

    Run as: Detection script in the Win32 app, 64-bit PowerShell = Yes, run as 32-bit = No,
    enforce signature check = No. The app must install in System context.

    Update $MinVersion every time the Win32 app is updated with a new MSIX.
#>

# ---- Settings ----
$MinVersion = [version]'20.3155.2.0'      # Set to the version of the MSIX in your Intune package
$NamePattern = '*Claude*'             # Matches the provisioned package DisplayName
$LogFile = 'C:\Windows\Logs\ClaudeDesktop-Detection.log'
# ------------------

$found = $null
try {
    $found = Get-AppxProvisionedPackage -Online -ErrorAction Stop |
        Where-Object { $_.DisplayName -like $NamePattern } |
        Sort-Object -Property { [version]$_.Version } -Descending |
        Select-Object -First 1
}
catch {
    $found = $null
}

$result = 'NotDetected'
$installedVersion = 'none'
if ($found) {
    $installedVersion = [string]$found.Version
    if ([version]$found.Version -ge $MinVersion) { $result = 'Detected' }
}

try {
    $line = '{0} | {1} | installed={2} | required={3}' -f (Get-Date -Format 'yyyy-MM-dd HH:mm:ss'), $result, $installedVersion, $MinVersion
    Set-Content -Path $LogFile -Value $line -Encoding ASCII -ErrorAction Stop
}
catch {
    # Logging must never break detection
}

if ($result -eq 'Detected') {
    Write-Output "Claude Desktop $installedVersion detected (required $MinVersion)"
    exit 0
}
exit 1
