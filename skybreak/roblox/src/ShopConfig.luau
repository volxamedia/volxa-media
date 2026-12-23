--!strict
-- Every Robux item, price and boost number. Paste the ids from the Creator Dashboard here; 0 shows "Coming soon" and cannot be bought.
-- "robux" is only shown until the live price has loaded: the price people pay is the one set on the Creator Dashboard.
return {
	-- Developer Products: can be bought again and again
	PRODUCTS = {
		{key = "skip", id = 0, robux = 10, icon = "⏭️", name = "Skip Level", desc = "Finish this level and go to the next one. No coins, medal or best time."},
		{key = "speed", id = 0, robux = 15, icon = "⚡", name = "Speed Boost", desc = "1.5x speed for 5 minutes."},
		{key = "jump", id = 0, robux = 15, icon = "🦘", name = "Super Jump", desc = "1.5x jump height for 5 minutes."},
		{key = "air", id = 0, robux = 19, icon = "☁️", name = "Extra Air Jump", desc = "One more jump in the air for 5 minutes."},
		{key = "shield", id = 0, robux = 10, icon = "🛡️", name = "Shield", desc = "Blocks your next 3 deaths and puts you back on your last safe platform."},
		{key = "flag", id = 0, robux = 10, icon = "🚩", name = "Place a Checkpoint", desc = "Drop your own checkpoint on any safe platform. Lasts for this run."},
		{key = "coins", id = 0, robux = 19, icon = "💰", name = "2x Coins", desc = "Double coins for 15 minutes."},
		{key = "bundle", id = 0, robux = 39, icon = "🎁", name = "Mega Bundle", desc = "Speed Boost, Super Jump and 2x Coins together."},
		-- shown elsewhere: on the character screen, and in the TAG tab and the map vote
		{key = "reset", id = 0, robux = 49, icon = "🔄", name = "Stat Reset", desc = "Gives back every stat point to spend again. Keeps your level and XP.", place = "char"},
		{key = "map", id = 0, robux = 25, icon = "🗺️", name = "Pick the Map", desc = "Choose the next map in your tag lobby. One per match. Kept until you use it.", place = "tag"},
	},
	-- Game Passes: bought once, kept forever
	PASSES = {
		{key = "speed", id = 0, robux = 149, icon = "👟", name = "Permanent Speed", desc = "1.5x speed whenever you want it, with an on/off switch."},
		{key = "coins", id = 0, robux = 199, icon = "💎", name = "Permanent 2x Coins", desc = "Double coins from every level, forever."},
		{key = "vip", id = 0, robux = 249, icon = "👑", name = "VIP", desc = "Gold name, VIP chat tag and the Royal Gold trail."},
	},
	-- What one purchase gives. Buying again adds more; the power itself never stacks
	GIVES = {
		skip = {skips = 1}, speed = {speed = 5 * 60}, jump = {jump = 5 * 60}, air = {air = 5 * 60}, shield = {shields = 3}, flag = {flags = 1}, reset = {resets = 1}, map = {picks = 1},
		coins = {coins = 15 * 60}, bundle = {speed = 5 * 60, jump = 5 * 60, coins = 15 * 60},
	} :: {[string]: {[string]: number}},
	SPEED = 1.5,          -- times normal speed
	JUMP = 1.5,           -- times normal jump height
	AIR_JUMPS = 1,        -- more jumps in the air
	COINS = 2,            -- times normal coins. The boost and the pass together still give 2x
	SAFE_TIME = 1.6,      -- seconds nothing can hurt you after a shield saves you
	GLOW_AFTER = 5,       -- deaths at one checkpoint before the Skip button glows
}
