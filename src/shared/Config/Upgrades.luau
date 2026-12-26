--!strict
-- The key is saved: never rename one. prices[n] buys level n; each level adds `step`.

export type Upgrade = {
	key: string,
	name: string,
	description: string,
	step: number,
	prices: { number },
}

local LIST: { Upgrade } = {
	{
		key = "Scoop",
		name = "Bigger Scoop",
		description = "+1 sweet in every parcel",
		step = 1,
		prices = { 200, 700, 2000 },
	},
	{
		key = "Swaps",
		name = "Steady Hand",
		description = "+1 candy swap per order",
		step = 1,
		prices = { 120, 500, 1500 },
	},
	{
		key = "Paper",
		name = "Fancy Paper",
		description = "+10% coins per parcel",
		step = 0.1,
		prices = { 150, 350, 800, 1600, 3000 },
	},
	{
		key = "Luck",
		name = "Golden Touch",
		description = "+3% chance of golden candy",
		step = 3,
		prices = { 100, 300, 700, 1500 },
	},
}

local Upgrades = { List = LIST }

function Upgrades.find(key: string): Upgrade?
	for _, upgrade in LIST do
		if upgrade.key == key then
			return upgrade
		end
	end
	return nil
end

function Upgrades.value(key: string, levels: { [string]: number }): number
	local upgrade = Upgrades.find(key)
	return if upgrade then upgrade.step * (levels[key] or 0) else 0
end

return Upgrades
