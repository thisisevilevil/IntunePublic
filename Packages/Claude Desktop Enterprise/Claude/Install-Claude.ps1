Param (
    [parameter(Mandatory=$false)]
    [switch]$install,
    [parameter(Mandatory=$false)]
    [switch]$uninstall 
)


if ($install) {
# One time set of policies
New-Item -Path "HKLM:\SOFTWARE\Policies\Claude" -Force
Set-ItemProperty -Path "HKLM:\SOFTWARE\Policies\Claude" -Name "disableAutoUpdates" -Value 0 -Type DWord
Set-ItemProperty -Path "HKLM:\SOFTWARE\Policies\Claude" -Name "isDesktopExtensionEnabled" -Value 1 -Type DWord
Set-ItemProperty -Path "HKLM:\SOFTWARE\Policies\Claude" -Name "isDesktopExtensionDirectoryEnabled" -Value 1 -Type DWord
Set-ItemProperty -Path "HKLM:\SOFTWARE\Policies\Claude" -Name "isLocalDevMcpEnabled" -Value 1 -Type DWord
Set-ItemProperty -Path "HKLM:\SOFTWARE\Policies\Claude" -Name "isClaudeCodeForDesktopEnabled" -Value 1 -Type DWord
Set-ItemProperty -Path "HKLM:\SOFTWARE\Policies\Claude" -Name "secureVmFeaturesEnabled" -Value 1 -Type DWord

# One-time cleanup of self-installed claude environments
gci C:\Users\*\AppData\Local\AnthropicClaude | Remove-Item -Recurse -Force -ErrorAction SilentlyContinue

# Install the app for all users
Add-AppxProvisionedPackage -Online -PackagePath "$PsScriptRoot\Claude.msix" -SkipLicense -Regions "all"

# For Intune detection
if (!(Test-Path "C:\ProgramData\Cook")) {New-Item -Path "C:\ProgramData\Cook" -ItemType Directory -Force}
New-Item -Path "C:\ProgramData\Cook\CookClaudeInstalled.dat" -ItemType File -Force
}

Copy-Item "$PsScriptRoot\Claude.lnk" "$Env:Public\Desktop\Claude.lnk" -Force

if ($uninstall) {
Get-AppxPackage -AllUsers | Where-Object { $_.Name -like "*Claude*" } | Remove-AppxPackage -AllUsers
Remove-Item "C:\ProgramData\Cook\CookClaudeInstalled.dat" -Force -ErrorAction SilentlyContinue
Remove-Item "$Env:Public\Desktop\Claude.lnk" -Force -ErrorAction SilentlyContinue
}
