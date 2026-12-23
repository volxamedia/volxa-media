-- Writes what the client is showing (parts, camera, interface) as JSON, to be drawn by shot_roblox.js for a rough look.
-- lune run tools/shot_roblox.luau <runs.json> <out.json> <width> <height> <device> <level:seconds or level:screen> ...
local fs, process, serde = require("@lune/fs"), require("@lune/process"), require("@lune/serde")
local roblox = require("@lune/roblox")
local R = require("./fake_roblox")
local a = process.args
local runs = serde.decode("json", fs.readFile(a[1]))
R.world.view = roblox.Vector2.new(tonumber(a[3]), tonumber(a[4]))
if a[5] ~= "keys" then R.world.device = a[5] end
R.open("roblox/SKYBREAK.rbxl")
local G = R.G
G.save.settings.all = true
for n = 1, 34 do if n % 3 > 0 then G.save.best[tostring(n)] = 20 + n G.save.gems[#G.save.gems + 1] = n end end
local function c3(c) return {c.R, c.G, c.B} end
local function ud(u) return {u.X.Scale, u.X.Offset, u.Y.Scale, u.Y.Offset} end
local PROPS = {"Text", "TextSize", "TextTransparency", "BackgroundTransparency", "Visible", "Rotation", "TextWrapped", "GroupTransparency", "Transparency", "Thickness", "Scale", "Enabled"}
local function gui(o)
	local q = {c = o.ClassName, n = o.Name, k = {}}
	for _, p in PROPS do pcall(function() q[p] = o[p] end) end
	for _, p in {"Size", "Position", "CellSize", "CellPadding"} do pcall(function() q[p] = ud(o[p]) end) end
	for _, p in {"TextColor3", "BackgroundColor3", "Color"} do pcall(function() q[p] = c3(o[p]) end) end
	for _, p in {"TextXAlignment", "TextYAlignment", "FillDirection", "HorizontalAlignment", "VerticalAlignment", "AutomaticSize", "ScreenInsets"} do pcall(function() q[p] = o[p].Name end) end
	for _, p in {"PaddingLeft", "PaddingRight", "PaddingTop", "PaddingBottom", "Padding", "CornerRadius"} do pcall(function() q[p] = o[p].Offset q[p .. "S"] = o[p].Scale end) end
	pcall(function() q.AnchorPoint = {o.AnchorPoint.X, o.AnchorPoint.Y} end)
	pcall(function() q.LayoutOrder = o.LayoutOrder end)
	pcall(function() q.DisplayOrder = o.DisplayOrder end)
	for i, k in o:GetChildren() do q.k[i] = gui(k) end
	return q
end
local shots = {}
for i = 6, #a do
	local n, what = a[i]:match("^(%d+):(.+)$")
	n = tonumber(n)
	local r
	for _, q in runs do if q.n == n then r = q end end
	R.world.keep = true
	G:load(n)
	R.world.keep = false
	G:play(n)
	local want, held = what:match("^~(%a+)"), 0          -- ~slide, ~roll, ~bars: the first time that move is in full swing
	local k, idle, secs = 0, 12, if want then 60 else tonumber(what)
	G.auto = function(inp)
		inp:clear()
		if idle > 0 then idle -= 1 return end
		k += 1
		local row = r and r.rec[k]
		if row then for j, key in r.keys do inp[key] = row[j] end end
	end
	for f = 1, math.floor((secs or .1) * 60) do
		-- the bot does not look around, so turn the camera to where it runs
		if G.p:speed() > 3 then G.yaw += ((math.atan2(G.p.vy, G.p.vx) - G.yaw + math.pi) % (2 * math.pi) - math.pi) * .06 end
		R.frame(1 / 60)
		if want then
			local on = if want == "slide" then G.p.sliding elseif want == "roll" then G.style1 and G.style1.roll else G.p.state == want
			held = if on then held + 1 else 0
			if held == 14 then break end
		end
	end
	if not secs then G:go(what) for _ = 1, 30 do R.frame(1 / 60) end end
	R.world.keep = true
	for _, g in G.view.cps do g.shown = false end
	for _, o in G.view.movers do o.set = false o.g.shown = false end
	R.frame(1 / 60)
	R.world.keep = false
	local cam = R.game.Workspace:FindFirstChildOfClass("Camera")
	local shot = {name = a[i], w = R.world.view.X, h = R.world.view.Y, cam = {cam.CFrame:GetComponents()}, fov = cam.FieldOfView, parts = {}, gui = {}, state = G.p.state}
	local L = R.game.Lighting
	shot.amb, shot.fog, shot.sky, shot.clock, shot.bright = c3(L.Ambient), c3(L:FindFirstChildOfClass("Atmosphere").Color), c3(L:FindFirstChildOfClass("Atmosphere").Decay), L.ClockTime, L.Brightness
	shot.dens, shot.tint = L:FindFirstChildOfClass("Atmosphere").Density, c3(L:FindFirstChildOfClass("ColorCorrectionEffect").TintColor)
	for _, f in {G.view.folder, R.game.Workspace.Stage} do
		for _, p in f:GetDescendants() do
			if p:IsA("BasePart") and p.Transparency < .98 then
				local shape = if p.ClassName == "MeshPart" then "box" elseif p.ClassName == "WedgePart" then "wedge" elseif p:FindFirstChildOfClass("SpecialMesh") then "ball" else ({Ball = "ball", Cylinder = "cyl", Block = "box"})[p.Shape.Name]
				table.insert(shot.parts, {shape, {p.CFrame:GetComponents()}, {p.Size.X, p.Size.Y, p.Size.Z}, c3(p.Color), p.Material.Name, p.Transparency})
			end
		end
	end
	for _, s in R.player.PlayerGui:GetChildren() do if s.Enabled then table.insert(shot.gui, gui(s)) end end
	table.insert(shots, shot)
	G.auto = nil
end
fs.writeFile(a[2], serde.encode("json", shots))
