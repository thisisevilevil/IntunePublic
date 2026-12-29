Param (
    [parameter(Mandatory=$false)]
    [switch]$install,
    [parameter(Mandatory=$false)]
    [switch]$uninstall 
)


if ($install) {
# One time set of sample policies - Make sure to adjust these to suit your environment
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

# Copy desktop shortcut to all users desktops
Copy-Item "$PsScriptRoot\Claude.lnk" "$Env:Public\Desktop\Claude.lnk" -Force
}

if ($uninstall) {
Get-AppxPackage -AllUsers | Where-Object { $_.Name -like "*Claude*" } | Remove-AppxPackage -AllUsers
Remove-Item "C:\ProgramData\Cook\CookClaudeInstalled.dat" -Force -ErrorAction SilentlyContinue
Remove-Item "$Env:Public\Desktop\Claude.lnk" -Force -ErrorAction SilentlyContinue
}
