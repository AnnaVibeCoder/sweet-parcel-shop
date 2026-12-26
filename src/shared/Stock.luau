--!strict
-- The Fresh shelf: a few discounted finds that change every few minutes. Everything follows
-- from the clock, so the server and every client agree without sending anything.

local GameConfig = require("./Config/GameConfig")
local Styles = require("./Config/Styles")
local Sweets = require("./Config/Sweets")
local Types = require("./Types")

export type Offer = { kind: Types.BuyKind, key: string, price: number }

local WEIGHTS: { [Types.Rarity]: number } = { Common = 6, Rare = 3, Legendary = 1 }

type Entry = { kind: Types.BuyKind, key: string, price: number, weight: number }

local Stock = {}

function Stock.period(now: number): number
	return now // GameConfig.FreshSeconds
end

function Stock.secondsLeft(now: number): number
	return math.ceil(GameConfig.FreshSeconds - now % GameConfig.FreshSeconds)
end

local function everything(): { Entry }
	local entries: { Entry } = {}
	for _, sweet in Sweets.List do
		if sweet.price > 0 then
			local weight = WEIGHTS[sweet.rarity]
			table.insert(
				entries,
				{ kind = "Sweet", key = sweet.key, price = sweet.price, weight = weight }
			)
		end
	end
	for _, style in Styles.List do
		if style.price > 0 then
			local weight = WEIGHTS[style.rarity]
			table.insert(
				entries,
				{ kind = "Style", key = style.key, price = style.price, weight = weight }
			)
		end
	end
	return entries
end

function Stock.offers(period: number): { Offer }
	-- A small fixed generator: Random could differ between Roblox and the tests.
	local seed = (period * 7919 + 12345) % 2147483647
	local function roll(high: number): number
		seed = (seed * 16807 + 11) % 2147483647
		return seed % high + 1
	end
	for _ = 1, 3 do
		roll(1) -- neighbouring periods start out alike
	end

	local entries = everything()
	local offers: { Offer } = {}
	for _ = 1, GameConfig.FreshOffers do
		local total = 0
		for _, entry in entries do
			total += entry.weight
		end
		local left = roll(total)
		for index, entry in entries do
			left -= entry.weight
			if left <= 0 then
				local price = math.floor(entry.price * (1 - GameConfig.FreshDiscount))
				table.insert(offers, { kind = entry.kind, key = entry.key, price = price })
				table.remove(entries, index)
				break
			end
		end
	end
	return offers
end

-- What it costs right now, including a Fresh discount.
function Stock.price(kind: Types.BuyKind, key: string, fullPrice: number, now: number): number
	for _, offer in Stock.offers(Stock.period(now)) do
		if offer.kind == kind and offer.key == key then
			return offer.price
		end
	end
	return fullPrice
end

return Stock
