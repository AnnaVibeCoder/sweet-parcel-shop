--!strict
-- The shared garden between the houses: lawn, paths, fountain, trees, flowers and benches.
-- The models come from assets/Garden.rbxm, made from art/sculta. Players walk through their
-- meshes, so simple invisible parts stand in for what should stop them.

local ServerStorage = game:GetService("ServerStorage")

local HouseBuilder = require(script.Parent.HouseBuilder)
local Parts = require(script.Parent.Parts)

local LAWN = 112 -- reaches exactly to the four shop floors
local PATH_WIDTH = 11
local ROUND_PATH = 34 -- width
local ROUND_BLOCKS = 16 -- turned blocks that make the round path; Roblox's discs show corners
local FOUNTAIN_SCALE, TREE_SCALE = 1.35, 1.25 -- how much bigger than their models
local CORNER = 33 -- where the trees stand, from the middle
local BED_NEAR, BED_FAR = 13, 31 -- where the flower beds along the paths lie
local BENCH_DISTANCE = 19.5
local SPAWN_DISTANCE = 23 -- from the middle; nearer, the camera would be inside the fountain

local GRASS = Color3.fromRGB(150, 210, 140) -- the Ground in default.project.json has it too
local STONE = Color3.fromRGB(245, 230, 215)
local DROPS = Color3.fromRGB(215, 242, 255)

local GardenBuilder = {}

-- From the middle of the garden to the middle of each house.
GardenBuilder.HOUSE_DISTANCE = LAWN / 2 + HouseBuilder.FLOOR_FRONT

-- What stands beside each house, measured from its middle. There is a tree outside every side
-- window; flowers alone are too low to be seen over the sill.
local GROUND = -0.4 -- top of the Ground in default.project.json, a little below the lawn
local SIDE_TREES =
	{ Vector3.new(46, GROUND, -8), Vector3.new(56, GROUND, 4), Vector3.new(48, GROUND, 16) }
local SIDE_BEDS = { Vector3.new(60, GROUND, -14) }

local function copyModel(
	garden: Instance,
	name: string,
	at: CFrame,
	castsShadow: boolean,
	scale: number?
)
	local growth = scale or 1
	local model = ServerStorage.Garden:FindFirstChild(name):Clone()
	for _, item in model:GetChildren() do
		local part = item :: MeshPart
		part.Size *= growth
		part.CFrame = at * (part.CFrame + part.CFrame.Position * (growth - 1))
		part.CastShadow = castsShadow
	end
	model.Parent = garden
end

local function hide(part: Part)
	part.Transparency = 1
	part.CastShadow = false
end

-- Small drops that jump up where the water lands.
local function addSplash(garden: Instance)
	local size = Vector3.new(6.6 * FOUNTAIN_SCALE, 0.1, 6.6 * FOUNTAIN_SCALE)
	local at = CFrame.new(0, 1.5 * FOUNTAIN_SCALE, 0)
	local surface = Parts.block(garden, "Splash", size, at, DROPS)
	hide(surface)
	surface.CanCollide = false
	surface.CanQuery = false
	local drops = Instance.new("ParticleEmitter")
	drops.Rate = 16
	drops.Lifetime = NumberRange.new(0.4, 0.8)
	drops.Speed = NumberRange.new(2, 4)
	drops.SpreadAngle = Vector2.new(25, 25)
	drops.Acceleration = Vector3.new(0, -9, 0)
	drops.Size = NumberSequence.new(0.35, 0.05)
	drops.Color = ColorSequence.new(DROPS)
	drops.Parent = surface
end

-- All paths have one height and colour, so no edge shows where they cross.
local function buildPaths(garden: Instance)
	local function path(name: string, width: number, length: number, angle: number)
		local at = CFrame.new(0, 0.05, 0) * CFrame.Angles(0, angle, 0)
		local part = Parts.block(garden, name, Vector3.new(width, 0.1, length), at, STONE)
		part.CanCollide = false
		part.CastShadow = false
	end
	path("Path", PATH_WIDTH, LAWN, 0)
	path("Path", PATH_WIDTH, LAWN, math.pi / 2)
	local width = ROUND_PATH * math.tan(math.pi / ROUND_BLOCKS / 2)
	for index = 1, ROUND_BLOCKS do
		path("RoundPath", width, ROUND_PATH, math.pi * index / ROUND_BLOCKS)
	end
end

local function buildFountain(garden: Instance)
	copyModel(garden, "Fountain", CFrame.new(), true, FOUNTAIN_SCALE)
	local function wall(name: string, width: number, height: number, y: number)
		local at = CFrame.new(0, y * FOUNTAIN_SCALE, 0)
		hide(Parts.disc(garden, name, width * FOUNTAIN_SCALE, height * FOUNTAIN_SCALE, at, STONE))
	end
	wall("BasinWall", 10, 1.65, 0.82)
	wall("BowlWall", 4, 4, 3.6)
	addSplash(garden)
end

-- A tree in a flower bed. Each is turned another way, so they do not look the same.
local function plantTree(parent: Instance, spot: CFrame, turned: number)
	copyModel(parent, "FlowerBed", spot, false, TREE_SCALE)
	local at = spot * CFrame.Angles(0, turned, 0) + Vector3.new(0, 0.2, 0)
	copyModel(parent, "Tree", at, true, TREE_SCALE)
	hide(Parts.disc(parent, "TrunkWall", 1.8 * TREE_SCALE, 7, spot * CFrame.new(0, 3.5, 0), STONE))
end

-- Trees and flowers on both sides of a house.
local function buildSideGardens(garden: Instance, index: number, turn: CFrame)
	local plants = Parts.group("SideGarden", "Model", garden)
	local house = turn * CFrame.new(0, 0, -GardenBuilder.HOUSE_DISTANCE)
	for _, side in { -1, 1 } do
		for number, spot in SIDE_TREES do
			local at = house * CFrame.new(side * spot.X, spot.Y, spot.Z)
			plantTree(plants, at, index * 1.3 + number * 2.3 + side)
		end
		for _, spot in SIDE_BEDS do
			copyModel(plants, "FlowerBed", house * CFrame.new(side * spot.X, spot.Y, spot.Z), false)
		end
	end
end

local function buildCorner(garden: Instance, index: number, turn: CFrame)
	plantTree(garden, turn * CFrame.new(CORNER, 0, CORNER), index * 1.9)
	-- Two more flower beds, one beside each path that leads to a house.
	copyModel(garden, "FlowerBed", turn * CFrame.new(BED_NEAR, 0, BED_FAR), false)
	copyModel(garden, "FlowerBed", turn * CFrame.new(BED_FAR, 0, BED_NEAR), false)

	-- A bench beside the round path, facing the fountain.
	local bench = turn
		* CFrame.Angles(0, math.rad(45), 0)
		* CFrame.new(0, 0, BENCH_DISTANCE)
		* CFrame.Angles(0, math.pi, 0)
	copyModel(garden, "Bench", bench, true)
	-- The back reaches the ground: players climb over ledges as if they were ladders.
	local seat, back = Vector3.new(5.8, 1.6, 2.4), Vector3.new(5.8, 3.8, 0.4)
	hide(Parts.block(garden, "BenchSeat", seat, bench * CFrame.new(0, 0.8, 0.2), STONE))
	hide(Parts.block(garden, "BenchBack", back, bench * CFrame.new(0, 1.9, -1.05), STONE))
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
	buildPaths(garden)
	buildFountain(garden)
	local spawns: { SpawnLocation } = {}
	for index = 1, 4 do
		local turn = CFrame.Angles(0, math.rad(90 * (index - 1)), 0)
		buildCorner(garden, index, turn)
		buildSideGardens(garden, index, turn)
		spawns[index] = buildSpawn(garden, turn)
	end
	return spawns
end

return GardenBuilder
