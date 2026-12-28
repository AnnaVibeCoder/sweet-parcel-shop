--!strict
-- The scooping station: a big cupcake cup full of beads, a striped spoon, and an open wooden
-- case with a board that says which bead stands for which treat, and a tray for scooped beads.
-- The client finds the models Cup and ScoopStation by name, moves ScoopStation's Spoon and the
-- cup's Beads, and hides the scooped ones until they land. Sizes are in Shared.ScoopLayout.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ItemModels = require(script.Parent.ItemModels)
local Parts = require(script.Parent.Parts)
local ScoopLayout = require(ReplicatedStorage.Shared.ScoopLayout)
local Shapes = require(script.Parent.Shapes)
local Sweets = require(ReplicatedStorage.Shared.Config.Sweets)

type Row = { sweet: Sweets.Sweet, dot: Frame, label: TextLabel }
export type Station = {
	click: ClickDetector,
	prompt: ProximityPrompt,
	origin: CFrame,
	beads: { Part },
	rows: { Row },
}

local WHITE = Color3.fromRGB(255, 252, 250)
local CREAM = Color3.fromRGB(255, 243, 226)
local PINK = Color3.fromRGB(255, 196, 216)
local ROSE = Color3.fromRGB(242, 128, 170)
local MINT = Color3.fromRGB(180, 230, 210)
local LILAC = Color3.fromRGB(214, 196, 245)
local MARBLE = Color3.fromRGB(246, 238, 244)
local WOOD = Color3.fromRGB(196, 142, 100)
local WOOD_DARK = Color3.fromRGB(168, 116, 80)
local GOLD = Color3.fromRGB(235, 190, 110)
local GLOW = Color3.fromRGB(235, 200, 145) -- Neon looks brighter than its colour
local INK = Color3.fromRGB(95, 55, 95)
local LOCKED = Color3.fromRGB(205, 195, 203)

local TOP, CUP = ScoopLayout.TOP, ScoopLayout.CUP
local STAVES = 30 -- around the cup
local CUP_FOOT_RADIUS = 1.25
local BEAD_COUNT, BEAD_WIDTH = 74, 0.5
local LAMP = Color3.fromRGB(255, 226, 190)
local GOLDEN_ANGLE = 2.39996 -- spreads the beads evenly, like the seeds of a sunflower

local turn = Shapes.turn

local ScoopBuilder = {}

local function buildCounter(kit: Shapes.Kit, station: Model, origin: CFrame)
	local body = Vector3.new(11, TOP - 0.3, 4.6)
	Parts.block(station, "Counter", body, origin * CFrame.new(0, body.Y / 2, 0), WHITE)
	kit.add("Marble", Vector3.new(11.6, 0.3, 5.2), CFrame.new(0, TOP - 0.15, 0), MARBLE)
	kit.add("Plinth", Vector3.new(11.2, 0.4, 4.8), CFrame.new(0, 0.2, 0), PINK)
	for index = 0, 12 do
		local at = CFrame.new(-5.4 + index * 0.9, TOP - 0.32, 2.36)
		kit.face("Scallop", 0.9, 0.12, at, PINK)
	end
	for _, x in { -3.6, 0, 3.6 } do
		local door = CFrame.new(x, 1.4, 2.32)
		kit.slab("Door", Vector3.new(3.2, 1.9, 0.08), 0.35, door, PINK)
		kit.slab("Door", Vector3.new(2.8, 1.5, 0.1), 0.3, door * CFrame.new(0, 0, 0.02), CREAM)
		kit.heart(0.42, door * CFrame.new(0, 0.12, 0.08), ROSE)
		kit.ball("Knob", 0.26, door * CFrame.new(0, -0.52, 0.12), GOLD)
	end
end

-- Returns the beads.
local function buildCup(cup: Model, origin: CFrame): { Part }
	local kit = Shapes.new(cup, origin)
	local foot = CFrame.new(CUP.X, TOP, CUP.Z)
	kit.disc("Saucer", 4.5, 0.12, foot * CFrame.new(0, 0.1, 0), ROSE)
	kit.disc("Saucer", 4.1, 0.12, foot * CFrame.new(0, 0.14, 0), WHITE)
	kit.disc("Bottom", CUP_FOOT_RADIUS * 2, 0.2, foot * CFrame.new(0, 0.28, 0), PINK)

	-- The sides: staves that lean outwards, in two colours, like the paper of a cupcake.
	local rim = CUP.Y + 0.1 - TOP
	local lean = math.atan2(ScoopLayout.RIM_RADIUS - CUP_FOOT_RADIUS, rim - 0.2)
	local length = (rim - 0.2) / math.cos(lean)
	local middle = (ScoopLayout.RIM_RADIUS + CUP_FOOT_RADIUS) / 2
	for index = 1, STAVES do
		local around = turn(0, index * 360 / STAVES, 0)
		local at = foot * around * CFrame.new(0, (rim + 0.2) / 2, middle)
		local stave = at * CFrame.Angles(lean, 0, 0)
		if index % 2 == 0 then -- a stripe, a little in front of the rest
			local stripe = stave * CFrame.new(0, 0, 0.05)
			kit.add("Stripe", Vector3.new(0.3, length, 0.16), stripe, ROSE)
		end
		kit.add("Stave", Vector3.new(0.5, length, 0.16), stave, PINK)
	end
	-- Under the beads, so no gap between them shows the inside.
	local filling = foot * CFrame.new(0, CUP.Y - TOP - 0.3, 0)
	kit.disc("Filling", ScoopLayout.CUP_RADIUS * 2 + 0.3, 0.2, filling, INK)

	-- Whipped cream around the rim, running down here and there.
	for index = 1, 26 do
		local around = foot * turn(0, index * 360 / 26, 0)
		local width = 0.62 + (index % 3) * 0.09
		local at = around * CFrame.new(0, rim + 0.06, ScoopLayout.RIM_RADIUS + 0.02)
		kit.ball("Cream", width, at, WHITE)
		if index % 4 == 0 then
			local drop = 0.7 + (index % 8) * 0.06
			local drip = at * CFrame.new(0, -drop / 2, 0.02)
			kit.egg("Cream", Vector3.new(0.32, drop + 0.3, 0.28), drip, WHITE)
		end
		if index % 5 == 2 then
			local color = if index % 2 == 0 then MINT else LILAC
			local sprinkle = at * CFrame.new(0, 0.3, 0.12) * turn(0, index * 50, 60)
			kit.disc("Sprinkle", 0.12, 0.34, sprinkle, color)
		end
	end
	-- The handle: a ring of short pieces, with its lower half nearer to the cup.
	for index = 0, 8 do
		local angle = math.rad(100 - index * 25)
		local x = ScoopLayout.RIM_RADIUS - 0.3 + math.cos(angle) * 0.75
		local at = foot * CFrame.new(x, 1.3 + math.sin(angle) * 0.75, 0)
		kit.ball("Handle", 0.42, at, ROSE)
	end
	-- A candy stick.
	local stick = foot * CFrame.new(0.95, rim + 0.6, -1.25) * turn(-8, 0, -14)
	for index = 0, 7 do
		local at = stick * CFrame.new(0, -0.6 + index * 0.26, 0)
		kit.disc("Stick", 0.26, 0.26, at, if index % 2 == 0 then ROSE else WHITE)
	end
	kit.ball("StickEnd", 0.42, stick * CFrame.new(0, 1.42, 0), ROSE)

	-- Parts.group with its own name, because clients stir what is in it.
	local folder = Parts.group("Beads", "Folder", cup)
	local loose = Shapes.new(folder, origin)
	local beads = {}
	for index = 1, BEAD_COUNT do
		local out = math.sqrt((index - 0.5) / BEAD_COUNT)
		local angle = index * GOLDEN_ANGLE
		local radius = out * (ScoopLayout.CUP_RADIUS - 0.1)
		-- A little heap: higher in the middle, and uneven.
		local y = CUP.Y + 0.28 * (1 - out * out) + (index * 7 % 5) * 0.03 - 0.12
		local at = CFrame.new(CUP.X + math.cos(angle) * radius, y, CUP.Z + math.sin(angle) * radius)
		local bead = loose.ball("Bead", BEAD_WIDTH, at, PINK)
		bead.CastShadow = false
		table.insert(beads, bead)
	end
	return beads
end

local function buildSpoon(station: Model, origin: CFrame)
	local spoon = Parts.group("Spoon", "Model", station) :: Model
	local kit = Shapes.new(spoon, origin * ScoopLayout.SPOON)
	kit.egg("Bowl", Vector3.new(1.7, 0.5, 1.35), CFrame.new(), WHITE)
	kit.egg("Hollow", Vector3.new(1.4, 0.3, 1.08), CFrame.new(0, 0.13, 0), LILAC)
	for index = 0, 9 do
		local at = CFrame.new(0.92 + index * 0.26, 0.1 + index * 0.015, 0) * turn(0, 0, 90)
		kit.disc("Handle", 0.24, 0.28, at, if index % 2 == 0 then ROSE else WHITE)
	end
	kit.egg("HandleEnd", Vector3.new(0.6, 0.3, 0.42), CFrame.new(3.65, 0.25, 0), WHITE)
	spoon.WorldPivot = origin * ScoopLayout.SPOON
end

local function buildBoard(board: Part): { Row }
	local title = Parts.sign(board, "Bead Colors", INK)
	local gui = title.Parent :: SurfaceGui
	gui.LightInfluence = 0.3
	gui.PixelsPerStud = 100
	title.Name = "Title"
	title.Position = UDim2.fromScale(0.1, 0.04)
	title.Size = UDim2.fromScale(0.8, 0.2)
	local function line(name: string, text: string, position: UDim2, size: UDim2): TextLabel
		local label = Instance.new("TextLabel")
		label.Name = name
		label.Position = position
		label.Size = size
		label.BackgroundTransparency = 1
		label.Font = Enum.Font.GothamBold
		label.TextColor3 = INK
		label.TextScaled = true
		label.Text = text
		label.Parent = gui
		return label
	end
	local intro = UDim2.fromScale(0.1, 0.24)
	line("Intro", "Every color is one treat", intro, UDim2.fromScale(0.8, 0.08))
	local rows: { Row } = {}
	local perColumn = math.ceil(#Sweets.List / 2)
	for index, sweet in Sweets.List do
		local x = 0.04 + ((index - 1) // perColumn) * 0.48
		local y = 0.38 + ((index - 1) % perColumn) * 0.56 / perColumn
		local dot = Instance.new("Frame")
		dot.Name = "Dot"
		dot.AnchorPoint = Vector2.new(0, 0.5)
		dot.Position = UDim2.fromScale(x, y + 0.05)
		dot.Size = UDim2.fromOffset(24, 24)
		dot.BorderSizePixel = 0
		dot.Parent = gui
		local round = Instance.new("UICorner")
		round.CornerRadius = UDim.new(1, 0)
		round.Parent = dot
		local place = UDim2.new(x, 31, y, 0)
		local label = line("Treat", sweet.name, place, UDim2.new(0.46, -31, 0.1, 0))
		label.TextScaled = false
		label.TextSize = 17
		label.TextXAlignment = Enum.TextXAlignment.Left
		table.insert(rows, { sweet = sweet, dot = dot, label = label })
	end
	return rows
end

local function buildCase(kit: Shapes.Kit): { Row }
	-- The tray.
	local tray = CFrame.new(ScoopLayout.TRAY)
	kit.add("TrayFloor", Vector3.new(4.2, 0.24, 2.4), tray * CFrame.new(0, -0.12, 0), WHITE)
	for _, side in { -1, 1 } do
		local long = tray * CFrame.new(0, 0.02, side * 1.3)
		kit.add("TrayEdge", Vector3.new(4.7, 0.62, 0.26), long, WOOD)
		local short = tray * CFrame.new(side * 2.22, 0.02, 0)
		kit.add("TrayEdge", Vector3.new(0.26, 0.62, 2.6), short, WOOD)
		for _, z in { -1.3, 1.3 } do
			kit.disc("Corner", 0.42, 0.66, tray * CFrame.new(side * 2.22, 0.02, z), WOOD_DARK)
		end
		kit.ball("Hinge", 0.3, tray * CFrame.new(side * 1.4, 0.3, -1.4), GOLD)
	end
	kit.heart(0.3, tray * CFrame.new(0, 0.02, 1.45), PINK)

	-- The lid stands open behind it, leaning back.
	local lid = CFrame.new(ScoopLayout.TRAY.X, 5.25, -0.75) * turn(-7, 0, 0)
	kit.slab("Lid", Vector3.new(4.9, 3.7, 0.3), 0.25, lid, WOOD)
	kit.slab("LidEdge", Vector3.new(4.5, 3.3, 0.1), 0.2, lid * CFrame.new(0, 0, 0.12), WOOD_DARK)
	local board = kit.add("Board", Vector3.new(4.2, 3, 0.1), lid * CFrame.new(0, 0, 0.16), WHITE)
	for _, side in { -1, 1 } do
		local post = lid * CFrame.new(side * 2.5, 0.35, 0)
		kit.disc("Post", 0.24, 4.4, post, WOOD_DARK)
		kit.ball("PostEnd", 0.42, post * CFrame.new(0, 2.3, 0), WHITE)
	end
	-- A striped awning on top.
	local stripes = 9
	local width = 5.4 / stripes
	for index = 1, stripes do
		local color = if index % 2 == 1 then ROSE else WHITE
		local x = (index - (stripes + 1) / 2) * width
		local cloth = lid * CFrame.new(x, 2.25, 0.45) * turn(28, 0, 0)
		kit.add("Awning", Vector3.new(width, 0.12, 1.3), cloth, color)
		local edge = lid * CFrame.new(x, 1.88, 1.02)
		kit.add("Awning", Vector3.new(width, 0.3, 0.12), edge, color)
		kit.face("Awning", width, 0.12, edge * CFrame.new(0, -0.15, 0), color)
	end
	return buildBoard(board)
end

-- Jars of beads on a shelf high up.
local function buildJarShelf(kit: Shapes.Kit)
	local shelf = CFrame.new(0, 10.6, -1.7)
	kit.add("JarShelf", Vector3.new(9, 0.3, 1.5), shelf, WHITE)
	kit.add("JarShelfEdge", Vector3.new(9.1, 0.14, 0.1), shelf * CFrame.new(0, 0, 0.78), PINK)
	local strip = kit.add(
		"JarShelfLight",
		Vector3.new(8.4, 0.1, 0.14),
		shelf * CFrame.new(0, -0.2, 0.5),
		GLOW
	)
	strip.Material = Enum.Material.Neon
	for _, x in { -3.6, 3.6 } do
		local bracket = shelf * CFrame.new(x, -0.55, -0.2)
		kit.add("Bracket", Vector3.new(0.2, 0.9, 1), bracket, GOLD)
	end
	for index = 1, 5 do
		local sweet = Sweets.List[(index - 1) % #Sweets.List + 1]
		local jar = shelf * CFrame.new((index - 3) * 1.7, 0.85, 0)
		kit.disc(
			"JarBeads",
			1,
			0.95,
			jar * CFrame.new(0, -0.2, 0),
			ItemModels.candyColor(sweet.key)
		)
		kit.disc("JarGlass", 1.15, 1.4, jar, Color3.fromRGB(235, 245, 255)).Transparency = 0.6
		kit.disc("JarLid", 0.95, 0.26, jar * CFrame.new(0, 0.8, 0), PINK)
		kit.ball("JarKnob", 0.3, jar * CFrame.new(0, 1, 0), WHITE)
	end
end

-- origin is on the floor in the middle of the station; its back stands against a wall.
function ScoopBuilder.build(model: Model, origin: CFrame): Station
	local station = Parts.group("ScoopStation", "Model", model) :: Model
	local kit = Shapes.new(station, origin)
	buildCounter(kit, station, origin)
	local rows = buildCase(kit)
	buildSpoon(station, origin)
	-- The corner is far from the lamps on the beams.
	local lamp = kit.add("Lamp", Vector3.one, CFrame.new(-1, 9.6, 3), WHITE)
	lamp.Transparency = 1
	local light = Instance.new("PointLight")
	light.Color = LAMP
	light.Brightness = 0.7
	light.Range = 13
	light.Parent = lamp
	station.WorldPivot = origin

	local cup = Parts.group("Cup", "Model", model) :: Model
	local beads = buildCup(cup, origin)
	local around = origin * CFrame.new(CUP.X, TOP + 1.5, CUP.Z)
	local target = Parts.block(cup, "ClickTarget", Vector3.new(4.6, 3.2, 4.4), around, PINK)
	target.Transparency = 1
	target.CanCollide = false
	local click = Instance.new("ClickDetector")
	click.MaxActivationDistance = 40
	click.Parent = target
	-- The E button floats in front of the counter, so it does not cover the cup.
	local spot = Instance.new("Attachment")
	spot.Name = "ButtonSpot"
	spot.CFrame = CFrame.new(1.5, -2.4, 2.8)
	spot.Parent = target
	local prompt = Instance.new("ProximityPrompt")
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt.ActionText = "Scoop the beads"
	prompt.MaxActivationDistance = 11
	prompt.RequiresLineOfSight = false
	prompt.Parent = spot

	return { click = click, prompt = prompt, origin = origin, beads = beads, rows = rows }
end

-- The shelf of jars, on any wall. at is on the floor, 3 studs in front of it.
function ScoopBuilder.buildJars(model: Model, at: CFrame)
	buildJarShelf(Shapes.new(Parts.group("Jars", "Folder", model), at))
end

-- Fills the cup with the colours this player can scoop, and names them on the board.
function ScoopBuilder.showColors(station: Station, owned: { [string]: boolean })
	local colors = {}
	for _, row in station.rows do
		local color = ItemModels.candyColor(row.sweet.key)
		local isUnlocked = Sweets.isUnlocked(row.sweet, owned)
		if isUnlocked then
			table.insert(colors, color)
		end
		row.dot.BackgroundColor3 = if isUnlocked then color else LOCKED
		row.label.TextColor3 = if isUnlocked then INK else LOCKED
	end
	for index, bead in station.beads do
		-- Neighbours in the sunflower are 8 and 13 apart, so this mixes them well.
		bead.Color = colors[(index + index // 5) % #colors + 1]
	end
end

return ScoopBuilder
