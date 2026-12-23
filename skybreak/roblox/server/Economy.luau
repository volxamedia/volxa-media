--!nocheck
-- What a player owns, as plain data. Nothing here talks to Roblox, so every rule can be tested on its own.
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Skybreak")
local Shop, Fx = require(Shared.ShopConfig), require(Shared.EffectsConfig)
local Items, SeasonConfig, Season = require(Shared.TagShopConfig), require(Shared.SeasonConfig), require(script.Parent.Season)
local Economy = {PRODUCT = {}, PASS = {}, EFFECT = {}, BY_ID = {}, PASS_ID = {}}

for _, p in Shop.PRODUCTS do Economy.PRODUCT[p.key] = p end
for _, p in Shop.PASSES do Economy.PASS[p.key] = p if p.id ~= 0 then Economy.PASS_ID[p.id] = p.key end end
for _, e in Fx.EFFECTS do Economy.EFFECT[e.key] = e end
-- product id -> the reward's name, as written next to the PurchaseId in the save
local function list(id, name)
	if id == 0 then return end
	if Economy.BY_ID[id] then warn("SKYBREAK shop: product id " .. id .. " is used twice (" .. name .. " and " .. Economy.BY_ID[id] .. ")") return end
	Economy.BY_ID[id] = name
end
for _, p in Shop.PRODUCTS do list(p.id, p.key) end
for _, e in Fx.EFFECTS do list(e.id, "fx:" .. e.key) end
for _, i in Items.ITEMS do if not i.season then list(i.id, "tag:" .. i.key) end end
for n, s in SeasonConfig.SEASONS do list(s.pass.id, "season:" .. n) end

function Economy.fresh()
	return {coins = 0, fx = {}, fxOn = "", done = {}, skipped = {}, boosts = {speed = 0, jump = 0, air = 0, coins = 0}, shields = 0, flags = 0, skips = 0, speedOn = true, receipts = {},
		own = {}, on = {}, resets = 0, picks = 0, passes = {}, season = Season.fresh()}      -- own: tag cosmetics. on: the one worn of each kind. resets, picks: tokens
end
function Economy.price(key) return Fx.RARITY[Economy.EFFECT[key].rarity].coins end
function Economy.owns(d, key, pass)
	if key == "royal" then return pass.vip == true end
	return table.find(d.fx, key) ~= nil
end
-- Adds one paid reward. Returns what it turned into (a second copy of an effect becomes its coin price)
function Economy.grant(d, reward)
	local fx = reward:match("^fx:(.+)$")
	if fx then
		if table.find(d.fx, fx) then
			d.coins += Economy.price(fx)
			return "refund"
		end
		table.insert(d.fx, fx)
		d.fxOn = fx
		return "fx"
	end
	local item, pass = reward:match("^tag:(.+)$"), reward:match("^season:(%d+)$")
	if item then
		if d.own[item] then d.coins += Fx.RARITY[Items.BY[item].rarity].coins return "refund" end
		d.own[item] = true
		d.on[Items.BY[item].kind] = item
		return "fx"
	end
	if pass then return Season.pass(d, tonumber(pass)) end
	for k, v in Shop.GIVES[reward] do
		if d.boosts[k] then d.boosts[k] += v else d[k] += v end
	end
	return reward
end
function Economy.buy(d, key, pass)               -- with coins
	local tag = key:match("^tag:(.+)$")
	if tag then
		local i = Items.BY[tag]
		if not i or i.season then return false, "That is not for sale" end
		if d.own[tag] then return false, "You already own this" end
		local cost = Fx.RARITY[i.rarity].coins
		if d.coins < cost then return false, "You need " .. (cost - d.coins) .. " more coins" end
		d.coins -= cost
		d.own[tag], d.on[i.kind] = true, tag
		return true
	end
	local e = Economy.EFFECT[key]
	if not e or e.rarity == "vip" or e.rarity == "season" then return false, "That is not for sale" end
	if Economy.owns(d, key, pass) then return false, "You already own this" end
	local cost = Economy.price(key)
	if d.coins < cost then return false, "You need " .. (cost - d.coins) .. " more coins" end
	d.coins -= cost
	table.insert(d.fx, key)
	d.fxOn = key
	return true
end
function Economy.wear(d, kind, key)                -- puts a cosmetic on, or takes it off ("")
	if key == "" then d.on[kind] = nil return true end
	local i = Items.BY[key]
	if not i or i.kind ~= kind or not d.own[key] then return false, "You do not own this yet" end
	d.on[kind] = key
	return true
end
function Economy.doubled(d, pass) return if pass.coins or d.boosts.coins > 0 then Shop.COINS else 1 end
return Economy
