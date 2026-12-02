# Minecraft World Backups — Setup & Usage Guide

Automatic world backups, easy restores, and syncing your worlds between computers so you
can pick up where you left off on another PC.

## What you get

- **Automatic backups** every 15 minutes while you play — timestamped `.zip` "restore
  points," each with a stable ID like `#47`. Each point includes the worlds and the Xaero
  data that lives outside them: waypoints, the explored world map, and Xaero settings.
- **Restore** any point interactively (a safety snapshot of your current worlds and Xaero
  data is taken first). Older points that contain only the worlds still restore; those leave
  the map pins as they are.
- **Sync** your worlds between computers through a shared folder. The default is your
  personal OneDrive, `Scratch\minecraft` — not the work OneDrive.

Covers both installs: **main** (`.minecraft`, 26.1.2) and **ai** (`.minecraft-ai`, 1.21.1).

## 1. Set up a computer (once per PC)

**Option A — brand-new PC, nothing installed yet.** Open PowerShell and paste one line:

```powershell
iwr https://raw.githubusercontent.com/ehalsey/minecraft-stuff/main/setup.ps1 -OutFile "$env:TEMP\mc-setup.ps1"; & "$env:TEMP\mc-setup.ps1"
```

**Option B — you already have the repo cloned.** Double-click **`Setup-Minecraft-Utilities.bat`**
(or run `.\setup.ps1`).

The setup will:

1. Install all scripts to `%APPDATA%\.minecraft\backups\`.
2. Ask to register the **15-minute auto-backup task** — say **Y**.
3. Ask for a **shared folder** to remember for syncing. Press Enter to accept the default:
   your personal OneDrive at `%OneDriveConsumer%\Scratch\minecraft`. That is not the work
   OneDrive (`OneDrive - A CTO, LLC`, which is what `%OneDrive%` points at on a PC signed
   into both). A USB drive `E:\` or a network share `\\NAS\minecraft` still works if you
   type one.

Do this on **each** computer you play on, pointing them all at the **same** shared folder.

> Flags for advanced use: `setup.ps1 -NoTask` (skip the scheduled task),
> `-SyncLocation <path>` (preset the shared folder), `-NoPrompt` (non-interactive).

## 2. Everyday use

- **Backups just happen** every 15 minutes while Minecraft is running. Nothing is created
  when the game is closed and idle, and the final save written when you quit is still
  captured. To force a backup now: double-click **`Backup-Minecraft-World.bat`**.
- **Restore a world:** close Minecraft, double-click **`Restore-Minecraft-World.bat`**, pick
  the world (main/ai), then type the restore point's **ID** (e.g. `47`). It snapshots your
  current world first, then rolls back.

## 3. Move to another computer

The 15-minute task is already registered on the PC you played on? Follow
[Get the latest save onto another PC](docs/Get-Latest-Save.md). That playbook
updates the scripts without recreating the task, forces one backup that includes
Xaero, and restores that point on the other PC.

On the PC you **played on**:

1. Double-click **`Sync-Minecraft-Backups.bat`** → choose **1 (Push)**. Copies your restore
   points to the shared folder.

On the **other** PC:

2. Double-click **`Sync-Minecraft-Backups.bat`** → choose **2 (Pull)** → it offers to
   **restore** right away (close Minecraft first).
3. Launch that profile — your world is exactly where you left it.

By default sync moves only the **newest 3 restore points per world** — all you need to
continue elsewhere, and light on cloud/disk. Add `-Count N` to move more or `-All` for the
full history. Sync is **additive** (never deletes anything on either side, so the shared
folder still builds up a sparse offsite history over time) and keeps the `#IDs` consistent
across machines.

### One-click "other computer" (OneDrive users)

If you sync through personal OneDrive, there's a shortcut for setting up a brand-new PC in one step.
After your first Push, copy `pull-setup.ps1` and `Setup-And-Pull.bat` into
`%OneDriveConsumer%\Scratch\minecraft\minecraft-world-backups\`. Then on the other PC (signed
into the same personal OneDrive, not the work one), just **double-click `Setup-And-Pull.bat`** —
it installs the tools, registers the auto-backup task, and pulls your worlds in one go.
Equivalent one-liner in PowerShell:

```powershell
iwr https://raw.githubusercontent.com/ehalsey/minecraft-stuff/main/setup.ps1 -OutFile "$env:TEMP\mc-setup.ps1"; & "$env:TEMP\mc-setup.ps1" -SyncLocation (Join-Path $env:OneDriveConsumer 'Scratch\minecraft') -NoPrompt; & "$env:APPDATA\.minecraft\backups\sync-backups.ps1" -Mode Pull -Location (Join-Path $env:OneDriveConsumer 'Scratch\minecraft')
```

## Good to know

- **Keep the repo public** — the one-line fresh-PC installer downloads over anonymous
  `raw.githubusercontent.com`. If you make the repo private it stops working; a clone +
  `setup.ps1` still works either way.
- **Cloud folder = easiest sync:** the default shared folder is personal OneDrive
  (`%OneDriveConsumer%\Scratch\minecraft`). Push/Pull is effectively automatic once that
  folder has finished syncing. Do not point it at the work OneDrive.
- **Same world on two PCs at once?** Back up on each independently and their IDs can collide
  (the timestamp still tells them apart) — fine for "play here, then there," just don't treat
  it as live two-way sync.

## Files (installed to `%APPDATA%\.minecraft\backups\`)

| File | What it does |
|---|---|
| `backup-world.ps1` | Creates restore points; driven by the 15-minute Scheduled Task |
| `restore-world.ps1` | Interactive restore by stable `#ID` |
| `sync-backups.ps1` | Push/Pull restore points to/from the shared folder |
| `*.bat` | Double-click launchers for the above |
| `setup.ps1` | Installer (repo root) — run once per computer |
