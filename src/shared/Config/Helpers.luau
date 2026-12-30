--!strict
-- The girls who help in the shop and pack parcels by themselves. The key is saved: never rename one.

local GameConfig = require("./GameConfig")
local Types = require("../Types")

export type Helper = {
	key: string,
	name: string,
	color: Types.Color, -- of her sweater
	hair: Types.Color,
	bow: Types.Color, -- and of her skirt
	perMinute: number, -- coins earned while the player is in the game, before Income
	price: number,
	rarity: Types.Rarity,
}

local SECONDS = 60

local LIST: { Helper } = {
	{
		key = "Ginger",
		name = "Ginger",
		color = { 190, 160, 230 },
		hair = { 92, 62, 58 },
		bow = { 250, 165, 190 },
		perMinute = 4,
		price = 150,
		rarity = "Common",
	},
	{
		key = "Mochi",
		name = "Mochi",
		color = { 160, 220, 195 },
		hair = { 240, 200, 130 },
		bow = { 255, 205, 110 },
		perMinute = 8,
		price = 1500,
		rarity = "Rare",
	},
	{
		key = "Coco",
		name = "Coco",
		color = { 255, 180, 200 },
		hair = { 235, 140, 170 },
		bow = { 150, 190, 245 },
		perMinute = 12,
		price = 5000,
		rarity = "Legendary",
	},
}

local Helpers = { List = LIST }

function Helpers.find(key: string): Helper?
	for _, helper in LIST do
		if helper.key == key then
			return helper
		end
	end
	return nil
end

function Helpers.hired(owned: { [string]: boolean }): number
	local count = 0
	for _, helper in LIST do
		count += if owned[helper.key] then 1 else 0
	end
	return count
end

function Helpers.perMinute(owned: { [string]: boolean }): number
	local total = 0
	for _, helper in LIST do
		if owned[helper.key] then
			total += helper.perMinute
		end
	end
	return total
end

-- Coins earned since paidAt, and the new paidAt. Only whole minutes count; the rest is kept
-- for next time. Time beyond the limit is lost. pay is how much Income multiplies it, see Upgrades.
function Helpers.earned(
	owned: { [string]: boolean },
	paidAt: number,
	now: number,
	isAway: boolean,
	pay: number
): (number, number)
	local minutes = math.max(0, (now - paidAt) // SECONDS)
	local limit = if isAway then GameConfig.AwayMinutes else GameConfig.CatchUpMinutes
	local rate = Helpers.perMinute(owned) * pay * (if isAway then GameConfig.AwayRate else 1)
	return math.floor(math.min(minutes, limit) * rate), paidAt + minutes * SECONDS
end

return Helpers
