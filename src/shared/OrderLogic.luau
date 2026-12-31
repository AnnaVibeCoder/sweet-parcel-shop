--!strict
-- The rules of one order, from scooping to posting. No Roblox APIs, so tests can run it.
-- Functions change the order they are given and say what happened.

local GameConfig = require("./Config/GameConfig")
local Sweets = require("./Config/Sweets")
local Types = require("./Types")
local Upgrades = require("./Config/Upgrades")

export type Result = "Ok" | "Mistake" | "Refused"
-- Full: no more fits in the hands. Enough: this order has all it needs of that treat.
export type GatherResult = Result | "Full" | "Enough"
export type Roll = (low: number, high: number) -> number -- whole number, both ends included

local LABEL_CHOICES = 3

local OrderLogic = {}

local function pick(list: { string }, roll: Roll): string
	return list[roll(1, #list)]
end

local function rollCandy(keys: { string }, levels: { [string]: number }, roll: Roll): Types.Candy
	local chance = Upgrades.studio(levels).golden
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

-- The names on the labels to choose from. The first guest is the customer, the next ones are on
-- the wrong labels; made-up names fill the gaps.
local function rollAddresses(guests: { Types.Guest }, roll: Roll): { string }
	local addresses = {}
	for _, guest in guests do
		if #addresses < LABEL_CHOICES and not table.find(addresses, guest.name) then
			table.insert(addresses, guest.name)
		end
	end
	local names = table.clone(GameConfig.Customers)
	while #addresses < LABEL_CHOICES do
		local name = table.remove(names, roll(1, #names)) :: string
		if not table.find(addresses, name) then
			table.insert(addresses, name)
		end
	end
	return addresses
end

-- guests: real people who may order, the next one first; see CustomerService.
function OrderLogic.new(
	id: string,
	unlocked: { string },
	levels: { [string]: number },
	roll: Roll,
	guests: { Types.Guest }?
): Types.Order
	local guest = if guests then guests[1] else nil
	local addresses = rollAddresses(guests or {}, roll)
	local customer = if guest then guest.name else pick(addresses, roll)
	if guest then
		local place = roll(1, LABEL_CHOICES)
		addresses[1], addresses[place] = addresses[place], addresses[1]
	end
	return {
		id = id,
		customer = customer,
		guest = guest,
		addresses = addresses,
		wish = pick(unlocked, roll),
		size = Upgrades.studio(levels).treats,
		stage = "Scoop",
		candies = {},
		swapsLeft = Upgrades.studio(levels).swaps,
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
			order.size = Upgrades.studio(levels).treats
			order.swapsLeft = Upgrades.studio(levels).swaps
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

-- Swaps are only allowed before the first treat is taken from the shelf.
function OrderLogic.canSwap(order: Types.Order): boolean
	if order.stage ~= "Gather" or order.swapsLeft <= 0 then
		return false
	end
	for _, candy in order.candies do
		if candy.packed or candy.held then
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

-- The keys of the treats in the player's hands.
function OrderLogic.held(order: Types.Order): { string }
	local keys = {}
	for _, candy in order.candies do
		if candy.held then
			table.insert(keys, candy.key)
		end
	end
	return keys
end

-- Takes a treat from the shelf. hands is how many can be carried at once.
function OrderLogic.gather(order: Types.Order, key: string, hands: number): GatherResult
	if order.stage ~= "Gather" then
		return "Refused"
	end
	local isWanted = false
	local found: Types.Candy? = nil
	for _, candy in order.candies do
		if candy.key == key then
			isWanted = true
			found = if candy.packed or candy.held then found else candy
		end
	end
	if not isWanted then
		order.mistakes += 1
		return "Mistake"
	elseif not found then
		return "Enough"
	elseif #OrderLogic.held(order) >= hands then
		return "Full"
	end
	found.held = true
	return "Ok"
end

-- Whether the player has to go to the box now: their hands are full, or nothing is left to take.
function OrderLogic.mustPutDown(order: Types.Order, hands: number): boolean
	local held = #OrderLogic.held(order)
	if order.stage ~= "Gather" or held == 0 then
		return false
	end
	local left = 0
	for _, candy in order.candies do
		left += if candy.packed or candy.held then 0 else 1
	end
	return held >= hands or left == 0
end

-- Puts everything in the player's hands into the box.
function OrderLogic.putDown(order: Types.Order): Result
	if order.stage ~= "Gather" or #OrderLogic.held(order) == 0 then
		return "Refused"
	end
	local isComplete = true
	for _, candy in order.candies do
		candy.packed = candy.packed or candy.held == true
		candy.held = nil
		isComplete = isComplete and candy.packed
	end
	if isComplete then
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
	order.stage = "Post"
	return "Ok"
end

function OrderLogic.post(order: Types.Order): Result
	if order.stage ~= "Post" then
		return "Refused"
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
	local multiplier = (1 + streakBonus + petBonus) * Upgrades.pay(levels)
	return math.floor(total * multiplier * GameConfig.OrderPay[order.rarity] + 0.5)
end

return OrderLogic
