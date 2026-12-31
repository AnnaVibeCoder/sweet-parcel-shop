--!strict
-- The shared garden between the houses: lawn, paths, fountain, trees, flowers and benches.
-- The models come from assets/Garden.rbxm, made from art/sculta, and the tree and the grass by
-- tools/grow-garden. Players walk through their
-- meshes, so simple invisible parts stand in for what should stop them.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local HouseBuilder = require(script.Parent.HouseBuilder)
local Houses = require(ReplicatedStorage.Shared.Config.Houses)
local Parts = require(script.Parent.Parts)

-- From the middle to each shop floor. Wide enough that eight houses do not touch.
local LAWN = 100.5
-- The stone paths, as long and wide as tools/grow-garden makes them.
local PATH_WIDTH, PATH_PIECE = 9.6, 13.08
local RING = 22 -- from the middle to where the stones around the fountain end
local FOUNTAIN_SCALE, TREE_SCALE = 1.35, 1.25 -- how much bigger than their models
local CORNER_TREES = { 56, 80 } -- between two paths, from the middle
local BED_SIDE, BED_DISTANCE = 13, 70 -- the flower beds: from the path, and from the middle
local BENCH_DISTANCE = 25
local SPAWN_DISTANCE = 62 -- from the middle; a few seconds from the door

-- Tufts of grass grow in round patches this wide from their middle, all over the lawn.
local PATCH, PATCH_STEP = 3, 4.2
local BLADES = 0.6 -- how high the blades are, next to their model
local GRASS_FROM, GRASS_TO = 28, 84 -- from behind the benches to in front of the fences
local GRASS = Color3.fromRGB(158, 236, 118) -- the Ground in default.project.json has it too
-- Soft and even; the material called Grass is rough. Nothing clear may lie on the lawn: Roblox
-- would draw it over the pink path of the hints.
local LAWN_MATERIAL = Enum.Material.Carpet
local STONE = Color3.fromRGB(245, 230, 215)
local DROPS = Color3.fromRGB(215, 242, 255)

local GardenBuilder = {}

-- From the middle of the garden to the middle of each house.
GardenBuilder.HOUSE_DISTANCE = LAWN + HouseBuilder.FLOOR_FRONT

local STEP = 2 * math.pi / #Houses -- the angle from one house to the next

-- Turned so that this house lies straight ahead of the middle of the garden.
function GardenBuilder.turnOf(slot: number): CFrame
	return CFrame.Angles(0, STEP * (slot - 1), 0)
end

-- What stands between two houses, measured from the middle of the garden. There is a tree outside
-- every side window; flowers alone are too low to be seen over the sill.
local GROUND = -0.4 -- top of the Ground in default.project.json, a little below the lawn
local SIDE_TREES = { -8, 7.5, 23 } -- from the distance of the houses
local SIDE_BED = 37

local function copyModel(
	garden: Instance,
	name: string,
	at: CFrame,
	castsShadow: boolean,
	scale: number?
): Model
	local growth = scale or 1
	local model = ServerStorage.Garden:FindFirstChild(name):Clone()
	for _, item in model:GetChildren() do
		local part = item :: MeshPart
		part.Size *= growth
		part.CFrame = at * (part.CFrame + part.CFrame.Position * (growth - 1))
		part.CastShadow = castsShadow
	end
	model.Parent = garden
	return model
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

-- One slab from the middle to each house. Together they have a corner between every two houses.
local function buildLawn(garden: Instance)
	local size = Vector3.new(2 * LAWN * math.tan(STEP / 2), 0.5, LAWN)
	for slot in Houses do
		local at = GardenBuilder.turnOf(slot) * CFrame.new(0, -0.25, -LAWN / 2)
		Parts.block(garden, "Lawn", size, at, GRASS).Material = LAWN_MATERIAL
	end
end

-- Stepping stones: a ring around the fountain, and from there a path to every house.
local function buildPaths(garden: Instance)
	local function lay(name: string, at: CFrame)
		copyModel(garden, name, at, false)
	end
	lay("StoneRing", CFrame.new())
	for slot in Houses do
		for piece = 1, math.round((LAWN - RING) / PATH_PIECE) do
			local at = CFrame.new(0, 0, -RING - (piece - 0.5) * PATH_PIECE)
			lay("StonePath", GardenBuilder.turnOf(slot) * at)
		end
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

-- Trees and flowers between two houses, seen from the side windows of both.
local function buildSideGarden(garden: Instance, index: number, between: CFrame)
	local plants = Parts.group("SideGarden", "Model", garden)
	for number, further in SIDE_TREES do
		local distance = GardenBuilder.HOUSE_DISTANCE + further
		local spot = between * CFrame.new(0, GROUND, -distance)
		plantTree(plants, spot, index * 1.3 + number * 2.3)
	end
	copyModel(
		plants,
		"FlowerBed",
		between * CFrame.new(0, GROUND, -GardenBuilder.HOUSE_DISTANCE - SIDE_BED),
		false
	)
end

-- Flowers beside the path to a house.
local function buildPathBeds(garden: Instance, turn: CFrame)
	for _, side in { -1, 1 } do
		copyModel(garden, "FlowerBed", turn * CFrame.new(side * BED_SIDE, 0, -BED_DISTANCE), false)
	end
end

local function buildCorner(garden: Instance, index: number, between: CFrame)
	for number, distance in CORNER_TREES do
		local spot = between * CFrame.new(0, 0, -distance)
		plantTree(garden, spot, index * 1.9 + number * 2.3)
		local petals = spot * CFrame.Angles(0, index * 1.1 + number, 0)
		copyModel(garden, "FallenPetals", petals, false, TREE_SCALE)
	end
	-- A bench beside the round path, facing the fountain.
	local bench = between * CFrame.new(0, 0, -BENCH_DISTANCE)
	copyModel(garden, "Bench", bench, true)
	-- The back reaches the ground: players climb over ledges as if they were ladders.
	local seat, back = Vector3.new(5.8, 1.6, 2.4), Vector3.new(5.8, 3.8, 0.4)
	hide(Parts.block(garden, "BenchSeat", seat, bench * CFrame.new(0, 0.8, 0.2), STONE))
	hide(Parts.block(garden, "BenchBack", back, bench * CFrame.new(0, 1.9, -1.05), STONE))
end

-- Whether a patch of grass here stays off the paths, the flower beds, and what stands around them.
local function canGrow(x: number, z: number): boolean
	local spot = Vector3.new(x, 0, z)
	if spot.Magnitude < GRASS_FROM + PATCH then
		return false
	end
	for slot in Houses do
		local turn = GardenBuilder.turnOf(slot)
		local place = turn:PointToObjectSpace(spot)
		local ahead, side = -place.Z, math.abs(place.X)
		if ahead > GRASS_TO - PATCH or (ahead > 0 and side < PATH_WIDTH / 2 + PATCH) then
			return false
		end
		if Vector3.new(side - BED_SIDE, 0, ahead - BED_DISTANCE).Magnitude < 4.6 + PATCH then
			return false
		end
		local between = turn * CFrame.Angles(0, STEP / 2, 0)
		for _, distance in CORNER_TREES do
			local tree = (between * CFrame.new(0, 0, -distance)).Position
			if (spot - tree).Magnitude < 4.6 * TREE_SCALE + PATCH then
				return false
			end
		end
	end
	return true
end

local function buildGrass(garden: Instance)
	local lawn = Parts.group("Grass", "Model", garden)
	local reach = math.ceil(GRASS_TO * 1.1 / PATCH_STEP)
	for row = -reach, reach do
		for column = -reach, reach do
			-- Every other row is moved, and every patch a little, so no lines show.
			local wobble = math.sin(row * 12.9 + column * 78.2)
			local x = (column + (row % 2) / 2) * PATCH_STEP + wobble
			local z = row * PATCH_STEP * 0.87 + math.cos(row * 39.3 + column * 11.1)
			if canGrow(x, z) then
				local at = CFrame.new(x, 0, z) * CFrame.Angles(0, wobble * 9, 0)
				for _, item in copyModel(lawn, "Grass", at, false):GetChildren() do
					local blades = item :: MeshPart
					blades.Size *= Vector3.new(1, BLADES, 1)
					blades.CFrame -= Vector3.new(0, blades.CFrame.Y * (1 - BLADES), 0)
				end
			end
		end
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
	buildLawn(garden)
	buildPaths(garden)
	buildFountain(garden)
	buildGrass(garden)
	local spawns: { SpawnLocation } = {}
	for slot in Houses do
		local turn = GardenBuilder.turnOf(slot)
		local between = turn * CFrame.Angles(0, STEP / 2, 0) -- halfway to the next house
		buildPathBeds(garden, turn)
		buildCorner(garden, slot, between)
		buildSideGarden(garden, slot, between)
		spawns[slot] = buildSpawn(garden, turn)
	end
	return spawns
end

return GardenBuilder
