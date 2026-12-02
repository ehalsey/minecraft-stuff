# Get the latest save onto another PC

Use this when the 15-minute backup task is already registered on the computer you
played on, and you want that world on another computer. The task runs
`%APPDATA%\.minecraft\backups\backup-world.ps1`. Replace that file. Do not create
the task again.

Both computers must be signed into the same **personal** OneDrive. The shared
folder is:

`%OneDriveConsumer%\Scratch\minecraft`

That is not the work folder `OneDrive - A CTO, LLC`.

## On the computer you played on

1. Install the current scripts without touching the scheduled task. In PowerShell:

   ```powershell
   iwr https://raw.githubusercontent.com/ehalsey/minecraft-stuff/main/setup.ps1 -OutFile "$env:TEMP\mc-setup.ps1"; & "$env:TEMP\mc-setup.ps1" -NoTask
   ```

   Accept the shared folder only when it is `%OneDriveConsumer%\Scratch\minecraft`.
   If the prompt shows `OneDrive - A CTO, LLC`, type the personal path instead.

2. Force one backup. The task skips a run when the world has not changed since the
   last zip, and restore points made before the Xaero update contain worlds only:

   ```powershell
   powershell -NoProfile -ExecutionPolicy Bypass -File "$env:APPDATA\.minecraft\backups\backup-world.ps1" -Force
   ```

   Minecraft can stay open. The line for the profile you play should say the restore
   point includes waypoints and the world map. Note the `#ID`. After this, the
   existing 15-minute task uses the new script.

3. Double-click **`Sync-Minecraft-Backups.bat`** in
   `%APPDATA%\.minecraft\backups\`. Choose **1 (Push)** and accept the same personal
   OneDrive path. The newest 3 restore points are enough. The forced backup is the
   newest, so it is included.

4. Wait until OneDrive has finished uploading
   `Scratch\minecraft\minecraft-world-backups\`.

## On the computer that should get the save

1. Close Minecraft. If this PC does not have the scripts yet, run the same
   `setup.ps1 -NoTask` command as above (drop `-NoTask` only when this PC has no
   backup task at all).
2. Wait until the new zip is visible in File Explorer under
   `%OneDriveConsumer%\Scratch\minecraft\minecraft-world-backups\main\`
   (and `ai\` when you want the 1.21.1 profile too).
3. Double-click **`Sync-Minecraft-Backups.bat`**, choose **2 (Pull)**, and accept
   `%OneDriveConsumer%\Scratch\minecraft`.
4. Restore when offered. Pick **main (26.1.2)** for the current world, or
   **ai (1.21.1)** for the other profile. Type the `#ID` from the forced backup.
5. Launch that profile. The world, waypoints, and explored map come back together.

Pull copies the zips onto the computer. The world on disk changes only when you
restore. Restore the `#ID` from the forced backup. Older points that came along in
the same Push do not contain Xaero.
