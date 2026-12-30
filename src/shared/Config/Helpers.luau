--!strict
-- The helper: one girl, who packs parcels by herself. She is hired with the first of these levels,
-- and every other one makes her earn more. The key is saved: never rename one.

local GameConfig = require("./GameConfig")

export type Helper = {
	key: string,
	-- Added to the levels before it: coins earned while the player is in the game, before Income.
	perMinute: number,
	price: number,
}

local SECONDS = 60

local LIST: { Helper } = {
	{
		key = "Ginger",
		perMinute = 4,
		price = 150,
	},
	{
		key = "Mochi",
		perMinute = 8,
		price = 1500,
	},
	{
		key = "Coco",
		perMinute = 12,
		price = 5000,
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
