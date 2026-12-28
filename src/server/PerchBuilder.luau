--!strict
-- The pet's tower: a base, posts, two clouds to lie on, a tunnel, and a cat and a dog on top.
-- The pet sits on the lower cloud with a name tag above.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Parts = require(script.Parent.Parts)
local PetModels = require(ReplicatedStorage.Shared.PetModels)
local Pets = require(ReplicatedStorage.Shared.Config.Pets)
local Shapes = require(script.Parent.Shapes)
local Tags = require(ReplicatedStorage.Shared.Tags)

local BASE = Vector3.new(8, 0.5, 5.4)
local LOW, HIGH = 3, 7.7 -- the middles of the two clouds
local THICK = 0.5 -- of the clouds
local SEAT = Vector3.new(-1.3, LOW + THICK / 2, 1.1) -- where the pet sits
local BED = Vector3.new(-0.6, 9.1, -1) -- on top, behind the sign
local PET_HEIGHT = 4.2 -- of a pet at scale 1

local CREAM = Color3.fromRGB(255, 246, 232)
local INK = Color3.fromRGB(95, 65, 80)
local GREEN = Color3.fromRGB(45, 150, 100)
local BAR = Color3.fromRGB(245, 110, 160)
local BAR_BACK = Color3.fromRGB(252, 218, 230)
local PLUSH = Color3.fromRGB(246, 200, 206)
local PLUSH_DARK = Color3.fromRGB(236, 178, 188)
local CLOUD = Color3.fromRGB(250, 248, 252)
local ROPE = Color3.fromRGB(236, 224, 214)
local ROPE_DARK = Color3.fromRGB(216, 200, 190)
local GOLD = Color3.fromRGB(240, 196, 120)
local BLUSH = Color3.fromRGB(250, 165, 185)
local GINGER = Color3.fromRGB(250, 196, 140)
local CARAMEL = Color3.fromRGB(222, 170, 125)
local COCOA = Color3.fromRGB(160, 108, 80)
local MINT = Color3.fromRGB(190, 232, 214)
local KIBBLE = Color3.fromRGB(200, 150, 105)

-- The round pieces of each cloud, seen from above: x, z and width.
local LOW_CLOUD = {
	{ -3.2, -0.6, 2.6 },
	{ -2.9, 1.1, 2.4 },
	{ -1.3, 1.2, 3 },
	{ -1.3, -0.8, 3.2 },
	{ 0.3, 0.9, 2.4 },
	{ 0.5, -0.6, 2.4 },
}
local HIGH_CLOUD = {
	{ -3.1, -1.2, 2.4 },
	{ -1.6, -0.9, 2.9 },
	{ 0, -1.2, 2.8 },
	{ 1.5, -0.9, 2.8 },
	{ 3, -1.2, 2.5 },
}
local turn = Shapes.turn

local PerchBuilder = {}

-- A post from one height to another. One wound with rope is for scratching.
local function buildPost(
	kit: Shapes.Kit,
	x: number,
	z: number,
	from: number,
	to: number,
	isRope: boolean
)
	local middle = CFrame.new(x, (from + to) / 2, z)
	kit.disc("Post", 0.95, to - from, middle, if isRope then ROPE else PLUSH)
	if isRope then
		for index = 1, math.floor((to - from) / 0.24) do
			local ring = CFrame.new(x, from + index * 0.24 - 0.1, z)
			kit.disc("Rope", 1.03, 0.08, ring, ROPE_DARK)
		end
	end
end

local function buildCloud(kit: Shapes.Kit, puffs: { { number } }, y: number)
	for _, puff in puffs do
		kit.disc("Cloud", puff[3], THICK, CFrame.new(puff[1], y, puff[2]), CLOUD)
	end
end

-- A plush ring to crawl through, with a cushion. It hangs under the upper cloud.
local function buildTunnel(kit: Shapes.Kit)
	local middle = CFrame.new(1.75, HIGH - THICK / 2 - 1.2, -0.9)
	local radius, sides = 1.12, 18
	local side = Vector3.new(2 * radius * math.tan(math.pi / sides) + 0.1, 0.18, 2.3)
	for index = 1, sides do
		local at = middle * turn(0, 0, index * 360 / sides) * CFrame.new(0, radius, 0)
		kit.add("Tunnel", side, at, if index % 2 == 0 then PLUSH else PLUSH_DARK)
	end
	kit.egg("Cushion", Vector3.new(1.7, 0.55, 2.1), middle * CFrame.new(0, -0.75, 0.1), CREAM)
end

-- What both faces on the sign share. Everything is flat and faces +Z.
local function buildFace(kit: Shapes.Kit, face: CFrame, color: Color3)
	kit.face("Face", 2.5, 0.4, face * CFrame.new(-0.16, 0, 0), color)
	kit.face("Face", 2.5, 0.4, face * CFrame.new(0.16, 0, 0), color)
	for _, side in { -1, 1 } do
		local eye = face * CFrame.new(side * 0.58, 0.12, 0.23)
		kit.face("Eye", 0.36, 0.08, eye, INK)
		kit.face("Shine", 0.13, 0.08, eye * CFrame.new(0.07, 0.08, 0.03), CLOUD)
		kit.face("Cheek", 0.4, 0.06, face * CFrame.new(side * 0.95, -0.35, 0.2), BLUSH)
	end
end

local function buildCat(kit: Shapes.Kit, face: CFrame)
	buildFace(kit, face, GINGER)
	for _, side in { -1, 1 } do
		-- A square standing on its corner: the lower half hides behind the face.
		local ear = face * CFrame.new(side * 0.82, 0.95, -0.04) * turn(0, 0, 45 - side * 16)
		kit.add("Ear", Vector3.new(1, 1, 0.3), ear, GINGER)
		kit.add("Ear", Vector3.new(0.6, 0.6, 0.1), ear * CFrame.new(0.06, 0.06, 0.14), BLUSH)
		for index = 0, 1 do
			local whisker = CFrame.new(side * 1.3, -0.12 - index * 0.2, 0.24)
			local slope = turn(0, 0, side * (8 - index * 16))
			kit.add("Whisker", Vector3.new(0.6, 0.05, 0.05), face * whisker * slope, INK)
		end
		local lip = face * CFrame.new(side * 0.12, -0.42, 0.22) * turn(0, 0, side * 35)
		kit.add("Mouth", Vector3.new(0.28, 0.07, 0.06), lip, INK)
	end
	for index = -1, 1 do
		local length = if index == 0 then 0.6 else 0.42
		local stripe = face * CFrame.new(index * 0.26, 1.02 - length / 2, 0.2)
		kit.add("Stripe", Vector3.new(0.12, length, 0.06), stripe, CARAMEL)
	end
	kit.face("Nose", 0.24, 0.08, face * CFrame.new(0, -0.24, 0.23), BAR)
end

local function buildDog(kit: Shapes.Kit, face: CFrame)
	kit.face("Patch", 0.95, 0.06, face * CFrame.new(0.58, 0.14, 0.19), CARAMEL)
	buildFace(kit, face, CREAM)
	for _, side in { -1, 1 } do
		local ear = face * CFrame.new(side * 1.28, 0.15, 0.1) * turn(0, 0, side * 14)
		kit.egg("Ear", Vector3.new(0.8, 1.9, 0.5), ear, COCOA)
	end
	kit.face("Tongue", 0.36, 0.06, face * CFrame.new(0, -0.72, 0.2), BLUSH)
	for _, side in { -1, 1 } do
		kit.face("Muzzle", 0.62, 0.1, face * CFrame.new(side * 0.22, -0.46, 0.22), CLOUD)
	end
	kit.egg("Nose", Vector3.new(0.42, 0.3, 0.2), face * CFrame.new(0, -0.24, 0.28), INK)
end

-- A cat and a dog looking over the edge of the bed on top, with a star and a heart below them.
local function buildSign(kit: Shapes.Kit)
	local sign = CFrame.new(BED) * CFrame.new(0, 1.15, 1.95)
	buildCat(kit, sign * CFrame.new(-1.45, 0, 0) * turn(0, 0, 5))
	buildDog(kit, sign * CFrame.new(1.45, 0, -0.06) * turn(0, 0, -5))
	for _, side in { -1, 1 } do
		local length = if side < 0 then 1.5 else 1.1
		local top = sign * CFrame.new(side * 2.3, -0.9, -0.05)
		kit.add(
			"String",
			Vector3.new(0.05, length, 0.05),
			top * CFrame.new(0, -length / 2, 0),
			CREAM
		)
		local toy = top * CFrame.new(0, -length - 0.2, 0)
		if side < 0 then
			for index = 0, 1 do
				kit.add("Star", Vector3.new(0.46, 0.46, 0.14), toy * turn(0, 0, index * 45), GOLD)
			end
		else
			kit.heart(0.36, toy, BLUSH)
		end
	end
end

-- at is on the floor, in the middle of the base; the front faces +Z. Returns the prompt, and
-- where the pet sits.
function PerchBuilder.build(model: Model, at: CFrame): (ProximityPrompt, CFrame)
	local perch = Parts.group("Perch", "Model", model)
	local kit = Shapes.new(perch, at)
	local flat = turn(-90, 0, 0)
	local slab = Vector3.new(BASE.X, BASE.Z, BASE.Y)
	kit.slab("Base", slab, 0.6, CFrame.new(0, BASE.Y / 2, 0) * flat, PLUSH)

	buildPost(kit, -3.1, -1.4, BASE.Y, LOW, false)
	buildPost(kit, -3.1, -1.4, LOW, HIGH, false)
	buildPost(kit, 3.2, -1.4, BASE.Y, HIGH, false)
	buildPost(kit, 0.4, 0.6, BASE.Y, LOW, true)
	buildPost(kit, BED.X, BED.Z, HIGH, BED.Y, true)

	-- A half moon beside the lower cloud, a little lower.
	kit.disc("Moon", 2.9, THICK, CFrame.new(2.5, LOW - 0.35, -0.5), PLUSH)
	kit.disc("Moon", 1.9, THICK, CFrame.new(1.5, LOW - 0.35, 0.7), PLUSH)
	buildCloud(kit, LOW_CLOUD, LOW)
	buildCloud(kit, HIGH_CLOUD, HIGH)
	buildTunnel(kit)

	kit.disc("Bed", 3.4, 0.6, CFrame.new(BED), PLUSH)
	kit.disc("Bed", 2.8, 0.1, CFrame.new(BED) * CFrame.new(0, 0.32, 0), CREAM)
	buildSign(kit)

	local bowl = CFrame.new(-3, 0, 3.8)
	kit.disc("Bowl", 1.5, 0.45, bowl * CFrame.new(0, 0.23, 0), MINT)
	kit.disc("Food", 1.2, 0.1, bowl * CFrame.new(0, 0.44, 0), KIBBLE)
	kit.ball("ToyBall", 1, CFrame.new(2.9, 0.5, 3.7), BLUSH)

	-- Stops people, but never clicks.
	local height = HIGH + THICK / 2
	local size = Vector3.new(BASE.X, height, BASE.Z)
	local blocker = kit.add("Blocker", size, CFrame.new(0, height / 2, 0), CLOUD)
	blocker.Transparency = 1
	blocker.CanCollide = true

	-- Low down in front, so the button does not cover the pet.
	local foot = kit.add("Foot", Vector3.one * 0.2, CFrame.new(0, 0.6, BASE.Z / 2), PLUSH)
	foot.Transparency = 1
	local prompt = Instance.new("ProximityPrompt")
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt.MaxActivationDistance = 10
	prompt.RequiresLineOfSight = false
	prompt.Parent = foot
	return prompt, at * CFrame.new(SEAT) * turn(0, 180, 0)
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
