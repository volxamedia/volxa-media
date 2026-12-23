--!nocheck
-- Player saves, kept by ProfileStore (by loleris / MAD STUDIO, see CREDITS). Saves from the game's first version are
-- moved over once, on a player's next visit. The old copy is left untouched as a backup.
local DataStores = game:GetService("DataStoreService")
local ProfileStore = require(script.Parent.Lib.ProfileStore)
local Saves = {STORE = "SkybreakProfiles1", OLD = "SkybreakSave1"}
local STALE = 200                                -- an old server that crashed lets go after this many seconds

local store, old
pcall(function() store = ProfileStore.New(Saves.STORE, {}) end)
pcall(function() old = DataStores:GetDataStore(Saves.OLD) end)

local function key(plr) return "p" .. plr.UserId end
-- false in Studio without access to API services: the game runs, but on a pretend save
function Saves.real() return ProfileStore.DataStoreState == "Access" end
-- Returns the profile and, on the first visit since the move, the old save. It keeps trying for as long as the player is
-- here: a server that crashed can hold a save for a minute, and Roblox's stores have bad moments. nil: the player left.
function Saves.open(plr, ended)
	local try = 0
	while plr.Parent do
		try += 1
		if not store then pcall(function() store = ProfileStore.New(Saves.STORE, {}) end) end
		local ok, profile = pcall(function()
			return store:StartSessionAsync(key(plr), {Cancel = function() return not plr.Parent end})
		end)
		if ok and profile then
			local from
			-- nothing may be saved under the new name until the old save has truly been read. A pretend save has no old one
			local t, wait = os.clock(), 1
			while not profile.Data.moved and Saves.real() do
				if not plr.Parent or not profile:IsActive() then break end
				if not old then pcall(function() old = DataStores:GetDataStore(Saves.OLD) end) end
				local fine, doc = pcall(function() return old:GetAsync(key(plr)) end)
				local l = fine and type(doc) == "table" and doc.lock
				if fine and not (l and os.time() - (l.t or 0) < STALE and os.clock() - t < 20) then      -- a server of the old version may still be writing
					from = if type(doc) == "table" then doc else false
					break
				end
				task.wait(if fine then 3 else wait)
				wait = math.min(15, wait * 1.5)
			end
			if profile:IsActive() and (profile.Data.moved or from ~= nil or not Saves.real()) then
				profile:AddUserId(plr.UserId)
				profile.OnSessionEnd:Connect(ended)
				return profile, from or nil
			end
			profile:EndSession()
		end
		task.wait(math.min(15, 2 + try * 2))
	end
	return nil
end
-- true once what is in the save right now has really been stored
function Saves.confirm(profile, stored)
	for try = 1, 3 do
		if stored(profile.LastSavedData) then return true end
		if not profile:IsActive() then return false end
		local done = false
		local c = profile.OnAfterSave:Connect(function() done = true end)
		local t = os.clock()
		profile:Save()
		while not done and os.clock() - t < 8 and profile:IsActive() do task.wait(.1) end
		c:Disconnect()
	end
	return stored(profile.LastSavedData)
end
return Saves
