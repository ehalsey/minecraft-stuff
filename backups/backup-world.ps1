# Minecraft world backup — creates timestamped .zip "restore points" for BOTH installs:
#   main = your 26.1.2 worlds (.minecraft)
#   ai   = your 1.21.1 AI-Player worlds (.minecraft-ai)
# Each restore point contains that profile's saves PLUS Xaero data, which lives outside
# the world folder:
#   saves/         the worlds
#   xaero/         minimap waypoints and the explored world map
#   config/xaero/  Xaero settings
# Older restore points (world folders at the zip root, no saves/ folder) still restore.
# Safe to run while playing: skips session.lock and .lock, and only backs up when something changed.
#
# Idle behavior: the task fires every 15 min, but it only does real work when Minecraft is
# RUNNING (an active session) OR a world, waypoint, or map changed since its last backup.
# The "changed" case captures the final save written when you quit, so your last session is
# never lost. When Minecraft is closed and nothing has changed, this exits immediately.
#
# -Force makes a restore point even when nothing changed (handy for an on-demand "back up now").
param([switch]$Force)
$ErrorActionPreference = 'Stop'

$backupRoot = Join-Path $env:APPDATA '.minecraft\backups'
$keep = 40   # restore points to keep per world before pruning the oldest

# Is Minecraft actually running right now? (its bundled Java runtime, or any java pointed at .minecraft)
$mcRunning = [bool](Get-Process javaw, java -ErrorAction SilentlyContinue |
    Where-Object { $_.Path -match 'minecraft|java-runtime' })

function Copy-BundleDir($from, $to) {
    if (-not (Test-Path $from)) { return $false }
    $hasFile = Get-ChildItem -Path $from -Recurse -File -ErrorAction SilentlyContinue |
        Where-Object { $_.Name -ne 'session.lock' -and $_.Name -ne '.lock' } |
        Select-Object -First 1
    if (-not $hasFile) { return $false }
    New-Item -ItemType Directory -Force -Path $to | Out-Null
    # Robocopy tolerates files the game has open. Exit codes 0-7 are success.
    & robocopy.exe $from $to /E /XF session.lock .lock /R:1 /W:1 /NFL /NDL /NJH /NJS /NP | Out-Null
    if ($LASTEXITCODE -ge 8) { throw "robocopy failed ($LASTEXITCODE) copying $from" }
    return $true
}

function Get-LatestChange($paths) {
    $max = $null
    foreach ($p in $paths) {
        if (-not (Test-Path $p)) { continue }
        $found = Get-ChildItem -Path $p -Recurse -File -ErrorAction SilentlyContinue |
            Where-Object { $_.Name -ne 'session.lock' -and $_.Name -ne '.lock' } |
            Measure-Object -Property LastWriteTime -Maximum
        if ($found.Maximum -and ((-not $max) -or ($found.Maximum -gt $max))) { $max = $found.Maximum }
    }
    return $max
}

$profiles = @(
    @{ Name = 'main (26.1.2)'; Root = Join-Path $env:APPDATA '.minecraft';    Dest = Join-Path $backupRoot 'main' },
    @{ Name = 'ai (1.21.1)';   Root = Join-Path $env:APPDATA '.minecraft-ai'; Dest = Join-Path $backupRoot 'ai' }
)

foreach ($s in $profiles) {
    $saves = Join-Path $s.Root 'saves'
    $xaero = Join-Path $s.Root 'xaero'
    $xaeroConfig = Join-Path $s.Root 'config\xaero'
    if (-not (Test-Path $saves) -or
        -not (Get-ChildItem -Path $saves -Directory -ErrorAction SilentlyContinue)) {
        Write-Host "[$($s.Name)] no worlds yet - skipping."
        continue
    }
    New-Item -ItemType Directory -Force -Path $s.Dest | Out-Null

    # Skip if nothing changed since the most recent backup. Waypoint and map edits count.
    $latestChange = Get-LatestChange @($saves, $xaero, $xaeroConfig)
    $lastBackup = Get-ChildItem -Path $s.Dest -Filter 'world_*.zip' -ErrorAction SilentlyContinue |
        Sort-Object LastWriteTime -Descending | Select-Object -First 1
    if (-not $Force -and $lastBackup -and $latestChange -and $lastBackup.LastWriteTime -ge $latestChange) {
        $state = if ($mcRunning) { 'playing, but no new changes' } else { 'Minecraft closed and idle' }
        Write-Host "[$($s.Name)] $state since $($lastBackup.Name) - skipping."
        continue
    }

    $staging = Join-Path $env:TEMP ('mc_backup_stage_' + ($s.Name -replace '[^a-zA-Z0-9]', ''))
    Remove-Item -Recurse -Force $staging -ErrorAction SilentlyContinue
    New-Item -ItemType Directory -Force -Path $staging | Out-Null
    Copy-BundleDir $saves (Join-Path $staging 'saves') | Out-Null
    $gotXaero = Copy-BundleDir $xaero (Join-Path $staging 'xaero')
    $gotConfig = Copy-BundleDir $xaeroConfig (Join-Path $staging 'config\xaero')

    $stamp = Get-Date -Format 'yyyy-MM-dd_HH-mm-ss'

    # Stable, monotonic restore-point ID (per profile). Baked into the filename so it
    # survives pruning and is easy to refer back to (#47). Never resets or reuses a
    # number: take the max of any IDs still on disk and a persisted counter, then +1.
    $counterFile = Join-Path $s.Dest 'counter.txt'
    $maxFromFiles = (Get-ChildItem -Path $s.Dest -Filter 'world_*.zip' -ErrorAction SilentlyContinue |
        ForEach-Object { if ($_.Name -match '^world_(\d+)_') { [int]$Matches[1] } } |
        Measure-Object -Maximum).Maximum
    $maxFromCounter = 0
    if (Test-Path $counterFile) {
        [int]::TryParse((Get-Content $counterFile -Raw).Trim(), [ref]$maxFromCounter) | Out-Null
    }
    $id    = [Math]::Max([int]$maxFromFiles, $maxFromCounter) + 1
    Set-Content -Path $counterFile -Value $id
    $zip   = Join-Path $s.Dest ('world_{0:00000}_{1}.zip' -f $id, $stamp)
    $extra = @()
    if ($gotXaero) { $extra += 'waypoints and world map' }
    if ($gotConfig) { $extra += 'Xaero settings' }
    $suffix = if ($extra) { ' (includes ' + ($extra -join ', ') + ')' } else { '' }
    Write-Host "[$($s.Name)] creating restore point #${id}$suffix"
    Write-Host "  $zip"
    Compress-Archive -Path (Join-Path $staging '*') -DestinationPath $zip -CompressionLevel Optimal
    Remove-Item -Recurse -Force $staging -ErrorAction SilentlyContinue

    Get-ChildItem -Path $s.Dest -Filter 'world_*.zip' | Sort-Object LastWriteTime -Descending |
        Select-Object -Skip $keep | Remove-Item -Force -ErrorAction SilentlyContinue
    $count = (Get-ChildItem -Path $s.Dest -Filter 'world_*.zip').Count
    Write-Host "[$($s.Name)] done. Restore points kept: $count"
}
