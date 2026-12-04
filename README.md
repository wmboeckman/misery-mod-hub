![](media/banner-9c0fdcf10d.png)
![](media/badges-en-c1053c931f.png)

The loader, mod manager and settings menu for MISERY mods. Install it once; every Hub mod you subscribe to loads and updates through the Workshop from then on.

> **Still in active development.** These mods are new, so bugs can slip through. If something breaks, a comment saying what happened (with your UE4SS.log, see the [troubleshooting guide](docs/troubleshooting.md)) helps most. Replies can take a little while, thanks for your patience.

## Why the Hub?
- **One install for all your mods**: Hub mods, Mods Framework mods and plain UE4SS mods load straight from your subscriptions.
- **A Mods page in the game**: switch any mod on or off, change its settings, read the mod log, and see when two mods do the same job.
- **Fewer crashes**: safe mode switches off a mod that keeps crashing the game, and other mods' background loops run on the game thread.
- **Checked after game updates**, works next to MISERY UE4SS, and speaks English and Russian.

## Install (once)
1. Subscribe to this item and let it download.
2. In Steam, right-click MISERY, then Manage, then Browse local files.
3. Go up two folders to **steamapps**, then open **workshop\content\2119830\3847015797**.

### Windows
4. Run **Install.cmd**. It finds the game, adds UE4SS 4.0.0 if you don't have it yet, and adds the Hub.

**No folder browsing:** instead of steps 2 to 4, right-click MISERY in Steam, open Properties, and paste this into Launch Options. The game then installs or repairs the Hub by itself every time it starts:
```lua
"..\..\workshop\content\2119830\3847015797\Launch.cmd" %command%
```

**Uninstall.cmd** in the same folder removes the Hub, and UE4SS too if the installer added it. Clear the launch option first if you set one.

**Report.cmd** there gathers the logs for a bug report into one file on your Desktop and can upload it for a link.

### Linux
4. Run **install.sh** via ```./install/install.sh``` (or ```./install/install.sh --game-path "/path/to/MISERY"```)

**No folder browsing:** instead of steps 2 to 4, right-click MISERY in Steam, open Properties, and paste this into Launch Options. The game then installs or repairs the Hub by itself every time it starts:
```lua
"../../workshop/content/2119830/3847015797/install/install.sh" --launch -- %command%
```

**Uninstall**: remove via ```./install/install.sh --uninstall``` to remove the Hub and UE4SS. Be sure to remove the launch option to avoid reinstallation!

## Features
- **Loader**: loads every subscribed Hub mod in dependency order, including mods that finish downloading after the game starts.
- **Other mod formats**: Mods Framework and plain UE4SS mods get a switch, the mod log and safe mode. The installer keeps MISERY UE4SS and adds the Hub next to it.
- **Mod manager**: Settings, then Mods, in the main menu or the pause menu, lists each mod with its version and status. Switch mods on or off; the change applies after a restart.
- **Status line**: the main and pause menus show the Hub version and anything that needs you, such as a stopped mod or a pending Install.cmd.
- **Settings**: every mod's options on one page, built from the game's own menu widgets. Changes apply within a second.
- **Self-updating**: the Hub loads its own code from this item, so Workshop updates arrive without reinstalling. When Steam downloads an update mid-game, the Mods button says so.
- **Safe mode**: a mod that crashes the game while loading twice in a row is switched off, with a note on the Mods page.
- **Mod log**: recent messages and errors from every Hub mod, readable in game on the Mods page.
- **English and Russian**: follows your Steam language, or pick one on the Mods page.

## Hub mods
- [Storage Overhaul: Sort, Deposit, Base Overview](https://steamcommunity.com/sharedfiles/filedetails/?id=3847015855)
- [UI Scale and Fonts](https://steamcommunity.com/sharedfiles/filedetails/?id=3847015899)
- [Placement Grid](https://steamcommunity.com/sharedfiles/filedetails/?id=3847015938)
- [Survival Info: Base Board, Alerts, Crops, Fuel](https://steamcommunity.com/sharedfiles/filedetails/?id=3847287835)
- [Map and Compass: Large Map, Mini-map, Markers](https://steamcommunity.com/sharedfiles/filedetails/?id=3847362725)
- [Chronicle: Run Journal and Survival Stats](https://steamcommunity.com/sharedfiles/filedetails/?id=3847981590)

## For modders
A Hub mod is a folder with a **misery-mod.lua** manifest and Lua scripts. Each mod gets a **Hub** table: settings on the Mods page (including rebindable keys and buttons), translations, data files, logging, dependencies, a hot reload key for local testing, and the UI kit these mods use to copy the game's own widgets and show game-style dialogs. Start with the [modding guide](docs/modding.md) and the HelloHub example in the source repo; NewMod.cmd next to it copies the example under your own id. Coming from the Mods Framework? The [porting guide](docs/porting.md) walks through the move.

## Trouble?
Last checked in game on 2026-12-03 with game build 26823796 and Hub 1.12.0. The [troubleshooting guide](docs/troubleshooting.md) covers a missing Mods button, antivirus, game updates and resets.

## Source and issues
[github.com/SkillerDankOP/misery-mod-hub](https://github.com/SkillerDankOP/misery-mod-hub)

## Notes
- No mod runs twice: if Mods Framework, MISERY UE4SS or a copy in ue4ss\Mods already runs it, the Hub leaves it alone.
- Settings and mod data live in files named MiseryMods.* in %LOCALAPPDATA%\MISERY\Saved
- The Workshop item ships the official UE4SS 4.0.0 release by the RE-UE4SS team, under its MIT license (UE4SS-LICENSE.txt).

## Repository layout
- `core/`: the Hub itself, loaded from the Workshop item at every launch.
- `bootstrap/`: the small UE4SS mod the installer copies to `ue4ss/Mods/MiseryModHub`.
- `install/`: `Install.cmd`, `Uninstall.cmd` and the PowerShell script they run.
- `examples/HelloHub/`: a complete small Hub mod to copy from.
- `examples/NewMod.cmd`: copies HelloHub into the game's local mods folder under a new id and name.
- `docs/`: the modding and troubleshooting guides.

## Steam Workshop
[MISERY Mod Hub](https://steamcommunity.com/sharedfiles/filedetails/?id=3847015797)

## Nexus Mods
[MISERY Mod Hub](https://www.nexusmods.com/misery/mods/92)
