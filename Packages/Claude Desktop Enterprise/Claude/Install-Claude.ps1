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
Get-AppxPackage -AllUsers | Where-Object { $_.Name -like "*Claude*" } | Remove-AppxPackage -AllUsers
Remove-Item "$Env:Public\Desktop\Claude.lnk" -Force -ErrorAction SilentlyContinue
}
