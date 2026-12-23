-- A stand-in for the Roblox client, so the real scripts inside SKYBREAK.rbxl can run and be tested here.
-- Instances and property types come from lune's copy of Roblox's API: a wrong name or type is an error.
-- Anything that needs the engine (rendering, input devices, saving) is imitated below.
local fs, luau, serde, roblox, task = require("@lune/fs"), require("@lune/luau"), require("@lune/serde"), require("@lune/roblox"), require("@lune/task")
local R = {}
local Instance, Enum = roblox.Instance, roblox.Enum
local V2 = roblox.Vector2

-- lune answers for properties it knows, so the imitated ones get their own name in the scripts under test
local renamed = {}
local function imitate(class, name, get, put)
	renamed[name] = true
	roblox.implementProperty(class, "Fake" .. name, get, put)
end

local signals = {}
local function signal(key)
	local s = signals[key]
	if not s then
		s = {list = {}}
		function s:Connect(f) assert(type(f) == "function") table.insert(self.list, f) return {Disconnect = function() self.list[table.find(self.list, f)] = nil end} end
		function s:Fire(...)
			for _, f in table.clone(self.list) do
				if key ~= "Players.PlayerAdded" then f(...) continue end
				local co = coroutine.create(f)       -- joining can take long: in a thread of its own, as in Roblox
				local ok, e = coroutine.resume(co, ...)
				if not ok then error(debug.traceback(co, tostring(e))) end
			end
		end
		function s:Wait() end
		signals[key] = s
	end
	return s
end
R.signal = signal
local function event(class, ...)
	for _, n in {...} do imitate(class, n, function() return signal(class .. "." .. n) end) end
end
event("UserInputService", "InputBegan", "InputChanged", "InputEnded", "WindowFocusReleased", "TextBoxFocused", "GamepadDisconnected")
event("GuiService", "MenuOpened")
event("Players", "PlayerAdded", "PlayerRemoving")
event("DataModel", "Loaded")
event("RunService", "Heartbeat", "PreSimulation")
event("MarketplaceService", "PromptProductPurchaseFinished", "PromptGamePassPurchaseFinished")
-- per-object state the API copy does not hold
local extra = {}
local function field(class, name, default)
	imitate(class, name, function(o)
		local v = extra[o] and extra[o][name]
		return if v == nil then default else v
	end, function(o, v) extra[o] = extra[o] or {} extra[o][name] = v end)
end
R.world = {keys = {}, delta = V2.new(), focus = nil, menu = false, played = {}, emitted = 0, moved = 0, view = V2.new(1280, 720)}
local W = R.world
imitate("GuiButton", "Activated", function(o)
	extra[o] = extra[o] or {}
	extra[o].act = extra[o].act or {list = {}, Connect = function(s, f) table.insert(s.list, f) end}
	return extra[o].act
end)
R.parked = {}
function R.turn() local l = R.parked R.parked, R.spins = {}, 0 for _, c in l do coroutine.resume(c) end end
function R.click(b) for _, f in extra[b].act.list do f() end end
imitate("Camera", "ViewportSize", function() return W.view end)
imitate("Workspace", "CurrentCamera", function(o) return o:FindFirstChildOfClass("Camera") end)
imitate("Players", "LocalPlayer", function() return R.player end)
imitate("Player", "UserId", function(p) return if p.Name == "Tester" then 1 else tonumber(p.Name:match("%d+$")) end)
imitate("Player", "DisplayName", function(p) return p.Name end)
roblox.implementMethod("Players", "GetPlayers", function(o) return o:GetChildren() end)
roblox.implementMethod("Players", "GetPlayerByUserId", function(o, id) for _, p in o:GetChildren() do if p.FakeUserId == id then return p end end return nil end)
field("TextChatService", "OnIncomingMessage")
-- the shop: windows that open are only noted down, tests decide what happens next
R.windows, R.owned, R.prices = {}, {}, {}
field("MarketplaceService", "ProcessReceipt")
roblox.implementMethod("MarketplaceService", "PromptProductPurchase", function(_, p, id) assert(p:IsA("Player") and id > 0) table.insert(R.windows, {p, id}) end)
roblox.implementMethod("MarketplaceService", "PromptGamePassPurchase", function(_, p, id) assert(p:IsA("Player") and id > 0) table.insert(R.windows, {p, id, true}) end)
roblox.implementMethod("MarketplaceService", "UserOwnsGamePassAsync", function(_, u, id) if R.passFail then error("offline") end return R.owned[u .. ":" .. id] == true end)
roblox.implementMethod("MarketplaceService", "GetProductInfoAsync", function(_, id, kind) assert(kind == Enum.InfoType.Product or kind == Enum.InfoType.GamePass) return {PriceInRobux = R.prices[id] or 7} end)
roblox.implementMethod("HttpService", "GenerateGUID", function() R.guid = (R.guid or 0) + 1 return "visit" .. R.guid end)
field("UserInputService", "MouseBehavior")
field("UserInputService", "MouseIconEnabled")
imitate("UserInputService", "TouchEnabled", function() return W.device == "touch" end)
imitate("UserInputService", "MouseEnabled", function() return W.device ~= "touch" end)
imitate("UserInputService", "KeyboardEnabled", function() return W.device == nil end)
imitate("UserInputService", "GamepadEnabled", function() return W.device == "pad" end)
roblox.implementMethod("UserInputService", "GetFocusedTextBox", function() return W.focus end)
roblox.implementMethod("UserInputService", "IsKeyDown", function(_, k) return W.keys[k.Name] or false end)
roblox.implementMethod("UserInputService", "GetMouseDelta", function() local d = W.delta W.delta = V2.new() return d end)
roblox.implementMethod("UserInputService", "GetStringForKeyCode", function(_, k) return k.Name end)
field("GuiService", "SelectedObject")
field("GuiService", "AutoSelectGuiEnabled")
field("GuiService", "TouchControlsEnabled")
imitate("GuiService", "MenuIsOpen", function() return W.menu end)
roblox.implementMethod("StarterGui", "SetCoreGuiEnabled", function() end)
roblox.implementMethod("HapticService", "SetMotor", function(_, _, _, v) assert(v >= 0 and v <= 1) end)
roblox.implementMethod("HttpService", "JSONDecode", function(_, s) return serde.decode("json", s) end)
roblox.implementMethod("HttpService", "JSONEncode", function(_, t) return serde.encode("json", t) end)
roblox.implementMethod("DataModel", "IsLoaded", function() return true end)
local closers = {}
roblox.implementMethod("DataModel", "BindToClose", function(_, f) table.insert(closers, f) end)
function R.close() for _, f in closers do f() end end
roblox.implementMethod("Instance", "WaitForChild", function(o, n, limit) return o:FindFirstChild(n) or (if limit then nil else error("no child " .. n)) end)
roblox.implementMethod("Instance", "GetPropertyChangedSignal", function(o, n) return signal(o.ClassName .. ":" .. n) end)
roblox.implementMethod("RunService", "BindToRenderStep", function(_, _, p, f) assert(type(p) == "number") R.render = f end)
-- only the clamped values a real client keeps would be visible, so check for bad numbers here
local function good(cf)
	for _, v in {cf:GetComponents()} do if v ~= v or math.abs(v) > 1e6 then return false end end
	return true
end
R.at = {}
roblox.implementMethod("Workspace", "BulkMoveTo", function(_, parts, cfs, mode)
	assert(#parts == #cfs, "BulkMoveTo: lists differ")
	assert(mode == Enum.BulkMoveMode.FireCFrameChanged)
	W.moved += #parts
	W.calls = (W.calls or 0) + 1
	if W.calls % 50 == 0 or W.keep then
		for i, p in parts do
			assert(good(cfs[i]), "BulkMoveTo: bad position")
			if W.keep then p.CFrame = cfs[i] end
		end
	end
end)
roblox.implementMethod("Camera", "WorldToViewportPoint", function(c, v)
	local l = c.CFrame:PointToObjectSpace(v)
	local t = math.tan(math.rad(c.FieldOfView) / 2)
	local d = -l.Z
	return roblox.Vector3.new((l.X / d / t / (W.view.X / W.view.Y) + 1) / 2 * W.view.X, (1 - l.Y / d / t) / 2 * W.view.Y, d), d > 0
end)
roblox.implementMethod("Trail", "Clear", function() end)
roblox.implementMethod("ParticleEmitter", "Emit", function(_, n) assert(n >= 0) W.emitted += n end)
roblox.implementMethod("Sound", "Play", function(o) assert(o.Volume <= 10 and o.PlaybackSpeed > 0) W.played[o.Name] = (W.played[o.Name] or 0) + 1 extra[o] = extra[o] or {} extra[o].on = o.Looped end)
roblox.implementMethod("Sound", "Stop", function(o) extra[o].on = false end)
imitate("Sound", "IsPlaying", function(o) return extra[o] and extra[o].on or false end)

-- networking: straight calls, with the same copying JSON-like data gets on the wire
local handlers = {}
imitate("RemoteFunction", "OnServerInvoke", function() end, function(o, f) handlers[o.Name] = f end)
roblox.implementMethod("RemoteFunction", "InvokeServer", function(o, ...) return handlers[o.Name](R.as or R.player, ...) end)
local wires = {}
local ears = {}
R.heard = {}
for _, class in {"RemoteEvent", "UnreliableRemoteEvent"} do
	imitate(class, "OnServerEvent", function(o) wires[o.Name] = wires[o.Name] or signal("wire" .. o.Name) return wires[o.Name] end)
	roblox.implementMethod(class, "FireServer", function(o, ...) R.sent = (R.sent or 0) + 1 if wires[o.Name] then wires[o.Name]:Fire(R.as or R.player, ...) end end)
	imitate(class, "OnClientEvent", function(o) ears[o.Name] = ears[o.Name] or signal("ear" .. o.Name) return ears[o.Name] end)
	roblox.implementMethod(class, "FireClient", function(o, p, ...)
		table.insert(R.heard, {o.Name, p, ...})
		if #R.heard > (R.hearMax or 400) then table.remove(R.heard, 1) end
		if p == R.player and ears[o.Name] then ears[o.Name]:Fire(...) end
	end)
end
-- avatars: a plain R15 body with a hat, joints and a shirt script-free
local function att(p, n, x, y, z) local a = Instance.new("Attachment") a.Name, a.CFrame, a.Parent = n, roblox.CFrame.new(x, y, z or 0), p end
roblox.implementMethod("Players", "GetHumanoidDescriptionFromUserId", function() if R.noAvatar then error("offline") end return Instance.new("HumanoidDescription") end)
roblox.implementMethod("Players", "CreateHumanoidModelFromDescription", function(_, d, rig)
	assert(d.ClassName == "HumanoidDescription" and rig == Enum.HumanoidRigType.R15)
	local m = Instance.new("Model")
	Instance.new("Humanoid").Parent = m
	local skin, shirt, jeans = roblox.Color3.fromRGB(234, 184, 146), roblox.Color3.fromRGB(38, 104, 178), roblox.Color3.fromRGB(44, 48, 60)
	local function part(n, x, y, z, c, at)
		local p = Instance.new("MeshPart")
		p.Name, p.Size, p.Color, p.Parent = n, roblox.Vector3.new(x, y, z), c, m
		for k, v in at do att(p, k .. "RigAttachment", v[1], v[2]) end
		return p
	end
	part("HumanoidRootPart", 2, 2, 1, skin, {Root = {0, -1}}).Transparency = 1
	part("LowerTorso", 2, .4, 1, jeans, {Root = {0, -.2}, Waist = {0, .2}, LeftHip = {-.5, -.2}, RightHip = {.5, -.2}})
	part("UpperTorso", 2, 1.6, 1, shirt, {Waist = {0, -.8}, Neck = {0, .8}, LeftShoulder = {-1, .563}, RightShoulder = {1, .563}})
	local head = part("Head", 1.2, 1.2, 1.2, skin, {Neck = {0, -.6}})
	att(head, "HatAttachment", 0, .6)
	head.Position = roblox.Vector3.new(0, 4.6, 0)
	for s, g in {Left = 1, Right = -1} do
		part(s .. "UpperArm", 1, 1.169, 1, shirt, {[s .. "Shoulder"] = {.5 * g, .394}, [s .. "Elbow"] = {0, -.334}})
		part(s .. "LowerArm", 1, 1.052, 1, skin, {[s .. "Elbow"] = {0, .259}, [s .. "Wrist"] = {0, -.501}})
		part(s .. "Hand", 1, .3, 1, skin, {[s .. "Wrist"] = {0, .125}})
		part(s .. "UpperLeg", 1, 1.217, 1, jeans, {[s .. "Hip"] = {0, .421}, [s .. "Knee"] = {0, -.401}})
		part(s .. "LowerLeg", 1, 1.193, 1, jeans, {[s .. "Knee"] = {0, .379}, [s .. "Ankle"] = {0, -.547}})
		part(s .. "Foot", 1, .3, 1, roblox.Color3.fromRGB(230, 230, 230), {[s .. "Ankle"] = {0, .102}}).Position = roblox.Vector3.new(0, .15, 0)
	end
	local hat = Instance.new("Accessory")
	local h = Instance.new("Part")
	h.Name, h.Size, h.Color, h.Parent = "Handle", roblox.Vector3.new(1.3, .5, 1.5), roblox.Color3.fromRGB(180, 40, 40), hat
	att(h, "HatAttachment", 0, -.1, -.1)
	hat.Parent = m
	local j = Instance.new("Motor6D")
	j.Part0, j.Part1, j.Parent = m.UpperTorso, head, head
	return m
end)
roblox.implementMethod("Model", "GetExtentsSize", function() return roblox.Vector3.new(4, 5.4, 2) end)
roblox.implementMethod("Model", "ScaleTo", function(m, k)
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then d.Size *= k elseif d:IsA("Attachment") then d.CFrame = roblox.CFrame.new(d.CFrame.Position * k) end
	end
end)

-- data store
R.db, R.dbFail = {}, false
local pages = {}
local function copy(v) return if v == nil then nil else serde.decode("json", serde.encode("json", {v}))[1] end
roblox.implementMethod("DataStoreService", "GetOrderedDataStore", function(_, name)
	pages[name] = pages[name] or {}
	return {SetAsync = function(_, k, v) if R.dbFail then error("offline") end assert(type(v) == "number" and v % 1 == 0) pages[name][k] = v end,
		GetSortedAsync = function(_, up, n)
			if R.dbFail then error("offline") end
			local l = {}
			for k, v in pages[name] do l[#l + 1] = {key = k, value = v} end
			table.sort(l, function(a, b) return a.value > b.value end)
			return {GetCurrentPage = function() return l end}
		end}
end)
R.pages = pages
roblox.implementMethod("DataStoreOptions", "SetExperimentalFeatures", function() end)
roblox.implementMethod("Players", "GetNameFromUserIdAsync", function(_, id) return "User" .. id end)
roblox.implementMethod("RunService", "IsStudio", function() return R.studio == true end)
roblox.implementMethod("Workspace", "GetServerTimeNow", function() return 1e6 + W.clock end)
local topics = {}
roblox.implementMethod("MessagingService", "SubscribeAsync", function(_, topic, f) topics[topic] = f return {Disconnect = function() topics[topic] = nil end} end)
roblox.implementMethod("MessagingService", "PublishAsync", function(_, topic, data) if topics[topic] then topics[topic]({Data = data}) end end)
imitate("DataModel", "JobId", function() return "job" .. (R.job or 1) end)
imitate("DataModel", "PlaceId", function() return 77 end)
roblox.implementMethod("TweenService", "SmoothDamp", function(_, cur, target, vel, smooth, most, dt)      -- a critically damped spring, as on Roblox
	local w = 2 / math.max(1e-4, smooth)
	local x = w * dt
	local e = 1 / (1 + x + .48 * x * x + .235 * x * x * x)
	if typeof(cur) == "CFrame" then return cur:Lerp(target, 1 - e), vel end
	local d = cur - target
	local tmp = (vel + d * w) * dt
	return target + (d + tmp) * e, (vel - tmp * w) * e
end)
roblox.implementMethod("DataStoreService", "GetDataStore", function(_, name)
	return {GetAsync = function(_, k) if R.dbFail or R.oldFail and name == "SkybreakSave1" then error("offline") end local v = R.db[name .. k] return v and serde.decode("json", v)[1] end,
		UpdateAsync = function(_, k, f)
			if R.pause then R.pause("before") end
			if R.dbFail or R.dbFailWrites then error("offline") end
			local v = R.db[name .. k]
			local out = f(v and serde.decode("json", v)[1])
			if out == nil then return nil end
			R.writes = (R.writes or 0) + 1
			R.spins = 0
			R.db[name .. k] = serde.encode("json", {out})
			if R.pause then R.pause("after") end
			return copy(out), {}
		end,
		SetAsync = function(_, k, v) if R.dbFail then error("offline") end R.db[name .. k] = serde.encode("json", {v}) end}
end)

-- layout of what the scripts ask about: enough for the touch buttons
local function size(o)
	if not o:IsA("GuiObject") then return W.view end
	local p, s = size(o.Parent), o.Size
	return V2.new(p.X * s.X.Scale + s.X.Offset, p.Y * s.Y.Scale + s.Y.Offset)
end
local function place(o)
	if not o:IsA("GuiObject") then return V2.new() end
	local p, q, s, a, b = place(o.Parent), size(o.Parent), size(o), o.Position, o.AnchorPoint
	return V2.new(p.X + q.X * a.X.Scale + a.X.Offset - s.X * b.X, p.Y + q.Y * a.Y.Scale + a.Y.Offset - s.Y * b.Y)
end
imitate("GuiObject", "AbsoluteSize", size)
imitate("GuiObject", "AbsolutePosition", place)

-- runs the task.delay calls whose time has come
function R.due()
	for i = #R.later, 1, -1 do local q = R.later[i] if q.off then table.remove(R.later, i) elseif W.clock >= q.at then table.remove(R.later, i) q.f() end end
end
function R.open(file, opt)
	local game = roblox.deserializePlace(fs.readFile(file))
	R.game = game
	for _, s in {"UserInputService", "GuiService", "RunService", "HttpService", "DataStoreService", "HapticService", "MarketplaceService", "TextChatService", "TweenService", "MessagingService"} do game:GetService(s) end
	local ws = game:GetService("Workspace")
	Instance.new("Camera").Parent = ws
	local G, loaded = {}, {}
	W.clock = 100
	local lib = table.clone(os)
	lib.clock = function() return W.clock end
	lib.time = function(t) return if t then os.time(t) else math.floor(1e6 + W.clock) end
	R.later, R.main = {}, coroutine.running()      -- the test itself never sleeps
	local env_spawn
	local env = {game = game, workspace = ws, Instance = Instance, Enum = Enum, _G = G, os = lib,
		-- a short wait passes at once and moves the clock; one that keeps failing (no data store) is parked until R.turn()
		task = {wait = function(t)
				if R.sleep then return R.sleep(t) end
				if t and t >= 60 then coroutine.yield() return t end
				W.clock += t or 1 / 60
				R.spins = (R.spins or 0) + 1
				if R.dbFail or R.dbFailWrites or R.oldFail then
					if R.dbFail or R.oldFail then R.due() end
					if R.spins > 60 and coroutine.isyieldable() and coroutine.running() ~= R.main then table.insert(R.parked, coroutine.running()) coroutine.yield() end
				end
				return t
			end, spawn = function(f, ...)
				if type(f) == "thread" then local ok, e = coroutine.resume(f, ...) if not ok then error(e) end return f end
				if f == nil then return end      -- an imitated engine method given as a function
				local co = coroutine.create(f)
				local ok, e = coroutine.resume(co, ...)
				if not ok then error(debug.traceback(co, tostring(e))) end
				return co
			end,
			defer = function(f, ...) f(...) end, delay = function(t, f, ...)
				local a = {...}
				local q = {at = W.clock + t, f = function() env_spawn(f, table.unpack(a)) end}
				if t < 5 then q.f() else table.insert(R.later, q) end      -- long ones wait for the clock: see R.due
				return q
			end, cancel = function(q) if type(q) == "table" then q.off = true end end}, warn = function(...) R.warned = table.concat({...}, " ") end}
	for _, k in {"Vector2", "Vector3", "CFrame", "Color3", "UDim", "UDim2", "NumberRange", "NumberSequence", "ColorSequence", "NumberSequenceKeypoint", "ColorSequenceKeypoint"} do env[k] = roblox[k] end
	env_spawn = env.task.spawn
	env.Random = {new = function() return {NextNumber = function(_, a, b) return (a or 0) + ((b or 1) - (a or 0)) * math.random() end, NextInteger = function(_, a, b) return math.random(a, b) end} end}
	env.typeof = function(v) return if type(v) == "userdata" and pcall(function() return v.EnumType end) then "EnumItem" else typeof(v) end
	function env.require(m)
		local k = m:GetFullName()
		if not loaded[k] then loaded[k] = R.run(m, env) end
		return loaded[k]
	end
	R.env, R.require = env, env.require
	-- keep hold of every open profile, so that a test can look at what would be stored now
	local lib = game:GetService("ServerScriptService"):FindFirstChild("Lib")
	if lib then
		local PS = env.require(lib.ProfileStore)
		local new = PS.New
		R.profiles = {}
		PS.New = function(...)
			local s = new(...)
			return setmetatable({StartSessionAsync = function(_, k, o) local p = s:StartSessionAsync(k, o) R.profiles[k] = p return p end}, {__index = s})
		end
	end
	-- order as on Roblox: server first, then the player joins, then the client
	R.run(game:GetService("ServerScriptService").SkybreakServer, env)
	local p = Instance.new("Player")
	p.Name, p.Parent = "Tester", game:GetService("Players")
	Instance.new("PlayerGui").Parent = p
	R.player = p
	signal("Players.PlayerAdded"):Fire(p)
	if opt and opt.serverOnly then return R end
	R.run(game:GetService("StarterPlayer").StarterPlayerScripts.SkybreakClient, env)
	R.G = G.SKYBREAK
	return R
end
function R.run(s, env)
	local e = table.clone(env)
	e.script = s
	local src = s.Source:gsub("%.([%a]+)", function(n) return if renamed[n] then ".Fake" .. n else nil end):gsub("Enum%.Fake", "Enum.")
	local from = ({ShopConfig = 1000, EffectsConfig = 2000, TagShopConfig = 3000, SeasonConfig = 4000})[s.Name]
	if R.edit and R.edit[s.Name] then src = R.edit[s.Name](src) end      -- a setting the owner changed
	if R.ids and from then                         -- as if every product had been created
		local n = from
		src = src:gsub("id = 0", function() n += 1 return "id = " .. n end)
	end
	return luau.load(src, {debugName = s.Name, environment = e, injectGlobals = true, codegenEnabled = true})()
end
function R.random(seed) local s = (seed * 48271 + 11) % 2147483647 return function() s = s * 48271 % 2147483647 return s / 2147483647 end end
function R.frame(dt) W.clock += dt R.due() R.render(dt) end
-- what a client has been sent since the last look, for players other than the one on screen
R.join = function(name)
	local p = Instance.new("Player")
	p.Name, p.Parent = name, R.game:GetService("Players")
	signal("Players.PlayerAdded"):Fire(p)
	return p
end
function R.key(name, on, kind)
	local i = {KeyCode = Enum.KeyCode[name], UserInputType = Enum.UserInputType[kind or "Keyboard"], Position = roblox.Vector3.new()}
	W.keys[name] = on or nil
	signal("UserInputService." .. (if on then "InputBegan" else "InputEnded")):Fire(i, false)
end
return R
