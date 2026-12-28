--!strict
-- The pets' tower, with a sleepy cat and dog on top. The model is made by art/blender/pettower.py.
-- The pet sits on the blanket on the lower cloud, with a name tag above.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Parts = require(script.Parent.Parts)
local PetModels = require(ReplicatedStorage.Shared.PetModels)
local Pets = require(ReplicatedStorage.Shared.Config.Pets)
local ShopModels = require(ReplicatedStorage.Shared.ShopModels)
local Shapes = require(script.Parent.Shapes)
local Tags = require(ReplicatedStorage.Shared.Tags)

-- These are measured in the model.
local SIZE = Vector3.new(8, 8, 5.4) -- without the bed and the heads on top
local SEAT = Vector3.new(-1.3, 3.58, 1.1) -- where the pet sits
local PET_HEIGHT = 4.2 -- of a pet at scale 1

local CREAM = Color3.fromRGB(255, 246, 232)
local INK = Color3.fromRGB(95, 65, 80)
local GREEN = Color3.fromRGB(45, 150, 100)
local BAR = Color3.fromRGB(245, 110, 160)
local BAR_BACK = Color3.fromRGB(252, 218, 230)
local BLUSH = Color3.fromRGB(250, 165, 185)
local MINT = Color3.fromRGB(190, 232, 214)
local KIBBLE = Color3.fromRGB(200, 150, 105)

local PerchBuilder = {}

-- at is on the floor, in the middle of the base; the front faces +Z. Returns the prompt, and
-- where the pet sits.
function PerchBuilder.build(model: Model, at: CFrame): (ProximityPrompt, CFrame)
	local perch = Parts.group("Perch", "Model", model)
	ShopModels.copy("PetTower", at, perch)

	local kit = Shapes.new(perch, at)
	local bowl = CFrame.new(-3, 0, 3.8)
	kit.disc("Bowl", 1.5, 0.45, bowl * CFrame.new(0, 0.23, 0), MINT)
	kit.disc("Food", 1.2, 0.1, bowl * CFrame.new(0, 0.44, 0), KIBBLE)
	kit.ball("ToyBall", 1, CFrame.new(2.9, 0.5, 3.7), BLUSH)

	-- Stops people, but never clicks.
	local blocker = kit.add("Blocker", SIZE, CFrame.new(0, SIZE.Y / 2, 0), CREAM)
	blocker.Transparency = 1
	blocker.CanCollide = true

	-- Low down in front, so the button does not cover the pet.
	local foot = kit.add("Foot", Vector3.one * 0.2, CFrame.new(0, 0.6, SIZE.Z / 2), CREAM)
	foot.Transparency = 1
	local prompt = Instance.new("ProximityPrompt")
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt.MaxActivationDistance = 10
	prompt.RequiresLineOfSight = false
	prompt.Parent = foot
	return prompt, at * CFrame.new(SEAT) * Shapes.turn(0, 180, 0)
end

local function text(
	parent: Instance,
	name: string,
	x: number,
	y: number,
	width: number,
	height: number,
	color: Color3
): TextLabel
	local label = Instance.new("TextLabel")
	label.Name = name
	label.Position = UDim2.fromScale(x, y)
	label.Size = UDim2.fromScale(width, height)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.FredokaOne
	label.TextScaled = true
	label.TextColor3 = color
	label.Parent = parent
	return label
end

local function bar(parent: Instance, width: number, color: Color3)
	local frame = Instance.new("Frame")
	frame.Position = UDim2.fromScale(0.07, 0.66)
	frame.Size = UDim2.fromScale(0.86 * width, 0.16)
	frame.BackgroundColor3 = color
	frame.BorderSizePixel = 0
	frame.Parent = parent
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(1, 0)
	corner.Parent = frame
end

local function buildTag(anchor: BasePart, height: number, name: string, orders: number)
	local level, nextLevel = Pets.level(orders)
	local gui = Instance.new("BillboardGui")
	gui.Name = "NameTag"
	gui.Size = UDim2.fromScale(3.4, 1.1) -- studs
	gui.StudsOffsetWorldSpace = Vector3.new(0, height, 0)
	gui.MaxDistance = 45
	gui.Parent = anchor
	local card = Instance.new("Frame")
	card.Name = "Card"
	card.Size = UDim2.fromScale(1, 1)
	card.BackgroundColor3 = CREAM
	card.BorderSizePixel = 0
	card.Parent = gui
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.25, 0)
	corner.Parent = card
	text(card, "PetName", 0.07, 0.12, 0.55, 0.46, INK).TextXAlignment = Enum.TextXAlignment.Left
	local bonus = text(card, "Bonus", 0.64, 0.16, 0.29, 0.38, GREEN)
	bonus.TextXAlignment = Enum.TextXAlignment.Right
	bonus.Text = `+{math.round(level.bonus * 100)}%`
	local label = card:FindFirstChild("PetName") :: TextLabel
	label.Text = name
	bar(card, 1, BAR_BACK)
	bar(card, if nextLevel then math.max(0.08, orders / nextLevel.orders) else 1, BAR)
end

-- Puts this look on the tower in place of what was there. "" leaves it empty. Clients make it
-- walk around from there, see PetMotion; floor is the middle of the shop's floor.
function PerchBuilder.showPet(
	folder: Folder,
	home: CFrame,
	floor: CFrame,
	look: string,
	name: string,
	orders: number
)
	folder:ClearAllChildren()
	local pet = Pets.read(look)
	if not pet then
		return
	end
	local size = Pets.level(orders).size
	local model = PetModels.build(pet, home, size, folder)
	model:SetAttribute("Look", look)
	model:SetAttribute("Floor", floor)
	model:AddTag(Tags.Pet)
	-- A still, invisible part holds the tag, so it does not move with the breathing pet.
	local anchor = Parts.block(folder, "TagAnchor", Vector3.one, home, CREAM)
	anchor.Transparency = 1
	anchor.CanCollide = false
	anchor.CanQuery = false
	buildTag(anchor, PET_HEIGHT * size + 0.9, name, orders)
end

return PerchBuilder
