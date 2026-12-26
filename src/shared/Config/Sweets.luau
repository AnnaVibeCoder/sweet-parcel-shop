--!strict
-- Each candy colour stands for one treat on the shelves. The key is saved: never rename one.
-- A price of 0 means every player starts with it.

local Types = require("../Types")

export type Sweet = {
	key: string,
	name: string,
	color: Types.Color,
	value: number,
	price: number,
	rarity: Types.Rarity,
}

local LIST: { Sweet } = {
	{
		key = "Macaron",
		name = "Strawberry Macaron",
		color = { 255, 145, 175 },
		value = 8,
		price = 0,
		rarity = "Common",
	},
	{
		key = "Cupcake",
		name = "Mint Cupcake",
		color = { 130, 220, 180 },
		value = 10,
		price = 0,
		rarity = "Common",
	},
	{
		key = "Tart",
		name = "Lemon Tart",
		color = { 255, 222, 95 },
		value = 12,
		price = 0,
		rarity = "Common",
	},
	{
		key = "Donut",
		name = "Blueberry Donut",
		color = { 100, 150, 240 },
		value = 16,
		price = 150,
		rarity = "Common",
	},
	{
		key = "Pudding",
		name = "Caramel Pudding",
		color = { 240, 155, 70 },
		value = 22,
		price = 400,
		rarity = "Common",
	},
	{
		key = "Lollipop",
		name = "Grape Lollipop",
		color = { 170, 110, 225 },
		value = 30,
		price = 900,
		rarity = "Rare",
	},
	{
		key = "Truffle",
		name = "Cocoa Truffle",
		color = { 120, 75, 55 },
		value = 40,
		price = 1800,
		rarity = "Rare",
	},
	{
		key = "Cake",
		name = "Starlight Cake",
		color = { 245, 245, 255 },
		value = 55,
		price = 3500,
		rarity = "Legendary",
	},
}

local Sweets = { List = LIST }

function Sweets.find(key: string): Sweet?
	for _, sweet in LIST do
		if sweet.key == key then
			return sweet
		end
	end
	return nil
end

function Sweets.isUnlocked(sweet: Sweet, owned: { [string]: boolean }): boolean
	return sweet.price == 0 or owned[sweet.key] == true
end

function Sweets.unlockedKeys(owned: { [string]: boolean }): { string }
	local keys = {}
	for _, sweet in LIST do
		if Sweets.isUnlocked(sweet, owned) then
			table.insert(keys, sweet.key)
		end
	end
	return keys
end

return Sweets
