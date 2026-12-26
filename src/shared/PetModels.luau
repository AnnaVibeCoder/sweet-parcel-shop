--!strict
-- Builds sitting cats and dogs from simple shapes, for the shops and for pictures on screen.
-- They face -Z, with the pivot on the floor. The folders OpenEyes and HappyEyes are the two
-- faces; PetMotion shows one at a time.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Pets = require(ReplicatedStorage.Shared.Config.Pets)
local Types = require(ReplicatedStorage.Shared.Types)

type Shape = "Egg" | "Block" | "Disc" -- an Egg can be stretched; a Disc faces its front
type Paint = (shape: Shape, size: Vector3, at: CFrame, color: Color3, parent: Instance?) -> Part

local INK = Color3.fromRGB(52, 38, 48)
local WHITE = Color3.fromRGB(255, 255, 255)
local PINK = Color3.fromRGB(242, 155, 172)
local GLOW = 0.6 -- brighter Neon washes out to white

local HEAD = CFrame.new(0, 2.75, -0.15)
local HEAD_RADIUS = Vector3.new(1.25, 1.05, 1)
local BODY = CFrame.new(0, 1, 0.15)
local BODY_RADIUS = Vector3.new(0.775, 1.05, 0.75)
local EYE_X = 0.57

-- Coat patches: balls sunk so deep that only a gentle, round cap shows. toward is a direction
-- from the middle of the head or body.
local SPOTS = {
	{ onHead = true, toward = Vector3.new(0.75, 0.75, -0.6), size = 1.5 },
	{ onHead = false, toward = Vector3.new(-1, 0.1, -0.25), size = 1.05 },
	{ onHead = true, toward = Vector3.new(-0.45, 0.9, 0.2), size = 1.6 },
	{ onHead = false, toward = Vector3.new(0.9, 0.3, 0.3), size = 1.1 },
	{ onHead = true, toward = Vector3.new(-1, -0.2, 0.3), size = 1.4 },
	{ onHead = false, toward = Vector3.new(0.1, 0.2, 1), size = 1.1 },
}

local PetModels = {}

local function rgb(color: Types.Color): Color3
	return Color3.fromRGB(color[1], color[2], color[3])
end

-- A spot on an egg's surface, facing outwards. toward is a unit direction from its middle.
local function onEgg(middle: CFrame, radius: Vector3, toward: Vector3): CFrame
	local point = toward * radius
	return middle * CFrame.lookAt(point, point + toward / radius)
end

-- A spot on the front of the head, by distance from its middle.
local function onHead(x: number, y: number): CFrame
	local across, up = x / HEAD_RADIUS.X, y / HEAD_RADIUS.Y
	local toward = Vector3.new(across, up, -math.sqrt(1 - across * across - up * up))
	return onEgg(HEAD, HEAD_RADIUS, toward)
end

local function buildBody(paint: Paint, coat: Color3, light: Color3)
	paint("Egg", BODY_RADIUS * 2, BODY, coat)
	paint("Egg", Vector3.new(1.1, 1.6, 0.9), CFrame.new(0, 0.95, -0.2), light)
	for _, side in { -1, 1 } do
		paint("Egg", Vector3.new(0.52, 1.25, 0.55), CFrame.new(side * 0.33, 0.62, -0.5), coat)
		paint("Egg", Vector3.new(0.55, 0.38, 0.7), CFrame.new(side * 0.35, 0.18, -0.65), light)
		paint("Egg", Vector3.new(0.8, 0.95, 1.2), CFrame.new(side * 0.66, 0.46, 0.2), coat)
		paint("Egg", Vector3.new(0.45, 0.32, 0.65), CFrame.new(side * 0.82, 0.16, -0.4), light)
	end
end

local function buildEars(paint: Paint, species: string, color: Color3)
	for _, side in { -1, 1 } do
		if species == "Cat" then
			-- A square standing on its corner: the lower half hides in the head.
			local ear = CFrame.new(side * 0.78, 3.42, -0.1)
				* CFrame.Angles(0, 0, math.rad(45 - side * 14))
			paint("Block", Vector3.new(0.86, 0.86, 0.3), ear, color)
			paint("Block", Vector3.new(0.56, 0.56, 0.1), ear * CFrame.new(0, 0, -0.14), PINK)
		else
			local ear = CFrame.new(side * 1.22, 2.72, -0.1) * CFrame.Angles(0, 0, side * 0.22)
			paint("Egg", Vector3.new(0.42, 1.5, 0.85), ear, color)
		end
	end
end

local function buildTail(paint: Paint, species: string, color: Color3)
	if species == "Cat" then
		local tail = CFrame.new(1.05, 0.25, 0.55) * CFrame.Angles(0, math.rad(-25), 0)
		paint("Egg", Vector3.new(0.4, 0.4, 1.5), tail, color)
		paint("Egg", Vector3.new(0.38, 0.38, 0.8), CFrame.new(1.25, 0.24, -0.2), color)
	else
		local tail = CFrame.new(0.55, 0.95, 1) * CFrame.Angles(math.rad(-40), math.rad(25), 0)
		paint("Egg", Vector3.new(0.36, 0.36, 1.1), tail, color)
	end
end

local function buildMuzzle(paint: Paint, species: string, light: Color3)
	if species == "Dog" then
		paint("Egg", Vector3.new(0.95, 0.7, 0.75), onHead(0, -0.42), light)
		local nose = onHead(0, -0.28) * CFrame.new(0, 0, -0.32)
		paint("Egg", Vector3.new(0.34, 0.24, 0.24), nose, INK)
		local tongue = onHead(0, -0.62) * CFrame.new(0, 0, -0.26)
		paint("Egg", Vector3.new(0.24, 0.34, 0.14), tongue, PINK)
		return
	end
	-- A little in front of the head, to stay clear of a face patch.
	local out = CFrame.new(0, 0, -0.05)
	paint("Egg", Vector3.new(0.24, 0.16, 0.18), onHead(0, -0.3) * out, PINK)
	for _, side in { -1, 1 } do
		local lip = onHead(side * 0.09, -0.46) * out * CFrame.Angles(0, 0, math.rad(side * 35))
		paint("Block", Vector3.new(0.2, 0.045, 0.08), lip, INK)
		for index = -1, 1 do
			local whisker = CFrame.new(side * 1.35, 2.5 + index * 0.13, -0.62)
				* CFrame.Angles(0, math.rad(side * 25), math.rad(side * index * 9))
			paint("Block", Vector3.new(0.75, 0.025, 0.025), whisker, WHITE)
		end
	end
end

local function buildOpenEye(paint: Paint, at: CFrame, color: Color3, eyes: Pets.Eyes, lid: Color3)
	-- Each layer sticks out a little further than the one below it.
	local function layer(width: number, front: number, tint: Color3, x: number?, y: number?): Part
		local size = Vector3.new(width, width, front * 2)
		return paint("Disc", size, at * CFrame.new(x or 0, y or 0, 0), tint)
	end
	layer(0.86, 0.06, INK)
	layer(0.77, 0.075, WHITE)
	layer(0.65, 0.09, color)
	layer(0.41, 0.105, INK)
	layer(0.17, 0.12, WHITE, 0.12, 0.13)
	if eyes.isStarry then
		for _, turn in { 0, 45 } do
			local star = at * CFrame.Angles(0, 0, math.rad(turn))
			local glint = paint("Block", Vector3.new(0.24, 0.24, 0.25), star, WHITE)
			glint.Material = Enum.Material.Neon
		end
	end
	if eyes.isSleepy then
		paint("Egg", Vector3.new(1.12, 0.62, 0.36), at * CFrame.new(0, 0.3, 0), lid)
		paint("Block", Vector3.new(0.86, 0.06, 0.3), at * CFrame.new(0, 0.08, 0), INK)
	end
end

-- A smiling, closed eye: three short lines in an arch.
local function buildHappyEye(paint: Paint, at: CFrame)
	for index = -1, 1 do
		local line = at
			* CFrame.new(index * 0.25, if index == 0 then 0.13 else 0, 0)
			* CFrame.Angles(0, 0, math.rad(index * -42))
		paint("Egg", Vector3.new(0.4, 0.11, 0.18), line, INK)
	end
end

local function buildCoat(paint: Paint, coat: Pets.Coat)
	local mask = coat.mask
	if mask then
		-- Almost as deep as the head, so it follows its curve.
		local size = Vector3.new(1.9, 1.5, 1.95)
		paint("Egg", size, HEAD * CFrame.new(0, -0.3, 0), rgb(mask))
	end
	local stripes = coat.stripes
	if stripes then
		for index = -1, 1 do
			local stripe = onHead(index * 0.26, 0.78) * CFrame.Angles(0, 0, math.rad(index * -8))
			paint("Egg", Vector3.new(0.13, 0.5, 0.12), stripe, rgb(stripes))
		end
		for _, side in { -1, 1 } do
			local stripe = CFrame.new(side * 0.72, 1.15, 0.25)
			paint("Egg", Vector3.new(0.16, 0.16, 0.8), stripe, rgb(stripes))
		end
	end
	local spots = coat.spots
	if spots then
		for index, spot in SPOTS do
			local color = rgb(spots[(index - 1) % #spots + 1])
			local at = if spot.onHead
				then onEgg(HEAD, HEAD_RADIUS, spot.toward.Unit)
				else onEgg(BODY, BODY_RADIUS, spot.toward.Unit)
			at *= CFrame.new(0, 0, spot.size / 2 - 0.05)
			local size = Vector3.new(spot.size, spot.size, spot.size)
			local part = paint("Egg", size, at, color)
			if coat.glows then
				part.Material = Enum.Material.Neon
				part.Color = Color3.new(color.R * GLOW, color.G * GLOW, color.B * GLOW)
			end
		end
	end
end

local function addSparkles(parent: Instance)
	local sparkles = Instance.new("ParticleEmitter")
	sparkles.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	sparkles.Color = ColorSequence.new(Color3.fromRGB(255, 215, 100))
	sparkles.LightEmission = 1
	sparkles.Size = NumberSequence.new(0.6, 0)
	sparkles.Lifetime = NumberRange.new(0.8, 1.4)
	sparkles.Rate = 8
	sparkles.Speed = NumberRange.new(2, 3)
	sparkles.SpreadAngle = Vector2.new(180, 180)
	sparkles.Parent = parent
end

function PetModels.build(look: Pets.Look, floor: CFrame, scale: number, parent: Instance): Model
	local model = Instance.new("Model")
	model.Name = "Pet"
	model.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	local function paint(
		shape: Shape,
		size: Vector3,
		at: CFrame,
		color: Color3,
		into: Instance?
	): Part
		local part = Instance.new("Part")
		part.Name = shape
		part.Anchored = true
		part.CanCollide = false
		part.CanQuery = false -- never in the way of a click
		part.CanTouch = false
		part.Material = Enum.Material.SmoothPlastic
		local place = floor * CFrame.new(at.Position * scale) * at.Rotation
		if shape == "Disc" then
			-- Roblox cylinders lie along X, so turn the flat side to the front.
			part.Shape = Enum.PartType.Cylinder
			part.Size = Vector3.new(size.Z, size.Y, size.X) * scale
			part.CFrame = place * CFrame.Angles(0, math.rad(90), 0)
		else
			part.Size = size * scale
			part.CFrame = place
		end
		if shape == "Egg" then
			local mesh = Instance.new("SpecialMesh")
			mesh.MeshType = Enum.MeshType.Sphere
			mesh.Parent = part
		end
		part.Color = color
		part.Parent = into or model
		return part
	end

	local coat = look.Coat
	local base, light = rgb(coat.base), rgb(coat.light)
	local points = if coat.points then rgb(coat.points) else base
	buildBody(paint, base, light)
	paint("Egg", HEAD_RADIUS * 2, HEAD, base)
	buildEars(paint, look.species, points)
	buildTail(paint, look.species, points)
	buildCoat(paint, coat)
	buildMuzzle(paint, look.species, if coat.mask then rgb(coat.mask) else light)

	local open = Instance.new("Folder")
	open.Name = "OpenEyes"
	local happy = Instance.new("Folder")
	happy.Name = "HappyEyes"
	local function paintInto(folder: Folder): Paint
		return function(shape, size, at, color)
			return paint(shape, size, at, color, folder)
		end
	end
	-- The pet's left eye is on its -X side, which is on the right when you look at it.
	buildOpenEye(paintInto(open), onHead(-EYE_X, 0.06), rgb(look.Eyes.left), look.Eyes, base)
	buildOpenEye(paintInto(open), onHead(EYE_X, 0.06), rgb(look.Eyes.right), look.Eyes, base)
	buildHappyEye(paintInto(happy), onHead(-EYE_X, 0.06))
	buildHappyEye(paintInto(happy), onHead(EYE_X, 0.06))
	open.Parent = model
	happy.Parent = model
	PetModels.setHappy(model, false)

	if coat.glows then
		addSparkles(model:FindFirstChild("Egg") :: Instance)
	end
	model.WorldPivot = floor
	model.Parent = parent
	return model
end

-- Swaps between open and smiling eyes.
function PetModels.setHappy(model: Model, isHappy: boolean)
	for name, isShown in { OpenEyes = not isHappy, HappyEyes = isHappy } do
		local folder = model:FindFirstChild(name)
		for _, part in if folder then folder:GetChildren() else {} do
			(part :: Part).Transparency = if isShown then 0 else 1
		end
	end
end

return PetModels
