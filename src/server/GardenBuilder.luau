--!strict
-- The shared garden between the houses: lawn, paths, fountain, trees and flowers.

local Parts = require(script.Parent.Parts)

local LAWN = 86 -- reaches exactly to the four shop floors
local FOUNTAIN_WIDTH = 9
local PATH_WIDTH = 9
local CORNER = 26 -- where the trees stand, from the middle

local GRASS = Color3.fromRGB(150, 210, 140)
local STONE = Color3.fromRGB(245, 230, 215)
local WATER = Color3.fromRGB(120, 205, 240)
local BARK = Color3.fromRGB(165, 115, 80)
local LEAVES = Color3.fromRGB(120, 190, 120)
local WOOD = Color3.fromRGB(226, 184, 140)
local SPAWN_DISTANCE = 12 -- from the middle
local PETALS = {
	Color3.fromRGB(255, 140, 185),
	Color3.fromRGB(255, 215, 100),
	Color3.fromRGB(190, 150, 240),
	Color3.fromRGB(255, 255, 255),
}

local GardenBuilder = {}

local function ball(parent: Instance, name: string, width: number, at: CFrame, color: Color3): Part
	local part = Parts.block(parent, name, Vector3.new(width, width, width), at, color)
	part.Shape = Enum.PartType.Ball
	part.CanCollide = false
	return part
end

local function buildFountain(garden: Instance)
	local function disc(name: string, width: number, height: number, y: number, color: Color3): Part
		return Parts.disc(garden, name, width, height, CFrame.new(0, y, 0), color)
	end
	disc("Basin", FOUNTAIN_WIDTH, 1.4, 0.7, STONE)
	disc("Water", FOUNTAIN_WIDTH - 1.4, 0.1, 1.42, WATER)
	disc("Column", 1.2, 4, 2, STONE)
	disc("Bowl", 4, 0.5, 4, STONE)
	disc("BowlWater", 3.4, 0.1, 4.27, WATER)
	ball(garden, "Drop", 1.2, CFrame.new(0, 4.9, 0), WATER)
end

local function buildCorner(garden: Instance, turn: CFrame)
	local spot = turn * CFrame.new(CORNER, 0, CORNER)
	Parts.block(garden, "Trunk", Vector3.new(1.4, 6, 1.4), spot * CFrame.new(0, 3, 0), BARK)
	ball(garden, "Leaves", 7, spot * CFrame.new(0, 8, 0), LEAVES)
	ball(garden, "Leaves", 5, spot * CFrame.new(2.4, 6.8, 1), LEAVES)
	ball(garden, "Leaves", 5, spot * CFrame.new(-2, 7, -1.6), LEAVES)
	for index = 1, 8 do
		local angle = index / 8 * math.pi * 2
		local at = spot * CFrame.new(math.cos(angle) * 4, 0, math.sin(angle) * 4)
		local stem = Vector3.new(0.15, 1, 0.15)
		Parts.block(garden, "Stem", stem, at * CFrame.new(0, 0.5, 0), LEAVES).CanCollide = false
		ball(garden, "Flower", 0.8, at * CFrame.new(0, 1.2, 0), PETALS[index % #PETALS + 1])
	end
	-- A bench beside the round path, facing the fountain.
	local bench = turn * CFrame.Angles(0, math.rad(45), 0) * CFrame.new(0, 0, 14)
	Parts.block(garden, "Bench", Vector3.new(5, 0.4, 1.6), bench * CFrame.new(0, 1.4, 0), WOOD)
	Parts.block(
		garden,
		"BenchBack",
		Vector3.new(5, 1.4, 0.3),
		bench * CFrame.new(0, 2.5, 0.8),
		WOOD
	)
	for _, x in { -2, 2 } do
		local leg = bench * CFrame.new(x, 0.6, 0)
		Parts.block(garden, "BenchLeg", Vector3.new(0.4, 1.2, 1.4), leg, BARK)
	end
end

-- An invisible pad that faces the house on its side of the garden.
local function buildSpawn(garden: Instance, turn: CFrame): SpawnLocation
	local pad = Instance.new("SpawnLocation")
	pad.Name = "Spawn"
	pad.Anchored = true
	pad.Neutral = true
	pad.Duration = 0
	pad.Transparency = 1
	pad.CanCollide = false
	pad.Size = Vector3.new(6, 0.2, 6)
	pad.CFrame = turn * CFrame.new(0, 0.2, -SPAWN_DISTANCE)
	pad.Parent = garden
	return pad
end

-- Returns the spawns, in the order of the houses they face.
function GardenBuilder.build(parent: Instance): { SpawnLocation }
	local garden = Parts.group("Garden", "Model", parent)
	Parts.block(garden, "Lawn", Vector3.new(LAWN, 0.5, LAWN), CFrame.new(0, -0.25, 0), GRASS)
	-- Paths lie at slightly different heights so they never flicker where they cross.
	Parts.disc(garden, "RoundPath", 24, 0.12, CFrame.new(0, 0.06, 0), STONE).CanCollide = false
	for index, size in { Vector3.new(PATH_WIDTH, 0.1, LAWN), Vector3.new(LAWN, 0.08, PATH_WIDTH) } do
		local at = CFrame.new(0, size.Y / 2, 0)
		Parts.block(garden, `Path{index}`, size, at, STONE).CanCollide = false
	end
	buildFountain(garden)
	local spawns: { SpawnLocation } = {}
	for index = 1, 4 do
		local turn = CFrame.Angles(0, math.rad(90 * (index - 1)), 0)
		buildCorner(garden, turn)
		spawns[index] = buildSpawn(garden, turn)
	end
	return spawns
end

return GardenBuilder
