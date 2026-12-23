-- Writes roblox/PRODUCTS.md: every Developer Product and Game Pass to create, straight from the game's own config files.
local fs, luau = require("@lune/fs"), require("@lune/luau")
local roblox = require("@lune/roblox")
local function load(n) return luau.load(fs.readFile("roblox/src/" .. n .. ".luau"), {environment = {Color3 = roblox.Color3, Vector3 = roblox.Vector3, os = os}, injectGlobals = true})() end
local Shop, Fx, Tag, Season = load("ShopConfig"), load("EffectsConfig"), load("TagShopConfig"), load("SeasonConfig")
local o, n = {}, 0
local function add(s) o[#o + 1] = s end
local seen = {}
local function item(kind, file, key, name, robux, desc, prefix)
	n += 1
	local full = (prefix or "") .. name
	assert(not seen[kind .. full], full) seen[kind .. full] = true
	add(string.format("| %d | %s | %s | %d | %s | `%s`: the line with `%s` |", n, full, kind, robux, desc, file, key))
end
local HEAD = "| # | Name | Type | Robux | Description | Where the id goes |\n|---|---|---|---|---|---|"
add("# SKYBREAK: every item to create\n")
add("Create these on the Creator Dashboard for your SKYBREAK game, under **Monetization**. Copy each id and put it in place of `id = 0` on the line named in the last column.\nThe scripts are in **ReplicatedStorage > Skybreak**. An item with `id = 0` shows \"Coming soon\" or hides its Robux button. Do not make up ids.\n")
add("Names that would appear twice carry a short prefix, so that you can tell them apart on the Dashboard. This file is written by `tools/products.luau`.\n")
add("## Start with these\n" .. HEAD)
item("Developer Product", "SeasonConfig", "pass = {id = 0", Season.SEASONS[1].pass.name, Season.SEASONS[1].pass.robux, Season.SEASONS[1].pass.desc)
for _, p in Shop.PRODUCTS do item("Developer Product", "ShopConfig, PRODUCTS", 'key = "' .. p.key .. '"', p.name, p.robux, p.desc or p.text) end
for _, p in Shop.PASSES do item("Game Pass", "ShopConfig, PASSES", 'key = "' .. p.key .. '"', p.name, p.robux, p.desc or p.text) end
add("\n## Trail effects\n" .. HEAD)
for _, e in Fx.EFFECTS do if e.id and Fx.RARITY[e.rarity].robux > 0 then item("Developer Product", "EffectsConfig", 'key = "' .. e.key .. '"', e.name, Fx.RARITY[e.rarity].robux, e.desc, "Trail: ") end end
add("\n## TAG tab\n" .. HEAD)
for _, k in Tag.KINDS do
	local one = k.name:sub(1, 1) .. k.name:sub(2):lower()
	for _, i in Tag.ITEMS do if i.kind == k.key and i.id then item("Developer Product", "TagShopConfig", 'key = "' .. i.key .. '"', i.name, Fx.RARITY[i.rarity].robux, i.desc, one:gsub("ies$", "y"):gsub("s$", "") .. ": ") end end
end
add(string.format("\nIn all: %d items.", n))
fs.writeFile("roblox/PRODUCTS.md", table.concat(o, "\n") .. "\n")
print(n .. " items")
