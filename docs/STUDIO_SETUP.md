# The permanent Studio place (Windows)

One published place, connected to this repository with Rojo. **GitHub owns the scripts, the place owns the map.**

## Once
1. Install the tools in PowerShell, then open a new PowerShell window:
   ```powershell
   Invoke-RestMethod https://raw.githubusercontent.com/rojo-rbx/rokit/main/scripts/install.ps1 | Invoke-Expression
   ```
2. Clone the repository with GitHub Desktop or git and switch to the working branch. In its folder:
   ```powershell
   rokit install
   rojo plugin install
   rojo build -o AntColony.rbxl
   ```
3. Open `AntColony.rbxl` in Studio. View > Command Bar, paste, Enter:
   ```lua
   require(game.ServerScriptService.Server.Map).save()
   ```
   After a few seconds the yard is in Workspace > World.
4. File > Publish to Roblox as a new private experience. From now on open that place, never the file, and **do not build the file again**: a new one has no map in it.

## Every time
Open the published place, run `rojo serve` in the repository folder, and press Connect in the Rojo plugin. After `git pull` the new code appears in Studio by itself. Publish to put it in the live game.

## Rules
- Edit scripts in files, not in Studio: Rojo overwrites them there.
- Scenery in Workspace > World may be edited by hand. Paths, camps and plots also have positions in the code (`Config/Territories`), so moving their scenery does not move the gameplay.
- Your own additions belong in Workspace beside `World`, not in it: the map command replaces `World` and leaves the rest alone.
- When Output says the saved map is old, reopen the place, connect Rojo and run the map command again. This replaces hand edits inside `World`; Ctrl+Z should bring them back.
- Without a saved map the game still builds the same yard at boot.
