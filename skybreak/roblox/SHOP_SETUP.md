# SKYBREAK shop setup

The shop is built into `roblox/SKYBREAK.rbxl`. Until you paste the ids below, items show **Coming soon** and effects can only be
bought with coins.

## 1. Publish and allow saving
1. Open `SKYBREAK.rbxl` in Roblox Studio, then **File > Publish to Roblox As** and pick your SKYBREAK game.
2. In Studio, open **Game Settings > Security** and turn on **Enable Studio Access to API Services**. Without it nothing can save in
   Studio. The shop then says TEST MODE: buying works for that session, but nothing is kept.

## 2. Create the items
`PRODUCTS.md` lists all 68: the exact name, type, price, description, and the config line its id goes on.
On the Creator Dashboard, open SKYBREAK and find **Monetization**. Make an item, set its price, copy its id, and put it in place
of `id = 0`. The items must belong to this same game. You can start with a few and add the rest later.
The price people see and pay is the one on the Creator Dashboard.

## 3. Try it
Press **Play** in Studio and buy something. Studio purchases are pretend and cost nothing. Then check these, which could not be
tested outside Roblox: how the particles and trails look, the frame rate on a phone, and the VIP chat tag.

## Every script and where it goes
See `TAG_SETUP.md`, which lists all of them.

## How it behaves
- **Purchases:** one `ProcessReceipt` handles everything. The reward and its PurchaseId are saved together, and only then is Roblox
  told the purchase is granted. If saving fails or the player has left, Roblox is told to ask again later.
- **Helped runs:** a run that used a speed or jump boost, Permanent Speed, an extra air jump, a shield or a placed checkpoint
  still earns coins and unlocks the next level, but sets no best time, medal or ghost. 2x Coins does not count as help.
- **Duplicates:** if someone pays Robux for an effect they already own, they get its coin price.
- **Saves that load slowly:** the server keeps trying for as long as the player is there, and the shop opens by itself when the save is
  in. A temporary save is never written over a real one.
- **Stat Reset** gives every point back and keeps level and XP. If it cannot be used right away, it is kept as a free reset.
- **Pick the Map** is kept as a token until the picked map is really played.
- **Season pass:** counts for its own season. Someone who pays for it twice gets 10,000 coins.
- **Passes that make a boost pointless:** Speed Boost is not sold to someone with Permanent Speed, nor 2x Coins to someone with
  the 2x Coins pass.
