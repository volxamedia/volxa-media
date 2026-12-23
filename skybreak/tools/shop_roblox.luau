-- The shop, coins and trail effects in the real scripts from SKYBREAK.rbxl, against a stand-in for Roblox's purchases.
-- lune run tools/shop_roblox.luau buy|leave|coins|move|look|soon. Called by test_roblox.py.
local process, roblox, serde = require("@lune/process"), require("@lune/roblox"), require("@lune/serde")
local R = require("./fake_roblox")
local W, Enum, V3, V2 = R.world, roblox.Enum, roblox.Vector3, roblox.Vector2
local mode, bad, n = process.args[1], 0, 0
local function check(ok, ...) n += 1 if not ok then bad += 1 print("FAIL", ...) end end
R.ids = mode ~= "soon"
R.open("roblox/SKYBREAK.rbxl")
local G = R.G
local RS = R.game:GetService("ReplicatedStorage")
local Sh, Rem, Market = RS.Skybreak, RS.Remotes, R.game:GetService("MarketplaceService")
local Shop, FxC, Ui, ShopUi = R.require(Sh.ShopConfig), R.require(Sh.EffectsConfig), R.require(Sh.Ui), R.require(Sh.ShopUi)
local YES = Enum.ProductPurchaseDecision.PurchaseGranted
local function frames(k, dt) for _ = 1, k do R.frame(dt or 1 / 60) end end
local KEY = "SkybreakProfiles1p1"
local function kept() return serde.decode("json", R.db[KEY])[1].Data end      -- what is stored this moment, without help
local function doc()                             -- the save, once ProfileStore's regular saving has come round
	local p = R.profiles.p1
	if p and p:IsActive() then p:Save() end
	return kept()
end
local function put(f) local q = serde.decode("json", R.db[KEY]) f(q[1].Data, q[1].MetaData) R.db[KEY] = serde.encode("json", q) end      -- change a stored save
local ID = {}
for _, p in Shop.PRODUCTS do ID[p.key] = p.id end
for _, p in FxC.EFFECTS do ID["fx:" .. p.key] = p.id end
local bought = 0
local function pay(key, id)                      -- what Roblox does once the Robux are paid
	bought += 1
	return Market.FakeProcessReceipt({PlayerId = 1, ProductId = ID[key], PurchaseId = id or "buy" .. bought, CurrencySpent = 10}) == YES
end
local function shut(did) R.signal("MarketplaceService.PromptProductPurchaseFinished"):Fire(1, 0, did) end
local function leave() R.signal("Players.PlayerRemoving"):Fire(R.player) end
local function come() R.signal("Players.PlayerAdded"):Fire(R.player) return serde.decode("json", Rem.Load:InvokeServer()) end
local function call(...) return Rem.Shop:InvokeServer(...) end
local function press(k) R.key(k, true) frames(1) R.key(k, false) end
local function stand() frames(40) check(G.p.state == "ground", "standing") end

if mode == "buy" then
	local v
	G.save.settings.all = true Rem.Set:FireServer("settings", {all = true})
	G:play(3) stand()
	check(#R.windows == 0, "nothing opens by itself")
	-- a cancelled purchase
	press("B")
	check(#R.windows == 1 and R.windows[1][2] == ID.speed and G.hold, "B opens the Speed Boost window and freezes the run")
	local t = G.p.time
	frames(30)
	check(G.p.time == t, "frozen while the window is open")
	shut(false)
	check(not G.hold and G.shop.boosts.speed == 0 and next(doc().receipts) == nil, "cancelled: nothing given, run goes on")
	frames(70)
	press("N")
	check(#R.windows == 2 and R.windows[2][2] == ID.skip, "N opens the Skip window")
	R.key("P", true) R.key("P", false)
	check(not G.hold and G.screen == "play", "P goes on without waiting for the window")
	-- boosts
	frames(70)
	press("B")
	check(pay("speed", "A1"), "speed granted")
	shut(true)
	check(G.p.sm == 1.5 and G.shop.boosts.speed == 300 and kept().receipts.A1 == "speed" and kept().boosts.speed == 300, "works at once, saved with its receipt")
	check(pay("speed", "A1") and G.shop.boosts.speed <= 300 and doc().boosts.speed == 300, "the same receipt again gives nothing more")
	check(pay("speed") and G.shop.boosts.speed > 590 and G.p.sm == 1.5, "a second one adds time, not power")
	frames(60)
	local left = G.shop.boosts.speed
	check(left < 600 and left > 597, "the timer runs while playing", left)
	G:go("pause") frames(600)
	v = call("equip", "")
	check(math.abs(v.view.boosts.speed - left) < .2 and math.abs(G.shop.boosts.speed - v.view.boosts.speed) < .2, "stops in menus, on both sides", left, v.view.boosts.speed)
	Ui.press("menu") frames(600)
	check(math.abs(call("equip", "").view.boosts.speed - left) < .3, "stops in the main menu")
	G:play(3) stand()
	check(pay("jump") and math.abs(G.p.jm ^ 2 - 1.5) < 1e-9 and pay("air") and G.p.djump == 2, "super jump and extra air jump work at once")
	check(pay("coins") and G.shop.boosts.coins == 900, "2x coins")
	check(pay("bundle") and G.shop.boosts.coins > 1799 and G.shop.boosts.jump > 599 and G.shop.boosts.speed > 890, "bundle adds all three")
	-- shield
	check(pay("shield") and G.shop.shields == 3 and pay("shield") and G.shop.shields == 6, "shields add up")
	local spot = G.spot
	check(spot, "a safe platform is remembered")
	local deaths = G.p.deaths
	G.p.z -= 40
	frames(5)
	check(G.p.deaths == deaths and G.shop.shields == 5 and G.p.dead <= 0 and (V3.new(G.p.x, G.p.y, G.p.z) - V3.new(table.unpack(spot.pos))).Magnitude < 1.6, "a fall costs a shield, not a death")
	check(call("equip", "").view.shields == 5, "the server counts it")
	G.p.safe_t = 0
	G.p:die("hazard") frames(1)
	check(G.p.deaths == deaths and G.shop.shields == 4 and G.p.safe_t > 1, "a laser too, with a moment of safety")
	-- a placed checkpoint
	stand()
	check(pay("flag") and G.p.own and call("equip", "").view.flags == 0, "bought on safe ground: placed at once")
	G.shop.shields = 0
	local own = G.p.own.pos
	G.p.x += 3 G.p:die("fall") frames(30)
	check((V3.new(G.p.x, G.p.y, 0) - V3.new(own[1], own[2], 0)).Magnitude < .5, "respawns at it")
	press("R")
	check((V3.new(G.p.x, G.p.y, 0) - V3.new(own[1], own[2], 0)).Magnitude < .5, "R goes to it too")
	G.p.state = "air" G.p.ground = nil G.p.z += 3
	pay("flag")
	check(call("equip", "").view.flags == 1, "bought in the air: kept to place later")
	frames(70)
	press("V")
	check(call("equip", "").view.flags == 0, "V places it")
	-- a finish with help: progress yes, records no
	W.clock += 90 call("equip", "")
	Rem.Finish:FireServer(3, 60, false, 0, "[[1]]", 0, 1)
	check(doc().best["3"] == nil and doc().done["3"] and R.db["SkybreakGhost11_3"] == nil, "helped run: finished, but no best time and no ghost")
	-- skip
	local coins = doc().coins
	G:play(4) frames(10)
	check(pay("skip") and G.lv.n == 5 and G.screen == "play" and doc().coins == coins and doc().best["4"] == nil and not doc().done["4"], "skip: next level, no coins, no best time")
	Ui.press("menu")
	check(pay("skip") and G.shop.skips == 1 and G.mode == "lobby", "skip bought in the lobby is kept")
	G:play(100) frames(10)
	press("N")
	check(G.lv.n == 100 and G.shop.skips == 1 and not ShopUi.H.b_skip.Visible, "level 100 cannot be skipped, its button is hidden")
	check(call("skip", "").ok == false and call("robux", "product:skip").ok == false, "nor by asking the server")
	G:play(7) frames(10)
	local seen = #R.windows
	press("N")
	check(G.lv.n == 8 and G.shop.skips == 0 and #R.windows == seen, "a free skip is used without a purchase window")
	-- passes
	R.owned["1:" .. Shop.PASSES[1].id] = nil
	R.signal("MarketplaceService.PromptGamePassPurchaseFinished"):Fire(R.player, Shop.PASSES[1].id, true)
	check(not G.shop.pass.speed, "a claimed pass that Roblox does not confirm is not given")
	W.clock += 2
	for _, p in Shop.PASSES do
		check(call("robux", "pass:" .. p.key).ok, "pass window " .. p.key) W.clock += 2
		R.signal("MarketplaceService.PromptGamePassPurchaseFinished"):Fire(R.player, p.id, false)
		check(not G.shop.pass[p.key], "cancelled pass " .. p.key)
		R.owned["1:" .. p.id] = true
		R.signal("MarketplaceService.PromptGamePassPurchaseFinished"):Fire(R.player, p.id, true)
		check(G.shop.pass[p.key], "pass works at once " .. p.key)
		check(not call("robux", "pass:" .. p.key).ok, "cannot buy a pass twice") W.clock += 2
	end
	check(R.player:GetAttribute("VIP") and G.shop.fxOn == "royal" and R.player:GetAttribute("Effect") == "royal", "VIP name and trail")
	check(not call("robux", "product:speed").ok, "no boost for sale to someone who has it forever") W.clock += 2
	local had = call("equip", "royal").view.boosts.jump
	leave() W.clock += 500 v = come()
	check(v.shop.pass.speed and v.shop.pass.coins and v.shop.pass.vip and v.shop.fxOn == "royal", "passes are checked on joining")
	check(had > 60 and math.abs(v.shop.boosts.jump - had) < .1, "boost time left is saved", had, v.shop.boosts.jump)
	G:take(v.shop) G:play(2) frames(5)
	check(G.p.sm == 1.5, "permanent speed")
	Ui.press("speed") check(G.p.sm == 1.5 and G.shop.boosts.speed > 0, "a bought boost still runs with the switch off")
	G.shop.boosts.speed = 0 G:power() check(G.p.sm == 1, "switched off") Ui.press("speed") check(G.p.sm == 1.5, "and on")
	-- after five deaths the button glows, and nothing else happens
	G:play(2) frames(20)
	seen = #R.windows
	G.shop.shields = 0
	for _ = 1, 5 do G.p.dead = 0 G.p:die("fall") frames(40) end
	check(G.fails == 5 and #R.windows == seen and G.screen == "play", "five deaths open nothing")
	local lo, hi = 9, 0
	for _ = 1, 200 do frames(1) local t = ShopUi.H.line_skip.Thickness lo, hi = math.min(lo, t), math.max(hi, t) end
	check(hi - lo > 2, "the Skip button glows softly")
	-- odd receipts and requests
	check(Market.FakeProcessReceipt({PlayerId = 1, ProductId = 5, PurchaseId = "odd"}) ~= YES, "unknown product")
	for _, a in {{"robux", "x"}, {"robux", "product:none"}, {"coins", "none"}, {"equip", "dragon"}, {"grant", "speed"}, {"flag", ""}, {"robux", 5}, {}} do check(not call(table.unpack(a)).ok, "nonsense request", a[1], a[2]) W.clock += 2 end
elseif mode == "leave" then
	-- every kind of trouble while a purchase is on its way. Tasks can really wait here
	local before = doc()
	R.dbFailWrites = true
	local got
	local co = coroutine.create(function() got = pay("speed", "L1") end)      -- the server keeps trying for a while before it gives up
	assert(coroutine.resume(co))
	for _ = 1, 900 do if coroutine.status(co) == "dead" then break end W.clock += 1 R.turn() end
	check(coroutine.status(co) == "dead" and got == false and kept().receipts.L1 == nil, "could not save: Roblox is not told that it was granted")
	R.dbFailWrites = false
	check(pay("speed", "L1") and pay("speed", "L1") and kept().boosts.speed == 300, "granted once when Roblox asks again")
	local here = R.player
	local function gone() leave() here.Parent = nil end
	local function back() here.Parent = R.game:GetService("Players") return come() end
	gone()
	check(not pay("skip", "L2"), "gone before the receipt: Roblox is told to ask again")
	local v = back()
	check(pay("skip", "L2") and kept().skips == 1 and v.shop.boosts.speed == 300, "granted on the next visit, as a free skip")
	-- leaving in the middle of the save, before and after it lands
	for _, when in {"before", "after"} do
		local tasks = {}
		local waiting = {}                         -- every thread that sleeps, those inside ProfileStore too
		local main = coroutine.running()
		local function rest() if coroutine.running() ~= main then table.insert(waiting, coroutine.running()) coroutine.yield() end end
		local function go(f) local c = coroutine.create(f) table.insert(tasks, c) local ok, e = coroutine.resume(c) check(ok, e) end
		R.sleep = function(t) rest() return t end
		R.pause = function(w) if w == when then rest() end end
		local id, granted = "M" .. when, nil
		local had = doc().flags
		go(function() granted = pay("flag", id) end)      -- the save has started...
		go(function() gone() end)                  -- ...and the player leaves
		for _ = 1, 900 do
			local l = waiting
			waiting = {}
			W.clock += .1
			for _, c in l do if coroutine.status(c) == "suspended" then local ok, e = coroutine.resume(c) check(ok, e) end end
			R.signal("RunService.Heartbeat"):Fire(.1)
		end
		for _, c in tasks do check(coroutine.status(c) == "dead", "finished", when) end
		R.sleep, R.pause = nil, nil
		local d = kept()
		check(granted == (d.receipts[id] ~= nil) and d.flags == had + (if granted then 1 else 0), "granted exactly when saved, " .. when, granted, d.flags)
		check(serde.decode("json", R.db[KEY])[1].MetaData.ActiveSession == nil, "the save is let go")
		back()
		check(pay("flag", id) and doc().flags == had + 1, "and never twice, " .. when)
	end
	-- a save taken over by another server: this one must not write over it
	local function hold(t) put(function(d, m) d.coins = 777 m.ActiveSession = {77, "elsewhere", "other"} m.LastUpdate = t end) end
	hold(math.floor(1e6 + W.clock))
	check(not pay("speed", "L9") and kept().coins == 777, "newer save elsewhere: no write, no grant")
	gone()
	check(kept().coins == 777, "nor on leaving")
	hold(1e6 + W.clock - 9000)
	v = back()
	check(v.safe and v.shop.coins == 777, "a crashed server's hold runs out")
	check(pay("speed", "L9"), "and the purchase arrives")
	-- data stores down on joining: shop shut, nothing lost
	gone()
	local was = kept()
	R.dbFail = true
	v = back()
	check(not v.safe and not call("robux", "product:speed").ok and not pay("speed", "L10"), "no save loaded: shop shut")
	check(v.shop.why == "loading", "and says why", v.shop.why)
	W.clock += 5
	gone()
	R.dbFail = false R.turn()
	check(kept().coins == was.coins and kept().boosts.speed == was.boosts.speed and kept().receipts.L10 == nil, "and the old save survives")
	-- two servers' worth of leaving and joining keeps every receipt
	back()
	check(pay("speed", "L10") and doc().receipts.L1 and doc().receipts.L2 and doc().receipts.Mbefore and doc().receipts.L9, "receipts stay")
	-- down for a while, then back: the shop opens in the same visit, with everything in it
	gone() R.dbFail = true v = back() check(not v.safe, "down again")
	R.dbFail = false R.turn()
	check(G.safe and G.shop.safe and G.shop.coins == was.coins and call("equip", "").ok and pay("speed", "L11"), "the shop opens by itself once the save is in")
	-- pass service down on joining
	R.passFail = true gone() v = back() R.passFail = false
	check(v.safe and not v.shop.pass.vip, "passes unknown: the game still runs")
elseif mode == "coins" then
	local Score, Index = R.require(Sh.Score), serde.decode("json", R.require(Sh.Index))
	local function run(l, t, gem, style, combo, deaths, wait)
		Rem.Run:FireServer("start", l)
		W.clock += wait or t + 1
		Rem.Finish:FireServer(l, t, gem, style, nil, combo, deaths)
		local q
		for i = #R.heard, 1, -1 do if R.heard[i][3] == "result" then q = R.heard[i][5] break end end
		return q and q.points
	end
	W.clock += 100
	-- ranks
	local T = Index.levels[1].times
	for _, q in {{T[1] * .9, 3000, 12, 0, true, 1}, {T[1], 1200, 5, 0, false, 2}, {T[3], 300, 2, 1, false, 3}, {T[4] * 2, 0, 0, 5, false, 4}} do
		check(Score.points(T, q[1], q[2], q[3], q[4], q[5]).rank == q[6], "rank " .. q[6], Score.points(T, q[1], q[2], q[3], q[4], q[5]).total)
	end
	local last = 1e9
	for t = 1, T[4] * 3, .5 do local p = Score.points(T, t, 0, 0, 0, false).time check(p <= last and p >= 300, "slower is never better") last = p end
	-- first finish, replay, shard
	local p = run(1, T[4] * 2, true, 0, 0, 5)
	check(p and p.rank == 4 and p.first and p.coins == 22 * 2 + 25 and doc().coins == 69, "first finish: double, and the shard", p and p.coins)
	p = run(1, T[4] * 2, true, 0, 0, 5)
	check(p.coins == 11 and doc().coins == 80, "replay: half, no second shard", p.coins)
	check(pay("coins"), "2x")
	p = run(2, Index.levels[2].times[4] * 2, false, 0, 0, 9)
	check(p.coins == 24 * 2 * 2 and doc().coins == 176, "2x coins", p.coins)
	-- impossible claims
	local c = doc().coins
	for _, q in {{3, 2, false, 0, 0, 0, 60}, {3, 50, false, 9e6, 10, 0}, {3, 50, false, 500, 0, 0}, {3, 50, false, 500, 900, 0}, {3, 50, false, 0, 0, -1}, {3, 50, false, 0, 0, .5}, {3, 60, false, 0, 0, 0, 20}, {80, 200, false, 0, 0, 0},
		{3, 0 / 0, false, 0, 0, 0, 60}, {3, "60", false, 0, 0, 0, 60}} do
		check(run(table.unpack(q, 1, 7)) == nil and call("equip", "").view.coins == c, "refused", q[1], q[2], q[4], q[5])
	end
	Rem.Run:FireServer("leave") Rem.Finish:FireServer(3, 60, false, 0, nil, 0, 0)
	W.clock += 60 Rem.Run:FireServer("start", 3) Rem.Run:FireServer("play", false) W.clock += 60 Rem.Finish:FireServer(3, 50, false, 0, nil, 0, 0)
	check(doc().coins == c and not doc().done["3"], "no run, or a run that was paused all along, pays nothing")
	-- buying with coins
	check(not call("coins", "neon").ok and call("coins", "neon").why:find(tostring(250 - c)), "says how many are missing", call("coins", "neon").why)
	local function rich(x)                        -- a save with coins in it
		leave() put(function(d) d.coins = x end) G:take(come().shop)
	end
	rich(250)
	local v = call("coins", "neon")
	check(v.ok and v.view.coins == 0 and v.view.fxOn == "neon" and doc().coins == 0 and doc().fx[1] == "neon", "bought, paid, equipped, saved")
	rich(20000)
	check(not call("coins", "neon").ok and not call("coins", "royal").ok and doc().coins == 20000, "not twice, and VIP's is not for coins")
	check(not call("equip", "dragon").ok, "cannot equip what you do not own")
	-- with Robux
	for _, e in FxC.EFFECTS do
		if e.rarity ~= "vip" and e.rarity ~= "season" and e.key ~= "neon" then
			W.clock += 2
			check(call("robux", "fx:" .. e.key).ok and R.windows[#R.windows][2] == e.id, "window " .. e.key)
			check(pay("fx:" .. e.key, "F" .. e.key) and kept().fxOn == e.key and R.player:GetAttribute("Effect") == e.key, "bought " .. e.key)
			check(pay("fx:" .. e.key, "F" .. e.key), "same receipt")
			W.clock += 2
			check(not call("robux", "fx:" .. e.key).ok, "already owned: no window " .. e.key)
		end
	end
	check(#doc().fx == 16 and doc().coins == 20000, "sixteen effects, each once", #doc().fx, doc().coins)
	check(pay("fx:dragon", "twice") and doc().coins == 30000 and #doc().fx == 16, "a duplicate that slips through becomes its coin price")
	check(pay("fx:dragon", "twice") and doc().coins == 30000, "also only once")
	check(call("equip", "smoke").ok and call("equip", "").ok and call("equip", "phoenix").ok, "equip and unequip")
	leave() v = come()
	check(v.shop.fxOn == "phoenix" and #v.shop.fx == 16 and v.shop.coins == 30000, "all still there after rejoining")
	-- the results screen: counts up, pays, shows
	G:take(v.shop) G:play(1)
	W.clock += 60 frames(60)
	G.p.finished = true G.p.time = T[2] G.p:ev("finish") frames(2)
	check(G.screen == "results" and G.result.points and Ui.sum, "results show", G.screen)
	frames(240)
	check(Ui.sum.total.Text:find("SCORE " .. G.result.points.total) and Ui.sum.coins.Text:find("+" .. G.result.points.coins, 1, true), "score counts up and turns into coins", Ui.sum.total.Text, Ui.sum.coins.Text)
	-- an old save from before the shop
	leave() R.db[KEY] = nil
	R.db.SkybreakSave1p1 = serde.encode("json", {{unlocked = 9, last = 9, best = {["1"] = 40}, gems = {1}, score = {}, jacket = 1, trail = 1, settings = {mouse = 2}}})
	v = come()
	check(v.d.unlocked == 9 and v.d.done["1"] and v.shop.coins == 0 and v.d.settings.mouse == 2, "older saves carry over")
elseif mode == "move" then
	-- boosts in every way of moving. Same moves with and without, straight in the movement code
	local S = R.require(Sh.Sim)
	local function lab(extra, rails, anchors)
		local boxes = {S.Box.new("floor", 0, 0, -1, 400, 400, 1)}
		for _, b in extra or {} do table.insert(boxes, b) end
		local far = {pos = {0, 0, 0}, yaw = 0, r = 2}
		return S.World.new({n = 100, boxes = boxes, rails = rails or {}, anchors = anchors or {}, path = {{-390, 0, 0}, {390, 0, 0}}, cps = {far}, finish = {390, 390, 0}})
	end
	local function go(w, set, steps, drive)
		local p, i = S.Player.new(w), S.Inp.new()
		for k, v in set do p[k] = v end
		p.djump = 1 + p.extra
		for t = 1, steps do i:clear() drive(p, i, t) p:step(i) end
		return p
	end
	local J = math.sqrt(1.5)
	local function both(what, want, tol, w, f) local a, b = f({}, w()), f({sm = 1.5, jm = J}, w()) check(math.abs(b / a - want) < tol, what, a, b, b / a) end
	local function peak(from, act) return function(set, w)
		local top = -9
		go(w, set, 200, function(p, i, t) from(p, i, t) if act then act(p, i, t) end top = math.max(top, p.z) end)
		return top - .9
	end end
	local function run(p, i) i.wx, i.sprint, i.held = 1, true, true end
	both("sprint", 1.5, .01, lab, function(s, w) return go(w, s, 100, run):speed() end)
	both("jump height", 1.5, .03, lab, peak(run, function(p, i, t) i.jump = t == 40 end))
	both("double jump height", 1.5, .06, lab, peak(run, function(p, i, t) i.jump = t == 40 or t == 40 + math.floor(23 * p.jm) end))
	both("slide jump height", 1.5, .06, lab, peak(run, function(p, i, t) i.slide, i.slide_held, i.jump = t == 40, t >= 40 and t < 50, t == 50 end))
	both("dash", 1.5, .1, lab, function(s, w) local x p = go(w, s, 64, function(p, i, t) run(p, i) i.jump, i.dash = t == 40, t == 52 if t == 52 then x = p.x end end) return p.x - x end)
	both("wall run", 1.5, .06, function() return lab({S.Box.new("wall", 190, 1.4, 6, 200, .5, 8)}) end, function(s, w)
		local v = 0 go(w, s, 90, function(p, i, t) run(p, i) if t < 60 then i.wy = .25 end i.jump = t == 40 if p.state == "wall" then v = p:speed() end end) return v end)
	local rail = function(h) return function() return lab(nil, {S.Rail.new({{-5, 0, h}, {300, 0, h}}, -1, h > 1)}) end end
	both("rail", 1.5, .12, rail(.6), function(s, w) local v = 0 go(w, s, 160, function(p, i, t) run(p, i) i.jump = t == 25 if p.state == "rail" then v = p:speed() end end) return v end)
	both("monkey bars", 1.5, .06, rail(3), function(s, w) local v = 0 go(w, s, 260, function(p, i, t) run(p, i) i.jump = t == 25 if p.state == "bars" then v = p:speed() end end) return v end)
	both("climbing", 1.5, .12, function() return lab({S.Box.new("climb", 12, 0, 40, 1, 5, 40)}) end, function(s, w) local v = 0 go(w, s, 170, function(p, i) run(p, i) if p.state == "scale" then v = p.vu end end) return v end)
	both("slam bounce", 1.5, .1, lab, function(s, w) local v = 0 go(w, s, 200, function(p, i, t) run(p, i) i.jump = t == 40 if t == 41 then p.z, p.vu, p.apex = 9, 0, 9 end i.slide = t == 60 if p.state == "air" and t > 60 then v = math.max(v, p.vu) end end) return v ^ 2 end)
	local swing = function(s) local far = 0 go(lab(nil, nil, {{14, 0, 12}}), s, 170, function(p, i, t) run(p, i) i.ax, i.jump, i.grap = 1, t == 30, t >= 40 and t < 90 if p.state == "swing" then far = math.max(far, math.sqrt(p:speed() ^ 2 + p.vu ^ 2)) end end) return far end
	check(swing({sm = 1.5, jm = J}) > swing({}) * 1.1, "grapple", swing({}), swing({sm = 1.5, jm = J}))
	local shaft = function() return lab({S.Box.new("wall", 0, 2, 20, 30, .5, 20), S.Box.new("wall", 0, -2, 20, 30, .5, 20)}) end
	local climb = function(set, w) return peak(function(p, i, t) i.held, i.wy = true, 1 if p.wn then i.wy = -p.wn[2] end i.jump = t == 20 or t > 30 and p.wall_coy > 0 and t % 14 == 0 end)(set, w) end
	check(climb({jm = J, sm = 1.5}, shaft()) > climb({}, shaft()) * 1.1, "wall jumps", climb({}, shaft()), climb({jm = J, sm = 1.5}, shaft()))
	local p = go(lab(), {extra = 1}, 70, function(p, i, t) i.held = true i.jump = t == 20 or t == 32 or t == 44 or t == 56 end)
	local ups = 0 for _, e in p.events do if e[1] == "djump" then ups += 1 end end
	check(ups == 2, "extra air jump: two in the air, never three", ups)
	p = go(lab(), {}, 70, function(p, i, t) i.held = true i.jump = t == 20 or t == 32 or t == 44 or t == 56 end)
	ups = 0 for _, e in p.events do if e[1] == "djump" then ups += 1 end end
	check(ups == 1, "without it: one", ups)
	-- the server's time check allows for a boost, and only for a boost
	W.clock += 100
	local T = serde.decode("json", R.require(Sh.Index)).levels[1].times
	local function quick() Rem.Run:FireServer("start", 1) W.clock += T[1] Rem.Finish:FireServer(1, T[1] * .4, false, 0, nil, 0, 0) return doc().done["1"] == true end
	check(not quick(), "too quick without a boost")
	pay("speed")
	check(quick() and doc().best["1"] == nil, "the same time with a boost is believed, and is no record")
	-- shields bring you back to a spot that does not kill, all over the course: every checkpoint platform of every tenth level
	for l = 5, 95, 10 do
		G.save.settings.all = true Rem.Set:FireServer("settings", {all = true})
		G:play(l) frames(30)
		for c = 0, #G.lv.cps - 1 do
			G.p.cp = c G.p:spawn() G.spot = nil G.p.safe_t = 0 frames(50)
			G.shop.shields = 5
			local d = G.p.deaths
			G.p.vx, G.p.vy, G.p.z = 0, 0, G.p.z - 60 frames(2)
			check(G.p.dead <= 0 and G.p.deaths == d, "shield", l, c)
			frames(150)
			check(G.p.deaths == d and (G.p.state == "ground" or G.lv.chase), "safe after a shield", l, c, G.p.state, G.p.why)
		end
	end
elseif mode == "look" then
	-- every effect at every detail: right size, right place, quick enough
	local Effects = R.require(Sh.Effects)
	local stage = R.game.Workspace.Stage
	local bones = {}
	for i = 1, 15 do bones[i] = {roblox.CFrame.new(0, 1500, 0), V3.new(1, 1, 1)} end
	local worst, most, seen = 0, 0, {}
	W.keep = true
	for _, e in FxC.EFFECTS do
		local sig
		for _, detail in {1, .5, .2} do
			local f = Effects.new(e.key, stage, detail)
			local x, len = 0, {}
			local t0, k = os.clock(), 0
			local function drive(v, flow, state, wall)
				for i = 1, 90 do
					x += v / 60
					k += 1
					local s = {pos = V3.new(x, 1500, 0), dir = V3.new(1, 0, 0), up = V3.new(0, 1, 0), v = v, k = math.clamp((v - 12) / 42, 0, 1), flow = flow, state = state, wall = wall, on = true, reach = 13, cam = V3.new(x - 17, 1505, 0), body = function() return bones end}
					f:update(1 / 60, s)
					if i == 30 and state == "ground" then f:event("dash", s) f:event("djump", s) f:event("land", s, 9) f:event("slamhit", s, 5) f:event("flow", s) end
					if i == 85 then                      -- well after any burst: nothing visible past the runner, or up at the camera
						for _, p in f.folder:GetDescendants() do
							if p:IsA("BasePart") and p.Transparency < .95 and p.CFrame.Y < 5000 then
								local d = p.CFrame.Position - s.pos
								if state == "ground" then check(d.X < 1.6 and d.Y - p.Size.Y / 2 < 4 and d.Y < 3.4, "blocks the view ahead", e.key, d) end
								check((p.CFrame.Position - s.cam).Magnitude > 5, "in the camera", e.key, d)
							elseif p:IsA("Trail") then
								check(not p.Enabled or p.Lifetime * v < 13.6, "tail too long", e.key, p.Lifetime * v)
								len[v] = math.max(len[v] or 0, p.Lifetime * v)
							elseif p:IsA("ParticleEmitter") then check(p.Lifetime.Max * v < 13.6 and p.Rate < 110, "particles reach the camera", e.key) end
						end
					end
				end
			end
			drive(20, false, "ground") drive(50, false, "ground") drive(50, true, "ground")
			if len[20] then check(len[50] > len[20], "longer when faster", e.key) end
			local rail = f.spark.e
			check(not rail.Enabled, "no rail sparks on the ground") drive(50, false, "rail") check(rail.Enabled, "sparks on rails", e.key)
			drive(40, false, "wall", V3.new(0, 0, 1))
			local marks = 0 for _, m in f.marks do if m.left > 0 then marks += 1 end end
			check(marks >= 3, "marks on walls", e.key, marks)
			local s = {pos = V3.new(x, 1500, 0), dir = V3.new(1, 0, 0), up = V3.new(0, 1, 0), v = 0, k = 0, state = "ground", on = true, reach = 13, body = function() return bones end}
			f:finish(s) check((f.fin ~= nil) == (e.rarity == "legendary"), "finish show", e.key)
			for _ = 1, 240 do f:update(1 / 60, s) end
			check(f.fin == nil, "and it ends")
			local ms, count = (os.clock() - t0) / k * 1000, f:count()
			if detail == .5 then worst, most = math.max(worst, ms), math.max(most, count) check(count < 110, "light enough for phones", e.key, count) end
			if detail == .2 then check(count < 70, "light enough far away", e.key, count) end
			if detail == 1 then sig = #f.ribbons .. "," .. #f.emitters .. "," .. tostring(f.L.drop ~= nil) .. "," .. tostring(f.L.move ~= nil) .. "," .. tostring(f.L.mark) .. "," .. f.emitters[1].e.Texture check(not seen[sig], "looks like another", e.key) seen[sig] = true end
			f:destroy()
		end
	end
	W.keep = false
	print(string.format("17 effects: at phone detail at most %d objects and %.2f ms a frame in the stand-in", most, worst))
	-- in the real game: preview, try-on, other runners, the setting
	for _, view in {V2.new(1280, 720), V2.new(390, 844)} do
		W.view = view R.signal("Camera:ViewportSize"):Fire()
		G.back = "menu" ShopUi.tab = "effects" G:go("shop")
		for _, e in FxC.EFFECTS do Ui.press("pick", e.key) frames(70) check(G.fxKey == e.key and G.fx, "preview", e.key) end
	end
	Ui.press("try", "dragon") frames(60)
	check(G.screen == "play" and G.fxKey == "dragon" and G.shop.fxOn == "" and #G.shop.fx == 0, "try-on")
	frames(15 * 60)
	check(G.try == nil and G.fxKey == "", "ends after 15 seconds")
	local mates = {}
	for i = 2, 6 do
		local p = roblox.Instance.new("Player") p.Name = "Mate" .. i p.Parent = R.game:GetService("Players") mates[i] = p
		R.signal("Players.PlayerAdded"):Fire(p)
		R.as = p Rem.Run:FireServer("start", 1)
		p:SetAttribute("Effect", ({"fire", "dragon", "hole", "clones", "petals"})[i - 1]) p:SetAttribute("VIP", i == 3)
		R.as = nil
	end
	local Others = R.require(Sh.Others)
	G:play(1)
	local function crowd(secs)
		for k = 1, secs * 10 do
			for i, p in mates do R.as = p Rem.Move:FireServer(G.p.x + k * .1, G.p.y + i, G.p.z, 0, 1, 1 + k // 20 % 9) end
			R.as = nil
			R.signal("RunService.Heartbeat"):Fire(.11)
			frames(6)
		end
	end
	crowd(3)
	local c, fx = 0, 0 for _, o in Others.list do c += 1 if o.fx then fx += 1 end end
	check(c == 5 and fx == 5, "other runners and their effects", c, fx)
	Ui.press("tog", "others") crowd(4) fx = 0 for _, o in Others.list do if o.fx then fx += 1 end end
	check(G.save.settings.others == 0 and fx == 0, "setting hides them", fx)
	Ui.press("tog", "others") crowd(1) for _, o in Others.list do check(o.fx and o.detail == .2, "setting reduces them") end
	R.as = mates[2] Rem.Move:FireServer(0 / 0, 1, 1, 0, 1, 1) Rem.Move:FireServer("x") R.as = nil
	crowd(.2) frames(180)
	check(next(Others.list) == nil, "they go when they leave")
	local m = R.game:GetService("TextChatService").FakeOnIncomingMessage({TextSource = {UserId = 3, FakeUserId = 3}, PrefixText = "Mate3:"})
	check(m and m.PrefixText:find("VIP") and m.PrefixText:find("Mate3"), "VIP chat tag")
elseif mode == "soon" then
	-- as delivered: no ids yet. Everything says so and nothing can be bought
	for _, tab in {"boosts", "forever", "effects"} do
		G.back = "menu" ShopUi.tab = tab G:go("shop")
		for _, b in R.player.PlayerGui.SkybreakMenu:GetDescendants() do if b:IsA("TextButton") then check(not b.Name:find("^robux:") or not b.Active, "not for sale yet", b.Name) end end
	end
	for _, l in {{"product", Shop.PRODUCTS}, {"pass", Shop.PASSES}, {"fx", FxC.EFFECTS}} do for _, p in l[2] do W.clock += 2 local a = call("robux", l[1] .. ":" .. p.key) check(not a.ok and a.why == "Coming soon", "coming soon", p.key) end end
	G:play(1) frames(5)
	check(#R.windows == 0 and not ShopUi.H.b_skip.Visible and not ShopUi.H.b_boost.Visible, "no dead buttons beside the course")
	press("N") press("B") check(#R.windows == 0 and not G.hold, "keys do nothing either")
end
print(n .. " shop checks: " .. mode)
process.exit(if bad > 0 then 1 else 0)
