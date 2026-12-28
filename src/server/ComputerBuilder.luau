--!strict
-- The computer that orders come in on: a big screen with cat ears, a keyboard, a mouse, and a
-- case with glowing fans. The owner opens it with E, or by clicking it.
-- The client finds the model by its name, Computer, and the E button inside it.

local Parts = require(script.Parent.Parts)

export type Computer = { click: ClickDetector, prompt: ProximityPrompt, screen: TextLabel }

local WHITE = Color3.fromRGB(255, 252, 250)
local CREAM = Color3.fromRGB(255, 243, 226)
local PINK = Color3.fromRGB(255, 190, 212)
local ROSE = Color3.fromRGB(245, 130, 175)
local MINT = Color3.fromRGB(170, 226, 204)
local LILAC = Color3.fromRGB(212, 192, 245)
local BUTTER = Color3.fromRGB(255, 226, 150)
local GLASS = Color3.fromRGB(78, 58, 92)
local FAN_PINK = Color3.fromRGB(225, 60, 140) -- Neon looks brighter than its colour
local FAN_MINT = Color3.fromRGB(40, 175, 140)
local COCOA = Color3.fromRGB(135, 85, 70)
local LEAF = Color3.fromRGB(120, 180, 120)
local SCREEN_TOP = Color3.fromRGB(255, 176, 208)
local SCREEN_BOTTOM = Color3.fromRGB(190, 160, 240)

local USE_DISTANCE = 10 -- for the E button
local KEY_COLUMNS, KEY_ROWS = 11, 3

local ComputerBuilder = {}

local function turn(x: number, y: number, z: number): CFrame
	return CFrame.Angles(math.rad(x), math.rad(y), math.rad(z))
end

-- Fills the screen in, and returns the big text in its middle.
local function drawScreen(display: Part): TextLabel
	local label = Parts.sign(display, "", WHITE)
	local gui = label.Parent :: SurfaceGui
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
	local function round(target: Frame, share: number)
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(share, 0)
		corner.Parent = target
	end

	local wallpaper = frame("Wallpaper", UDim2.new(), UDim2.fromScale(1, 1), WHITE)
	wallpaper.ZIndex = 0
	local shades = Instance.new("UIGradient")
	shades.Color = ColorSequence.new(SCREEN_TOP, SCREEN_BOTTOM)
	shades.Rotation = 60
	shades.Parent = wallpaper

	frame("TopBar", UDim2.new(), UDim2.fromScale(1, 0.16), WHITE)
	for index, color in { ROSE, BUTTER, MINT } do
		local at = UDim2.new(0, index * 13 - 4, 0.08, -5)
		round(frame("Dot", at, UDim2.fromOffset(10, 10), color), 0.5)
	end
	local title = label:Clone()
	title.Name = "Title"
	title.Text = "Sweet Orders"
	title.TextColor3 = ROSE
	title.Position = UDim2.fromScale(0.25, 0.02)
	title.Size = UDim2.fromScale(0.5, 0.12)
	title.ZIndex = 2
	title.Parent = gui

	-- A row of little apps along the bottom.
	local dock = frame("Dock", UDim2.fromScale(0.28, 0.78), UDim2.fromScale(0.44, 0.17), WHITE)
	dock.BackgroundTransparency = 0.45
	round(dock, 0.4)
	for index, color in { ROSE, BUTTER, MINT, LILAC } do
		local at = UDim2.new(0.28 + 0.44 * (index - 0.5) / 4, -8, 0.865, -8)
		local app = frame("App", at, UDim2.fromOffset(16, 16), color)
		app.ZIndex = 2
		round(app, 0.3)
	end

	label.Position = UDim2.fromScale(0.08, 0.26)
	label.Size = UDim2.fromScale(0.84, 0.42)
	label.ZIndex = 2
	local stroke = Instance.new("UIStroke")
	stroke.Color = ROSE
	stroke.Thickness = 3
	stroke.Parent = label
	return label
end

-- top is the middle of the desk's top. The front faces +Z.
function ComputerBuilder.build(model: Model, top: CFrame): Computer
	local computer = Parts.group("Computer", "Model", model) :: Model

	local function decorate(part: Part): Part
		part.CanCollide = false
		part.CanQuery = false -- clicks go to the target around it all
		part.CanTouch = false
		return part
	end
	local function add(name: string, size: Vector3, at: CFrame, color: Color3): Part
		return decorate(Parts.block(computer, name, size, top * at, color))
	end
	local function disc(
		name: string,
		width: number,
		height: number,
		at: CFrame,
		color: Color3
	): Part
		return decorate(Parts.disc(computer, name, width, height, top * at, color))
	end
	-- A disc whose flat side faces +Z.
	local function face(name: string, width: number, depth: number, at: CFrame, color: Color3): Part
		return disc(name, width, depth, at * turn(90, 0, 0), color)
	end
	local function egg(name: string, size: Vector3, at: CFrame, color: Color3)
		local mesh = Instance.new("SpecialMesh")
		mesh.MeshType = Enum.MeshType.Sphere
		mesh.Parent = add(name, size, at, color)
	end
	-- A block with round corners, seen from +Z.
	local function slab(name: string, size: Vector3, radius: number, at: CFrame, color: Color3)
		add(name, size - Vector3.new(radius * 2, 0, 0), at, color)
		add(name, size - Vector3.new(0, radius * 2, 0), at, color)
		for _, x in { -1, 1 } do
			for _, y in { -1, 1 } do
				local corner = CFrame.new(x * (size.X / 2 - radius), y * (size.Y / 2 - radius), 0)
				face(name, radius * 2, size.Z, at * corner, color)
			end
		end
	end
	local function heart(size: number, at: CFrame, color: Color3)
		add("Heart", Vector3.new(size, size, 0.06), at * turn(0, 0, 45), color)
		for _, side in { -1, 1 } do
			local half = CFrame.new(side * size * 0.354, size * 0.354, 0)
			face("Heart", size, 0.06, at * half, color)
		end
	end

	-- The screen, on a round foot and tipped back a little.
	disc("Foot", 2.2, 0.14, CFrame.new(-0.9, 0.07, -1), WHITE)
	disc("Foot", 1.7, 0.1, CFrame.new(-0.9, 0.18, -1), PINK)
	add("Neck", Vector3.new(0.6, 1.5, 0.25), CFrame.new(-0.9, 0.9, -1.2), WHITE)
	local monitor = CFrame.new(-0.9, 2.75, -0.95) * turn(-4, 0, 0)
	slab("Case", Vector3.new(5.4, 3.6, 0.35), 0.4, monitor, PINK)
	slab("Bezel", Vector3.new(5.1, 3.3, 0.1), 0.3, monitor * CFrame.new(0, 0, 0.16), WHITE)
	local display = add(
		"Display",
		Vector3.new(4.7, 2.55, 0.06),
		monitor * CFrame.new(0, 0.2, 0.2),
		SCREEN_BOTTOM
	)
	heart(0.2, monitor * CFrame.new(0, -1.35, 0.2), ROSE)
	heart(0.8, monitor * CFrame.new(0, 0, -0.19), WHITE) -- on the back
	-- Cat ears: squares on their corner, half hidden behind the case.
	for _, side in { -1, 1 } do
		local ear = monitor * CFrame.new(side * 1.75, 1.75, 0)
		add("Ear", Vector3.new(1.1, 1.1, 0.3), ear * turn(0, 0, 45), PINK)
		local inner = ear * CFrame.new(0, 0.12, 0.02)
		add("EarInside", Vector3.new(0.7, 0.7, 0.3), inner * turn(0, 0, 45), ROSE)
	end

	-- The keyboard, with a coloured key here and there.
	local keyboard = CFrame.new(-1.3, 0.16, 1.35) * turn(5, 0, 0)
	add("Keyboard", Vector3.new(3.7, 0.18, 1.5), keyboard, PINK)
	local colors = { WHITE, WHITE, CREAM, WHITE, LILAC, WHITE, WHITE, MINT, WHITE, CREAM }
	for row = 1, KEY_ROWS do
		for column = 1, KEY_COLUMNS do
			local color = colors[(row * 4 + column * 3) % #colors + 1]
			local x, z = (column - (KEY_COLUMNS + 1) / 2) * 0.32, (row - 2.5) * 0.33
			local key = keyboard * CFrame.new(x, 0.13, z)
			add("Key", Vector3.new(0.27, 0.12, 0.27), key, color)
		end
	end
	local bottom = keyboard * CFrame.new(0, 0.13, 0.5)
	add("Key", Vector3.new(1.55, 0.12, 0.27), bottom, WHITE)
	for _, side in { -1, 1 } do
		local key = bottom * CFrame.new(side * 1.28, 0, 0)
		add("Key", Vector3.new(0.9, 0.12, 0.27), key, if side == 1 then ROSE else LILAC)
	end

	-- The mouse, on a round mat.
	local mat = CFrame.new(1.55, 0.03, 1.35)
	disc("Mat", 1.7, 0.06, mat, LILAC)
	disc("Mat", 1.5, 0.06, mat * CFrame.new(0, 0.02, 0), WHITE)
	egg("Mouse", Vector3.new(0.55, 0.4, 0.8), mat * CFrame.new(0, 0.2, 0), PINK)
	egg("Wheel", Vector3.new(0.1, 0.12, 0.2), mat * CFrame.new(0, 0.38, -0.18), ROSE)

	-- The case, with two fans that glow.
	local tower = CFrame.new(3, 1.65, -0.9)
	slab("Tower", Vector3.new(1.7, 3.1, 2.4), 0.25, tower, WHITE)
	local front = tower * CFrame.new(0, 0, 1.2)
	slab("TowerFront", Vector3.new(1.4, 2.8, 0.08), 0.2, front, GLASS)
	for index, color in { FAN_PINK, FAN_MINT } do
		local fan = front * CFrame.new(0, 1.85 - index * 1.15, 0.05)
		face("FanRing", 1.1, 0.08, fan, color).Material = Enum.Material.Neon
		face("Fan", 0.88, 0.1, fan, GLASS)
		for blade = 0, 2 do
			local at = fan * CFrame.new(0, 0, 0.03) * turn(0, 0, blade * 60 + 15)
			add("Blade", Vector3.new(0.78, 0.13, 0.08), at, LILAC)
		end
		face("Hub", 0.26, 0.18, fan, WHITE)
	end
	heart(0.18, front * CFrame.new(0, -1.15, 0.05), ROSE)
	for _, x in { -0.55, 0.55 } do
		add("TowerFoot", Vector3.new(0.35, 0.1, 2), CFrame.new(3 + x, 0.05, -0.9), PINK)
	end
	-- A little plant on top of it.
	disc("SmallPot", 0.6, 0.45, CFrame.new(3, 3.42, -0.9), MINT)
	for _, leaf in { Vector3.new(2.82, 3.85, -0.9), Vector3.new(3.18, 3.9, -0.8) } do
		egg("Leaf", Vector3.new(0.5, 0.6, 0.5), CFrame.new(leaf), LEAF)
	end

	-- A mug of cocoa.
	local mug = CFrame.new(3.1, 0.35, 1.4)
	face("Handle", 0.5, 0.12, mug * CFrame.new(0.32, 0, 0), ROSE)
	disc("Mug", 0.7, 0.7, mug, ROSE)
	disc("Cocoa", 0.58, 0.04, mug * CFrame.new(0, 0.35, 0), COCOA)
	egg("Marshmallow", Vector3.new(0.2, 0.14, 0.2), mug * CFrame.new(-0.08, 0.38, 0.08), WHITE)

	-- An invisible box around it all catches the clicks and keeps people out of the screen.
	local target = Parts.block(
		computer,
		"ClickTarget",
		Vector3.new(7.6, 4.6, 3.8),
		top * CFrame.new(0, 2.3, 0.1),
		CREAM
	)
	target.Transparency = 1
	target.CanCollide = false
	local click = Instance.new("ClickDetector")
	click.MaxActivationDistance = 40
	click.Parent = target

	-- The E button floats in front of the desk, so it does not cover the screen.
	local spot = Instance.new("Attachment")
	spot.Name = "ButtonSpot"
	spot.CFrame = CFrame.new(0, -3.6, 2.6)
	spot.Parent = target
	local prompt = Instance.new("ProximityPrompt")
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt.ActionText = "Pick an order"
	prompt.ObjectText = "Computer"
	prompt.MaxActivationDistance = USE_DISTANCE
	prompt.RequiresLineOfSight = false
	prompt.Parent = spot

	return { click = click, prompt = prompt, screen = drawScreen(display) }
end

return ComputerBuilder
