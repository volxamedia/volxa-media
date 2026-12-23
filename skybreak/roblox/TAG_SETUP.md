# SKYBREAK: Parkour Tag, lobby and character levels

## What you do yourself
1. Open `SKYBREAK.rbxl` in Roblox Studio, then **File > Publish to Roblox As** and pick your SKYBREAK game.
2. On the Creator Dashboard, set the maximum players per server to **40**. The file does not carry this setting.
3. In Studio's game settings, under **Security**, turn on **Enable Studio Access to API Services**. Without it nothing saves in
   Studio, the shop stays shut there and the lobby says that progress is not being saved.
4. Shop items still need ids: see `SHOP_SETUP.md`. Music still needs the files in `audio/` uploaded and their ids in `Config`.
5. Test with several players: in Studio's **Test** tab, start a local server with 2 to 6 players.

`backup/SKYBREAK_before_tag.rbxl` is the game from before this update. It does not know the new saves, so going back to it would
show players their progress from before the update.

## Changing the numbers
- `TagConfig`: round times, countdowns, tag distance, lunge and juke, stamina costs, map names.
- `LevelConfig`: XP rewards, XP per level, what a point in each stat gives, the ten skills, reset cost.

## Every script and where it goes
`SKYBREAK.rbxl` has all of these in place. **New** and **changed** are since the shop update.

### ServerScriptService
| Script | Type | What it does | |
|---|---|---|---|
| `SkybreakServer` (`src/Server.server.luau`) | Script | Saving, purchases, coins, XP, checks on everything players send | changed |
| `TagServer` | ModuleScript | Pads, countdowns, voting, starting and ending matches, spectators | **new** |
| `TagMatch` | ModuleScript | The rules of one match: rounds, tags, ties, players leaving | **new** |
| `Leveling` | ModuleScript | XP, levels, points, resets, converting existing players | **new** |
| `Saves` | ModuleScript | ProfileStore, and moving the old saves over | **new** |
| `Boards` | ModuleScript | Leaderboards and the top 3 podium | **new** |
| `Economy` | ModuleScript | What each purchase gives | |
| `Lib > ProfileStore` | ModuleScript | Library by loleris / MAD STUDIO | **new** |

### ReplicatedStorage > Skybreak
| Script (all ModuleScripts) | What it does | |
|---|---|---|
| `Lobby` | The lobby's layout | **new** |
| `Arena` | The ten tag maps | **new** |
| `ArenaView` | Draws the lobby and maps, moving parts, signs, statues | **new** |
| `Mode` | Lobby and tag on the player's side: camera, stamina, lunge, juke, spectating, podium | **new** |
| `TagUi` | Tag display, voting, results, pad panel, upgrade screen | **new** |
| `TagConfig`, `LevelConfig` | All the numbers | **new** |
| `Feel` | Camera shake, springs, auras, hands and feet (IKControl) | **new** |
| `Lib > Trove, Spring, CameraShaker` | Libraries by Stephen Leitnick | **new** |
| `Sim` | Movement: now takes character stats and skills | changed |
| `Ui`, `Input`, `Others`, `Avatar`, `Build` | Menus, controls, other players, avatar, drawing | changed |
| `Art`, `Audio`, `AudioInfo`, `Config`, `Effects`, `EffectsConfig`, `Index`, `Kit`, `Moves`, `Parts`, `Poses`, `Real`, `Runner`, `Scenery`, `Score`, `ShopConfig`, `ShopUi`, `World1` to `World10` | `World1` to `World10` are Levels 1 to 100 | not changed |

### StarterPlayer > StarterPlayerScripts
| Script | Type | What it does | |
|---|---|---|---|
| `SkybreakClient` (`src/Client.client.luau`) | LocalScript | The game loop, camera and animation | changed |
| `PlayerModule` (ModuleScript), `PlayerScriptsLoader`, `RbxCharacterSounds` (LocalScripts) | as named | Near-empty: they switch off Roblox's own movement | |

The server makes the remotes when the game starts. Library licences are in `CREDITS.md`, and in a `Credits` value beside each library.

## How it behaves
- **Fairness:** in tag no stat gives more than 10%, and boosts, shields and skips do nothing. In Levels 1 to 100 there is no stamina,
  and skills that could skip a checkpoint stay off. **Settings > Character stats in Levels 1 to 100** turns stats off there.
- **Repeat matches:** playing the same players again and again gives less XP each time.
- **Old saves** move over on a player's next visit. The old copy stays where it was. Players get XP for levels already beaten.
