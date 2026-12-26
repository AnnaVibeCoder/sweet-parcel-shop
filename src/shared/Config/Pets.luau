--!strict
-- Pets: a roll gives a cat or dog with four traits. A whole look is one saved string,
-- "Cat:Vanilla:Button:Chatty:Calm", so never rename a key.

local GameConfig = require("./GameConfig")
local Types = require("../Types")

export type Rarity = Types.Rarity | "Uncommon"
export type Slot = "Coat" | "Eyes" | "Heart" | "Star"
export type Trait = { key: string, chance: number, rarity: Rarity } -- percent; each list adds up to 100
export type Coat = Trait & {
	base: Types.Color,
	light: Types.Color, -- belly and paws
	points: Types.Color?, -- ears and tail, if not the base colour
	mask: Types.Color?, -- a patch over the face
	stripes: Types.Color?,
	spots: { Types.Color }?,
	glows: boolean?,
}
export type Eyes = Trait & {
	left: Types.Color,
	right: Types.Color,
	isSleepy: boolean?,
	isStarry: boolean?,
}
export type Look = { species: "Cat" | "Dog", Coat: Coat, Eyes: Eyes, Heart: Trait, Star: Trait }
export type Level = { name: string, orders: number, bonus: number, size: number }

type Random = (low: number, high: number) -> number

local WHITE = { 250, 246, 242 }

local COATS: { Coat } = {
	{ key = "Vanilla", chance = 25, rarity = "Common", base = { 252, 244, 232 }, light = WHITE },
	{
		key = "Cocoa",
		chance = 25,
		rarity = "Common",
		base = { 160, 115, 82 },
		light = WHITE,
		mask = WHITE,
		stripes = { 112, 76, 54 },
	},
	{
		key = "Marmalade",
		chance = 14,
		rarity = "Uncommon",
		base = { 242, 165, 92 },
		light = { 255, 238, 214 },
		stripes = { 215, 120, 60 },
	},
	{
		key = "Raincloud",
		chance = 14,
		rarity = "Uncommon",
		base = { 142, 150, 170 },
		light = { 222, 226, 236 },
	},
	{
		key = "Toffee",
		chance = 8,
		rarity = "Rare",
		base = { 240, 224, 202 },
		light = { 240, 224, 202 },
		points = { 112, 84, 74 },
		mask = { 150, 116, 100 },
	},
	{
		key = "Patchwork",
		chance = 8,
		rarity = "Rare",
		base = WHITE,
		light = WHITE,
		points = { 240, 155, 85 },
		spots = { { 240, 155, 85 }, { 88, 70, 72 } },
	},
	{
		key = "Sherbet",
		chance = 3,
		rarity = "Legendary",
		base = { 255, 205, 225 },
		light = { 255, 245, 215 },
		points = { 190, 170, 245 },
		spots = { { 150, 215, 245 }, { 190, 170, 245 }, { 255, 230, 140 } },
	},
	{
		key = "Stardust",
		chance = 3,
		rarity = "Legendary",
		base = { 72, 62, 128 },
		light = { 150, 135, 215 },
		points = { 48, 42, 95 },
		spots = { { 255, 215, 100 }, { 255, 150, 215 } },
		glows = true,
	},
}

local BROWN = { 110, 72, 52 }
local SKY = { 95, 160, 235 }
local GOLD = { 245, 185, 60 }

local EYES: { Eyes } = {
	{ key = "Button", chance = 40, rarity = "Common", left = BROWN, right = BROWN },
	{
		key = "Honey",
		chance = 20,
		rarity = "Uncommon",
		left = { 222, 130, 55 },
		right = { 222, 130, 55 },
	},
	{
		key = "Minty",
		chance = 15,
		rarity = "Uncommon",
		left = { 90, 195, 145 },
		right = { 90, 195, 145 },
	},
	{ key = "Sky", chance = 10, rarity = "Rare", left = SKY, right = SKY },
	{ key = "Dozy", chance = 8, rarity = "Rare", left = SKY, right = SKY, isSleepy = true },
	{ key = "Two-Tone", chance = 4, rarity = "Legendary", left = SKY, right = GOLD },
	{
		key = "Starry",
		chance = 3,
		rarity = "Legendary",
		left = GOLD,
		right = GOLD,
		isStarry = true,
	},
}

local HEARTS: { Trait } = {
	{ key = "Chatty", chance = 30, rarity = "Common" },
	{ key = "Cuddly", chance = 30, rarity = "Common" },
	{ key = "Silly", chance = 17, rarity = "Uncommon" },
	{ key = "Shy", chance = 13, rarity = "Uncommon" },
	{ key = "Fancy", chance = 7, rarity = "Rare" },
	{ key = "Heroic", chance = 3, rarity = "Legendary" },
}

local STARS: { Trait } = {
	{ key = "Calm", chance = 30, rarity = "Common" },
	{ key = "Curious", chance = 30, rarity = "Common" },
	{ key = "Snacky", chance = 17, rarity = "Uncommon" },
	{ key = "Bouncy", chance = 13, rarity = "Uncommon" },
	{ key = "Dreamy", chance = 7, rarity = "Rare" },
	{ key = "Lucky", chance = 3, rarity = "Legendary" },
}

-- A pet grows with every order shipped. bonus is extra pay; size is its scale.
local LEVELS: { Level } = {
	{ name = "Baby", orders = 0, bonus = 0.05, size = 0.62 },
	{ name = "Junior", orders = 8, bonus = 0.1, size = 0.7 },
	{ name = "Teen", orders = 24, bonus = 0.15, size = 0.78 },
	{ name = "Grown-up", orders = 60, bonus = 0.2, size = 0.86 },
}

local Pets = {
	Coats = COATS,
	Eyes = EYES,
	Levels = LEVELS,
	Slots = { "Coat", "Eyes", "Heart", "Star" } :: { Slot },
	Traits = { Coat = COATS, Eyes = EYES, Heart = HEARTS, Star = STARS } :: { [Slot]: { any } },
	Names = { "Biscuit", "Peanut", "Noodle", "Waffles", "Pickle", "Muffin", "Pebble", "Sprinkles" },
}

local function find(list: { any }, key: string): any
	for _, trait in list do
		if trait.key == key then
			return trait
		end
	end
	return nil
end

-- nil for "" and for anything that is not a real look.
function Pets.read(text: string): Look?
	local parts = string.split(text, ":")
	local species = parts[1]
	if #parts ~= 5 or (species ~= "Cat" and species ~= "Dog") then
		return nil
	end
	local look: any = { species = species }
	for index, slot in Pets.Slots do
		look[slot] = find(Pets.Traits[slot], parts[index + 1])
		if not look[slot] then
			return nil
		end
	end
	return look
end

local function pick(list: { any }, random: Random): string
	local left = random(1, 100)
	for _, trait in list do
		left -= trait.chance
		if left <= 0 then
			return trait.key
		end
	end
	error("the chances do not add up to 100")
end

-- random gives a whole number from low to high. Cats and dogs are equally likely.
function Pets.roll(random: Random): string
	local parts = { if random(1, 2) == 1 then "Cat" else "Dog" }
	for _, slot in Pets.Slots do
		table.insert(parts, pick(Pets.Traits[slot], random))
	end
	return table.concat(parts, ":")
end

-- Seconds until the next free roll, 0 when it is ready. lastFreeAt is 0 before the first.
function Pets.freeRollIn(lastFreeAt: number, now: number): number
	return if lastFreeAt == 0
		then 0
		else math.max(0, lastFreeAt + GameConfig.PetFreeRollSeconds - now)
end

-- The pet's level after that many orders, and the one after it (nil when fully grown).
function Pets.level(orders: number): (Level, Level?)
	local current = 1
	for index, level in LEVELS do
		if orders >= level.orders then
			current = index
		end
	end
	return LEVELS[current], LEVELS[current + 1]
end

-- Extra pay as a share, 0 without a pet.
function Pets.bonus(look: string, orders: number): number
	return if Pets.read(look) then Pets.level(orders).bonus else 0
end

return Pets
