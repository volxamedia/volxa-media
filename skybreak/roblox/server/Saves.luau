--!nocheck
-- Player saves, kept by ProfileStore (by loleris / MAD STUDIO, see CREDITS). Saves from the game's first version are
-- moved over once, on a player's next visit. The old copy is left untouched as a backup.
local DataStores = game:GetService("DataStoreService")
local ProfileStore = require(script.Parent.Lib.ProfileStore)
local Saves = {STORE = "SkybreakProfiles1", OLD = "SkybreakSave1"}
local STALE = 200                                -- an old server that crashed lets go after this many seconds
local PATIENCE = 25                              -- then the player gets to play without saving

local store, old
pcall(function() store = ProfileStore.New(Saves.STORE, {}) end)
pcall(function() old = DataStores:GetDataStore(Saves.OLD) end)

local function key(plr) return "p" .. plr.UserId end
-- returns the profile and, on the first visit since the move, the old save. nil: it could not be loaded
function Saves.open(plr, ended)
	if not store then return nil end
	local t = os.clock()
	local ok, profile = pcall(function()
		return store:StartSessionAsync(key(plr), {Cancel = function() return not plr.Parent or os.clock() - t > PATIENCE end})
	end)
	if not ok or not profile then return nil end
	local from
	if not profile.Data.moved then
		-- nothing may be saved under the new name until the old save has truly been read
		local read = false
		for try = 1, 6 do
			local fine, doc = pcall(function() return old:GetAsync(key(plr)) end)
			local l = fine and type(doc) == "table" and doc.lock
			if fine and not (l and os.time() - (l.t or 0) < STALE and try < 6) then      -- a server of the old version may still be writing
				read, from = true, if type(doc) == "table" then doc else nil
				break
			end
			task.wait(if fine then 3 else try)
		end
		if not read then profile:EndSession() return nil end
	end
	profile:AddUserId(plr.UserId)
	profile.OnSessionEnd:Connect(ended)
	return profile, from
end
-- false in Studio without access to API services: the game runs, but on a pretend save
function Saves.real() return ProfileStore.DataStoreState == "Access" end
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
