<#
.SYNOPSIS
    Installs or uninstalls Claude Desktop Enterprise (MSIX) for all users, using Intune.

.DESCRIPTION
    Made to be packaged as a Win32 app in Intune, and run in System context.

    Install (-Install):
      1. Removes versions of Claude that users have installed themselves with the .exe installer
      2. Installs Claude.msix for all users on the device
      3. Copies the Claude shortcut to the public desktop

    Uninstall (-Uninstall):
      1. Removes the provisioned package, so new users don't get Claude
      2. Removes Claude for all existing users, including leftovers only registered for SYSTEM
      3. Verifies that Claude is gone, and then removes the shortcut from the public desktop

    The uninstall doesn't delete user data, such as settings and sign-in. It doesn't remove the
    Microsoft Store version of Claude either. It logs to %TEMP%\Claude-Uninstall-*.log, which is
    C:\Windows\Temp when running as SYSTEM. Exit code 0 = Claude is gone, 1 = something went wrong.

    Claude policies are not set by this script. Manage them from Intune with the ADMX templates,
    as described in the blog post below.

    Files needed in the same folder as this script:
      Claude.msix    Download it from Anthropic's deployment guide below
      Claude.lnk     The desktop shortcut. Remove the Copy-Item line if you don't want it

.PARAMETER install
    Installs Claude Desktop.

.PARAMETER uninstall
    Uninstalls Claude Desktop.

.EXAMPLE
    PowerShell.exe -ExecutionPolicy Bypass -File Install-Claude.ps1 -Install

.EXAMPLE
    PowerShell.exe -ExecutionPolicy Bypass -File Install-Claude.ps1 -Uninstall

.NOTES
    Author: Mads Johansen
    The uninstall is based on the approach in Anthropic's own Uninstall-Claude.ps1.
    Test it on a few devices before you deploy it broadly.

.LINK
    Blog post: https://evil365.com/intune/HowTo-InstallClaudeEnterprise/

.LINK
    Anthropic's Intune guide and scripts: https://downloads.claude.ai/releases/enterprise/intune/Claude-Intune-README.md

.LINK
    Anthropic's Windows deployment guide: https://support.claude.com/en/articles/12622703-deploy-claude-desktop-for-windows

.LINK
    Claude Desktop policies: https://support.claude.com/en/articles/12622667-enterprise-configuration-for-claude-desktop
#>

Param (
    [parameter(Mandatory=$false)]
    [switch]$install,
    [parameter(Mandatory=$false)]
    [switch]$uninstall 
)


if ($install) {
# One-time cleanup of self-installed claude environments
gci C:\Users\*\AppData\Local\AnthropicClaude | Remove-Item -Recurse -Force -ErrorAction SilentlyContinue

# Install the app for all users
Add-AppxProvisionedPackage -Online -PackagePath "$PsScriptRoot\Claude.msix" -SkipLicense -Regions "all"

# Copy desktop shortcut to all users desktops
Copy-Item "$PsScriptRoot\Claude.lnk" "$Env:Public\Desktop\Claude.lnk" -Force
}

if ($uninstall) {
# Relaunch in 64-bit PowerShell if started from a 32-bit host, like the Intune Management Extension
$Sysnative = "$Env:windir\Sysnative\WindowsPowerShell\v1.0\powershell.exe"
if ($Env:PROCESSOR_ARCHITEW6432 -and -not [Environment]::Is64BitProcess -and (Test-Path $Sysnative)) {
    & $Sysnative -NoProfile -ExecutionPolicy Bypass -File $PSCommandPath -Uninstall
    exit $LASTEXITCODE
}

# Matching on the publisher ID makes sure we only touch Anthropic's own MSIX package
$PublisherId = "pzs8sxrjxfjjc"
$FamilyName = "Claude_$PublisherId"
$SystemSid = "S-1-5-18"

function Get-ProvisionedClaude {
    Get-AppxProvisionedPackage -Online -ErrorAction Stop |
        Where-Object { $_.DisplayName -eq "Claude" -and $_.PackageName -like "*__$PublisherId" }
}
function Get-InstalledClaude {
    Get-AppxPackage -Name "Claude" -AllUsers -ErrorAction Stop |
        Where-Object { $_.PackageFamilyName -eq $FamilyName }
}

# The random suffix keeps the log name unpredictable. A logging failure must never stop the uninstall
$LogFile = Join-Path $Env:TEMP ("Claude-Uninstall-{0:yyyyMMdd-HHmmss}-{1}.log" -f (Get-Date), [guid]::NewGuid().ToString("N").Substring(0, 8))
try { Start-Transcript -Path $LogFile -Force | Out-Null } catch {}

$ExitCode = 0
try {
    # Remove the provisioned package, so new users don't get Claude
    foreach ($Package in @(Get-ProvisionedClaude)) {
        Write-Output "Removing provisioned package $($Package.PackageName)"
        Remove-AppxProvisionedPackage -Online -PackageName $Package.PackageName -ErrorAction Stop | Out-Null
    }

    # Remove Claude for all existing users. Errors are logged, and the check at the end decides the result
    foreach ($Package in @(Get-InstalledClaude)) {
        Write-Output "Removing $($Package.PackageFullName) for all users"
        try { Remove-AppxPackage -Package $Package.PackageFullName -AllUsers -ErrorAction Stop }
        catch { Write-Output "Could not remove $($Package.PackageFullName): $($_.Exception.Message)" }
    }

    # -AllUsers can leave a copy behind that is only registered for SYSTEM. Clean it up, if nobody else has Claude
    if ([System.Security.Principal.WindowsIdentity]::GetCurrent().IsSystem) {
        $OtherUsers = @(Get-InstalledClaude | ForEach-Object { $_.PackageUserInformation } |
            Where-Object { "$($_.UserSecurityId.Sid)" -ne $SystemSid })
        if ($OtherUsers.Count -eq 0 -and @(Get-ProvisionedClaude).Count -eq 0) {
            $SystemOnly = @(Get-AppxPackage -Name "Claude" -ErrorAction Stop | Where-Object { $_.PackageFamilyName -eq $FamilyName })
            foreach ($Package in $SystemOnly) {
                Write-Output "Removing $($Package.PackageFullName), which is only registered for SYSTEM"
                try { Remove-AppxPackage -Package $Package.PackageFullName -ErrorAction Stop }
                catch { Write-Output "Could not remove $($Package.PackageFullName): $($_.Exception.Message)" }
            }
        }
    }

    # Verify that Claude is really gone, before we report success to Intune
    $Left = @(Get-InstalledClaude | ForEach-Object { $_.PackageFullName }) + @(Get-ProvisionedClaude | ForEach-Object { $_.PackageName })
    if ($Left.Count -gt 0) { throw "Claude is still on this device: $($Left -join ', ')" }

    Remove-Item "$Env:Public\Desktop\Claude.lnk" -Force -ErrorAction SilentlyContinue
    Write-Output "Claude is uninstalled"
}
catch {
    Write-Output "ERROR: $($_.Exception.Message)"
    $ExitCode = 1
}
finally {
    try { Stop-Transcript | Out-Null } catch {}
}
exit $ExitCode
}
