# SKYBREAK: Parkour Tag, lobby and character levels

## What you do yourself
1. Open `SKYBREAK.rbxl` in Roblox Studio, then **File > Publish to Roblox As** and pick your SKYBREAK game.
2. On the Creator Dashboard, set the maximum players per server to **40**. The file does not carry this setting.
3. In Studio's game settings, under **Security**, turn on **Enable Studio Access to API Services**. Without it nothing saves in
   Studio, and the shop says TEST MODE.
4. Shop items still need ids: see `SHOP_SETUP.md` and `PRODUCTS.md`. Music still needs the files in `audio/` uploaded and their ids in `Config`.
5. Test with several players: in Studio's **Test** tab, start a local server with 2 to 6 players.

## The season's two switches
At the top of `SeasonConfig`:
- `SeasonActive = true` keeps Season 1 running. Set it to `false` to end it.
- `SeasonEndDate = nil` means no end date. To set one, write it in UTC, for example `"2027-03-31"` or `"2027-03-31 18:00"`, and publish.
  The game then shows the real date and a countdown, and announces it in the lobby from that moment. Set it at least 14 days ahead.

When the season ends, the pass is no longer sold, everyone gets the rewards they earned and did not claim, and they keep everything.

`backup/SKYBREAK_before_season.rbxl` is the game from before the season update. `backup/SKYBREAK_before_tag.rbxl` is the game from before this update. It does not know the new saves, so going back to it would
show players their progress from before the update.

## Changing the numbers
- `TagConfig`: round times, countdowns, tag distance, lunge and juke, stamina costs, map names.
- `LevelConfig`: XP rewards, XP per level, what a point in each stat gives, the ten skills, bot pay, coins from tag.
- `TagShopConfig`: everything in the TAG tab. `SeasonConfig`: season, tiers, stars, quests.

## Every script and where it goes
`SKYBREAK.rbxl` has all of these in place. **New** and **changed** are since the Parkour Tag update.

### ServerScriptService
| Script | Type | What it does | |
|---|---|---|---|
| `SkybreakServer` (`src/Server.server.luau`) | Script | Saving, purchases, coins, XP, checks on everything players send | changed |
| `TagServer` | ModuleScript | Pads, countdowns, voting, starting and ending matches, spectators | changed |
| `TagMatch` | ModuleScript | The rules of one match: rounds, tags, ties, players leaving | changed |
| `Leveling` | ModuleScript | XP, levels, points, resets, converting existing players | changed |
| `Saves` | ModuleScript | ProfileStore, and moving the old saves over | changed |
| `Boards` | ModuleScript | Leaderboards and the top 3 podium | |
| `Economy` | ModuleScript | What each purchase gives | changed |
| `Season` | ModuleScript | Stars, quests, claiming, the end of a season | **new** |
| `Bot` | ModuleScript | The practice opponent: seeing, deciding, moving | **new** |
| `BotMoves`, `BotNavA`, `BotNavB` | ModuleScripts | The bot's moves, and the movement links of all ten maps (made by `tools/build_botnav.py`) | **new** |
| `Lib > ProfileStore` | ModuleScript | Library by loleris / MAD STUDIO | |

### ReplicatedStorage > Skybreak
| Script (all ModuleScripts) | What it does | |
|---|---|---|
| `Lobby` | The lobby's layout | changed |
| `Arena` | The ten tag maps | |
| `ArenaView` | Draws the lobby and maps, moving parts, signs, statues | changed |
| `Mode` | Lobby and tag on the player's side: camera, stamina, lunge, juke, spectating, podium | changed |
| `TagUi` | Tag display, voting, results, pad panel, upgrade screen | changed |
| `TagConfig`, `LevelConfig` | All the numbers | changed |
| `SeasonConfig` | The season: switches, pass, 50 tiers, quests | **new** |
| `TagShopConfig` | Everything in the TAG tab and the season's cosmetics | **new** |
| `Extras` | The TAG tab, season, pass, bot and reset screens | **new** |
| `Flair` | How tag effects, auras, outfits, pets, dances and entrances look | **new** |
| `Feel` | Camera shake, springs, auras, hands and feet (IKControl) | |
| `Lib > Trove, Spring, CameraShaker` | Libraries by Stephen Leitnick | |
| `Sim` | Movement: now takes character stats and skills | |
| `Ui`, `Input`, `Others`, `ShopUi`, `ShopConfig`, `Runner`, `Effects`, `EffectsConfig` | Menus, controls, other players, shop, runner, trails | changed |
| `Avatar`, `Build` | Avatar and drawing | |
| `Art`, `Audio`, `AudioInfo`, `Config`, `Index`, `Kit`, `Moves`, `Parts`, `Poses`, `Real`, `Scenery`, `Score`, `World1` to `World10` | `World1` to `World10` are Levels 1 to 100 | |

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
- **Bots:** offered after 15 seconds alone on a 1v1 pad, or any time in the Training Zone. A bot moves with the same rules and speed as a
  player, sees with a delay and makes mistakes. Bot matches pay 25% XP and coins, and no wins, daily bonus, quests or stars.
- **Coins from tag:** a match pays some coins too, less against the same players again and again. The amounts are in `LevelConfig`.
