# SKYBREAK: every item to create

Create these on the Creator Dashboard for your SKYBREAK game, under **Monetization**. Copy each id and put it in place of `id = 0` on the line named in the last column.
The scripts are in **ReplicatedStorage > Skybreak**. An item with `id = 0` shows "Coming soon" or hides its Robux button. Do not make up ids.

Names that would appear twice carry a short prefix, so that you can tell them apart on the Dashboard. This file is written by `tools/products.luau`.

## Start with these
| # | Name | Type | Robux | Description | Where the id goes |
|---|---|---|---|---|---|
| 1 | Season 1 Pass: Neon Outlaws | Developer Product | 399 | Unlocks every pass reward of Season 1, also for tiers you have already reached. | `SeasonConfig`: the line with `pass = {id = 0` |
| 2 | Skip Level | Developer Product | 10 | Finish this level and go to the next one. No coins, medal or best time. | `ShopConfig, PRODUCTS`: the line with `key = "skip"` |
| 3 | Speed Boost | Developer Product | 15 | 1.5x speed for 5 minutes. | `ShopConfig, PRODUCTS`: the line with `key = "speed"` |
| 4 | Super Jump | Developer Product | 15 | 1.5x jump height for 5 minutes. | `ShopConfig, PRODUCTS`: the line with `key = "jump"` |
| 5 | Extra Air Jump | Developer Product | 19 | One more jump in the air for 5 minutes. | `ShopConfig, PRODUCTS`: the line with `key = "air"` |
| 6 | Shield | Developer Product | 10 | Blocks your next 3 deaths and puts you back on your last safe platform. | `ShopConfig, PRODUCTS`: the line with `key = "shield"` |
| 7 | Place a Checkpoint | Developer Product | 10 | Drop your own checkpoint on any safe platform. Lasts for this run. | `ShopConfig, PRODUCTS`: the line with `key = "flag"` |
| 8 | 2x Coins | Developer Product | 19 | Double coins for 15 minutes. | `ShopConfig, PRODUCTS`: the line with `key = "coins"` |
| 9 | Mega Bundle | Developer Product | 39 | Speed Boost, Super Jump and 2x Coins together. | `ShopConfig, PRODUCTS`: the line with `key = "bundle"` |
| 10 | Stat Reset | Developer Product | 49 | Gives back every stat point to spend again. Keeps your level and XP. | `ShopConfig, PRODUCTS`: the line with `key = "reset"` |
| 11 | Pick the Map | Developer Product | 25 | Choose the next map in your tag lobby. One per match. Kept until you use it. | `ShopConfig, PRODUCTS`: the line with `key = "map"` |
| 12 | Permanent Speed | Game Pass | 149 | 1.5x speed whenever you want it, with an on/off switch. | `ShopConfig, PASSES`: the line with `key = "speed"` |
| 13 | Permanent 2x Coins | Game Pass | 199 | Double coins from every level, forever. | `ShopConfig, PASSES`: the line with `key = "coins"` |
| 14 | VIP | Game Pass | 249 | Gold name, VIP chat tag and the Royal Gold trail. | `ShopConfig, PASSES`: the line with `key = "vip"` |

## Trail effects
| # | Name | Type | Robux | Description | Where the id goes |
|---|---|---|---|---|---|
| 15 | Trail: Neon Streak | Developer Product | 15 | Three laser-straight light lines. | `EffectsConfig`: the line with `key = "neon"` |
| 16 | Trail: Smoke | Developer Product | 15 | Thick rolling smoke with every step. | `EffectsConfig`: the line with `key = "smoke"` |
| 17 | Trail: Bubbles | Developer Product | 15 | Wobbly glass bubbles that float up and pop. | `EffectsConfig`: the line with `key = "bubbles"` |
| 18 | Trail: Sparkles | Developer Product | 15 | A twinkling line of stardust. | `EffectsConfig`: the line with `key = "sparkles"` |
| 19 | Trail: Fire | Developer Product | 39 | Flames off your back and embers on the floor. | `EffectsConfig`: the line with `key = "fire"` |
| 20 | Trail: Ice Crystals | Developer Product | 39 | Crystals shoot out of the ground behind you. | `EffectsConfig`: the line with `key = "ice"` |
| 21 | Trail: Lightning | Developer Product | 39 | Jagged bolts that crackle after you. | `EffectsConfig`: the line with `key = "lightning"` |
| 22 | Trail: Falling Petals | Developer Product | 39 | Blossom petals tumble and drift down. | `EffectsConfig`: the line with `key = "petals"` |
| 23 | Trail: Galaxy | Developer Product | 79 | Twin star spirals with planets in orbit. | `EffectsConfig`: the line with `key = "galaxy"` |
| 24 | Trail: Pixel Glitch | Developer Product | 79 | Broken pixels that snap out of place. | `EffectsConfig`: the line with `key = "glitch"` |
| 25 | Trail: Rainbow Wave | Developer Product | 79 | Six colour bands that ripple like a flag. | `EffectsConfig`: the line with `key = "rainbow"` |
| 26 | Trail: Shadow Clones | Developer Product | 79 | Dark copies of you, frozen mid-move. | `EffectsConfig`: the line with `key = "clones"` |
| 27 | Trail: Dragon Spirit | Developer Product | 149 | A spirit dragon snakes along behind you. Circles you at the finish. | `EffectsConfig`: the line with `key = "dragon"` |
| 28 | Trail: Black Hole | Developer Product | 149 | Bends light and swallows stars. Collapses at the finish. | `EffectsConfig`: the line with `key = "hole"` |
| 29 | Trail: Phoenix Wings | Developer Product | 149 | Burning wings that beat as you run. Rises at the finish. | `EffectsConfig`: the line with `key = "phoenix"` |
| 30 | Trail: Reality Tear | Developer Product | 149 | Rips open the world where you ran. Shatters it at the finish. | `EffectsConfig`: the line with `key = "tear"` |

## TAG tab
| # | Name | Type | Robux | Description | Where the id goes |
|---|---|---|---|---|---|
| 31 | Tag effect: Freeze | Developer Product | 15 | Locks them in a block of ice that cracks apart. | `TagShopConfig`: the line with `key = "freeze"` |
| 32 | Tag effect: Confetti | Developer Product | 15 | A party popper of paper and streamers. | `TagShopConfig`: the line with `key = "confetti"` |
| 33 | Tag effect: Lightning | Developer Product | 39 | A bolt from the roof, right on target. | `TagShopConfig`: the line with `key = "bolt"` |
| 34 | Tag effect: Pixel Burst | Developer Product | 39 | They fall apart into bright cubes. | `TagShopConfig`: the line with `key = "pixel"` |
| 35 | Tag effect: Black Hole | Developer Product | 79 | A dark star opens and swallows the light. | `TagShopConfig`: the line with `key = "void"` |
| 36 | Lunge trail: Ember Streak | Developer Product | 15 | A tail of hot sparks. | `TagShopConfig`: the line with `key = "ember"` |
| 37 | Lunge trail: Ice Slash | Developer Product | 15 | A cold white blade of light. | `TagShopConfig`: the line with `key = "slash"` |
| 38 | Lunge trail: Volt Dash | Developer Product | 39 | Blue electric ribbons. | `TagShopConfig`: the line with `key = "volt"` |
| 39 | Lunge trail: Shadow Rush | Developer Product | 79 | Purple smoke that swirls shut behind you. | `TagShopConfig`: the line with `key = "shade"` |
| 40 | Tagger aura: Crimson Pulse | Developer Product | 15 | A slow red heartbeat. | `TagShopConfig`: the line with `key = "pulse"` |
| 41 | Tagger aura: Storm Cloud | Developer Product | 39 | Grey clouds with sparks inside. | `TagShopConfig`: the line with `key = "storm"` |
| 42 | Tagger aura: Inferno | Developer Product | 79 | Flames that lick around your feet. | `TagShopConfig`: the line with `key = "inferno"` |
| 43 | Runner aura: Cool Mist | Developer Product | 15 | Soft blue mist at ankle height. | `TagShopConfig`: the line with `key = "mist"` |
| 44 | Runner aura: Firefly Swarm | Developer Product | 39 | Little green lights that circle you. | `TagShopConfig`: the line with `key = "swarm"` |
| 45 | Runner aura: Starlight | Developer Product | 79 | Slow white stars. | `TagShopConfig`: the line with `key = "starlight"` |
| 46 | Victory dance: The Robot | Developer Product | 15 | Stiff, square, perfect. | `TagShopConfig`: the line with `key = "robot"` |
| 47 | Victory dance: Arm Wave | Developer Product | 15 | One long ripple from hand to hand. | `TagShopConfig`: the line with `key = "wavey"` |
| 48 | Victory dance: Spin Master | Developer Product | 39 | Round and round on one foot. | `TagShopConfig`: the line with `key = "spinner"` |
| 49 | Victory dance: Floor Spin | Developer Product | 79 | Down on the floor, legs in the air. | `TagShopConfig`: the line with `key = "breaker"` |
| 50 | Emote: Wave | Developer Product | 15 | A friendly hello. | `TagShopConfig`: the line with `key = "hello"` |
| 51 | Emote: Clap | Developer Product | 15 | Well played. | `TagShopConfig`: the line with `key = "clap"` |
| 52 | Emote: Salute | Developer Product | 15 | At your service. | `TagShopConfig`: the line with `key = "salute"` |
| 53 | Emote: Big Laugh | Developer Product | 39 | Hands on your belly. | `TagShopConfig`: the line with `key = "laugh"` |
| 54 | Match entrance: Beam Down | Developer Product | 15 | You arrive in a column of light. | `TagShopConfig`: the line with `key = "beam"` |
| 55 | Match entrance: Smoke Bomb | Developer Product | 39 | A puff, and there you are. | `TagShopConfig`: the line with `key = "smokebomb"` |
| 56 | Match entrance: Portal Step | Developer Product | 79 | Out of a spinning ring. | `TagShopConfig`: the line with `key = "portal"` |
| 57 | Name card: Neon Grid | Developer Product | 15 | Cyan into purple. | `TagShopConfig`: the line with `key = "grid"` |
| 58 | Name card: Gold Leaf | Developer Product | 39 | Warm brushed gold. | `TagShopConfig`: the line with `key = "goldleaf"` |
| 59 | Name card: Deep Sea | Developer Product | 15 | Blue going down into the dark. | `TagShopConfig`: the line with `key = "deepsea"` |
| 60 | Name card: Lava Flow | Developer Product | 39 | Black rock, orange cracks. | `TagShopConfig`: the line with `key = "lavaflow"` |
| 61 | Title: Speed Demon | Developer Product | 15 | For those who never brake. | `TagShopConfig`: the line with `key = "t_speed"` |
| 62 | Title: Wall Runner | Developer Product | 15 | Floors are optional. | `TagShopConfig`: the line with `key = "t_wall"` |
| 63 | Title: Untouchable | Developer Product | 39 | They never got close. | `TagShopConfig`: the line with `key = "t_ghost"` |
| 64 | Title: Tag Master | Developer Product | 79 | It is not even fair. | `TagShopConfig`: the line with `key = "t_master"` |
| 65 | Tag sound: Boing | Developer Product | 15 | A big rubber spring. | `TagShopConfig`: the line with `key = "boing"` |
| 66 | Tag sound: Cartoon Bonk | Developer Product | 15 | Right on the head. | `TagShopConfig`: the line with `key = "bonk"` |
| 67 | Tag sound: Arcade Win | Developer Product | 39 | Three notes, going up. | `TagShopConfig`: the line with `key = "levelup"` |
| 68 | Tag sound: Bass Drop | Developer Product | 39 | Deep, then deeper. | `TagShopConfig`: the line with `key = "bassdrop"` |

In all: 68 items.
