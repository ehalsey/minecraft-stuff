# Minecraft world restore — puts a chosen restore point back, for either install.
# A current restore point also puts back Xaero waypoints, the explored world map,
# and Xaero settings (they are not stored inside the world folder). Older restore
# points that contain only the worlds still work; those leave Xaero data as it is.
# CLOSE Minecraft before running this.
$ErrorActionPreference = 'Stop'

$backupRoot = Join-Path $env:APPDATA '.minecraft\backups'
$sets = @(
    @{ Name = 'main (26.1.2)'; Root = Join-Path $env:APPDATA '.minecraft';    Dest = Join-Path $backupRoot 'main' },
    @{ Name = 'ai (1.21.1)';   Root = Join-Path $env:APPDATA '.minecraft-ai'; Dest = Join-Path $backupRoot 'ai' }
)

# Replace $to with the contents of $from. Robocopy exit codes 0-7 are success.
function Restore-Tree($from, $to) {
    New-Item -ItemType Directory -Force -Path (Split-Path $to -Parent) | Out-Null
    if (Test-Path $to) {
        Get-ChildItem -Path $to -Force -ErrorAction SilentlyContinue | Remove-Item -Recurse -Force
    } else {
        New-Item -ItemType Directory -Force -Path $to | Out-Null
    }
    & robocopy.exe $from $to /E /R:1 /W:1 /NFL /NDL /NJH /NJS /NP | Out-Null
    if ($LASTEXITCODE -ge 8) { throw "robocopy failed ($LASTEXITCODE) restoring $to" }
}

# Same layout backup-world.ps1 writes: saves/, xaero/, config/xaero/.
function Save-ProfileBundle($root, $destinationZip) {
    $staging = Join-Path $env:TEMP ('mc_restore_safety_' + [guid]::NewGuid().ToString('N'))
    New-Item -ItemType Directory -Force -Path $staging | Out-Null
    try {
        $pairs = @(
            @{ From = Join-Path $root 'saves';        To = Join-Path $staging 'saves' },
            @{ From = Join-Path $root 'xaero';        To = Join-Path $staging 'xaero' },
            @{ From = Join-Path $root 'config\xaero'; To = Join-Path $staging 'config\xaero' }
        )
        $any = $false
        foreach ($p in $pairs) {
            if (-not (Test-Path $p.From)) { continue }
            $hasFile = Get-ChildItem -Path $p.From -Recurse -File -ErrorAction SilentlyContinue |
                Where-Object { $_.Name -ne 'session.lock' -and $_.Name -ne '.lock' } |
                Select-Object -First 1
            if (-not $hasFile) { continue }
            & robocopy.exe $p.From $p.To /E /XF session.lock .lock /R:1 /W:1 /NFL /NDL /NJH /NJS /NP | Out-Null
            if ($LASTEXITCODE -ge 8) { throw "robocopy failed ($LASTEXITCODE) snapshotting $($p.From)" }
            $any = $true
        }
        if (-not $any) { return $false }
        if (Test-Path $destinationZip) { Remove-Item $destinationZip -Force }
        Compress-Archive -Path (Join-Path $staging '*') -DestinationPath $destinationZip -CompressionLevel Optimal
        return $true
    }
    finally {
        Remove-Item -Recurse -Force $staging -ErrorAction SilentlyContinue
    }
}

Write-Host ''
Write-Host 'Which world do you want to restore?' -ForegroundColor Cyan
for ($i = 0; $i -lt $sets.Count; $i++) { '{0}: {1}' -f ($i + 1), $sets[$i].Name }
$w = Read-Host 'Enter number (or Enter to cancel)'
if (-not $w) { Write-Host 'Cancelled.'; exit }
$wi = [int]$w - 1
if ($wi -lt 0 -or $wi -ge $sets.Count) { Write-Host 'Invalid choice.'; Read-Host 'Press Enter'; exit }
$set = $sets[$wi]
$src = Join-Path $set.Root 'saves'

$backups = Get-ChildItem -Path $set.Dest -Filter 'world_*.zip' -ErrorAction SilentlyContinue |
    Sort-Object LastWriteTime -Descending
if (-not $backups) { Write-Host "No restore points found for $($set.Name)."; Read-Host 'Press Enter'; exit }

Write-Host ''
Write-Host "Restore points for $($set.Name) (newest first):" -ForegroundColor Cyan
for ($i = 0; $i -lt $backups.Count; $i++) {
    $b = $backups[$i]
    $id = if ($b.Name -match '^world_(\d+)_') { '#{0}' -f [int]$Matches[1] } else { '—' }
    '{0,3}  {1,-7}  {2}   ({3})' -f ($i + 1), $id, $b.Name, $b.LastWriteTime
}
Write-Host ''
Write-Host 'Type the #ID (preferred, stable) or the row number on the left.' -ForegroundColor DarkGray
$choice = Read-Host 'Enter restore point (or Enter to cancel)'
if (-not $choice) { Write-Host 'Cancelled.'; exit }
$choice = $choice.Trim().TrimStart('#').Trim()

# Prefer a stable-ID match; fall back to the row number for legacy points without an ID.
$pick = $null
$num  = 0
if ([int]::TryParse($choice, [ref]$num)) {
    $pick = $backups | Where-Object { $_.Name -match '^world_(\d+)_' -and [int]$Matches[1] -eq $num } |
        Select-Object -First 1
    if (-not $pick -and $num -ge 1 -and $num -le $backups.Count) { $pick = $backups[$num - 1] }
}
if (-not $pick) { Write-Host 'Invalid choice.'; Read-Host 'Press Enter'; exit }

Write-Host ''
Write-Host "WARNING: this REPLACES the current $($set.Name) worlds with:" -ForegroundColor Yellow
Write-Host "  $($pick.Name)" -ForegroundColor Yellow
Write-Host 'If that restore point includes Xaero data, waypoints, the world map, and Xaero settings are replaced too.' -ForegroundColor Yellow
Write-Host 'Make sure Minecraft is CLOSED first.' -ForegroundColor Yellow
$confirm = Read-Host 'Type YES (capitals) to proceed'
if ($confirm -ne 'YES') { Write-Host 'Cancelled.'; exit }

New-Item -ItemType Directory -Force -Path $src | Out-Null

# Safety net: snapshot the current worlds and Xaero data before overwriting.
$stamp  = Get-Date -Format 'yyyy-MM-dd_HH-mm-ss'
$safety = Join-Path $set.Dest "before-restore_$stamp.zip"
try {
    if (Save-ProfileBundle $set.Root $safety) {
        Write-Host "Saved current worlds and Xaero data to: $safety"
    }
} catch {
    Write-Host "Could not snapshot current worlds (is Minecraft still open?): $_" -ForegroundColor Red
    Read-Host 'Press Enter'; exit
}

$temp = Join-Path $env:TEMP ('mc_restore_' + [guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Force -Path $temp | Out-Null
try {
    Expand-Archive -Path $pick.FullName -DestinationPath $temp -Force
    $savesInZip = Join-Path $temp 'saves'
    if (Test-Path $savesInZip) {
        Restore-Tree $savesInZip $src
        $xaeroInZip = Join-Path $temp 'xaero'
        $configInZip = Join-Path $temp 'config\xaero'
        $restoredXaero = $false
        if (Test-Path $xaeroInZip) {
            Restore-Tree $xaeroInZip (Join-Path $set.Root 'xaero')
            $restoredXaero = $true
        }
        if (Test-Path $configInZip) {
            Restore-Tree $configInZip (Join-Path $set.Root 'config\xaero')
            $restoredXaero = $true
        }
        if (-not $restoredXaero) {
            Write-Host 'This restore point has no Xaero data. Waypoints and the world map were left as they are.'
        }
    }
    else {
        # Legacy restore point: world folders sit at the archive root.
        Restore-Tree $temp $src
        Write-Host 'This is an older restore point (worlds only). Waypoints and the world map were left as they are.'
    }
}
finally {
    Remove-Item -Recurse -Force $temp -ErrorAction SilentlyContinue
}

Write-Host ''
Write-Host "Restore complete for $($set.Name). Launch that profile - your world is back at that point." -ForegroundColor Green
Read-Host 'Press Enter to close'
