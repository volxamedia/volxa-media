--!strict
-- Every trail effect, its price and its Developer Product id (0 hides the Robux button), and what a level pays.
-- How the effects look is in the Effects module.
return {
	RARITY = {
		common = {name = "COMMON", coins = 250, robux = 15, color = Color3.fromRGB(176, 190, 205)},
		rare = {name = "RARE", coins = 1000, robux = 39, color = Color3.fromRGB(77, 160, 255)},
		epic = {name = "EPIC", coins = 3500, robux = 79, color = Color3.fromRGB(190, 96, 255)},
		legendary = {name = "LEGENDARY", coins = 10000, robux = 149, color = Color3.fromRGB(255, 176, 32)},
		season = {name = "SEASON 1", coins = 0, robux = 0, color = Color3.fromRGB(255, 90, 200)},
		vip = {name = "VIP", coins = 0, robux = 0, color = Color3.fromRGB(255, 215, 80)},
	},
	EFFECTS = {
		{key = "neon", rarity = "common", id = 0, name = "Neon Streak", desc = "Three laser-straight light lines."},
		{key = "smoke", rarity = "common", id = 0, name = "Smoke", desc = "Thick rolling smoke with every step."},
		{key = "bubbles", rarity = "common", id = 0, name = "Bubbles", desc = "Wobbly glass bubbles that float up and pop."},
		{key = "sparkles", rarity = "common", id = 0, name = "Sparkles", desc = "A twinkling line of stardust."},
		{key = "fire", rarity = "rare", id = 0, name = "Fire", desc = "Flames off your back and embers on the floor."},
		{key = "ice", rarity = "rare", id = 0, name = "Ice Crystals", desc = "Crystals shoot out of the ground behind you."},
		{key = "lightning", rarity = "rare", id = 0, name = "Lightning", desc = "Jagged bolts that crackle after you."},
		{key = "petals", rarity = "rare", id = 0, name = "Falling Petals", desc = "Blossom petals tumble and drift down."},
		{key = "galaxy", rarity = "epic", id = 0, name = "Galaxy", desc = "Twin star spirals with planets in orbit."},
		{key = "glitch", rarity = "epic", id = 0, name = "Pixel Glitch", desc = "Broken pixels that snap out of place."},
		{key = "rainbow", rarity = "epic", id = 0, name = "Rainbow Wave", desc = "Six colour bands that ripple like a flag."},
		{key = "clones", rarity = "epic", id = 0, name = "Shadow Clones", desc = "Dark copies of you, frozen mid-move."},
		{key = "dragon", rarity = "legendary", id = 0, name = "Dragon Spirit", desc = "A spirit dragon snakes along behind you. Circles you at the finish."},
		{key = "hole", rarity = "legendary", id = 0, name = "Black Hole", desc = "Bends light and swallows stars. Collapses at the finish."},
		{key = "phoenix", rarity = "legendary", id = 0, name = "Phoenix Wings", desc = "Burning wings that beat as you run. Rises at the finish."},
		{key = "tear", rarity = "legendary", id = 0, name = "Reality Tear", desc = "Rips open the world where you ran. Shatters it at the finish."},
		{key = "royal", rarity = "vip", id = 0, name = "Royal Gold", desc = "Two gold ribbons and spinning coins. Comes with VIP."},
		-- only from the season track
		{key = "tumble", rarity = "season", id = 0, name = "Neon Tumbleweed", desc = "Glowing tumbleweeds bounce along behind you."},
		{key = "sunset", rarity = "season", id = 0, name = "Sunset Stripes", desc = "Five flat bands of desert evening light."},
		{key = "rails", rarity = "season", id = 0, name = "Laser Rails", desc = "A railway of light, laid as you run."},
		{key = "dawn", rarity = "season", id = 0, name = "Outlaw's Dawn", desc = "A rising sun and golden dust. Season 1 only."},
	},
	-- coins for finishing a level: (BASE + PER_LEVEL x level) x rank, then the bonuses below
	BASE = 20, PER_LEVEL = 2,
	RANKS = {{name = "S", score = 8000, bonus = 2}, {name = "A", score = 6500, bonus = 1.5}, {name = "B", score = 4500, bonus = 1.25}, {name = "C", score = 0, bonus = 1}},
	FIRST = 2, REPLAY = .5, SHARD = 25,
	TRY_SECONDS = 15,
}
