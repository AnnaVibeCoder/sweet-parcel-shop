--!strict
-- Builds cats and dogs out of simple parts. They face -Z, with the pivot on the floor.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Pets = require(ReplicatedStorage.Shared.Config.Pets)
local Types = require(ReplicatedStorage.Shared.Types)

type Paint = (shape: Enum.PartType, size: Vector3, at: CFrame, color: Color3) -> Part

local INK = Color3.fromRGB(55, 40, 50)
local NOSE = Color3.fromRGB(235, 125, 145)
local COLLAR = Color3.fromRGB(236, 120, 156)
local Ball, Block, Cylinder = Enum.PartType.Ball, Enum.PartType.Block, Enum.PartType.Cylinder

-- Half sunk into the body and head, so only a round patch shows.
local SPOTS = {
	{ at = Vector3.new(0.42, 1.3, -0.2), size = 0.6 },
	{ at = Vector3.new(-0.4, 1.35, 0.25), size = 0.66 },
	{ at = Vector3.new(0.4, 1.2, 0.7), size = 0.56 },
	{ at = Vector3.new(0, 1.5, 0.75), size = 0.6 },
	{ at = Vector3.new(-0.42, 1.15, -0.4), size = 0.5 },
	{ at = Vector3.new(0.38, 2.42, -1.2), size = 0.6 },
	{ at = Vector3.new(-0.5, 2.1, -0.85), size = 0.6 },
}

local GLOW = 0.6 -- brighter Neon washes out to white

local PetModels = {}

local function glow(part: Part)
	part.Material = Enum.Material.Neon
	part.Color = Color3.new(part.Color.R * GLOW, part.Color.G * GLOW, part.Color.B * GLOW)
end

local function addSparkles(parent: Part, color: Color3)
	local sparkles = Instance.new("ParticleEmitter")
	sparkles.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	sparkles.Color = ColorSequence.new(color)
	sparkles.LightEmission = 1
	sparkles.Size = NumberSequence.new(0.6, 0)
	sparkles.Lifetime = NumberRange.new(0.8, 1.4)
	sparkles.Rate = 8
	sparkles.Speed = NumberRange.new(2, 3)
	sparkles.SpreadAngle = Vector2.new(180, 180)
	sparkles.Parent = parent
end

local function rgb(color: Types.Color): Color3
	return Color3.fromRGB(color[1], color[2], color[3])
end

local function cube(size: number): Vector3
	return Vector3.new(size, size, size)
end

local function buildBody(paint: Paint, coat: Color3, light: Color3)
	-- Cylinders lie along X, so turn this one to run from head to tail.
	local along = CFrame.new(0, 1.05, 0.1) * CFrame.Angles(0, math.rad(90), 0)
	paint(Cylinder, Vector3.new(1.3, 1.2, 1.2), along, coat)
	paint(Ball, cube(1.2), CFrame.new(0, 1.05, -0.55), coat)
	paint(Ball, cube(1.2), CFrame.new(0, 1.05, 0.75), coat)
	for _, x in { -0.35, 0.35 } do
		for _, z in { -0.6, 0.8 } do
			paint(Block, Vector3.new(0.36, 0.6, 0.36), CFrame.new(x, 0.4, z), coat)
			paint(Ball, cube(0.44), CFrame.new(x, 0.22, z - 0.05), light)
		end
	end
	local neck = CFrame.new(0, 1.5, -0.72) * CFrame.Angles(math.rad(35), math.rad(90), 0)
	paint(Cylinder, Vector3.new(0.18, 1.15, 1.15), neck, COLLAR)
end

local function buildHead(paint: Paint, pet: Pets.Pet, coat: Color3, light: Color3)
	paint(Ball, cube(1.5), CFrame.new(0, 2, -1.1), coat)
	local muzzle = if pet.species == "Dog" then 0.8 else 0.6
	paint(Ball, cube(muzzle), CFrame.new(0, 1.75, -1.66), light)
	local nose = if pet.species == "Dog" then INK else NOSE
	paint(Ball, cube(0.2), CFrame.new(0, 1.85, -1.64 - muzzle / 2), nose)
	for index, x in { -0.34, 0.34 } do
		local color = if pet.eyes then rgb(pet.eyes[index]) else INK
		local eye = paint(Ball, cube(0.38), CFrame.new(x, 2.2, -1.66), color)
		if pet.eyes then
			glow(eye)
			paint(Ball, cube(0.18), CFrame.new(x, 2.2, -1.79), INK)
		end
	end
end

local function buildEarsAndTail(paint: Paint, species: Pets.Species, coat: Color3, light: Color3)
	for _, side in { -1, 1 } do
		if species == "Cat" then
			-- A square standing on its corner: the lower half hides in the head.
			local ear = CFrame.new(side * 0.45, 2.6, -1.05) * CFrame.Angles(0, 0, math.rad(45))
			paint(Block, Vector3.new(0.52, 0.52, 0.2), ear, coat)
			paint(Block, Vector3.new(0.32, 0.32, 0.06), ear * CFrame.new(0, 0, -0.1), light)
		else
			local ear = CFrame.new(side * 0.78, 2, -1.05) * CFrame.Angles(0, 0, side * 0.2)
			paint(Block, Vector3.new(0.22, 0.95, 0.5), ear, light)
		end
	end
	if species == "Cat" then
		paint(Block, Vector3.new(0.22, 1.2, 0.22), CFrame.new(0, 1.8, 1.4), coat)
		paint(Ball, cube(0.32), CFrame.new(0, 2.4, 1.4), light)
	else
		local tail = CFrame.new(0, 1.55, 1.45) * CFrame.Angles(math.rad(35), 0, 0)
		paint(Block, Vector3.new(0.26, 0.75, 0.26), tail, coat)
	end
end

function PetModels.build(pet: Pets.Pet, floor: CFrame, parent: Instance): Model
	local model = Instance.new("Model")
	model.Name = pet.key
	model.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	local function paint(shape: Enum.PartType, size: Vector3, at: CFrame, color: Color3): Part
		local part = Instance.new("Part")
		part.Name = "Piece"
		part.Anchored = true
		part.CanCollide = false
		part.CanQuery = false -- never in the way of a click
		part.CanTouch = false
		part.Material = Enum.Material.SmoothPlastic
		part.Shape = shape
		part.Size = size
		part.CFrame = floor * at
		part.Color = color
		part.Parent = model
		return part
	end

	local coat, light = rgb(pet.color), rgb(pet.light)
	buildBody(paint, coat, light)
	buildHead(paint, pet, coat, light)
	buildEarsAndTail(paint, pet.species, coat, light)
	local spots = pet.spots
	if spots then
		for index, spot in SPOTS do
			local color = rgb(spots[(index - 1) % #spots + 1])
			local part = paint(Ball, cube(spot.size), CFrame.new(spot.at), color)
			if pet.glows then
				glow(part)
			end
			if pet.glows and index == 1 then
				addSparkles(part, color)
			end
		end
	end
	model.WorldPivot = floor
	model.Parent = parent
	return model
end

return PetModels
