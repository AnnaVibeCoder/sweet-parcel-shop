--!strict
-- The pets a die roll can bring. The die has 4 sides, one per trait.
-- Pet keys are saved: never rename one.

local GameConfig = require("./GameConfig")
local Types = require("../Types")

export type Species = "Cat" | "Dog"
export type Trait = {
	name: string,
	chance: number, -- percent; all four add up to 100
	rarity: Types.Rarity,
}
export type Pet = {
	key: string,
	name: string,
	species: Species,
	trait: number, -- the die side, an index into Pets.Traits
	color: Types.Color,
	light: Types.Color, -- muzzle and paws
	spots: { Types.Color }?, -- nil for a plain coat
	eyes: { Types.Color }?, -- left and right; nil for ordinary dark eyes
	glows: boolean, -- shining spots and sparkles
}

local TRAITS: { Trait } = {
	{ name = "Classic", chance = 55, rarity = "Common" },
	{ name = "Rare Eyes", chance = 25, rarity = "Rare" },
	{ name = "Wild Pattern", chance = 15, rarity = "Rare" },
	{ name = "Stardust", chance = 5, rarity = "Legendary" },
}

local LIST: { Pet } = {
	{
		key = "CatClassic",
		name = "Classic Cat",
		species = "Cat",
		trait = 1,
		color = { 240, 165, 95 },
		light = { 255, 240, 220 },
		glows = false,
	},
	{
		key = "DogClassic",
		name = "Classic Dog",
		species = "Dog",
		trait = 1,
		color = { 190, 135, 90 },
		light = { 250, 232, 208 },
		glows = false,
	},
	{
		key = "CatEyes",
		name = "Rare-Eyed Cat",
		species = "Cat",
		trait = 2,
		color = { 245, 242, 240 },
		light = { 255, 215, 220 },
		eyes = { { 60, 170, 255 }, { 255, 185, 40 } },
		glows = false,
	},
	{
		key = "DogEyes",
		name = "Rare-Eyed Dog",
		species = "Dog",
		trait = 2,
		color = { 120, 125, 140 },
		light = { 245, 245, 250 },
		eyes = { { 60, 200, 255 }, { 120, 220, 90 } },
		glows = false,
	},
	{
		key = "CatPattern",
		name = "Patchwork Cat",
		species = "Cat",
		trait = 3,
		color = { 205, 185, 245 },
		light = { 255, 245, 255 },
		spots = { { 255, 140, 185 }, { 110, 175, 240 } },
		glows = false,
	},
	{
		key = "DogPattern",
		name = "Patchwork Dog",
		species = "Dog",
		trait = 3,
		color = { 255, 232, 190 },
		light = { 255, 250, 240 },
		spots = { { 90, 200, 170 }, { 255, 135, 115 } },
		glows = false,
	},
	{
		key = "CatStardust",
		name = "Stardust Cat",
		species = "Cat",
		trait = 4,
		color = { 70, 60, 125 },
		light = { 190, 175, 240 },
		spots = { { 255, 215, 100 }, { 255, 150, 215 } },
		eyes = { { 90, 230, 255 }, { 255, 215, 100 } },
		glows = true,
	},
	{
		key = "DogStardust",
		name = "Stardust Dog",
		species = "Dog",
		trait = 4,
		color = { 40, 85, 125 },
		light = { 165, 215, 240 },
		spots = { { 255, 215, 100 }, { 130, 255, 225 } },
		eyes = { { 255, 150, 215 }, { 255, 215, 100 } },
		glows = true,
	},
}

local Pets = { List = LIST, Traits = TRAITS }

function Pets.find(key: string): Pet?
	for _, pet in LIST do
		if pet.key == key then
			return pet
		end
	end
	return nil
end

-- The first roll is free.
function Pets.rollPrice(rollsSoFar: number): number
	return if rollsSoFar == 0 then 0 else GameConfig.PetRollPrice
end

-- random gives a whole number from low to high. Cats and dogs are equally likely.
function Pets.roll(random: (low: number, high: number) -> number): Pet
	local left = random(1, 100)
	local side = 1
	while left > TRAITS[side].chance do
		left -= TRAITS[side].chance
		side += 1
	end
	local choices: { Pet } = {}
	for _, pet in LIST do
		if pet.trait == side then
			table.insert(choices, pet)
		end
	end
	return choices[random(1, #choices)]
end

return Pets
