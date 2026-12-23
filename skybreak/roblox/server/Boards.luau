--!nocheck
-- The leaderboards on the lobby wall and the top 3 on the podium.
local DataStores, Players, RS = game:GetService("DataStoreService"), game:GetService("Players"), game:GetService("ReplicatedStorage")
local B = {LIST = {"wins", "chars", "levels"}, view = {}}
local stores, sent, names = {}, {}, {}
for _, k in B.LIST do pcall(function() stores[k] = DataStores:GetOrderedDataStore("SkybreakTop_" .. k .. "1") end) B.view[k] = {} end

function B.values(d)
	local n = 0
	for _ in d.done do n += 1 end
	return {wins = d.wins, chars = d.char.level, levels = n}
end
function B.put(id, d)                             -- only what changed since last time
	local was = sent[id] or {}
	sent[id] = was
	for k, v in B.values(d) do
		if v > 0 and v ~= was[k] and stores[k] then
			if pcall(function() stores[k]:SetAsync(tostring(id), v) end) then was[k] = v end
		end
	end
end
function B.forget(id) sent[id] = nil end
local function name(id)
	if not names[id] then
		local p = Players:GetPlayerByUserId(id)
		local ok, n = true, p and p.DisplayName
		if not n then ok, n = pcall(function() return Players:GetNameFromUserIdAsync(id) end) end
		if not ok then return "Player" end
		names[id] = n
	end
	return names[id]
end
-- the ten best of each list: from the store, with everyone on this server counted as of now
function B.read(live)
	for _, k in B.LIST do
		local best = {}
		pcall(function()
			for _, q in stores[k]:GetSortedAsync(false, 10):GetCurrentPage() do best[tonumber(q.key)] = q.value end
		end)
		for plr, q in live do local v = B.values(q.d)[k] if v > 0 then best[plr.UserId] = v end end
		local list = {}
		for id, v in best do list[#list + 1] = {id, v} end
		table.sort(list, function(a, b) if a[2] ~= b[2] then return a[2] > b[2] end return a[1] < b[1] end)
		local o = {}
		for i = 1, math.min(10, #list) do o[i] = {name(list[i][1]), list[i][2], list[i][1]} end
		B.view[k] = o
	end
	return B.view
end
-- statues of the top 3, as avatar models for the clients to pose
local box = Instance.new("Folder")
box.Name, box.Parent = "Podium", RS
function B.podium()
	for i = 1, 3 do
		local q, old = B.view.wins[i], box:FindFirstChild(tostring(i))
		local id = if q then q[3] else 0
		if old and old:GetAttribute("Who") == id or not old and id == 0 then continue end
		if old then old:Destroy() end
		if id > 0 then
			local ok, m = pcall(function() return Players:CreateHumanoidModelFromDescription(Players:GetHumanoidDescriptionFromUserId(id), Enum.HumanoidRigType.R15) end)
			if ok and m then
				m.Name = tostring(i)
				m:SetAttribute("Who", id)
				m.Parent = box
			end
		end
	end
end
return B
