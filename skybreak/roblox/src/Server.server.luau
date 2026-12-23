--!nocheck
-- Saves each player's progress. The course itself runs on the player's own device; finishes are checked here
-- for level order and a believable time before they are stored.
local Players, DataStores = game:GetService("Players"), game:GetService("DataStoreService")
local HttpService, RS = game:GetService("HttpService"), game:GetService("ReplicatedStorage")
local Shared = RS:WaitForChild("Skybreak")
local Index = HttpService:JSONDecode(require(Shared.Index))

local remotes = Instance.new("Folder")
remotes.Name = "Remotes"
local function make(class, name) local r = Instance.new(class) r.Name = name r.Parent = remotes return r end
local Load, Ghost, Finish, Set = make("RemoteFunction", "Load"), make("RemoteFunction", "Ghost"), make("RemoteEvent", "Finish"), make("RemoteEvent", "Set")
remotes.Parent = RS

local store, ghosts
pcall(function()
	store, ghosts = DataStores:GetDataStore("SkybreakSave1"), DataStores:GetDataStore("SkybreakGhost1")
end)

local SETTINGS = {mouse = {1, .2, 3}, shake = {1, 0, 1.5}, tilt = {1, 0, 1.5}, fov = {1, .8, 1.25}, sfx = {.8, 0, 1}, music = {.6, 0, 1}, big = {1, .7, 1.4},
	quality = {2, 0, 2}, assist = {true}, invert = {false}, ghost = {true}, all = {false}}
local function fresh()
	local s = {}
	for k, v in SETTINGS do s[k] = v[1] end
	return {unlocked = 1, last = 1, best = {}, gems = {}, score = {}, jacket = 1, trail = 1, settings = s}
end
local function number(v, lo, hi) return type(v) == "number" and v == v and v >= lo and v <= hi end
local function setting(s, k, v)
	local r = SETTINGS[k]
	if r and type(v) == type(r[1]) and (type(v) == "boolean" or number(v, r[2], r[3])) then s[k] = v end
end

-- live[player] = {data, safe to write?, changed?, when the last run could have started}
local live, loading = {}, {}
local function retry(f)
	for i = 1, 3 do
		local ok, r = pcall(f)
		if ok then return true, r end
		if i < 3 then task.wait(i) end
	end
	return false
end
local function show(plr, d)
	local l = plr:FindFirstChild("leaderstats")
	if not l then
		l = Instance.new("Folder")
		l.Name = "leaderstats"
		for _, n in {"Level", "Shards"} do
			local v = Instance.new("IntValue")
			v.Name, v.Parent = n, l
		end
		l.Parent = plr
	end
	l.Level.Value, l.Shards.Value = d.unlocked, #d.gems
end
local function open(plr)
	if live[plr] or loading[plr] then return end
	loading[plr] = true
	local d, ok, old = fresh(), false, nil
	if store then ok, old = retry(function() return store:GetAsync("p" .. plr.UserId) end) end
	if ok and type(old) == "table" then
		for k, v in d do if k ~= "settings" and type(old[k]) == type(v) then d[k] = old[k] end end
		for k, v in old.settings or {} do setting(d.settings, k, v) end
	end
	loading[plr] = nil
	if plr.Parent then
		live[plr] = {d = d, safe = ok, dirty = false, since = os.clock()}      -- a failed load is never written back
		show(plr, d)
	end
end
local function save(plr)
	local q = live[plr]
	if not q or not q.safe or not q.dirty then return end
	q.dirty = false
	if not retry(function() store:SetAsync("p" .. plr.UserId, q.d, {plr.UserId}) end) then q.dirty = true end
end
local function wait(plr)
	open(plr)
	while plr.Parent and not live[plr] do task.wait(.05) end
	return live[plr]
end

Load.OnServerInvoke = function(plr)
	local q = wait(plr)
	return q and HttpService:JSONEncode({d = q.d, safe = q.safe})
end
Ghost.OnServerInvoke = function(plr, n)
	if not ghosts or not number(n, 1, 100) or n % 1 ~= 0 then return nil end
	local q = live[plr]
	if not q or not q.d.best[tostring(n)] or os.clock() - (q.asked or 0) < .4 then return nil end
	q.asked = os.clock()
	local ok, s = pcall(function() return ghosts:GetAsync(plr.UserId .. "_" .. n) end)
	return if ok and type(s) == "string" then s else nil
end
Finish.OnServerEvent:Connect(function(plr, n, t, gem, score, ghost)
	local q = live[plr]
	if not q or not number(n, 1, 100) or n % 1 ~= 0 or not number(t, 1, 36000) or not number(score, 0, 1e9) then return end
	local d, lv, now = q.d, Index.levels[n], os.clock()
	if n > d.unlocked and not d.settings.all then return end
	if t < lv.times[1] * .5 or now - q.since < t * .85 then return end
	q.since, q.dirty = now, true
	local k = tostring(n)
	t = math.round(t * 100) / 100
	if not d.best[k] or t < d.best[k] then
		d.best[k] = t
		if ghosts and type(ghost) == "string" and #ghost < 400000 then
			task.spawn(pcall, function() ghosts:SetAsync(plr.UserId .. "_" .. n, ghost, {plr.UserId}) end)
		end
	end
	d.score[k] = math.max(d.score[k] or 0, math.floor(score))
	if gem == true and not table.find(d.gems, n) then table.insert(d.gems, n) end
	if n == d.unlocked and n < 100 then d.unlocked = n + 1 end
	d.last = math.min(100, n + 1)
	show(plr, d)
end)
local NEED = {jacket = {0, 5, 12, 20, 32, 48, 68, 100}, trail = {0, 3, 8, 16, 26, 40, 58, 84}}
Set.OnServerEvent:Connect(function(plr, k, v)
	local q = live[plr]
	if not q then return end
	if k == "settings" and type(v) == "table" then
		for a, b in v do setting(q.d.settings, a, b) end
	elseif NEED[k] and NEED[k][v] and #q.d.gems >= NEED[k][v] then
		q.d[k] = v
	elseif k == "last" and number(v, 1, 100) and v % 1 == 0 then
		q.d.last = v
	else
		return
	end
	q.dirty = true
end)

Players.PlayerAdded:Connect(open)
for _, p in Players:GetPlayers() do task.spawn(open, p) end
Players.PlayerRemoving:Connect(function(p) save(p) live[p] = nil end)
task.spawn(function()
	while true do
		task.wait(90)
		for p in live do task.spawn(save, p) end
	end
end)
game:BindToClose(function()
	local n = 0
	for p in live do n += 1 task.spawn(function() save(p) n -= 1 end) end
	local t = os.clock()
	while n > 0 and os.clock() - t < 25 do task.wait(.1) end
end)
