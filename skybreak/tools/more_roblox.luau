-- The season, the TAG shop, bots and the ways into the levels, in the real scripts from SKYBREAK.rbxl.
-- lune run tools/more_roblox.luau season|ending|off|tagshop|bot|places|fit. Called by test_roblox.py.
local process, roblox, serde = require("@lune/process"), require("@lune/roblox"), require("@lune/serde")
local R = require("./fake_roblox")
local W, V2 = R.world, roblox.Vector2
local mode, bad, n = process.args[1], 0, 0
local function check(ok, ...) n += 1 if not ok then bad += 1 print("FAIL", ...) end end
R.ids = mode ~= "fit"
local DAY = 86400
local END = "1970-02-20"                         -- the stand-in's clock starts on 1970-01-12
if mode == "ending" then R.edit = {SeasonConfig = function(s) return (s:gsub("C.SeasonEndDate = nil", 'C.SeasonEndDate = "' .. END .. '"', 1)) end} end
if mode == "off" then R.edit = {SeasonConfig = function(s) return (s:gsub("C.SeasonActive = true", "C.SeasonActive = false", 1)) end} end
R.open("roblox/SKYBREAK.rbxl")
local G, me = R.G, R.player
local RS, SSS = R.game:GetService("ReplicatedStorage"), R.game:GetService("ServerScriptService")
local Sh, Rem, Market = RS.Skybreak, RS.Remotes, R.game:GetService("MarketplaceService")
local function need(k) return R.require(Sh[k]) end
local Shop, FxC, Items, Season, Ui, ShopUi, Extras, TagUi, Lobby, Others, T, Input = need "ShopConfig", need "EffectsConfig", need "TagShopConfig", need "SeasonConfig", need "Ui", need "ShopUi", need "Extras", need "TagUi", need "Lobby", need "Others", need "TagConfig", need "Input"
local Tag, SS = R.require(SSS.TagServer), R.require(SSS.Season)
local YES = roblox.Enum.ProductPurchaseDecision.PurchaseGranted
local KEY = "SkybreakProfiles1p1"
local function run(k) for _ = 1, k do R.frame(1 / 60) R.signal("RunService.Heartbeat"):Fire(1 / 60) end end
local function kept() return serde.decode("json", R.db[KEY])[1].Data end
local function pay(id, purchase) return Market.FakeProcessReceipt({PlayerId = 1, ProductId = id, PurchaseId = purchase, CurrencySpent = 1}) == YES end
local function call(...) W.clock += 1.1 return Rem.Shop:InvokeServer(...) end
local function data() return R.profiles.p1.Data end
local function set(f) f(data()) G:ask("equip", "") end
local function ask(p, ...) R.as = p Rem.Tag:FireServer(...) R.as = nil end
local function again() R.signal("Players.PlayerRemoving"):Fire(me) R.signal("Players.PlayerAdded"):Fire(me) local v = serde.decode("json", Rem.Load:InvokeServer()) G:take(v.shop) ask(me, "lobby") return v end
local function find(name) for _, b in me.PlayerGui.SkybreakMenu:GetDescendants() do if b.Name == name then return b end end return nil end
local function words() local o = {} for _, b in me.PlayerGui.SkybreakMenu:GetDescendants() do if (b:IsA("TextLabel") or b:IsA("TextButton")) and b.Visible then o[#o + 1] = b.Text end end return table.concat(o, "\n") end
local function press(name) local b = find(name) check(b and b.Active, "button", name, G.screen) if b then R.click(b) run(1) end end
local function heard(what) for i = #R.heard, 1, -1 do if R.heard[i][3] == what then return R.heard[i] end end return nil end
local function move(p, x, y, z) R.as = p Rem.Move:FireServer(x, y, z, 0, 1, 1) R.as = nil end
local function stand(i) G.p.here = {pos = {Lobby.PADS[i].x, Lobby.PADS[i].y, 0}, yaw = 0, g = 1} G.p:spawn() G.p.here = nil end
local function match() if G.match and Tag.matches[G.match.id] then return Tag.matches[G.match.id] end for _, m in Tag.matches do return m end return nil end
local PASS = Season.SEASONS[1].pass
run(5)

if mode == "season" then
	-- no end date: LIMITED TIME everywhere, no date and no countdown anywhere
	check(Season.SeasonActive == true and Season.SeasonEndDate == nil and G.shop.season.on and G.shop.season.ends == nil, "on, without an end")
	check(TagUi.H.season.Visible and TagUi.H.season.Text:find("LIMITED TIME"), "the SEASON button says LIMITED TIME", TagUi.H.season.Text)
	R.click(TagUi.H.season) run(1)
	check(G.screen == "season" and find("Limited") and not words():find("ENDS") and not words():find(" LEFT"), "the season screen", G.screen)
	local was = G.t local line = find("Limited"):FindFirstChildOfClass("UIStroke") local a = line.Thickness run(40) check(line.Thickness ~= a and G.t > was, "the tag glows")
	for i = 1, 50 do check(find("reward:p" .. i), "pass reward on the track", i) check((find("reward:f" .. i) ~= nil) == (i % 5 == 0), "free reward every five tiers", i) end
	for _, b in me.PlayerGui.SkybreakMenu:GetDescendants() do if b:IsA("TextButton") and b.Name:find("^reward:") then check(b.Active, b.Name) end end
	local names = {}
	for i = 1, 50 do                                -- every reward has a name, a live preview, and is there once
		for _, k in {"p" .. i, "f" .. i} do
			for _, r in (Extras.rewards(k)) do
				local w = Extras.what(r)
				check(w.name and #w.name > 0 and not names[w.name], "named, and only once", k, w.name) names[w.name] = true
			end
			if #(Extras.rewards(k)) > 0 then Ui.press("reward", k) run(3) check(Extras.reward == k and words():find(Extras.what(Extras.rewards(k)[1]).name, 1, true), "previewed", k) end
		end
	end
	local q = 0 for _, b in me.PlayerGui.SkybreakMenu:GetDescendants() do if b.Name == "Quest" then q += 1 end end
	check(q == 8, "3 daily and 5 weekly quests", q)
	-- the purchase screen
	press("pass") check(G.screen == "pass" and find("Limited") and find("Notice").Text == "Season 1 is limited time. End date will be announced.", "the notice before buying", G.screen)
	check(words():find("7 Robux"), "the live price") for i = 1, 50 do check(find("reward:p" .. i), "all rewards before buying", i) end
	check(#R.windows == 0, "no window by itself") press("robux:season:1") check(#R.windows == 1 and R.windows[1][2] == PASS.id, "BUY opens Roblox's window")
	R.signal("MarketplaceService.PromptProductPurchaseFinished"):Fire(1, 0, false) run(2) check(not G.shop.season.pass, "cancelled: nothing")
	Ui.press("back") check(G.screen == "season", "back to the season") Ui.press("back") check(G.screen == "play", "and out", G.screen)
	-- stars, free claims, a late pass
	set(function(d) d.season.stars = 1230 end)
	check(not call("claim", "p1").ok and not call("claim", "f15").ok and not call("claim", "p13").ok and not call("claim", "f7").ok and not call("claim", "x").ok and not call("claim", "p99").ok, "locked, too high or nonsense: refused")
	local c = data().coins
	check(call("claim", "f5").ok and not call("claim", "f5").ok, "free tier 5, once")
	check(call("claim", "all").ok and data().season.got.f10 and not data().season.got.p1, "claim all without the pass: only free ones")
	check(pay(PASS.id, "S1") and pay(PASS.id, "S1") and kept().season.pass and kept().receipts.S1, "the pass is saved with its receipt")
	check(G.shop.season.pass and Extras.free(G.shop) == 12, "a late pass opens all 12 tiers reached at once", Extras.free(G.shop))
	Ui.press("season") press("reward:p1") press("claim:p1") check(data().own.outlaw, "Neon Outlaw") press("claim:all")
	for i = 1, 12 do check(data().season.got["p" .. i], "claimed", i) end check(not data().season.got.p13 and data().own.lasso, "not beyond, and the Laser Lasso is there")
	Ui.press("back")
	check(call("robux", "season:1").ok == false, "no second pass") c = data().coins check(pay(PASS.id, "S2") and data().coins == c + Season.AGAIN, "paid twice anyway: coins")
	local v = again() check(v.shop.season.pass and v.shop.season.stars == 1230 and v.shop.season.got.p12 and v.shop.own.lasso, "all there after rejoining")
	set(function(d) d.season.stars = 5400 end) check(call("claim", "all").ok, "to the top") for i = 1, 50 do check(data().season.got["p" .. i] and (i % 5 > 0 or data().season.got["f" .. i]), "tier", i) end
	check(data().own.king and data().own.board and data().own.wolf and data().own.meteor, "Outlaw King, Hoverboard, Cyber Wolf, Meteor Drop") check(not call("claim", "all").ok, "nothing twice")
	for k in data().own do local i = Items.BY[k] check(call("wear", i.kind .. ":" .. k).ok, "worn", k) end
	call("wear", "outfit:king") run(30) check(me:GetAttribute("Wear"):find("king"), "seen by others") G.p.flow_t = 5 run(30) G.p.flow_t = 0 run(30)
	-- quests: stars once, new ones each day and week, from real play
	set(function(d) d.season = SS.fresh() SS.refresh(d) end)
	local d = data()
	local day = Season.quests("daily", d.season.day.n)
	check(#day == 3 and #Season.quests("weekly", d.season.week.n) == 5, "3 and 5")
	for w = 0, 60 do for _, k in {"daily", "weekly"} do local s = {} for _, t in Season.quests(k, w) do check(not s[t.key], "different quests", k, w) s[t.key] = true end end end
	local s0 = d.season.stars SS.did(d, day[1].did, 1000, "somewhere") for i = 1, 12 do SS.did(d, day[1].did, 1000, i) end
	check(d.season.day.did[day[1].key] == day[1].n and d.season.stars >= s0 + 30, "a finished quest pays") local s1 = d.season.stars SS.did(d, day[1].did, 1000, 99) check(d.season.stars == s1, "once")
	W.clock += DAY SS.refresh(d) check(next(d.season.day.did) == nil and d.season.stars == s1, "new daily quests tomorrow, stars stay")
	W.clock += 7 * DAY SS.refresh(d) check(next(d.season.week.did) == nil, "new weekly quests next week")
	s1 = d.season.stars local _, stars = SS.match(d, {won = true, tags = 0, survived = 0, escapes = 0, map = 3}) check(stars >= 15, "match 5, win 10 more", stars)
	W.clock += 500 * DAY check(SS.view(d).on, "still on after 500 days")
	-- playing a level counts
	Rem.Run:FireServer("start", 1) W.clock += 70 Rem.Finish:FireServer(1, 60, false, 300, nil, 10, 0, 12)
	local p = heard("result")[5].points check(p and type(p.quests) == "table" and data().season.stars > 0, "a level reports its quests")
elseif mode == "ending" then
	local ends = Season.ends()
	check(ends and math.abs(ends - os.time({year = 1970, month = 2, day = 20, hour = 0})) <= DAY, "the date is read", ends)
	check(G.shop.season.on and G.shop.season.ends == ends, "on, with an end")
	check(TagUi.H.season.Text:find("LEFT"), "countdown on the button", TagUi.H.season.Text)
	local wall = false for _, b in R.game.Workspace:GetDescendants() do if b:IsA("TextLabel") and b.Text:find("SEASON 1 ENDS") then wall = true end end check(wall, "announced on the lobby wall")
	Ui.press("season") run(2) check(words():find("ENDS " .. Season.date(ends):upper(), 1, true), "the real date", Season.date(ends))
	Ui.press("pass") run(2) check(find("Notice").Text:find(Season.date(ends), 1, true) and words():find("ENDS"), "and before buying") Ui.press("back") Ui.press("back")
	check(call("robux", "season:1").ok, "still sold") check(pay(PASS.id, "E1"), "bought")
	set(function(d) d.season.stars = 730 end) call("claim", "p1")
	-- the end comes while they are away
	R.signal("Players.PlayerRemoving"):Fire(me) W.clock += ends - math.floor(1e6 + W.clock) + 5 R.signal("Players.PlayerAdded"):Fire(me)
	local v = serde.decode("json", Rem.Load:InvokeServer()) G:take(v.shop)
	for i = 1, 7 do check(data().season.got["p" .. i], "handed out", i) end check(data().season.got.f5 and not data().season.got.p8, "all that was earned, and no more")
	check(v.shop.own.outlaw and not v.shop.season.on, "kept") check(not call("robux", "season:1").ok, "no longer sold") run(400) check(heard("gift"), "and the player is told")
	Ui.press("season") run(2) check(words():find("OVER") and not find("Limited") and not find("pass"), "the screen says it is over") Ui.press("pass") check(not find("robux:season:1").Active, "no Buy button") Ui.press("back") Ui.press("back")
	local s = data().season.stars SS.match(data(), {won = true, tags = 3, survived = 1, escapes = 0, map = 1}) check(data().season.stars == s, "no more stars")
	check(call("wear", "outfit:outlaw").ok, "still worn")
elseif mode == "off" then
	check(not G.shop.season.on and TagUi.H.season.Text:find("OVER"), "off", TagUi.H.season.Text)
	Ui.press("season") run(2) check(not find("Limited") and words():find("OVER"), "season screen") Ui.press("pass") check(not find("robux:season:1").Active, "not sold") Ui.press("back") Ui.press("back")
	check(not call("robux", "season:1").ok, "not from the server either")
	local s = data().season.stars SS.match(data(), {won = true, tags = 3, survived = 1, escapes = 0, map = 1}) check(data().season.stars == s, "no stars")
	-- a season that was played, then switched off
	R.signal("Players.PlayerRemoving"):Fire(me) do local q = serde.decode("json", R.db[KEY]) q[1].Data.season.stars, q[1].Data.season.pass = 1010, true R.db[KEY] = serde.encode("json", q) end R.signal("Players.PlayerAdded"):Fire(me)
	Rem.Load:InvokeServer() for i = 1, 10 do check(data().season.got["p" .. i], "handed out", i) end check(data().own.lasso and data().season.got.f10, "and theirs")
	check(pay(PASS.id, "O1") , "a receipt that was on its way is not lost")
elseif mode == "tagshop" then
	Ui.press("shop") Ui.press("tab", "tag") run(2) check(G.screen == "shop" and find("robux:product:map"), "the TAG tab")
	local groups = {}
	for _, q in Items.KINDS do press("tagkind:" .. q.key) check(Extras.kind == q.key, q.key) for _, i in Items.ITEMS do if i.kind == q.key then press("tagpick:" .. i.key) run(4) groups[q.key] = (groups[q.key] or 0) + (if i.season then 0 else 1) check(words():find(i.name, 1, true), i.name) end end end
	for _, k in {"effect", "lunge", "tagaura", "runaura", "dance", "emote", "entrance", "card", "title", "sound"} do check((groups[k] or 0) > 0, "something for coins and Robux in", k) end
	set(function(d) d.coins = 1e6 end)
	local k = 0
	for _, i in Items.ITEMS do
		if i.season then check(not call("coins", "tag:" .. i.key).ok and not call("robux", "tag:" .. i.key).ok, "season rewards are not sold", i.key) continue end
		k += 1
		local c, price = data().coins, FxC.RARITY[i.rarity].coins
		if k % 2 == 0 then
			check(call("coins", "tag:" .. i.key).ok and data().coins == c - price and data().on[i.kind] == i.key and kept().own[i.key], "with coins", i.key)
			check(not call("coins", "tag:" .. i.key).ok and not call("robux", "tag:" .. i.key).ok, "not twice", i.key)
		else
			check(call("robux", "tag:" .. i.key).ok and R.windows[#R.windows][2] == i.id, "window", i.key)
			check(pay(i.id, "T" .. i.key) and kept().own[i.key] and kept().receipts["T" .. i.key] and data().coins == c, "with Robux", i.key) check(pay(i.id, "T" .. i.key) and data().coins == c, "same receipt")
			check(pay(i.id, "U" .. i.key) and data().coins == c + price, "paid twice: its coin price", i.key)
		end
		if k == 1 then set(function(d) d.coins = 0 end) check(not call("coins", "tag:confetti").ok, "too few coins") set(function(d) d.coins = 1e6 end) end
	end
	check(not call("wear", "outfit:king").ok and not call("wear", "effect:nothing").ok and call("wear", "effect:").ok, "only what is owned, and off again")
	local v = again() local m = 0 for _ in v.shop.own do m += 1 end check(m == k, "all there after rejoining", m, k)
	-- the reset: 49 Robux, a token if it cannot be used now
	Ui.press("back") set(function(d) d.char.level, d.char.xp = 6, 77 d.char.stats.speed, d.char.stats.agility = 3, 2 end)
	Ui.press("char") Ui.press("askreset") run(1) check(G.screen == "askreset" and words():find("7 Robux") and #R.windows > 0, "asks first") local w = #R.windows W.clock += 2 press("robux:product:reset") check(#R.windows == w + 1 and R.windows[w + 1][2] == ShopUi.PRODUCT.reset.id, "then the window")
	check(pay(ShopUi.PRODUCT.reset.id, "R1") and data().char.stats.speed == 0 and data().char.level == 6 and data().char.xp == 77 and data().resets == 0 and kept().char.stats.speed == 0, "every point back, level and XP kept")
	check(pay(ShopUi.PRODUCT.reset.id, "R1") and data().resets == 0, "same receipt") check(pay(ShopUi.PRODUCT.reset.id, "R2") and data().resets == 1 and kept().resets == 1, "nothing to reset: saved as a free reset")
	set(function(d) d.char.stats.speed = 4 end) check(not call("robux", "product:reset").ok, "no sale while a free one is there") Ui.press("askreset") press("resetchar") check(data().char.stats.speed == 0 and data().resets == 0, "the free reset") Ui.press("back") 
	-- Pick the Map
	check(pay(ShopUi.PRODUCT.map.id, "M1") and kept().picks == 1, "a map token is saved") v = again() check(v.shop.picks == 1, "and kept")
	local other = R.join("P2")
	local function begin() ask(other, "lobby") move(other, Lobby.PADS[1].x + .3, Lobby.PADS[1].y, 0) if G.mode ~= "lobby" then G:home() end stand(1) for _ = 1, 60 * 20 do run(1) if G.screen == "vote" then break end end check(G.screen == "vote", "a vote", G.screen) end
	begin() press("picking") press("pickmap:7") run(20) check(G.match.pick and G.match.pick.map == 7 and data().picks == 1, "picked, not spent yet") ask(other, "map", 2) check(match().pick.map == 7, "one per match")
	Ui.press("vote", 1) ask(other, "vote", 1) for _ = 1, 60 * 20 do run(1) if G.match.state == "load" then break end end check(G.match.map == 7 and data().picks == 0, "the picked map is played, and the token is spent", G.match.map)
	Ui.press("leavematch") run(20) ask(other, "quit") run(60) set(function(d) d.picks = 1 end)
	W.clock += 5 begin() press("picking") press("pickmap:4") run(5) R.signal("Players.PlayerRemoving"):Fire(other) other.Parent = nil run(60) check(data().picks == 1, "match called off: the token stays", data().picks)
elseif mode == "bot" then
	stand(1) run(60 * 8) check(G.onPad == 1 and not TagUi.H.botA.Visible, "no offer yet") run(60 * 9)
	check(TagUi.H.botA.Visible and TagUi.H.botB.Visible and TagUi.H.botA.Text:find("PLAY A BOT") and match() == nil, "after 15 seconds: Play a Bot, Keep Waiting") run(60 * 30) check(match() == nil, "never forced")
	R.click(TagUi.H.botB) run(60 * 20) check(not TagUi.H.botA.Visible and match() == nil and G.padV[1].n == 1, "Keep Waiting keeps waiting")
	G:home() run(20) stand(1) run(60 * 17) check(TagUi.H.botA.Visible, "offered again later") R.click(TagUi.H.botA) run(1) check(G.screen == "bot" and find("botgo:easy") and find("botgo:medium") and find("botgo:hard") and find("botgo:adaptive"), "four strengths") Ui.press("back") check(G.screen == "play", "and back")
	local xp, w, first = data().char.total, data().wins, data().day.won
	for i, level in {"easy", "adaptive", "hard", "medium"} do
		local z for _, q in Lobby.ZONES do if q.key == "bot" then z = q end end
		G.p.here = {pos = {z.x, z.y, z.z}, yaw = 0, g = 1} G.p:spawn() G.p.here = nil run(20) check(G.near and G.near.key == "bot", "the Training Zone's button") Input.edge.grapple = true run(2) check(G.screen == "bot", "opens", G.screen) press("botgo:" .. level) run(5)
		check(G.screen == "vote" and match().bot, "a vote on the map", G.screen) Ui.press("vote", 1)
		for _ = 1, 60 * 30 do run(1) if G.match.state == "head" then break end end run(30)
		local o = Others.list[match().robot] check(o and o.text.Text:find("BOT"), "labelled BOT", o and o.text.Text) check(G.nameOf(match().robot):find("^BOT"), "also in the scores")
		if i == 1 then
			local rival = R.join("P3") ask(rival, "lobby") move(rival, Lobby.PADS[1].x, Lobby.PADS[1].y, 0) run(60) check(G.rival and TagUi.H.rival.Visible and G.match.state ~= "done", "someone real is waiting: offered", G.rival) R.click(TagUi.H.rival) run(2) check(G.mode == "tag" and G.switching, "not before the round is over")
			for _ = 1, 60 * 60 do run(1) if G.mode == "lobby" then break end end check(G.mode == "lobby", "then back") for _ = 1, 60 * 20 do run(1) if G.screen == "vote" then break end end check(G.screen == "vote" and not match().bot, "and into a match with them", G.screen)
			Ui.press("leavematch") run(10) R.signal("Players.PlayerRemoving"):Fire(rival) rival.Parent = nil run(120) G:home() run(5)
		else
			local tot = data().char.total local coins, stars = data().coins, data().season.stars
			for _ = 1, 60 * 120 do run(1) if G.match.state == "results" then break end end run(100) check(G.screen == "podium" and G.xp and G.xp.bot, "results", G.screen)
			check(G.xp.xp == math.floor(G.xp.sum * .25 + .5) and data().char.total == tot + G.xp.xp and data().coins == coins + G.xp.coins and G.xp.coins <= 30, "a quarter of the XP and coins", G.xp.xp, G.xp.sum, G.xp.coins) check(data().season.stars == stars and data().wins == w and data().day.won == first, "no win on the boards, no daily bonus, no stars")
			check(find("rematch") and words():find("25%%"), "said on the page") Ui.press("leavematch") run(60) check(G.mode == "lobby", "home")
		end
	end
elseif mode == "places" then
	for _, k in {"quick", "char", "shop", "season", "levels", "cont"} do check(TagUi.H[k].Visible, "lobby button", k) end
	-- visible from the spawn: the sign, the beam and the path
	local sign, light = false, false for _, b in R.game.Workspace:GetDescendants() do if b:IsA("TextLabel") and b.Text:find("LEVELS 1%-100") then sign = true end end check(sign, "LEVELS 1-100") check(#Lobby.PATH > 3, "a glowing path")
	set(function(d) d.unlocked = 37 end) G.save.unlocked = 37 G.save.settings.all = false run(2)
	R.click(TagUi.H.levels) run(1) check(G.screen == "levels" and find("level:37").Active and G.page == 4, "LEVELS opens on the page of the next level", G.screen, G.page) if find("level:38") then check(not find("level:38").Active, "locked") end press("level:35") check(G.mode == "level" and G.lv.n == 35 and G.screen == "play", "straight to a level")
	run(20) Ui.press("side", "lobby") check(G.mode == "lobby", "Return to Lobby on the screen") R.click(TagUi.H.cont) check(G.mode == "level" and G.lv.n == 37, "Continue: the highest unlocked", G.lv.n) run(10) G:go("pause") check(find("menu").Text:find("RETURN TO LOBBY"), "in the pause menu") press("menu") check(G.mode == "lobby", "back in the lobby")
	Ui.press("levels") Ui.press("continue") check(G.lv.n == 37, "Continue on the level page") G:home() run(5) for _, q in {{"L", "levels"}, {"J", "season"}} do R.key(q[1], true) run(2) R.key(q[1], false) check(G.screen == q[2], "key " .. q[1], G.screen) Ui.press("back") run(2) end R.key("Y", true) run(2) R.key("Y", false) check(G.mode == "level" and G.lv.n == 37, "key Y") G:home() run(5)
	-- never out of a tag match
	ask(me, "bot", "easy") run(5) check(G.mode == "tag" and G.screen == "vote" or G.screen == "vote", "in a match", G.screen)
	for _ = 1, 2 do for _, q in {{"levels"}, {"continue"}, {"level", 3}, {"season"}, {"shop"}, {"skiplevel"}} do pcall(Ui.press, q[1], q[2]) run(1) check(G.match and match() and G.mode ~= "level", "no teleport out of a match", q[1], G.mode) end G:play(5) check(G.mode ~= "level", "not that way either") Ui.press("vote", 1) for _ = 1, 60 * 20 do run(1) if G.match.state == "play" then break end end end
	Rem.Run:FireServer("start", 3) check(R.profiles.p1 and match(), "the server refuses too") Ui.press("leavematch") run(30) check(G.mode == "lobby", "leaving is always possible")
elseif mode == "fit" then
	-- the way back is on the screen on every size, on every page, with room for a finger
	for _, v in {V2.new(1920, 1080), V2.new(1280, 720), V2.new(3440, 1440), V2.new(1024, 768), V2.new(768, 1024), V2.new(844, 390), V2.new(667, 375), V2.new(568, 320), V2.new(390, 844), V2.new(360, 640), V2.new(320, 568)} do
		W.view = v R.signal("Camera:ViewportSize"):Fire()
		for _, path in {{"levels"}, {"settings"}, {"custom"}, {"controls"}, {"shop"}, {"shop", "tab:forever"}, {"shop", "tab:effects"}, {"shop", "tab:tag"}, {"char"}, {"season"}, {"season", "pass"}, {"bot"}} do
			G:home() run(1) for _, p in path do local a, b = p:match("^(%a+):?(.*)$") Ui.press(a, if b ~= "" then b else nil) end run(1)
			local b = find("back") check(b and b.Parent.Name == "Foot" and b.Parent.Visible, "a fixed Back button", path[#path], v) if not b then continue end
			local f = b.Parent local page for _, c in f.Parent:GetChildren() do if c:IsA("ScrollingFrame") then page = c end end
			local pad, x, top = f:FindFirstChildOfClass("UIPadding"), 0, 0
			local H, WW = f.Size.Y.Offset, f.Size.X.Scale * v.X for _, c in f:GetChildren() do if c:IsA("TextButton") then x += c.Size.X.Offset + c.Size.X.Scale * (WW - pad.PaddingLeft.Offset - pad.PaddingRight.Offset) + 6 * Ui.s top = math.max(top, c.Size.Y.Offset) end end
			check(f.Position.Y.Scale == 1 and f.Position.Y.Offset <= 0 and f.AnchorPoint.Y == 1 and top + pad.PaddingTop.Offset + pad.PaddingBottom.Offset <= H + 1, "whole height on the screen", path[#path], v, top, H) check(x - 6 * Ui.s + pad.PaddingLeft.Offset + pad.PaddingRight.Offset <= WW + 1, "whole width on the screen", path[#path], v, x, WW)
			local bottom = page.Position.Y.Scale * v.Y + page.Size.Y.Scale * v.Y + page.Size.Y.Offset check(bottom <= v.Y - H + 1, "the page ends above it", path[#path], v, bottom) check(top >= 22, "big enough to press", v, top)
			for _, l in me.PlayerGui.SkybreakMenu:GetDescendants() do if l:IsA("TextButton") or l:IsA("TextLabel") then check(not l.Text:find("🪽") and not l.Text:find("🪙"), "no broken icons", l.Text) end end
			Ui.press("back")
		end
	end
	check(not call("robux", "season:1").ok and not call("robux", "product:reset").ok and not call("robux", "tag:freeze").ok and not call("robux", "product:map").ok and #R.windows == 0, "ids of 0 sell nothing")
end
print("more " .. mode, n, "checks,", bad, "bad")
process.exit(if bad > 0 then 1 else 0)
