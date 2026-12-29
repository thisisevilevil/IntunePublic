<#
.SYNOPSIS
    Intune Win32 app detection script for the VirtualMachinePlatform feature.

.DESCRIPTION
    Detected when the feature is Enabled, or EnablePending (enabled, waiting for restart).
    Counting EnablePending as detected stops Intune from reporting the install as failed
    before the device has restarted, and stops it from running the install again.

    Intune detection rules for scripts:
      Detected     = exit code 0 AND something written to STDOUT
      Not detected = anything else

    Settings in Intune: Run script as 32-bit process = No, Enforce signature check = No.
#>

$FeatureName = 'VirtualMachinePlatform'

try {
    $feature = Get-WindowsOptionalFeature -Online -FeatureName $FeatureName -ErrorAction Stop
}
catch {
    exit 1
}

$state = [string]$feature.State
if ($state -eq 'Enabled' -or $state -eq 'EnablePending') {
    Write-Output "$FeatureName state: $state"
    exit 0
}
exit 1
