--!strict
-- The upgrades. Each starts at level 1. The Studio's level decides how far the others may go,
-- so the player expands first. The key is saved: never rename one. A save holds how many levels
-- were bought, so 0 or nothing means level 1.

export type Key = "Hands" | "Income" | "Studio"
export type Upgrade = {
	key: Key,
	name: string,
	prices: { number }, -- prices[n] buys level n + 1
	caps: { number }?, -- the highest level allowed at each level of the Studio
}
export type Studio = {
	orders: number, -- on the computer at once
	treats: number, -- in every parcel
	swaps: number, -- per order
	golden: number, -- percent chance of a golden bead
	deeper: number, -- studs behind the shelves, see ExtensionBuilder
	perks: string, -- what is new compared to the level before
	gift: string?, -- the style that comes free with this level
}

local LIST: { Upgrade } = {
	{
		key = "Hands",
		name = "Hands",
		prices = { 400, 2000, 6000 },
		caps = { 1, 2, 3, 4, 4 },
	},
	{
		key = "Income",
		name = "Income",
		prices = { 40, 250, 1200, 4000, 9000, 18000 },
		caps = { 3, 4, 5, 6, 7 },
	},
	{ key = "Studio", name = "Studio", prices = { 600, 3000, 9000, 20000 } },
}
local HANDS = { 3, 4, 5, 6 } -- treats carried at once
local PAY = { 1, 2, 4, 8, 12, 16, 20 } -- times the normal coins
local HELPER_CAPS = { 1, 2, 3, 3, 3 } -- helpers at each level of the Studio
-- A parcel never holds more than 6 treats: OrderView has 6 rows.
local STUDIOS: { Studio } = {
	{ orders = 3, treats = 3, swaps = 1, golden = 5, deeper = 0, perks = "" },
	{
		orders = 4,
		treats = 4,
		swaps = 1,
		golden = 5,
		deeper = 12,
		perks = "+1 order  +1 treat",
		gift = "MintTissue",
	},
	{
		orders = 4,
		treats = 5,
		swaps = 2,
		golden = 5,
		deeper = 20,
		perks = "+1 treat  +1 swap",
		gift = "BerryTape",
	},
	{
		orders = 4,
		treats = 6,
		swaps = 2,
		golden = 10,
		deeper = 28,
		perks = "+1 treat  +5% golden",
		gift = "LilacTissue",
	},
	{
		orders = 4,
		treats = 6,
		swaps = 3,
		golden = 15,
		deeper = 36,
		perks = "+1 swap  +5% golden",
		gift = "StarryTape",
	},
}
local WIDTH, DEPTH = 67, 52 -- of the shop at first, in whole studs; HouseBuilder.Room has the exact size
type Levels = { [string]: number }

local Upgrades = { List = LIST, Studios = STUDIOS }

function Upgrades.find(key: string): Upgrade?
	for _, upgrade in LIST do
		if upgrade.key == key then
			return upgrade
		end
	end
	return nil
end

function Upgrades.level(key: Key, levels: Levels): number
	local upgrade = Upgrades.find(key) :: Upgrade
	return math.min(#upgrade.prices, levels[key] or 0) + 1
end

function Upgrades.studio(levels: Levels): Studio
	return STUDIOS[Upgrades.level("Studio", levels)]
end

-- How big the shop is, such as "61 × 60". The next one is nil at the last level.
function Upgrades.sizes(levels: Levels): (string, string?)
	local bigger = STUDIOS[Upgrades.level("Studio", levels) + 1]
	local function size(studio: Studio): string
		return `{WIDTH} × {DEPTH + studio.deeper}`
	end
	return size(Upgrades.studio(levels)), if bigger then size(bigger) else nil
end

function Upgrades.hands(levels: Levels): number
	return HANDS[Upgrades.level("Hands", levels)]
end

function Upgrades.pay(levels: Levels): number
	return PAY[Upgrades.level("Income", levels)]
end

-- What the next level would give, or nil at the last one.
function Upgrades.nextHands(levels: Levels): number?
	return HANDS[Upgrades.level("Hands", levels) + 1]
end

function Upgrades.nextPay(levels: Levels): number?
	return PAY[Upgrades.level("Income", levels) + 1]
end

function Upgrades.nextPrice(key: Key, levels: Levels): number?
	local upgrade = Upgrades.find(key) :: Upgrade
	return upgrade.prices[Upgrades.level(key, levels)]
end

-- Whether the Studio has to grow before the next level can be bought.
function Upgrades.mustExpand(key: Key, levels: Levels): boolean
	local caps = (Upgrades.find(key) :: Upgrade).caps
	return caps ~= nil and Upgrades.level(key, levels) >= caps[Upgrades.level("Studio", levels)]
end

-- The same for hiring one more helper.
function Upgrades.mustExpandToHire(hired: number, levels: Levels): boolean
	return hired >= HELPER_CAPS[Upgrades.level("Studio", levels)]
end

return Upgrades
