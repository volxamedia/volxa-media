--!nocheck
-- Saves each player's progress, pays out coins and handles every purchase. The course itself runs on the player's own
-- device; finishes are checked here for level order, a believable time and a possible score before they are stored.
local Players, DataStores = game:GetService("Players"), game:GetService("DataStoreService")
local HttpService, RS = game:GetService("HttpService"), game:GetService("ReplicatedStorage")
local Market, Run = game:GetService("MarketplaceService"), game:GetService("RunService")
local Shared = RS:WaitForChild("Skybreak")
local Index = HttpService:JSONDecode(require(Shared.Index))
local Economy, Score, Shop, FxConfig = require(script.Parent.Economy), require(Shared.Score), require(Shared.ShopConfig), require(Shared.EffectsConfig)

local remotes = Instance.new("Folder")
remotes.Name = "Remotes"
local function make(class, name) local r = Instance.new(class) r.Name = name r.Parent = remotes return r end
local Load, Ghost, Finish, Set = make("RemoteFunction", "Load"), make("RemoteFunction", "Ghost"), make("RemoteEvent", "Finish"), make("RemoteEvent", "Set")
local RunEvent, ShopCall, State, Move = make("RemoteEvent", "Run"), make("RemoteFunction", "Shop"), make("RemoteEvent", "State"), make("UnreliableRemoteEvent", "Move")
remotes.Parent = RS

local store, ghosts
pcall(function()
	store, ghosts = DataStores:GetDataStore("SkybreakSave1"), DataStores:GetDataStore("SkybreakGhost1")
end)

local SETTINGS = {mouse = {1, .2, 3}, shake = {1, 0, 1.5}, tilt = {1, 0, 1.5}, fov = {1, .8, 1.25}, sfx = {.8, 0, 1}, music = {.6, 0, 1}, big = {1, .7, 1.4},
	quality = {2, 0, 2}, others = {2, 0, 2}, assist = {true}, invert = {false}, avatar = {true}, ghost = {true}, all = {false}}
local function fresh()
	local s = {}
	for k, v in SETTINGS do s[k] = v[1] end
	local d = Economy.fresh()
	for k, v in {unlocked = 1, last = 1, best = {}, gems = {}, score = {}, jacket = 1, trail = 1, settings = s} do d[k] = v end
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

-- live[player] = {d: the save, safe: may be written, id: this visit, pass: game passes owned, run: the level being played, ...}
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
-- The save carries the id of the visit that holds it. A server that lost its hold can no longer write over newer
-- progress, and a receipt is always stored in the same write as its reward.
local STALE = 200                                -- seconds after which a crashed server's hold is ignored
local function write(plr, q, d, last)
	local lost
	local ok = retry(function()
		lost = false
		store:UpdateAsync("p" .. plr.UserId, function(old)
			local l = type(old) == "table" and old.lock
			if type(old) == "table" and not (l and l.id == q.id) then lost = true return nil end      -- someone newer has it
			local doc = deep(d)
			doc.lock = if last then nil else {id = q.id, t = os.time()}
			return doc, {plr.UserId}
		end)
	end)
	if lost then q.safe = false end
	return ok and not lost
end
local function hold(q) while q.busy do task.wait(.05) end q.busy = true end
local function save(plr, last)
	local q = live[plr]
	if not q then return end
	hold(q)
	if q.closed then q.busy = false return end
	if last then q.closed = true end
	if q.safe then
		q.dirty = false
		if not write(plr, q, q.d, last) then q.dirty = true end
	end
	q.busy = false
end
local function show(plr, q)
	local d = q.d
	local l = plr:FindFirstChild("leaderstats")
	if not l then
		l = Instance.new("Folder")
		l.Name = "leaderstats"
		for _, n in {"Level", "Shards", "Coins"} do
			local v = Instance.new("IntValue")
			v.Name, v.Parent = n, l
		end
		l.Parent = plr
	end
	l.Level.Value, l.Shards.Value, l.Coins.Value = d.unlocked, #d.gems, d.coins
	if d.fxOn ~= "" and q.passed and not Economy.owns(d, d.fxOn, q.pass) then d.fxOn = "" end
	plr:SetAttribute("Effect", if Economy.EFFECT[d.fxOn] and Economy.owns(d, d.fxOn, q.pass) then d.fxOn else "")
	plr:SetAttribute("VIP", q.pass.vip == true)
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
		pass = table.clone(q.pass), safe = q.safe, unlocked = d.unlocked}
end
local function push(plr, q, what, info)
	show(plr, q)
	State:FireClient(plr, what, view(q), info)
end
RunEvent.OnServerEvent:Connect(function(plr, what, v)
	local q = live[plr]
	if not q then return end
	tick(q)
	if what == "start" and whole(v, 1, 100) and (v <= q.d.unlocked or q.d.settings.all) then
		q.run = {n = v, played = 0, on = true, assist = false}
		q.d.last = v
		q.dirty = true
	elseif what == "play" and q.run then q.run.on = v == true
	elseif what == "leave" then q.run, q.pose = nil, nil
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
	hold(q)
	local got
	local ok, why = pcall(function()
		if q.closed or not q.safe then return end
		if q.d.receipts[id] then got = "again" return end
		tick(q)
		local d = deep(q.d)
		Economy.grant(d, reward)
		d.receipts[id] = reward
		if write(plr, q, d) then
			got = Economy.grant(q.d, reward)          -- the live copy may have earned coins meanwhile, so add rather than replace
			q.d.receipts[id] = reward
		end
	end)
	q.busy = false
	if not ok then warn("SKYBREAK shop: " .. tostring(why)) end
	if not got then return false end
	if got ~= "again" then
		push(plr, q, "got", {reward = reward, as = got})
		if reward == "skip" then useSkip(plr, q) end      -- no level to skip right now: it stays as a free skip
	end
	return true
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
function ACT.robux(plr, q, key)                   -- opens the purchase window, only ever because the player pressed a button
	if not q.safe then return false, "The shop is closed: your save could not be loaded" end
	local kind, k = key:match("^(%a+):(%w+)$")
	local item = kind == "product" and Economy.PRODUCT[k] or kind == "pass" and Economy.PASS[k] or kind == "fx" and Economy.EFFECT[k]
	if not item or item.id == 0 then return false, "Coming soon" end
	if kind == "pass" then
		if q.pass[k] then return false, "You already own this" end
		Market:PromptGamePassPurchase(plr, item.id)
		return true
	end
	if kind == "fx" and Economy.owns(q.d, k, q.pass) then return false, "You already own this" end
	if (k == "speed" or k == "coins") and kind == "product" and q.pass[k] then return false, "You have this forever" end
	if k == "skip" and q.d.skips > 0 then return false, "You still have a free skip" end
	if k == "skip" and q.run and q.run.n == 100 then return false, "The last level cannot be skipped" end
	Market:PromptProductPurchase(plr, item.id)
	return true
end
function ACT.coins(plr, q, key)
	if not q.safe then return false, "The shop is closed: your save could not be loaded" end
	local ok, why = Economy.buy(q.d, key, q.pass)
	if ok then q.dirty = true task.spawn(save, plr) end
	return ok, why
end
function ACT.equip(_, q, key)
	if key ~= "" and not (Economy.EFFECT[key] and Economy.owns(q.d, key, q.pass)) then return false, "You do not own this yet" end
	q.d.fxOn, q.dirty = key, true
	return true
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
local function open(plr)
	if live[plr] or loading[plr] then return end
	loading[plr] = true
	local d, ok, old, id = fresh(), false, nil, HttpService:GenerateGUID(false)
	for try = 1, 6 do                             -- the last server may still be saving: give it a moment, then go ahead
		local held
		ok = store ~= nil and retry(function()
			held, old = false, nil
			store:UpdateAsync("p" .. plr.UserId, function(s)
				local l = type(s) == "table" and s.lock
				held = l and l.id ~= id and os.time() - (l.t or 0) < STALE and try < 6
				if held then return nil end
				old = if type(s) == "table" then deep(s) else nil
				local doc = if type(s) == "table" then s else fresh()
				doc.lock = {id = id, t = os.time()}
				return doc, {plr.UserId}
			end)
		end)
		if not held or not plr.Parent then break end
		task.wait(3)
	end
	if ok and type(old) == "table" then
		for k, v in d do if k ~= "settings" and k ~= "boosts" and type(old[k]) == type(v) then d[k] = old[k] end end
		for k, v in old.settings or {} do setting(d.settings, k, v) end
		for k in d.boosts do if old.boosts and number(old.boosts[k], 0, 1e8) then d.boosts[k] = old.boosts[k] end end
		for k in d.best do d.done[k] = true end      -- saves from before coins existed
	end
	local q = {d = d, safe = ok, id = id, dirty = false, since = os.clock(), at = os.clock(), pass = {}}      -- a failed load is never written back
	passes(plr, q)
	loading[plr] = nil
	live[plr] = q
	if not plr.Parent then save(plr, true) live[plr] = nil return end
	show(plr, q)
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
	local d = table.clone(q.d)
	d.receipts, d.lock = nil, nil
	return HttpService:JSONEncode({d = d, safe = q.safe, shop = view(q)})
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
local function finish(plr, q, n, t, gem, style, ghost, combo, deaths)
	combo, deaths = combo or 0, deaths or 0
	if not whole(n, 1, 100) or not number(t, 1, 36000) or not whole(style, 0, 1e9) or not whole(combo, 0, 1e6) or not whole(deaths, 0, 1e6) then return end
	local d, lv, now, r = q.d, Index.levels[n], os.clock(), q.run
	if not r or r.n ~= n then return end
	tick(q)
	if boosting(q) then r.assist = true end
	if t < lv.times[1] * (if r.assist then .3 else .5) or now - q.since < t * .85 or r.played < t * .85 - 1 then return end
	if not Score.possible(t, style, combo, deaths) then return end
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
	if not q or not q.run then return end
	if number(x, -1e5, 1e5) and number(y, -1e5, 1e5) and number(z, -1e5, 1e5) and number(yaw, -10, 10) and (g == 1 or g == -1) and whole(state, 0, 40) then
		q.pose = {plr.UserId, x, y, z, yaw, g, state}
	end
end)
local wait10 = 0
Run.Heartbeat:Connect(function(dt)
	wait10 += dt
	if wait10 < .1 then return end
	wait10 = 0
	local on = {}
	for p, q in live do
		if q.pose and q.run then
			on[q.run.n] = on[q.run.n] or {}
			table.insert(on[q.run.n], {p, q})
		end
	end
	for _, list in on do
		if #list > 1 then
			for _, a in list do
				local near, at = {}, a[2].pose
				for _, b in list do
					if b ~= a then
						local o = b[2].pose
						table.insert(near, {(o[2] - at[2]) ^ 2 + (o[3] - at[3]) ^ 2 + (o[4] - at[4]) ^ 2, o})
					end
				end
				table.sort(near, function(u, v) return u[1] < v[1] end)
				local out = {}
				for i = 1, math.min(8, #near) do out[i] = near[i][2] end
				Move:FireClient(a[1], out)
			end
		end
	end
end)

local function join(p) task.spawn(dress, p) open(p) end
Players.PlayerAdded:Connect(join)
for _, p in Players:GetPlayers() do task.spawn(join, p) end
Players.PlayerRemoving:Connect(function(p)
	local a = avatars:FindFirstChild(tostring(p.UserId))
	if a then a:Destroy() end
	if live[p] then tick(live[p]) end
	save(p, true)
	live[p] = nil
end)
task.spawn(function()
	while true do
		task.wait(90)
		for p, q in live do tick(q) task.spawn(save, p) end
	end
end)
game:BindToClose(function()
	local n = 0
	for p, q in live do n += 1 task.spawn(function() tick(q) save(p, true) n -= 1 end) end
	local t = os.clock()
	while n > 0 and os.clock() - t < 25 do task.wait(.1) end
end)
