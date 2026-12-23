--!nocheck
-- Saves each player's progress, pays out coins and handles every purchase. The course itself runs on the player's own
-- device; finishes are checked here for level order, a believable time and a possible score before they are stored.
local Players, DataStores = game:GetService("Players"), game:GetService("DataStoreService")
local HttpService, RS = game:GetService("HttpService"), game:GetService("ReplicatedStorage")
local Market, Run = game:GetService("MarketplaceService"), game:GetService("RunService")
local Shared = RS:WaitForChild("Skybreak")
local Index = HttpService:JSONDecode(require(Shared.Index))
local Levels, Lobby, Leveling = require(Shared.LevelConfig), require(Shared.Lobby), require(script.Parent.Leveling)
local Saves, TagServer, Boards = require(script.Parent.Saves), require(script.Parent.TagServer), require(script.Parent.Boards)
local Season, SeasonConfig, Items = require(script.Parent.Season), require(Shared.SeasonConfig), require(Shared.TagShopConfig)
local Economy, Score, Shop, FxConfig = require(script.Parent.Economy), require(Shared.Score), require(Shared.ShopConfig), require(Shared.EffectsConfig)

local remotes = Instance.new("Folder")
remotes.Name = "Remotes"
local function make(class, name) local r = Instance.new(class) r.Name = name r.Parent = remotes return r end
local Load, Ghost, Finish, Set = make("RemoteFunction", "Load"), make("RemoteFunction", "Ghost"), make("RemoteEvent", "Finish"), make("RemoteEvent", "Set")
local RunEvent, ShopCall, State, Move = make("RemoteEvent", "Run"), make("RemoteFunction", "Shop"), make("RemoteEvent", "State"), make("UnreliableRemoteEvent", "Move")
local TagCall = make("RemoteEvent", "Tag")
remotes.Parent = RS

local ghosts
pcall(function() ghosts = DataStores:GetDataStore("SkybreakGhost1") end)

local SETTINGS = {mouse = {1, .2, 3}, shake = {1, 0, 1.5}, tilt = {1, 0, 1.5}, fov = {1, .8, 1.25}, sfx = {.8, 0, 1}, music = {.6, 0, 1}, big = {1, .7, 1.4},
	quality = {2, 0, 2}, others = {2, 0, 2}, assist = {true}, invert = {false}, avatar = {true}, ghost = {true}, all = {false}, stats = {true}, effects = {1, 0, 1}}
local function fresh()
	local s = {}
	for k, v in SETTINGS do s[k] = v[1] end
	local d = Economy.fresh()
	for k, v in {unlocked = 1, last = 1, best = {}, gems = {}, score = {}, jacket = 1, trail = 1, settings = s, wins = 0, tagged = 0, char = Leveling.fresh(), day = {n = 0, won = false, coins = {}, seen = {}}} do d[k] = v end
	return d
end
local function number(v, lo, hi) return type(v) == "number" and v == v and v >= lo and v <= hi end
local function whole(v, lo, hi) return number(v, lo, hi) and v % 1 == 0 end
local function setting(s, k, v)
	local r = SETTINGS[k]
	if r and type(v) == type(r[1]) and (type(v) == "boolean" or number(v, r[2], r[3])) then s[k] = v end
end
local function deep(t)
	if type(t) ~= "table" then return t end
	local o = {}
	for k, v in t do o[k] = deep(v) end
	return o
end

-- live[player] = {d: the save, safe: may be written, why: what is wrong when it may not ("loading", "studio", "lost"), profile: their ProfileStore session, pass: game passes owned, run: the level being played, ...}
local live, loading = {}, {}
local function retry(f)
	for i = 1, 3 do
		local ok, r = pcall(f)
		if ok then return true, r end
		if i < 3 then task.wait(i) end
	end
	return false
end

-- ------------------------------------------------------------------ saving
-- ProfileStore holds each save for one server at a time and writes it every few minutes; q.d is its live table.
local function save(plr, last)
	local q = live[plr]
	if not q or q.closed or not q.profile then return end
	if last then
		q.closed = true
		q.profile:EndSession()
	elseif q.profile:IsActive() then
		q.dirty = false
		q.profile:Save()
	end
end
local function show(plr, q)
	local d = q.d
	local l = plr:FindFirstChild("leaderstats")
	if not l then
		l = Instance.new("Folder")
		l.Name = "leaderstats"
		for _, n in {"Level", "Wins", "Shards", "Coins"} do
			local v = Instance.new("IntValue")
			v.Name, v.Parent = n, l
		end
		l.Parent = plr
	end
	l.Level.Value, l.Wins.Value, l.Shards.Value, l.Coins.Value = d.char.level, d.wins, #d.gems, d.coins
	if d.fxOn ~= "" and q.passed and not Economy.owns(d, d.fxOn, q.pass) then d.fxOn = "" end
	plr:SetAttribute("Effect", if Economy.EFFECT[d.fxOn] and Economy.owns(d, d.fxOn, q.pass) then d.fxOn else "")
	plr:SetAttribute("VIP", q.pass.vip == true)
	plr:SetAttribute("Char", d.char.level)
	local full = {}                               -- maxed stats show as an aura
	for _, s in Levels.STATS do if d.char.stats[s.key] >= Levels.STAT_MAX then full[#full + 1] = s.key end end
	plr:SetAttribute("Aura", table.concat(full, ","))
	plr:SetAttribute("Wear", HttpService:JSONEncode(d.on))      -- tag cosmetics and season outfits
end

-- ------------------------------------------------------------------ the run: what is being played, and for how long
local function boosting(q) local b = q.d.boosts return b.speed > 0 or b.jump > 0 or b.air > 0 or q.pass.speed and q.d.speedOn end
local function spend(q, s)                       -- s seconds of play use up the boosts
	for k, v in q.d.boosts do if v > 0 then q.d.boosts[k] = math.max(0, v - s) q.dirty = true end end
end
local function tick(q)
	local now = os.clock()
	if q.run and q.run.on then
		local s = now - q.at
		q.run.played += s
		if boosting(q) then q.run.assist = true end
		spend(q, s)
	end
	q.at = now
end
local function view(q)
	local d = q.d
	return {coins = d.coins, fx = table.clone(d.fx), fxOn = d.fxOn, boosts = table.clone(d.boosts), shields = d.shields, flags = d.flags, skips = d.skips, speedOn = d.speedOn,
		own = table.clone(d.own), on = table.clone(d.on), picks = d.picks, resets = d.resets, season = Season.view(d), test = q.why == "studio", why = q.why,
		pass = table.clone(q.pass), safe = q.safe or q.why == "studio", unlocked = d.unlocked,
		char = deep(d.char), wins = d.wins, found = table.clone(Leveling.today(d).coins)}
end
local function push(plr, q, what, info)
	show(plr, q)
	State:FireClient(plr, what, view(q), info)
end
RunEvent.OnServerEvent:Connect(function(plr, what, v)
	local q = live[plr]
	if not q then return end
	tick(q)
	if q.match then return end
	if what == "start" and whole(v, 1, 100) and (v <= q.d.unlocked or q.d.settings.all) then
		q.run = {n = v, played = 0, on = true, assist = false}
		q.d.last = v
		q.dirty = true
		TagServer.quit(plr)
		q.lobby, q.pose = false, nil
	elseif what == "play" and q.run then q.run.on = v == true
	elseif what == "leave" then
		q.run = nil
		if not q.lobby then q.pose = nil end
	end
end)

-- ------------------------------------------------------------------ purchases
local function useSkip(plr, q)
	local r, d = q.run, q.d
	if not r or r.n >= 100 or d.skips < 1 or r.n > d.unlocked and not d.settings.all then return false end
	d.skips -= 1
	if not d.done[tostring(r.n)] then d.skipped[tostring(r.n)] = true end
	if r.n == d.unlocked then d.unlocked = r.n + 1 end
	d.last = r.n + 1
	q.run, q.dirty = nil, true
	push(plr, q, "skip", r.n)
	return true
end
local function visit(plr)                        -- waits until the player's save is in
	while plr.Parent and not live[plr] do task.wait(.05) end
	return live[plr]
end
-- true once the reward and its PurchaseId are stored together
local function receipt(info)
	local reward = Economy.BY_ID[info.ProductId]
	if not reward then warn("SKYBREAK shop: no item has product id " .. tostring(info.ProductId)) return false end
	local plr = Players:GetPlayerByUserId(info.PlayerId)
	local q = plr and visit(plr)
	if not q then return false end               -- gone: Roblox asks again on their next visit
	local id = tostring(info.PurchaseId)
	if q.closed then return false end
	if q.why == "studio" then                     -- a try-out in Studio: the item works, but nothing is saved, so nothing is confirmed
		if not q.d.receipts[id] then
			q.d.receipts[id] = reward
			push(plr, q, "got", {reward = reward, as = Economy.grant(q.d, reward)})
			if reward == "skip" then useSkip(plr, q) elseif reward == "reset" and not q.match then Leveling.reset(q.d) push(plr, q, "view") end
		end
		return false
	end
	if not q.safe then return false end           -- the save is still on its way: Roblox asks again
	local got = "again"
	if not q.d.receipts[id] then                  -- the reward and its PurchaseId go into the save in the same moment
		tick(q)
		got = Economy.grant(q.d, reward)
		q.d.receipts[id] = reward
		if reward == "reset" and not q.match then    -- in a match, or if anything goes wrong: it stays as a free reset
			local ok, done = pcall(Leveling.reset, q.d)
			if ok and done then got = "reset" end
		end
	end
	local kept = Saves.confirm(q.profile, function(d) return type(d) == "table" and type(d.receipts) == "table" and d.receipts[id] ~= nil end)
	if live[plr] ~= q then return kept end
	if got ~= "again" then
		push(plr, q, "got", {reward = reward, as = got})
		if reward == "skip" then useSkip(plr, q) end      -- no level to skip right now: it stays as a free skip
	end
	return kept                                   -- not stored yet: Roblox asks again, and the PurchaseId keeps it from being given twice
end
Market.ProcessReceipt = function(info)
	local ok, done = pcall(receipt, info)
	if not ok then warn("SKYBREAK shop: " .. tostring(done)) end
	return if ok and done then Enum.ProductPurchaseDecision.PurchaseGranted else Enum.ProductPurchaseDecision.NotProcessedYet
end
local function passes(plr, q)
	for id, key in Economy.PASS_ID do
		if not q.pass[key] then
			local ok, has = retry(function() return Market:UserOwnsGamePassAsync(plr.UserId, id) end)
			if ok and has then q.pass[key] = true end
			if not ok then q.unsure = true end
		end
	end
	if not q.unsure then q.passed = true end
end
Market.PromptGamePassPurchaseFinished:Connect(function(plr, id, bought)
	local q, key = live[plr], Economy.PASS_ID[id]
	if not q or not key then return end
	State:FireClient(plr, "closed", view(q), bought)
	if not bought then return end
	for i = 1, 8 do                               -- ask Roblox itself, never the client
		local ok, has = pcall(function() return Market:UserOwnsGamePassAsync(plr.UserId, id) end)
		if ok and has then
			if live[plr] ~= q then return end
			tick(q)
			q.pass[key] = true
			if key == "vip" then q.d.fxOn = "royal" end
			q.dirty = true
			push(plr, q, "got", {reward = "pass:" .. key, as = key})
			return
		end
		task.wait(math.min(i, 4))
	end
end)
Market.PromptProductPurchaseFinished:Connect(function(user, _, bought)
	local plr = Players:GetPlayerByUserId(user)
	local q = plr and live[plr]
	if q then State:FireClient(plr, "closed", view(q), bought) end
end)

local ACT = {}
local function shut(q)                            -- why nothing can be bought right now
	if q.safe or q.why == "studio" then return nil end
	return if q.why == "loading" then "Your save is still loading. The shop opens by itself in a moment" else "Your save is open on another server. Rejoin to go on"
end
function ACT.robux(plr, q, key)                   -- opens the purchase window, only ever because the player pressed a button
	if shut(q) then return false, shut(q) end
	if q.match and not (key == "product:map" and q.match.state == "vote") then return false, "The shop opens again after the match" end
	local kind, k = key:match("^(%a+):([%w_]+)$")
	local item = kind == "product" and Economy.PRODUCT[k] or kind == "pass" and Economy.PASS[k] or kind == "fx" and Economy.EFFECT[k] or kind == "tag" and Items.BY[k] or kind == "season" and SeasonConfig.SEASONS[tonumber(k) or 0] and SeasonConfig.SEASONS[tonumber(k)].pass
	if not item or item.id == 0 then return false, "Coming soon" end
	if kind == "pass" then
		if q.pass[k] then return false, "You already own this" end
		Market:PromptGamePassPurchase(plr, item.id)
		return true
	end
	if kind == "tag" and (item.season or q.d.own[k]) then return false, if item.season then "This comes from the season" else "You already own this" end
	if kind == "season" then
		if tonumber(k) ~= SeasonConfig.ID or not SeasonConfig.running(os.time()) then return false, "This season is over" end
		if q.d.season.pass then return false, "You already have the pass" end
	end
	if k == "reset" then
		if q.d.resets > 0 then return false, "You still have a free reset" end
		if Levels.spent(q.d.char.stats) == 0 then return false, "There are no points to give back" end
	end
	if kind == "fx" and Economy.owns(q.d, k, q.pass) then return false, "You already own this" end
	if (k == "speed" or k == "coins") and kind == "product" and q.pass[k] then return false, "You have this forever" end
	if k == "skip" and q.d.skips > 0 then return false, "You still have a free skip" end
	if k == "skip" and q.run and q.run.n == 100 then return false, "The last level cannot be skipped" end
	Market:PromptProductPurchase(plr, item.id)
	return true
end
function ACT.coins(plr, q, key)
	if shut(q) then return false, shut(q) end
	local ok, why = Economy.buy(q.d, key, q.pass)
	if ok then q.dirty = true task.spawn(save, plr) end
	return ok, why
end
function ACT.equip(_, q, key)
	if key ~= "" and not (Economy.EFFECT[key] and Economy.owns(q.d, key, q.pass)) then return false, "You do not own this yet" end
	q.d.fxOn, q.dirty = key, true
	return true
end
function ACT.wear(_, q, key)                       -- "kind:item", or "kind:" to take it off
	local kind, k = key:match("^(%a+):([%w_]*)$")
	if not kind or not Items.KIND[kind] then return false, "Try again" end
	local ok, why = Economy.wear(q.d, kind, k)
	if ok then q.dirty = true end
	return ok, why
end
function ACT.claim(plr, q, key)                   -- a season reward: "p12", "f5" or "all"
	if shut(q) then return false, shut(q) end
	Season.refresh(q.d)
	local ok, why
	if key == "all" then ok, why = Season.claimAll(q.d) > 0, "Nothing to claim yet" else ok, why = Season.claim(q.d, key) end
	if ok then q.dirty = true task.spawn(save, plr) end
	return ok, why
end
function ACT.skip(plr, q) return useSkip(plr, q), "Start a level first" end
function ACT.flag(_, q)
	if q.d.flags < 1 or not q.run then return false, "No checkpoint to place" end
	q.d.flags -= 1
	q.run.assist, q.dirty = true, true
	return true
end
function ACT.shield(_, q)
	if q.d.shields < 1 or not q.run then return false end
	q.d.shields -= 1
	q.run.assist, q.dirty = true, true
	return true
end
function ACT.speed(_, q)
	if not q.pass.speed then return false, "You do not own this yet" end
	q.d.speedOn, q.dirty = not q.d.speedOn, true
	return true
end
-- character levels: points are only ever spent here
function ACT.upgrade(_, q, key)
	if q.match then return false, "Not during a match" end
	local want = {}
	for n in key:gmatch("[^,]+") do table.insert(want, tonumber(n) or -1) end
	local ok, why = Leveling.spend(q.d.char, want)
	if ok then q.dirty = true end
	return ok, why
end
function ACT.reset(_, q)
	if q.match then return false, "Not during a match" end
	local ok, why = Leveling.reset(q.d)
	if ok then q.dirty = true end
	return ok, why
end
function ACT.found(_, q, key)                     -- a hidden coin in the lobby
	local i = tonumber(key)
	local c, z = i and Lobby.COINS[i], q.pose
	if not c or not q.lobby or not z or (z[2] - c[1]) ^ 2 + (z[3] - c[2]) ^ 2 + (z[4] - c[3]) ^ 2 > 25 then return false, "Come closer" end
	local day = Leveling.today(q.d)
	if day.coins[tostring(i)] then return false, "Already found today" end
	day.coins[tostring(i)] = true
	q.d.coins += Lobby.COIN_VALUE
	Season.did(q.d, "coin", 1)
	q.dirty = true
	return true
end
ShopCall.OnServerInvoke = function(plr, act, key)
	local q = live[plr]
	if not q or not ACT[act] or type(key) ~= "string" or #key > 40 then return {ok = false, why = "Try again in a moment"} end
	if act == "robux" then
		if os.clock() - (q.prompted or -9) < 1 then return {ok = false, why = "One moment"} end
		q.prompted = os.clock()
	end
	tick(q)
	local ok, why = ACT[act](plr, q, key)
	show(plr, q)
	return {ok = ok == true, why = if ok then nil else why, view = view(q)}
end

-- ------------------------------------------------------------------ joining and leaving
-- the player's own avatar, always as R15, for the client to pose
local function whole_save(q)                      -- what the client may see of it
	local d = table.clone(q.d)
	d.receipts, d.lock, d.day, d.season = nil, nil, nil, nil
	return d
end
local avatars = Instance.new("Folder")
avatars.Name, avatars.Parent = "Avatars", RS
local function dress(plr)
	local ok, m = pcall(function()
		return Players:CreateHumanoidModelFromDescription(Players:GetHumanoidDescriptionFromUserId(plr.UserId), Enum.HumanoidRigType.R15)
	end)
	if not ok or not m then return end
	if not plr.Parent then m:Destroy() return end
	m.Name = tostring(plr.UserId)
	local s = m:GetExtentsSize().Y
	local head, foot = m:FindFirstChild("Head"), m:FindFirstChild("LeftFoot")
	if head and foot then s = head.Position.Y + head.Size.Y / 2 - foot.Position.Y + foot.Size.Y / 2 end
	if s > 1 then m:ScaleTo(math.clamp(5.6 / s, .6, 1.6)) end        -- everyone fits the same gaps
	m.Parent = avatars
end
local PATIENCE = 8                               -- seconds before the player may start on a temporary save
local function open(plr)
	if live[plr] or loading[plr] then return end
	loading[plr] = true
	local q, inside
	-- the save takes long: let them in on a temporary one. It is never written, and the real one takes its place when it comes
	local early = task.delay(PATIENCE, function()
		if inside or not plr.Parent then return end
		q = {d = fresh(), safe = false, why = "loading", dirty = false, since = os.clock(), at = os.clock(), pass = {}}
		live[plr] = q
		show(plr, q)
		passes(plr, q)
	end)
	local profile, old = Saves.open(plr, function()      -- let go of: another server has it, or this one is closing
		if q and not q.closed then q.safe, q.why = false, "lost" if live[plr] == q then push(plr, q, "view") end end
	end)
	inside = true
	task.cancel(early)
	local d = fresh()
	if profile then
		if profile.Data.moved then old = profile.Data end
		if type(old) == "table" then
			for k, v in d do if k ~= "settings" and k ~= "boosts" and k ~= "char" and type(old[k]) == type(v) then d[k] = old[k] end end
			for k, v in old.settings or {} do setting(d.settings, k, v) end
			for k in d.boosts do if old.boosts and number(old.boosts[k], 0, 1e8) then d.boosts[k] = old.boosts[k] end end
			for k in d.best do d.done[k] = true end      -- saves from before coins existed
			d.char = Leveling.convert(old.char, d.done)
		end
		d.moved = true
		profile.Data = d
	end
	local late = q                                -- playing on a temporary save since a while
	if not late then
		q = {dirty = false, since = os.clock(), at = os.clock(), pass = {}}
		passes(plr, q)
	end
	q.d, q.profile = d, profile
	q.safe = profile ~= nil and profile:IsActive() and Saves.real()
	q.why = if q.safe then nil elseif profile and not Saves.real() then "studio" else "lost"
	local gifts = Season.refresh(d)
	loading[plr] = nil
	live[plr] = q
	if not plr.Parent then save(plr, true) live[plr] = nil return end
	if profile and old ~= profile.Data then profile:Save() end      -- a new or moved save is written straight away
	show(plr, q)
	if late then
		tick(q)
		State:FireClient(plr, "reload", view(q), HttpService:JSONEncode(whole_save(q)))
	end
	if gifts > 0 then task.delay(3, function() if live[plr] == q then push(plr, q, "gift", gifts) end end) end
	if q.unsure then
		task.delay(30, function()                  -- Roblox could not say which passes they own: ask once more
			q.unsure = nil
			passes(plr, q)
			if live[plr] == q then push(plr, q, "view") end
		end)
	end
end

Load.OnServerInvoke = function(plr)
	open(plr)
	local q = visit(plr)
	if not q then return nil end
	return HttpService:JSONEncode({d = whole_save(q), safe = q.safe, shop = view(q)})
end
Ghost.OnServerInvoke = function(plr, n)
	if not ghosts or not whole(n, 1, 100) then return nil end
	local q = live[plr]
	if not q or not q.d.best[tostring(n)] or os.clock() - (q.asked or 0) < .4 then return nil end
	q.asked = os.clock()
	local ok, s = pcall(function() return ghosts:GetAsync(plr.UserId .. "_" .. n) end)
	return if ok and type(s) == "string" then s else nil
end

-- ------------------------------------------------------------------ finishing a level
local function finish(plr, q, n, t, gem, style, ghost, combo, deaths, tricks)
	combo, deaths, tricks = combo or 0, deaths or 0, tricks or 0
	if not whole(n, 1, 100) or not number(t, 1, 36000) or not whole(style, 0, 1e9) or not whole(combo, 0, 1e6) or not whole(deaths, 0, 1e6) then return end
	local d, lv, now, r = q.d, Index.levels[n], os.clock(), q.run
	if not r or r.n ~= n then return end
	tick(q)
	if boosting(q) then r.assist = true end
	if t < lv.times[1] * (if r.assist then .3 else .5) or now - q.since < t * .85 or r.played < t * .85 - 1 then return end
	if not Score.possible(t, style, combo, deaths) then return end
	if not whole(tricks, 0, math.min(t * 2 + 5, style / 10)) then tricks = 0 end      -- only for the quests
	q.run, q.since, q.dirty = nil, now, true
	local k = tostring(n)
	local first, found = not d.done[k], gem == true and not table.find(d.gems, n)
	t = math.round(t * 100) / 100
	-- a run helped by a boost, shield or placed checkpoint counts as finished, but sets no records
	local best = not r.assist and (not d.best[k] or t < d.best[k])
	if best then
		d.best[k] = t
		if ghosts and type(ghost) == "string" and #ghost < 400000 then
			task.spawn(pcall, function() ghosts:SetAsync(plr.UserId .. "_" .. n, ghost, {plr.UserId}) end)
		end
	end
	if not r.assist then d.score[k] = math.max(d.score[k] or 0, math.floor(style)) end
	if found then table.insert(d.gems, n) end
	d.done[k], d.skipped[k] = true, nil
	if n == d.unlocked and n < 100 then d.unlocked = n + 1 end
	d.last = math.min(100, n + 1)
	local p = Score.points(lv.times, t, style, combo, deaths, table.find(d.gems, n) ~= nil)
	p.double, p.first, p.found, p.assist, p.best = Economy.doubled(d, q.pass), first, found, r.assist, best
	p.coins = Score.coins(n, p.rank, first, found, p.double)
	d.coins += p.coins
	p.xp = Levels.parkour(n, first)
	p.ups = Leveling.add(d.char, p.xp)
	p.quests = {}
	for _, w in {{"level", 1}, {"trick", tricks}, {"clean", if deaths == 0 then 1 else 0}} do for _, text in Season.did(d, w[1], w[2]) do table.insert(p.quests, text) end end
	return p
end
Finish.OnServerEvent:Connect(function(plr, n, ...)
	local q = live[plr]
	if not q then return end
	local p = finish(plr, q, n, ...)
	push(plr, q, "result", {n = n, points = p})
	if p then task.spawn(save, plr) end
end)
local NEED = {jacket = {0, 5, 12, 20, 32, 48, 68, 100}, trail = {0, 3, 8, 16, 26, 40, 58, 84}}
Set.OnServerEvent:Connect(function(plr, k, v)
	local q = live[plr]
	if not q then return end
	if k == "settings" and type(v) == "table" then
		for a, b in v do setting(q.d.settings, a, b) end
	elseif NEED[k] and NEED[k][v] and #q.d.gems >= NEED[k][v] then
		q.d[k] = v
	elseif k == "last" and whole(v, 1, 100) then
		q.d.last = v
	else
		return
	end
	q.dirty = true
end)

-- ------------------------------------------------------------------ other runners on the same level
Move.OnServerEvent:Connect(function(plr, x, y, z, yaw, g, state)
	local q = live[plr]
	if not q or not (q.run or q.lobby or q.match) then return end
	if number(x, -1e5, 1e5) and number(y, -1e5, 1e5) and number(z, -1e5, 1e5) and number(yaw, -10, 10) and (g == 1 or g == -1) and whole(state, 0, 40) then
		local pose = {plr.UserId, x, y, z, yaw, g, state, TagServer.now()}
		if q.run or TagServer.moved(plr, q, pose) then q.pose = pose end
	end
end)
local function relay(list, most)                  -- list: {player, entry} who can see each other. A bot is {{UserId = its id}, {pose, match}, true}
	for _, a in list do
		if a[3] then continue end
		local near, at = {}, a[2].pose
		for _, b in list do
			local o = b[2].pose
			if b ~= a and o and not (b[2].match and b[2].match.p[b[1].UserId].out) then
				table.insert(near, {if at then (o[2] - at[2]) ^ 2 + (o[3] - at[3]) ^ 2 + (o[4] - at[4]) ^ 2 else 0, o})
			end
		end
		if #near > 0 then
			table.sort(near, function(u, v) return u[1] < v[1] end)
			local out = {}
			for i = 1, math.min(most, #near) do out[i] = near[i][2] end
			Move:FireClient(a[1], out)
		end
	end
end
local wait20, turn = 0, 0
Run.Heartbeat:Connect(function(dt)
	wait20 += dt
	if wait20 < .05 then return end
	TagServer.step(wait20)
	wait20 = 0
	turn += 1
	local on = {}
	for p, q in live do
		local m = q.match or q.watch
		local k = if m then m elseif turn % 2 == 0 and q.pose and q.lobby then "lobby" elseif turn % 2 == 0 and q.pose and q.run then q.run.n else nil      -- matches 20 times a second, the rest 10
		if k then
			on[k] = on[k] or {}
			table.insert(on[k], {p, q})
		end
	end
	for m, list in on do if type(m) == "table" and m.bot and m.bot.pose then
		local who = {}
		who.UserId = m.bot.id
		table.insert(list, {who, {pose = m.bot.pose, match = m}, true})
	end end
	for k, list in on do if #list > 1 then relay(list, if k == "lobby" then 12 else 8) end end
end)

-- ------------------------------------------------------------------ Parkour Tag, XP and the lobby walls
TagServer.start({live = live, call = TagCall, push = push, paid = function(plr, q, r)
	local p = Leveling.match(q.d, r)
	p.ups = Leveling.add(q.d.char, p.xp)
	p.coins = math.floor(p.coins * Economy.doubled(q.d, q.pass) + .5)
	q.d.coins += p.coins
	p.quests, p.stars = {}, 0
	if not r.bot then                            -- practice counts for no board, no quest and no season
		if r.won then q.d.wins += 1 end
		q.d.tagged += r.tags
		p.quests, p.stars = Season.match(q.d, r)
	end
	q.dirty = true
	push(plr, q, "xp", p)
	task.spawn(save, plr)
end})
TagCall.OnServerEvent:Connect(TagServer.ask)
local boards = RS:FindFirstChild("SkybreakBoards") or Instance.new("StringValue")
boards.Name, boards.Parent = "SkybreakBoards", RS
local function wall()
	boards.Value = HttpService:JSONEncode(Boards.read(live))
	Boards.podium()
end

local function join(p) task.spawn(dress, p) open(p) if live[p] then task.spawn(wall) end end
Players.PlayerAdded:Connect(join)
for _, p in Players:GetPlayers() do task.spawn(join, p) end
Players.PlayerRemoving:Connect(function(p)
	local a = avatars:FindFirstChild(tostring(p.UserId))
	if a then a:Destroy() end
	TagServer.quit(p)
	if live[p] then tick(live[p]) task.spawn(Boards.put, p.UserId, live[p].d) end
	Boards.forget(p.UserId)
	save(p, true)
	live[p] = nil
end)
task.spawn(function()
	while true do
		task.wait(90)
		for p, q in live do tick(q) Boards.put(p.UserId, q.d) end
		wall()
	end
end)
-- new quests at midnight, and the last rewards on the day a season ends
do
	local was, clock5 = SeasonConfig.running(os.time()), 0
	local e, bad = SeasonConfig.ends()
	if bad then warn("SKYBREAK season: " .. bad) end
	if e and e > os.time() and e - os.time() < SeasonConfig.ANNOUNCE * 86400 then warn("SKYBREAK season: the end date is less than " .. SeasonConfig.ANNOUNCE .. " days away. Players were promised more notice than that.") end
	Run.Heartbeat:Connect(function(dt)
		clock5 += dt
		if clock5 < 5 then return end
		clock5 = 0
		local on = SeasonConfig.running(os.time())
		for p, q in live do
			local day = q.d.season.day.n
			local n = Season.refresh(q.d)
			if n > 0 then q.dirty = true push(p, q, "gift", n) task.spawn(save, p) elseif on ~= was or day ~= q.d.season.day.n then push(p, q, "view") end
		end
		was = on
	end)
end
-- ProfileStore stores and lets go of every save by itself when the server closes
game:BindToClose(function()
	for _, q in live do tick(q) end
end)
