--!strict
-- Builds the treats. A treat with a model in assets/models (made in Blender) uses that; the
-- others are put together from the simple shapes below.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local Sweets = require(ReplicatedStorage.Shared.Config.Sweets)

type Shape = "Ball" | "Block" | "Disc" -- a Disc is an upright cylinder
type Piece = {
	shape: Shape,
	size: Vector3, -- for a Disc: width, height, width
	y: number, -- height of the middle above the shelf
	color: Color3?, -- nil uses the candy's colour
}

local CREAM = Color3.fromRGB(255, 244, 225)
local CRUST = Color3.fromRGB(222, 170, 110)
local WHITE = Color3.fromRGB(255, 255, 255)
local GOLD = Color3.fromRGB(255, 205, 80)

local PIECES: { [string]: { Piece } } = {
	Macaron = {
		{ shape = "Disc", size = Vector3.new(1.6, 0.5, 1.6), y = 0.25 },
		{ shape = "Disc", size = Vector3.new(1.45, 0.3, 1.45), y = 0.6, color = CREAM },
		{ shape = "Disc", size = Vector3.new(1.6, 0.5, 1.6), y = 0.95 },
	},
	Cupcake = {
		{ shape = "Disc", size = Vector3.new(1.2, 0.8, 1.2), y = 0.4, color = CRUST },
		{ shape = "Ball", size = Vector3.new(1.4, 1.4, 1.4), y = 1 },
		{ shape = "Ball", size = Vector3.new(0.4, 0.4, 0.4), y = 1.8, color = WHITE },
	},
	Tart = {
		{ shape = "Disc", size = Vector3.new(1.7, 0.5, 1.7), y = 0.25, color = CRUST },
		{ shape = "Disc", size = Vector3.new(1.4, 0.2, 1.4), y = 0.55 },
		{ shape = "Ball", size = Vector3.new(0.5, 0.5, 0.5), y = 0.8, color = CREAM },
	},
	Donut = {
		{ shape = "Disc", size = Vector3.new(1.7, 0.4, 1.7), y = 0.2, color = CRUST },
		{ shape = "Disc", size = Vector3.new(1.6, 0.3, 1.6), y = 0.5 },
		{ shape = "Disc", size = Vector3.new(0.5, 0.04, 0.5), y = 0.66, color = CREAM },
	},
	Pudding = {
		{ shape = "Disc", size = Vector3.new(1.7, 0.15, 1.7), y = 0.08, color = WHITE },
		{ shape = "Disc", size = Vector3.new(1.3, 0.9, 1.3), y = 0.6, color = CREAM },
		{ shape = "Disc", size = Vector3.new(1.35, 0.25, 1.35), y = 1.15 },
	},
	Lollipop = {
		{ shape = "Block", size = Vector3.new(0.15, 1.2, 0.15), y = 0.6, color = WHITE },
		{ shape = "Ball", size = Vector3.new(1.1, 1.1, 1.1), y = 1.5 },
	},
	Truffle = {
		{ shape = "Block", size = Vector3.new(1.3, 0.25, 1.3), y = 0.13, color = GOLD },
		{ shape = "Ball", size = Vector3.new(1.2, 1.2, 1.2), y = 0.8 },
	},
	Cake = {
		{ shape = "Disc", size = Vector3.new(1.7, 0.7, 1.7), y = 0.35 },
		{ shape = "Disc", size = Vector3.new(1.1, 0.6, 1.1), y = 1 },
		{ shape = "Ball", size = Vector3.new(0.4, 0.4, 0.4), y = 1.5, color = GOLD },
	},
}

local ItemModels = {}

function ItemModels.candyColor(key: string): Color3
	local sweet = Sweets.find(key)
	return if sweet then Color3.fromRGB(sweet.color[1], sweet.color[2], sweet.color[3]) else WHITE
end

-- The models stand on 0, 0, 0.
local function copyDetailed(source: Instance, base: CFrame, scale: number): Model
	local model = source:Clone() :: Model
	for _, item in model:GetChildren() do
		local part = item :: BasePart
		local at = part.CFrame
		part.Size *= scale
		part.CFrame = base * (at + at.Position * (scale - 1))
	end
	return model
end

-- base is where the bottom middle of the treat goes.
function ItemModels.build(key: string, base: CFrame, scale: number, parent: Instance): Model
	local detailed = ServerStorage.Models:FindFirstChild(key)
	if detailed then
		local copy = copyDetailed(detailed, base, scale)
		copy.Parent = parent
		return copy
	end
	local model = Instance.new("Model")
	model.Name = key
	for _, piece in PIECES[key] or {} do
		local part = Instance.new("Part")
		local size = piece.size * scale
		local at = base * CFrame.new(0, piece.y * scale, 0)
		if piece.shape == "Disc" then
			-- Roblox cylinders lie along X, so stand them up.
			part.Shape = Enum.PartType.Cylinder
			part.Size = Vector3.new(size.Y, size.X, size.Z)
			part.CFrame = at * CFrame.Angles(0, 0, math.rad(90))
		else
			part.Shape = if piece.shape == "Ball" then Enum.PartType.Ball else Enum.PartType.Block
			part.Size = size
			part.CFrame = at
		end
		part.Name = piece.shape
		part.Anchored = true
		part.CanCollide = false
		part.CanQuery = false -- clicks go to the big invisible target instead
		part.Material = Enum.Material.SmoothPlastic
		part.Color = piece.color or ItemModels.candyColor(key)
		part.Parent = model
	end
	model.Parent = parent
	return model
end

return ItemModels
