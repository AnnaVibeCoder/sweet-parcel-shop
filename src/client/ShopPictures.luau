--!strict
-- Little 3D pictures of everything the shop sells, put together from simple shapes. Treats are
-- copies of the real ones, which the server leaves in ReplicatedStorage.TreatPictures.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Pets = require(ReplicatedStorage.Shared.Config.Pets)
local PetModels = require(ReplicatedStorage.Shared.PetModels)
local Types = require(ReplicatedStorage.Shared.Types)

-- Helper, Upgrade and Pet, or a StyleKind. For a Pet the key is its look.
export type Kind = "Sweet" | "Helper" | "Upgrade" | "Pet" | Types.StyleKind

type Paint = (shape: Enum.PartType, size: Vector3, at: CFrame, color: Color3) -> Part
type Draw = (paint: Paint, color: Color3, key: string) -> ()

local Ball, Block, Cylinder, Wedge =
	Enum.PartType.Ball, Enum.PartType.Block, Enum.PartType.Cylinder, Enum.PartType.Wedge

local WHITE = Color3.fromRGB(255, 250, 245)
local INK = Color3.fromRGB(95, 65, 80)
local PINK = Color3.fromRGB(255, 170, 195)
local MINT = Color3.fromRGB(150, 220, 190)
local GOLD = Color3.fromRGB(250, 195, 70)
local WOOD = Color3.fromRGB(205, 160, 115)

local FROM, TOWARDS = Vector3.new(-2, 2.6, 5.6), Vector3.new(0, 0.95, 0)

local ShopPictures = {}

-- A cylinder that stands upright.
local function disc(paint: Paint, width: number, height: number, y: number, color: Color3)
	local at = CFrame.new(0, y, 0) * CFrame.Angles(0, 0, math.rad(90))
	paint(Cylinder, Vector3.new(height, width, width), at, color)
end

local function drawBox(paint: Paint, color: Color3)
	paint(Block, Vector3.new(2.3, 1.3, 1.7), CFrame.new(0, 0.65, 0), color)
	paint(Block, Vector3.new(2.45, 0.35, 1.85), CFrame.new(0, 1.4, 0), color:Lerp(WHITE, 0.25))
	paint(Block, Vector3.new(0.35, 1.62, 1.9), CFrame.new(0, 0.79, 0), WHITE)
	for _, side in { -1, 1 } do
		local bow = CFrame.new(side * 0.3, 1.75, 0) * CFrame.Angles(0, 0, side * 0.5)
		paint(Block, Vector3.new(0.6, 0.25, 0.4), bow, WHITE)
	end
end

local function drawHouse(paint: Paint, roof: Color3, wall: Color3)
	paint(Block, Vector3.new(2.2, 1.2, 1.6), CFrame.new(0, 0.6, 0), wall)
	paint(Block, Vector3.new(0.5, 0.8, 0.1), CFrame.new(0, 0.4, 0.8), WOOD)
	for _, side in { -1, 1 } do
		paint(Block, Vector3.new(0.45, 0.45, 0.1), CFrame.new(side * 0.7, 0.7, 0.8), WHITE)
		-- Two wedges, back to back.
		local at = CFrame.new(side * 0.65, 1.7, 0) * CFrame.Angles(0, math.rad(side * -90), 0)
		paint(Wedge, Vector3.new(1.9, 1, 1.3), at, roof)
	end
end

local DRAW: { [string]: Draw } = {
	Sweet = function(paint, color) -- until the real one has arrived
		paint(Ball, Vector3.one * 1.6, CFrame.new(0, 0.9, 0), color)
	end,
	Box = drawBox,
	Tissue = function(paint, color)
		for index = 0, 3 do
			local at = CFrame.new(0, 0.5 + index * 0.16, 0)
				* CFrame.Angles(math.rad(12), math.rad(index * 24), 0)
			paint(Block, Vector3.new(2, 0.06, 2), at, color:Lerp(WHITE, index * 0.15))
		end
	end,
	Tape = function(paint, color)
		local at = CFrame.new(0, 1, 0) * CFrame.Angles(0, math.rad(70), 0)
		paint(Cylinder, Vector3.new(0.7, 2, 2), at, color)
		paint(Cylinder, Vector3.new(0.74, 1.3, 1.3), at, WHITE)
		paint(Cylinder, Vector3.new(0.78, 1.05, 1.05), at, INK)
	end,
	Room = function(paint, color)
		disc(paint, 1.3, 0.2, 0.1, WOOD)
		disc(paint, 0.2, 1.1, 0.6, WOOD)
		paint(Ball, Vector3.one * 1.5, CFrame.new(0, 1.6, 0), color).Material = Enum.Material.Neon
	end,
	Roof = function(paint, color)
		drawHouse(paint, color, WHITE)
	end,
	Wall = function(paint, color)
		drawHouse(paint, WOOD, color)
	end,
	-- The same little person that stands on the counters, see StudioBuilder.
	Helper = function(paint, color)
		paint(Block, Vector3.new(0.8, 0.9, 0.6), CFrame.new(0, 0.5, 0), color)
		paint(Block, Vector3.new(0.6, 0.6, 0.1), CFrame.new(0, 0.45, 0.32), WHITE)
		paint(Ball, Vector3.one * 1.1, CFrame.new(0, 1.4, 0), color)
		paint(Block, Vector3.new(0.7, 0.35, 0.7), CFrame.new(0, 2.05, 0), WHITE)
		for _, side in { -1, 1 } do
			paint(Ball, Vector3.one * 0.3, CFrame.new(side * 0.5, 0.65, 0.1), color)
			paint(Ball, Vector3.one * 0.16, CFrame.new(side * 0.2, 1.5, 0.5), INK)
		end
	end,
	Upgrade = function(paint, _, key)
		if key == "Scoop" then
			disc(paint, 1.7, 0.7, 0.6, PINK)
			local handle = CFrame.new(1.2, 1.1, 0) * CFrame.Angles(0, 0, math.rad(35))
			paint(Block, Vector3.new(1.4, 0.25, 0.3), handle, PINK)
			for index, color in { MINT, GOLD, WHITE } do
				local at = CFrame.new(index * 0.45 - 0.9, 1.1, (index % 2) * 0.3)
				paint(Ball, Vector3.one * 0.65, at, color)
			end
		elseif key == "Swaps" then
			paint(Ball, Vector3.one * 1.2, CFrame.new(-0.7, 0.8, 0), PINK)
			paint(Ball, Vector3.one * 1.2, CFrame.new(0.7, 1.2, 0), MINT)
		elseif key == "Paper" then
			drawBox(paint, PINK)
		else
			paint(Ball, Vector3.one * 1.4, CFrame.new(0, 0.9, 0), GOLD)
			for index = 0, 3 do
				local turn = math.rad(45 + index * 90)
				local at = CFrame.new(math.cos(turn) * 1.1, 0.9 + math.sin(turn) * 0.9, 0)
				paint(Block, Vector3.one * 0.3, at * CFrame.Angles(0, 0, math.rad(45)), WHITE)
			end
		end
	end,
}

function ShopPictures.new(position: UDim2, size: UDim2, parent: Instance): ViewportFrame
	local picture = Instance.new("ViewportFrame")
	picture.Name = "Picture"
	picture.Position = position
	picture.Size = size
	picture.BackgroundTransparency = 1
	picture.Ambient = Color3.fromRGB(195, 188, 192)
	picture.LightColor = Color3.fromRGB(200, 192, 185)
	picture.LightDirection = Vector3.new(0.5, -1, -0.8)
	picture.Parent = parent
	return picture
end

-- Does nothing when this is on show already. isTall is for pictures higher than they are wide:
-- the camera looks wider there, or the sides would be cut off.
function ShopPictures.show(
	picture: ViewportFrame,
	isTall: boolean,
	kind: Kind,
	key: string,
	color: Types.Color?
)
	local treats = ReplicatedStorage:FindFirstChild("TreatPictures")
	local treat = if kind == "Sweet" and treats then treats:FindFirstChild(key) else nil
	local id = `{kind} {key} {treat ~= nil} {isTall}`
	if picture:GetAttribute("Shows") == id then
		return
	end
	picture:SetAttribute("Shows", id)
	picture:ClearAllChildren()

	local pet = if kind == "Pet" then Pets.read(key) else nil
	if treat then
		treat:Clone().Parent = picture
	elseif pet then
		-- Pets face -Z and are twice as tall as the rest.
		PetModels.build(pet, CFrame.Angles(0, math.pi, 0), 0.56, picture)
	elseif DRAW[kind] then
		local function paint(shape: Enum.PartType, size: Vector3, at: CFrame, tint: Color3): Part
			local part = Instance.new("Part")
			part.Anchored = true
			part.Shape = shape
			part.Size = size
			part.CFrame = at
			part.Color = tint
			part.Material = Enum.Material.SmoothPlastic
			part.Parent = picture
			return part
		end
		local tint = if color then Color3.fromRGB(color[1], color[2], color[3]) else WHITE
		DRAW[kind](paint, tint, key)
	end
	local camera = Instance.new("Camera")
	camera.FieldOfView = if isTall then 44 else 28
	camera.CFrame = CFrame.lookAt(FROM, TOWARDS)
	camera.Parent = picture
	picture.CurrentCamera = camera
end

return ShopPictures
