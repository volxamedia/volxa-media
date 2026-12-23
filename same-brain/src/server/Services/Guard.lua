--!strict
--[[ Guard  (ModuleScript, server): rate limits every client -> server remote with a token bucket per player. ]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Net = require(ReplicatedStorage:WaitForChild("SameBrain"):WaitForChild("Net"))

type Bucket = { tokens: number, at: number }

local Guard = {}

-- rate = messages refilled per second, burst = most that can be sent at once.
function Guard.listen(name: string, rate: number, burst: number, handler: (Player, ...any) -> ())
	local buckets: { [Player]: Bucket } = {}
	Players.PlayerRemoving:Connect(function(player)
		buckets[player] = nil
	end)
	Net.get(name).OnServerEvent:Connect(function(player: Player, ...: any)
		if player.Parent ~= Players then
			return
		end
		local now = os.clock()
		local bucket = buckets[player]
		if not bucket then
			bucket = { tokens = burst, at = now }
			buckets[player] = bucket
		end
		bucket.tokens = math.min(burst, bucket.tokens + (now - bucket.at) * rate)
		bucket.at = now
		if bucket.tokens < 1 then
			return
		end
		bucket.tokens -= 1
		handler(player, ...)
	end)
end

-- True for real, finite whole numbers inside [low, high]. Rejects NaN, infinity and wrong types.
function Guard.isInt(value: any, low: number, high: number): boolean
	return type(value) == "number" and value == value and value >= low and value <= high and value % 1 == 0
end

return Guard
