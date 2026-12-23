--!nocheck
-- ================================================================ the two switches
local C = {}
C.SeasonActive = true            -- false ends the season
C.SeasonEndDate = nil            -- nil: no end date. Or a real one, in UTC: "2027-03-31" or "2027-03-31 18:00"
-- ================================================================
C.ID = 1                                         -- which of the seasons below is on. A pass counts for its own season only
C.STARS = 100                                    -- Season Stars for one tier
C.TIERS = 50
C.DAILY, C.WEEKLY = 30, 100                      -- stars for one quest
C.MATCH, C.WIN = 5, 10                           -- a finished tag match against real players, and winning it on top
C.ANNOUNCE = 14                                  -- days of notice an end date should give
C.AGAIN = 10000                                  -- coins if a pass is ever paid for twice

-- "item": something from TagShopConfig. "fx": a trail from EffectsConfig. "coins": how many
local function item(k) return {item = k} end
local function fx(k) return {fx = k} end
local function coins(n, name) return {coins = n, name = name} end
C.SEASONS = {
	[1] = {
		name = "NEON OUTLAWS",
		pass = {id = 0, robux = 399, name = "Season 1 Pass: Neon Outlaws", desc = "Unlocks every pass reward of Season 1, also for tiers you have already reached."},
		PASS = {
			item "outlaw", item "wanted", item "whip", item "hattip", fx "tumble", item "t_drifter", item "spurs", coins(300, "Coin Pouch"), item "desertfly", item "lasso",
			item "bootscoot", item "canyon", item "bell", item "twirl", item "duster", item "t_night", item "brand", coins(400, "Saddlebag"), item "saloon", item "board",
			item "neonherd", item "roper", item "zap", item "t_rail", fx "sunset", item "dustdevil", item "slowclap", item "nighttrain", item "stampede", item "wolf",
			item "t_wanted", item "railway", coins(600, "Strongbox"), item "moonlit", item "sheriff", item "fangs", item "drum", item "goldrush", fx "rails", item "meteor",
			item "t_legend", item "crownbow", item "halo", item "hawk", item "bandit", item "comet", coins(1000, "Bank Vault"), item "highnoon", item "strut", item "king",
		},
		FREE = {[5] = {coins(250, "Pocket Money")}, [10] = {item "t_rookie"}, [15] = {item "howdy"}, [20] = {item "sunrise"}, [25] = {coins(500, "Trail Wages")}, [30] = {item "coyote"}, [35] = {item "wind"},
			[40] = {item "dillo"}, [45] = {item "campfire"}, [50] = {item "t_season1", fx "dawn"}},
	},
}
-- did: what counts. n: how many. Tag quests count matches against real players only. All of them can be done without paying
C.QUESTS = {
	daily = {
		{key = "tag5", did = "tag", n = 5, text = "Tag 5 players"}, {key = "survive3", did = "survive", n = 3, text = "Survive 3 rounds"}, {key = "maps3", did = "map", n = 3, text = "Play 3 different tag maps", distinct = true},
		{key = "runwin", did = "runwin", n = 1, text = "Win a match after surviving a round as a runner"}, {key = "trick10", did = "trick", n = 10, text = "Land 10 tricks in Levels 1 to 100"},
		{key = "level1", did = "level", n = 1, text = "Beat a parkour level"}, {key = "escape3", did = "escape", n = 3, text = "Make 3 close escapes"}, {key = "match2", did = "match", n = 2, text = "Finish 2 tag matches"},
		{key = "coin4", did = "coin", n = 4, text = "Find 4 hidden lobby coins"}, {key = "clean1", did = "clean", n = 1, text = "Beat a level without falling"},
	},
	weekly = {
		{key = "tag25", did = "tag", n = 25, text = "Tag 25 players"}, {key = "survive12", did = "survive", n = 12, text = "Survive 12 rounds"}, {key = "maps7", did = "map", n = 7, text = "Play 7 different tag maps", distinct = true},
		{key = "win5", did = "win", n = 5, text = "Win 5 tag matches"}, {key = "trick60", did = "trick", n = 60, text = "Land 60 tricks in Levels 1 to 100"}, {key = "level8", did = "level", n = 8, text = "Beat 8 parkour levels"},
		{key = "match15", did = "match", n = 15, text = "Finish 15 tag matches"}, {key = "escape15", did = "escape", n = 15, text = "Make 15 close escapes"}, {key = "coin25", did = "coin", n = 25, text = "Find 25 hidden lobby coins"},
	},
}
C.PICK = {daily = 3, weekly = 5}

-- the end as a unix time, or nil. A date that cannot be read counts as no date, with a warning
function C.ends()
	local d = C.SeasonEndDate
	if d == nil then return nil end
	if type(d) == "number" then return d end
	local y, m, day, h, min = tostring(d):match("^(%d%d%d%d)-(%d%d?)-(%d%d?)[ T]*(%d*):?(%d*)")
	if not y then return nil, "SeasonEndDate cannot be read. Write it like \"2027-03-31\"" end
	return os.time({year = tonumber(y), month = tonumber(m), day = tonumber(day), hour = tonumber(h) or 0, min = tonumber(min) or 0, sec = 0})
end
function C.running(now) local e = C.ends() return C.SeasonActive == true and (e == nil or now < e) end
local MONTH = {"January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December"}
function C.date(t) local d = os.date("!*t", t) return d.day .. " " .. MONTH[d.month] .. " " .. d.year end
function C.left(t, now)
	local s = math.max(0, math.floor(t - now))
	return if s >= 86400 then string.format("%dd %dh", s // 86400, s % 86400 // 3600) else string.format("%d:%02d:%02d", s // 3600, s % 3600 // 60, s % 60)
end
-- the quests of a day or week are the same for everyone
function C.quests(kind, n)
	local bag, o, seed = table.clone(C.QUESTS[kind]), {}, (n * 7919 + 17) % 2147483647
	for i = 1, C.PICK[kind] do
		seed = (seed * 48271 + 11) % 2147483647
		o[i] = table.remove(bag, seed % #bag + 1)
	end
	return o
end
return C
