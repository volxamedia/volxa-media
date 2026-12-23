# SKYBREAK shop setup

The shop is built into `roblox/SKYBREAK.rbxl`. Until you paste the ids below, items show **Coming soon** and effects can only be
bought with coins.

## 1. Publish and allow saving
1. Open `SKYBREAK.rbxl` in Roblox Studio, then **File > Publish to Roblox As** and pick your SKYBREAK game.
2. In Studio's game settings, under **Security**, turn on **Enable Studio Access to API Services**. Without it, nothing saves in
   Studio, and the shop stays shut there because a purchase could not be saved.

## 2. Create the items
On the Creator Dashboard, open SKYBREAK and find **Monetization**. Make each item, set its price, copy its id.
They must belong to this same game.

### 8 Developer Products: ids go in `ShopConfig`, under `PRODUCTS`
| Name | Robux | Line to change |
|---|---|---|
| Skip Level | 10 | `key = "skip"` |
| Speed Boost | 15 | `key = "speed"` |
| Super Jump | 15 | `key = "jump"` |
| Extra Air Jump | 19 | `key = "air"` |
| Shield | 10 | `key = "shield"` |
| Place a Checkpoint | 10 | `key = "flag"` |
| 2x Coins | 19 | `key = "coins"` |
| Mega Bundle | 39 | `key = "bundle"` |

### 3 Game Passes: ids go in `ShopConfig`, under `PASSES`
| Name | Robux | Line to change |
|---|---|---|
| Permanent Speed | 149 | `key = "speed"` |
| Permanent 2x Coins | 199 | `key = "coins"` |
| VIP | 249 | `key = "vip"` |

### 16 Developer Products for effects: ids go in `EffectsConfig`
| Name | Rarity | Robux | Coins | Line to change |
|---|---|---|---|---|
| Neon Streak | Common | 15 | 250 | `key = "neon"` |
| Smoke | Common | 15 | 250 | `key = "smoke"` |
| Bubbles | Common | 15 | 250 | `key = "bubbles"` |
| Sparkles | Common | 15 | 250 | `key = "sparkles"` |
| Fire | Rare | 39 | 1,000 | `key = "fire"` |
| Ice Crystals | Rare | 39 | 1,000 | `key = "ice"` |
| Lightning | Rare | 39 | 1,000 | `key = "lightning"` |
| Falling Petals | Rare | 39 | 1,000 | `key = "petals"` |
| Galaxy | Epic | 79 | 3,500 | `key = "galaxy"` |
| Pixel Glitch | Epic | 79 | 3,500 | `key = "glitch"` |
| Rainbow Wave | Epic | 79 | 3,500 | `key = "rainbow"` |
| Shadow Clones | Epic | 79 | 3,500 | `key = "clones"` |
| Dragon Spirit | Legendary | 149 | 10,000 | `key = "dragon"` |
| Black Hole | Legendary | 149 | 10,000 | `key = "hole"` |
| Phoenix Wings | Legendary | 149 | 10,000 | `key = "phoenix"` |
| Reality Tear | Legendary | 149 | 10,000 | `key = "tear"` |

Royal Gold comes with the VIP pass and needs no product of its own.

In Studio the two scripts are under **ReplicatedStorage > Skybreak**. Change `id = 0` to the id on that line, then publish again.
The price people see and pay is the one on the Creator Dashboard.

## 3. Try it
Press **Play** in Studio and buy something. Studio purchases are pretend and cost nothing. Then check these, which could not be
tested outside Roblox: how the particles and trails look, the frame rate on a phone, and the VIP chat tag.

## Every script and where it goes
`SKYBREAK.rbxl` already has all of these in place. You only need this list to copy them by hand.

| Script | Type | Where |
|---|---|---|
| **`Server.server.luau`**, named `SkybreakServer`: saves, coins, purchases | Script | ServerScriptService |
| **`Economy.luau`**: what each purchase gives, coin purchases | ModuleScript | ServerScriptService |
| **`Client.client.luau`**, named `SkybreakClient`: the game itself | LocalScript | StarterPlayer > StarterPlayerScripts |
| **`ShopConfig.luau`**: shop ids, prices and boost numbers | ModuleScript | ReplicatedStorage > Skybreak |
| **`EffectsConfig.luau`**: effect ids, prices, coin rules | ModuleScript | ReplicatedStorage > Skybreak |
| **`ShopUi.luau`**: shop pages, side buttons, boost countdowns | ModuleScript | ReplicatedStorage > Skybreak |
| **`Effects.luau`**: the 17 trail effects | ModuleScript | ReplicatedStorage > Skybreak |
| **`Others.luau`**: other runners and their effects | ModuleScript | ReplicatedStorage > Skybreak |
| **`Score.luau`**: level score, rank and coins | ModuleScript | ReplicatedStorage > Skybreak |
| **`Ui.luau`**: menus, results screen | ModuleScript | ReplicatedStorage > Skybreak |
| **`Input.luau`**: keyboard, touch, controller | ModuleScript | ReplicatedStorage > Skybreak |
| **`Runner.luau`**: the runner's body | ModuleScript | ReplicatedStorage > Skybreak |
| **`Sim.luau`**: movement, now with boosts | ModuleScript | ReplicatedStorage > Skybreak |
| Not changed: `Art`, `Audio`, `AudioInfo`, `Avatar`, `Build`, `Config`, `Index`, `Kit`, `Moves`, `Parts`, `Poses`, `Real`, `Scenery`, `World1`, `World10`, `World2`, `World3`, `World4`, `World5`, `World6`, `World7`, `World8`, `World9` | ModuleScripts | ReplicatedStorage > Skybreak |
| `PlayerModule` (ModuleScript), `PlayerScriptsLoader`, `RbxCharacterSounds` (LocalScripts): near-empty, they switch off Roblox's own movement | as named | StarterPlayer > StarterPlayerScripts |

Bold ones are new or changed. The server makes the remotes when the game starts.

## How it behaves
- **Purchases:** one `ProcessReceipt` handles everything. The reward and its PurchaseId are saved together, and only then is Roblox
  told the purchase is granted. If saving fails or the player has left, Roblox is told to ask again later.
- **Helped runs:** a run that used a speed or jump boost, Permanent Speed, an extra air jump, a shield or a placed checkpoint
  still earns coins and unlocks the next level, but sets no best time, medal or ghost. 2x Coins does not count as help.
- **Duplicates:** if someone pays Robux for an effect they already own, they get its coin price.
- **Passes that make a boost pointless:** Speed Boost is not sold to someone with Permanent Speed, nor 2x Coins to someone with
  the 2x Coins pass.
