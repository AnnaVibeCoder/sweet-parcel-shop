--!strict
-- The desk under the window, where orders come in: a big all-in-one computer, a keyboard, a
-- mouse, a tablet and a chair. The owner opens the computer with E, or by clicking it.
-- The client finds the model Computer by name, for its outline, its E button and its clock.

local Parts = require(script.Parent.Parts)
local Shapes = require(script.Parent.Shapes)

export type Computer = {
	click: ClickDetector,
	prompt: ProximityPrompt,
	screen: TextLabel, -- what is going on, under the clock
	bubble: BillboardGui, -- floats above while orders wait
	count: TextLabel,
}

local WHITE = Color3.fromRGB(255, 252, 250)
local CREAM = Color3.fromRGB(255, 243, 226)
local PINK = Color3.fromRGB(255, 190, 212)
local ROSE = Color3.fromRGB(240, 125, 170)
local MINT = Color3.fromRGB(170, 226, 204)
local LILAC = Color3.fromRGB(212, 192, 245)
local BUTTER = Color3.fromRGB(255, 226, 150)
local PEACH = Color3.fromRGB(255, 214, 190)
local SKY = Color3.fromRGB(196, 224, 255)
local WOOD = Color3.fromRGB(176, 122, 88)
local GRAIN = Color3.fromRGB(160, 108, 76)
local GOLD = Color3.fromRGB(235, 190, 110)
local GLASS = Color3.fromRGB(78, 58, 92)
local COCOA = Color3.fromRGB(135, 85, 70)
local LEAF = Color3.fromRGB(120, 180, 120)
local INK = Color3.fromRGB(95, 65, 80)
local BADGE = Color3.fromRGB(230, 60, 85)

local TOP = 3.2 -- height of the desk
local WIDTH, DEPTH = 10, 4.4
local MIDDLE = DEPTH / 2 + 0.5 -- from the wall to the middle of the desk
local USE_DISTANCE = 11 -- for the E button
local KEY_COLUMNS, KEY_ROWS = 13, 4

local turn = Shapes.turn

local ComputerBuilder = {}

local function buildDesk(kit: Shapes.Kit, desk: Model, at: CFrame)
	local top = Vector3.new(WIDTH, 0.3, DEPTH)
	Parts.block(desk, "Top", top, at * CFrame.new(0, TOP - 0.15, MIDDLE), WOOD)
	for index = 1, 5 do
		local z = MIDDLE - DEPTH / 2 + index * DEPTH / 6
		kit.add("Grain", Vector3.new(WIDTH, 0.02, 0.05), CFrame.new(0, TOP, z), GRAIN)
	end
	kit.add("Rail", Vector3.new(WIDTH - 0.6, 0.4, 0.2), CFrame.new(0, TOP - 0.5, 0.9), WHITE)
	for _, z in { MIDDLE - 1.8, MIDDLE + 1.8 } do
		kit.add(
			"Leg",
			Vector3.new(0.4, TOP - 0.3, 0.4),
			CFrame.new(-4.6, (TOP - 0.3) / 2, z),
			WHITE
		)
	end
	-- Drawers on the right.
	local drawers = at * CFrame.new(3.6, (TOP - 0.3) / 2, MIDDLE)
	Parts.block(desk, "Drawers", Vector3.new(2.6, TOP - 0.3, DEPTH - 0.4), drawers, WHITE)
	for index = 0, 2 do
		local front = CFrame.new(3.6, 0.55 + index * 0.92, MIDDLE + DEPTH / 2 - 0.18)
		kit.slab("Drawer", Vector3.new(2.3, 0.8, 0.12), 0.12, front, PINK)
		kit.ball("Knob", 0.28, front * CFrame.new(0, 0, 0.16), GOLD)
	end
end

local function buildChair(kit: Shapes.Kit)
	local chair = CFrame.new(-0.7, 0, MIDDLE + 3.5) * turn(0, 14, 0)
	for index = 1, 5 do
		local leg = chair * turn(0, index * 72, 0)
		kit.add("ChairFoot", Vector3.new(0.2, 0.16, 1.2), leg * CFrame.new(0, 0.34, 0.6), WHITE)
		kit.ball("Wheel", 0.32, leg * CFrame.new(0, 0.16, 1.15), LILAC)
	end
	kit.disc("ChairPost", 0.3, 1.4, chair * CFrame.new(0, 1, 0), WHITE)
	kit.egg("Seat", Vector3.new(2.3, 0.7, 2.2), chair * CFrame.new(0, 1.9, 0), ROSE)
	kit.egg("Seat", Vector3.new(2, 0.5, 1.9), chair * CFrame.new(0, 2.06, 0), PINK)
	kit.add("ChairNeck", Vector3.new(0.35, 1.5, 0.16), chair * CFrame.new(0, 2.5, 1.12), WHITE)
	local back = chair * CFrame.new(0, 3.65, 1.05) * turn(8, 0, 0)
	kit.egg("ChairBack", Vector3.new(2.2, 2.2, 0.6), back, ROSE)
	kit.egg("ChairBack", Vector3.new(1.9, 1.9, 0.5), back * CFrame.new(0, 0, -0.1), PINK)
	kit.heart(0.5, back * CFrame.new(0, 0, 0.32), WHITE)
end

local function buildKeyboard(kit: Shapes.Kit, keyboard: CFrame)
	kit.add("Keyboard", Vector3.new(3.9, 0.18, 1.5), keyboard, PINK)
	local colors = { WHITE, WHITE, CREAM, WHITE, LILAC, WHITE, WHITE, WHITE, CREAM }
	for row = 1, KEY_ROWS do
		for column = 1, KEY_COLUMNS do
			local isEdge = column == 1 or column == KEY_COLUMNS
			local color = if isEdge
				then (if row % 2 == 0 then ROSE else LILAC)
				else colors[(row * 4 + column * 3) % #colors + 1]
			local x, z = (column - (KEY_COLUMNS + 1) / 2) * 0.285, (row - 3) * 0.27
			local key = keyboard * CFrame.new(x, 0.13, z)
			kit.add("Key", Vector3.new(0.24, 0.12, 0.22), key, color)
		end
	end
	for index, width in { 0.7, 1.75, 0.7 } do
		local key = keyboard * CFrame.new((index - 2) * 1.3, 0.13, 0.54)
		kit.add("Key", Vector3.new(width, 0.12, 0.22), key, if index == 2 then WHITE else ROSE)
	end
end

-- The small things on the desk.
local function buildThings(kit: Shapes.Kit)
	local top = CFrame.new(0, TOP, MIDDLE)
	buildKeyboard(kit, top * CFrame.new(-0.5, 0.16, 1.05) * turn(5, 0, 0))
	local mat = top * CFrame.new(-3.4, 0.03, 1.1) * turn(0, 8, 0)
	kit.add("Mat", Vector3.new(1.5, 0.05, 1.3), mat, LILAC)
	kit.egg("Mouse", Vector3.new(0.5, 0.36, 0.75), mat * CFrame.new(0, 0.14, 0), WHITE)
	kit.egg("Wheel", Vector3.new(0.1, 0.12, 0.2), mat * CFrame.new(0, 0.3, -0.18), ROSE)

	-- A tablet with a drawing on it; its picture faces up.
	local tablet = top * CFrame.new(3, 0.07, 1) * turn(0, -14, 0) * turn(-90, 0, 0)
	kit.slab("Tablet", Vector3.new(2.2, 1.6, 0.12), 0.15, tablet, GLASS)
	kit.slab("Tablet", Vector3.new(2, 1.4, 0.04), 0.1, tablet * CFrame.new(0, 0, 0.06), WHITE)
	kit.heart(0.42, tablet * CFrame.new(0.4, 0.05, 0.08), ROSE)
	for _, angle in { 0, 45 } do -- a star
		local star = tablet * CFrame.new(-0.5, 0.2, 0.08) * turn(0, 0, angle)
		kit.add("Drawing", Vector3.new(0.32, 0.32, 0.05), star, BUTTER)
	end
	local wave = tablet * CFrame.new(0, -0.45, 0.07)
	kit.add("Drawing", Vector3.new(1.5, 0.07, 0.05), wave, MINT)
	local pen = top * CFrame.new(3, 0.08, 2) * turn(0, -8, 90)
	kit.disc("Pen", 0.12, 1.5, pen, PINK)
	kit.disc("PenEnd", 0.13, 0.2, pen * CFrame.new(0, 0.8, 0), ROSE)

	-- Cocoa, a little plant, a picture and pencils along the back.
	local mug = top * CFrame.new(-4.3, 0.42, 0)
	kit.face("Handle", 0.5, 0.12, mug * CFrame.new(0.36, 0, 0), LILAC)
	kit.disc("Mug", 0.8, 0.84, mug, LILAC)
	kit.disc("Cocoa", 0.66, 0.04, mug * CFrame.new(0, 0.42, 0), COCOA)
	for _, x in { -0.12, 0.14 } do
		local at = mug * CFrame.new(x, 0.46, x)
		kit.egg("Marshmallow", Vector3.new(0.24, 0.16, 0.24), at, WHITE)
	end
	local pot = top * CFrame.new(-4.2, 0.28, -1.4)
	kit.disc("SmallPot", 0.75, 0.56, pot, MINT)
	kit.disc("SmallPot", 0.86, 0.16, pot * CFrame.new(0, 0.26, 0), WHITE)
	for index = 1, 5 do
		local leaf = pot * turn(0, index * 72, 0) * CFrame.new(0, 0.5, 0.2) * turn(25, 0, 0)
		kit.egg("Leaf", Vector3.new(0.34, 0.6, 0.24), leaf, LEAF)
	end
	local photo = top * CFrame.new(-3.1, 0.55, -1.5) * turn(-10, 10, 0)
	kit.add("Photo", Vector3.new(0.9, 1.05, 0.1), photo, WOOD)
	kit.add("Photo", Vector3.new(0.7, 0.85, 0.12), photo, PEACH)
	kit.heart(0.26, photo * CFrame.new(0, 0, 0.07), ROSE)
	local cup = top * CFrame.new(3.4, 0.4, -1.3)
	kit.disc("PencilCup", 0.6, 0.8, cup, LILAC)
	for index, color in { ROSE, BUTTER, MINT } do
		local pencil = cup * turn(0, index * 120, 0) * turn(10, 0, 0) * CFrame.new(0, 0.45, 0.06)
		kit.disc("Pencil", 0.11, 1.1, pencil, color)
	end
end

-- Fills the screen in: a clock, and a card that says what is waiting.
local function drawScreen(display: Part): TextLabel
	local clock = Parts.sign(display, "12:00", ROSE)
	local gui = clock.Parent :: SurfaceGui
	gui.LightInfluence = 0 -- lit from inside
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling

	local function frame(name: string, position: UDim2, size: UDim2, color: Color3): Frame
		local new = Instance.new("Frame")
		new.Name = name
		new.Position = position
		new.Size = size
		new.BackgroundColor3 = color
		new.BorderSizePixel = 0
		new.Parent = gui
		return new
	end
	local wallpaper = frame("Wallpaper", UDim2.new(), UDim2.fromScale(1, 1), WHITE)
	wallpaper.ZIndex = 0
	local shades = Instance.new("UIGradient")
	shades.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, PINK),
		ColorSequenceKeypoint.new(0.45, CREAM),
		ColorSequenceKeypoint.new(1, SKY),
	})
	shades.Rotation = 25
	shades.Parent = wallpaper

	clock.Name = "Clock" -- each client writes its own time here, see ComputerClock
	clock.Position = UDim2.fromScale(0.2, 0.08)
	clock.Size = UDim2.fromScale(0.6, 0.34)
	local card = frame("Card", UDim2.fromScale(0.15, 0.5), UDim2.fromScale(0.7, 0.26), WHITE)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.3, 0)
	corner.Parent = card
	local label = clock:Clone()
	label.Name = "Message"
	label.Text = ""
	label.TextColor3 = INK
	label.Position = UDim2.fromScale(0.06, 0.18)
	label.Size = UDim2.fromScale(0.88, 0.64)
	label.Parent = card
	local name = clock:Clone()
	name.Name = "Brand"
	name.Text = "Sweet Parcel"
	name.Position = UDim2.fromScale(0.3, 0.84)
	name.Size = UDim2.fromScale(0.4, 0.1)
	name.Parent = gui
	return label
end

local function buildBubble(target: Part): (BillboardGui, TextLabel)
	local bubble = Instance.new("BillboardGui")
	bubble.Name = "Bubble"
	bubble.Size = UDim2.fromScale(1.5, 1.5) -- studs
	bubble.StudsOffsetWorldSpace = Vector3.new(0, 2.8, 0)
	bubble.MaxDistance = 60
	local function circle(name: string, position: UDim2, size: UDim2, color: Color3): TextLabel
		local label = Instance.new("TextLabel")
		label.Name = name
		label.Position = position
		label.Size = size
		label.BackgroundColor3 = color
		label.BorderSizePixel = 0
		label.Font = Enum.Font.FredokaOne
		label.TextScaled = true
		label.TextColor3 = WHITE
		label.Parent = bubble
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0.5, 0)
		corner.Parent = label
		return label
	end
	circle("Ring", UDim2.fromScale(0, 0.1), UDim2.fromScale(0.9, 0.9), WHITE).Text = ""
	circle("Icon", UDim2.fromScale(0.08, 0.18), UDim2.fromScale(0.74, 0.74), PINK).Text = "📋"
	local count = circle("Count", UDim2.fromScale(0.62, 0), UDim2.fromScale(0.38, 0.38), BADGE)
	bubble.Parent = target
	return bubble, count
end

-- at is on the floor, against the wall, with +Z pointing into the room.
function ComputerBuilder.build(model: Model, at: CFrame): Computer
	local desk = Parts.group("Desk", "Model", model) :: Model
	local kit = Shapes.new(desk, at)
	buildDesk(kit, desk, at)
	buildChair(kit)
	buildThings(kit)

	-- One big pink screen with a deep chin, on a slim foot.
	local computer = Parts.group("Computer", "Model", model) :: Model
	local body = Shapes.new(computer, at * CFrame.new(-0.3, TOP, MIDDLE - 0.7))
	body.slab(
		"Foot",
		Vector3.new(1.5, 1.1, 0.1),
		0.2,
		CFrame.new(0, 0.05, 0) * turn(-90, 0, 0),
		ROSE
	)
	body.add(
		"Neck",
		Vector3.new(1.1, 1.1, 0.14),
		CFrame.new(0, 0.55, -0.32) * turn(-12, 0, 0),
		ROSE
	)
	local monitor = CFrame.new(0, 2.45, -0.1) * turn(-3, 0, 0)
	body.slab("Case", Vector3.new(5.2, 3.5, 0.24), 0.22, monitor, PINK)
	body.slab("Bezel", Vector3.new(5, 2.85, 0.06), 0.16, monitor * CFrame.new(0, 0.24, 0.12), WHITE)
	local display =
		body.add("Display", Vector3.new(4.7, 2.6, 0.05), monitor * CFrame.new(0, 0.24, 0.14), CREAM)
	body.heart(0.2, monitor * CFrame.new(0, -1.5, 0.13), WHITE)
	body.heart(0.8, monitor * CFrame.new(0, 0, -0.14), WHITE) -- on the back

	-- An invisible box around the screen catches the clicks.
	local middle = at * CFrame.new(-0.3, TOP + 2.2, MIDDLE - 0.7)
	local target = Parts.block(computer, "ClickTarget", Vector3.new(5.4, 4.3, 1.4), middle, CREAM)
	target.Transparency = 1
	target.CanCollide = false
	local click = Instance.new("ClickDetector")
	click.MaxActivationDistance = 40
	click.Parent = target

	-- The E button floats over the keyboard, so it does not cover the screen.
	local spot = Instance.new("Attachment")
	spot.Name = "ButtonSpot"
	spot.CFrame = CFrame.new(0, -2.2, 2.2)
	spot.Parent = target
	local prompt = Instance.new("ProximityPrompt")
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt.ActionText = "Take an order"
	prompt.MaxActivationDistance = USE_DISTANCE
	prompt.RequiresLineOfSight = false
	prompt.Parent = spot

	local bubble, count = buildBubble(target)
	return {
		click = click,
		prompt = prompt,
		screen = drawScreen(display),
		bubble = bubble,
		count = count,
	}
end

return ComputerBuilder
