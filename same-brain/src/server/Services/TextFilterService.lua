--!strict
--[[
	TextFilterService  (ModuleScript, server)
	Cleans up typed answers and runs them through Roblox's text filter.
	If filtering fails for any reason the result is nil and the game hides the text.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TextService = game:GetService("TextService")
local Config = require(ReplicatedStorage:WaitForChild("SameBrain"):WaitForChild("Config"))

local TextFilterService = {}

TextFilterService.HIDDEN = "🙈 hidden"

-- Returns the tidy text, or nil and a friendly reason.
function TextFilterService.clean(raw: any): (string?, string?)
	if type(raw) ~= "string" or #raw > Config.Match.AnswerLength * 8 or not utf8.len(raw) then
		return nil, "That answer didn't work. Try another!"
	end
	local text = raw:gsub("%c", " "):gsub("%s+", " "):gsub("^ ", ""):gsub(" $", "")
	local length = utf8.len(text) or 0
	if length == 0 then
		return nil, "Type something first!"
	elseif length > Config.Match.AnswerLength then
		return nil, "Too long! " .. Config.Match.AnswerLength .. " letters max."
	end
	return text, nil
end

-- Yields. Returns text that is safe to show to anyone, or nil if it must be hidden.
function TextFilterService.filter(text: string, userId: number): string?
	local ok, result = pcall(function()
		local filtered = TextService:FilterStringAsync(text, userId, Enum.TextFilterContext.PublicChat)
		return filtered:GetNonChatStringForBroadcastAsync()
	end)
	if ok and type(result) == "string" and result ~= "" then
		return result
	end
	return nil
end

-- Comparison key for Brain Match: ignores capitals, spaces, punctuation and simple plurals.
-- Works on any alphabet because only spaces and punctuation are removed.
function TextFilterService.matchKey(text: string): string
	local key = text:lower():gsub("[%s%p]", "")
	if key == "" then
		return text:lower()
	end
	if #key >= 4 and key:sub(-1) == "s" and not key:match("[siu]s$") then
		key = key:sub(1, -2)
	end
	-- Both the singular and the plural pass through these, so "cookie"/"cookies" and "box"/"boxes" agree.
	if key:sub(-2) == "ie" then
		key = key:sub(1, -3) .. "y"
	elseif #key >= 4 and (key:match("[oxz]e$") or key:match("[cs]he$") or key:match("sse$")) then
		key = key:sub(1, -2)
	end
	return key
end

return TextFilterService
