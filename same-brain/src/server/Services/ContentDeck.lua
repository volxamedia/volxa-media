--!strict
--[[
	ContentDeck  (ModuleScript, server)
	One shuffled deck per category per arena. Cards are drawn without replacement and only
	reshuffled once the deck runs out, so nothing repeats within a match (or for several matches after).
]]

local Content = require(script.Parent.Parent:WaitForChild("Content")) :: any

local ContentDeck = {}
ContentDeck.__index = ContentDeck

type Fields = { _decks: { [string]: { any } }, _rng: Random, _used: { [string]: { [any]: boolean } } }
export type ContentDeck = typeof(setmetatable({} :: Fields, ContentDeck))

function ContentDeck.new(): ContentDeck
	return setmetatable({ _decks = {}, _rng = Random.new(), _used = {} } :: Fields, ContentDeck)
end

-- Call at the start of each match.
function ContentDeck.newMatch(self: ContentDeck)
	self._used = {}
end

function ContentDeck.draw(self: ContentDeck, category: string): any
	local used = self._used[category]
	if not used then
		used = {}
		self._used[category] = used
	end
	local deck: { any } = self._decks[category] or {}
	if #deck == 0 then
		-- Refill with everything not already seen this match.
		for _, card in Content[category] do
			if not used[card] then
				table.insert(deck, card)
			end
		end
		if #deck == 0 then
			deck = table.clone(Content[category])
		end
		self._rng:Shuffle(deck)
		self._decks[category] = deck
	end
	local card = table.remove(deck)
	used[card] = true
	return card
end

return ContentDeck
