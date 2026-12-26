--!strict
-- The rules of one order, from scoop to label. No Roblox APIs, so tests can run it.
-- Functions change the order they are given and say what happened.

local GameConfig = require("./Config/GameConfig")
local Sweets = require("./Config/Sweets")
local Types = require("./Types")
local Upgrades = require("./Config/Upgrades")

export type Result = "Ok" | "Mistake" | "Refused"
export type Roll = (low: number, high: number) -> number -- whole number, both ends included

local LABEL_CHOICES = 3

local OrderLogic = {}

local function pick(list: { string }, roll: Roll): string
	return list[roll(1, #list)]
end

local function rollCandy(keys: { string }, levels: { [string]: number }, roll: Roll): Types.Candy
	local chance = GameConfig.GoldenChance + Upgrades.value("Luck", levels)
	return { key = pick(keys, roll), golden = roll(1, 100) <= chance, packed = false }
end

local function rollRarity(roll: Roll): Types.Rarity
	local chance = GameConfig.OrderChance
	local number = roll(1, 100)
	if number <= chance.Legendary then
		return "Legendary"
	elseif number <= chance.Legendary + chance.Rare then
		return "Rare"
	end
	return "Common"
end

function OrderLogic.new(
	id: string,
	unlocked: { string },
	levels: { [string]: number },
	roll: Roll
): Types.Order
	local names = table.clone(GameConfig.Customers)
	local addresses = {}
	for _ = 1, LABEL_CHOICES do
		table.insert(addresses, table.remove(names, roll(1, #names)) :: string)
	end
	return {
		id = id,
		customer = pick(addresses, roll),
		addresses = addresses,
		wish = pick(unlocked, roll),
		size = GameConfig.BaseOrderSize + Upgrades.value("Scoop", levels),
		stage = "Scoop",
		candies = {},
		swapsLeft = GameConfig.BaseSwaps + Upgrades.value("Swaps", levels),
		mistakes = 0,
		rarity = rollRarity(roll),
	}
end

-- Takes an order off the board. It may have waited there while the player bought upgrades.
function OrderLogic.take(
	board: { Types.Order },
	id: string,
	levels: { [string]: number }
): Types.Order?
	for index, order in board do
		if order.id == id then
			table.remove(board, index)
			order.size = GameConfig.BaseOrderSize + Upgrades.value("Scoop", levels)
			order.swapsLeft = GameConfig.BaseSwaps + Upgrades.value("Swaps", levels)
			return order
		end
	end
	return nil
end

function OrderLogic.scoop(
	order: Types.Order,
	unlocked: { string },
	levels: { [string]: number },
	roll: Roll
): Result
	if order.stage ~= "Scoop" then
		return "Refused"
	end
	for _ = 1, order.size do
		table.insert(order.candies, rollCandy(unlocked, levels, roll))
	end
	order.stage = "Gather"
	return "Ok"
end

-- Swaps are only allowed before the first treat goes in the box.
function OrderLogic.canSwap(order: Types.Order): boolean
	if order.stage ~= "Gather" or order.swapsLeft <= 0 then
		return false
	end
	for _, candy in order.candies do
		if candy.packed then
			return false
		end
	end
	return true
end

-- The new candy is always a different colour.
function OrderLogic.swap(
	order: Types.Order,
	index: number,
	unlocked: { string },
	levels: { [string]: number },
	roll: Roll
): Result
	local old = order.candies[index]
	if not old or not OrderLogic.canSwap(order) then
		return "Refused"
	end
	local others = {}
	for _, key in unlocked do
		if key ~= old.key then
			table.insert(others, key)
		end
	end
	if #others == 0 then
		return "Refused"
	end
	order.candies[index] = rollCandy(others, levels, roll)
	order.swapsLeft -= 1
	return "Ok"
end

function OrderLogic.gather(order: Types.Order, key: string): Result
	if order.stage ~= "Gather" then
		return "Refused"
	end
	local found = false
	local remaining = 0
	for _, candy in order.candies do
		if not candy.packed then
			if not found and candy.key == key then
				candy.packed = true
				found = true
			else
				remaining += 1
			end
		end
	end
	if not found then
		order.mistakes += 1
		return "Mistake"
	end
	if remaining == 0 then
		order.stage = "Tissue"
	end
	return "Ok"
end

-- Tissue first, then tape.
function OrderLogic.wrap(order: Types.Order): Result
	if order.stage == "Tissue" then
		order.stage = "Tape"
		return "Ok"
	elseif order.stage == "Tape" then
		order.stage = "Label"
		return "Ok"
	end
	return "Refused"
end

function OrderLogic.label(order: Types.Order, address: string): Result
	if order.stage ~= "Label" or not table.find(order.addresses, address) then
		return "Refused"
	end
	if address ~= order.customer then
		order.mistakes += 1
		return "Mistake"
	end
	order.stage = "Done"
	return "Ok"
end

-- streak counts perfect parcels in a row, including this one. petBonus is a share, like 0.1.
function OrderLogic.payout(
	order: Types.Order,
	streak: number,
	levels: { [string]: number },
	petBonus: number
): number
	local total = GameConfig.BasePay
	for _, candy in order.candies do
		local sweet = Sweets.find(candy.key)
		if sweet then
			local value = sweet.value
			if candy.golden then
				value *= GameConfig.GoldenMultiplier
			end
			if candy.key == order.wish then
				value *= 1 + GameConfig.WishBonus
			end
			total += value
		end
	end
	local streakBonus = math.min(streak * GameConfig.StreakBonus, GameConfig.MaxStreakBonus)
	local multiplier = 1 + streakBonus + Upgrades.value("Paper", levels) + petBonus
	return math.floor(total * multiplier * GameConfig.OrderPay[order.rarity] + 0.5)
end

return OrderLogic
