# Run this on a NEW / OTHER computer to get your Minecraft worlds there.
# It (1) installs the backup/restore/sync tools + the 15-minute auto-backup task,
# then (2) pulls your restore points from your personal OneDrive and offers to restore.
#
# Requires: this PC signed into the same personal OneDrive (not the work / ACTO OneDrive),
# and OneDrive finished syncing Scratch\minecraft\minecraft-world-backups. Close Minecraft
# before restoring.
$ErrorActionPreference = 'Stop'

function Get-PersonalMinecraftFolder {
    $personal = $env:OneDriveConsumer
    if (-not $personal) {
        $candidate = Join-Path $env:USERPROFILE 'OneDrive'
        if ((Test-Path $candidate) -and ($candidate -ne $env:OneDriveCommercial)) {
            $personal = $candidate
        }
    }
    if (-not $personal) { return $null }
    return (Join-Path $personal 'Scratch\minecraft')
}

$location = Get-PersonalMinecraftFolder
if (-not $location) {
    Write-Host 'Personal OneDrive was not found on this PC.' -ForegroundColor Red
    Write-Host 'Run setup.ps1 -SyncLocation <path> instead.'
    exit 1
}

Write-Host "Installing Minecraft backup tools (sync folder: $location)..." -ForegroundColor Cyan
$setup = Join-Path $env:TEMP 'mc-setup.ps1'
Invoke-WebRequest 'https://raw.githubusercontent.com/ehalsey/minecraft-stuff/main/setup.ps1' `
    -OutFile $setup -UseBasicParsing
& $setup -SyncLocation $location -NoPrompt

Write-Host ''
Write-Host 'Pulling your worlds from personal OneDrive...' -ForegroundColor Cyan
& (Join-Path $env:APPDATA '.minecraft\backups\sync-backups.ps1') -Mode Pull -Location $location
