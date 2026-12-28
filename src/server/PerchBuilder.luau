--!strict
-- The pet's perch: a cushion on a post, with the pet on it and a name tag above.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Parts = require(script.Parent.Parts)
local PetModels = require(ReplicatedStorage.Shared.PetModels)
local Pets = require(ReplicatedStorage.Shared.Config.Pets)
local Tags = require(ReplicatedStorage.Shared.Tags)

local TOP = 2.7 -- height of the cushion
local PET_HEIGHT = 4.2 -- of a pet at scale 1

local CREAM = Color3.fromRGB(255, 246, 232)
local PINK = Color3.fromRGB(245, 160, 195)
local INK = Color3.fromRGB(95, 65, 80)
local GREEN = Color3.fromRGB(45, 150, 100)
local BAR = Color3.fromRGB(245, 110, 160)
local BAR_BACK = Color3.fromRGB(252, 218, 230)

local PerchBuilder = {}

-- Returns the prompt, and where the pet sits.
function PerchBuilder.build(model: Model, origin: CFrame): (ProximityPrompt, CFrame)
	local perch = Parts.group("Perch", "Model", model)
	-- In the pet corner left of the jar's counter, turned a little towards the middle.
	local base = origin * CFrame.new(-21.5, 0, -0.6) * CFrame.Angles(0, math.rad(25), 0)
	local function disc(name: string, width: number, height: number, y: number, color: Color3): Part
		return Parts.disc(perch, name, width, height, base * CFrame.new(0, y, 0), color)
	end
	local foot = disc("Foot", 2.8, 0.3, 0.15, CREAM)
	disc("Post", 0.7, TOP - 0.5, TOP / 2, CREAM)
	disc("Board", 3.4, 0.25, TOP - 0.5, CREAM)
	disc("Rim", 3.6, 0.45, TOP - 0.2, PINK)
	disc("Cushion", 2.9, 0.1, TOP, CREAM)

	local prompt = Instance.new("ProximityPrompt")
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt.MaxActivationDistance = 10
	prompt.RequiresLineOfSight = false
	prompt.Parent = foot -- low down, so the button does not cover the pet
	return prompt, base * CFrame.new(0, TOP + 0.05, 0) * CFrame.Angles(0, math.rad(180), 0)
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

-- Puts this look on the perch in place of what was there. "" leaves it empty. Clients make it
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
