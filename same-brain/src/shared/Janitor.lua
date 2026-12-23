--!strict
--[[ Janitor  (ModuleScript, shared): remembers things to tidy up, then tidies them all at once. ]]

local Janitor = {}
Janitor.__index = Janitor

type Fields = { _items: { any } }
export type Janitor = typeof(setmetatable({} :: Fields, Janitor))

function Janitor.new(): Janitor
	return setmetatable({ _items = {} } :: Fields, Janitor)
end

-- Accepts an Instance, an RBXScriptConnection or a function.
function Janitor.add(self: Janitor, item: any): any
	table.insert(self._items, item)
	return item
end

function Janitor.clean(self: Janitor)
	local items = self._items
	self._items = {}
	for index = #items, 1, -1 do
		local item = items[index]
		local ok, err = pcall(function()
			if typeof(item) == "Instance" then
				(item :: any):Destroy()
			elseif typeof(item) == "RBXScriptConnection" then
				(item :: any):Disconnect()
			elseif type(item) == "function" then
				(item :: any)()
			end
		end)
		if not ok then
			warn("[SameBrain] cleanup problem:", err)
		end
	end
end

return Janitor
