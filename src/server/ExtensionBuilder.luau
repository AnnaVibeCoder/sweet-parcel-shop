--!strict
-- The room behind the shelves, which gets deeper with every level of the Studio. The shelves stay
-- where they are, as a wall in the middle; people walk past them on both sides. Everything here is
-- measured from the middle of the shop's floor, and goes back towards -Z. What stands in it keeps
-- its place when the room grows; only the back wall moves.

local HouseBuilder = require(script.Parent.HouseBuilder)
local InteriorBuilder = require(script.Parent.InteriorBuilder)
local ItemModels = require(script.Parent.ItemModels)
local Parts = require(script.Parent.Parts)

type Kit = InteriorBuilder.Kit

local ROOM = HouseBuilder.Room
local WALL_X = ROOM.halfWidth
local THICK = HouseBuilder.WALL -- of every wall
local FROM = -(ROOM.halfDepth + THICK) -- the back of the shop
local HEIGHT = 14 -- lower than the shop, so the roof fits under the big one
local MIDDLE = InteriorBuilder.MIDDLE_WALL -- width of the wall behind the shelves
local EAVE_X, EAVE, RIDGE = WALL_X + 3.6, HEIGHT + 0.3, 21.4
local ROWS = 7 -- of tiles on each side of the roof
local WINDOWS = HouseBuilder.SideWindows

local WHITE = Color3.fromRGB(255, 252, 250)
local CREAM = Color3.fromRGB(255, 246, 232)
local WOOD = Color3.fromRGB(226, 184, 140)
local SEAM = Color3.fromRGB(208, 164, 122)
local PINK = Color3.fromRGB(255, 205, 220)
local ROSE = Color3.fromRGB(245, 150, 185)
local MINT = Color3.fromRGB(190, 232, 214)
local LILAC = Color3.fromRGB(222, 206, 246)
local BUTTER = Color3.fromRGB(255, 236, 185)
local STRIPE = Color3.fromRGB(255, 226, 232)
local GOLD = Color3.fromRGB(235, 190, 110)
local GLOW = Color3.fromRGB(235, 200, 145)
local WARM = Color3.fromRGB(255, 214, 165)

local ExtensionBuilder = {}

local function turn(x: number, y: number, z: number): CFrame
	return CFrame.Angles(math.rad(x), math.rad(y), math.rad(z))
end

-- A spot this far behind the shop.
local function spot(x: number, behind: number): CFrame
	return CFrame.new(x, 0, FROM - behind)
end

-- A wall with windows. middle is on the floor at its inner face, with +Z into the room; windows
-- are measured from there along X.
local function buildWall(kit: Kit, middle: CFrame, width: number, windows: { number })
	local low, high = WINDOWS.low, WINDOWS.high
	local function piece(left: number, right: number, bottom: number, top: number)
		if right - left < 0.01 then
			return
		end
		local size = Vector3.new(right - left, top - bottom, THICK)
		local at = middle * CFrame.new((left + right) / 2, (bottom + top) / 2, 0)
		kit.solid("ExtensionWall", size, at * CFrame.new(0, 0, -THICK / 2), CREAM)
		local outside = at * CFrame.new(0, 0, -THICK - 0.08)
		kit.wall(
			kit.add("Cladding", size * Vector3.new(1, 1, 0) + Vector3.zAxis * 0.17, outside, WHITE)
		)
	end
	piece(-width / 2, width / 2, 0, low)
	piece(-width / 2, width / 2, high, HEIGHT)
	local from = -width / 2
	for _, x in windows do
		piece(from, x - WINDOWS.width / 2, low, high)
		from = x + WINDOWS.width / 2
		local pane = middle * CFrame.new(x, (low + high) / 2, 0)
		local size = Vector3.new(WINDOWS.width, high - low, 0.2)
		local glass = kit.solid("Glass", size, pane * CFrame.new(0, 0, -THICK / 2), CREAM)
		glass.Transparency = 0.85
		InteriorBuilder.buildWindow(kit, pane)
	end
	piece(from, width / 2, low, high)

	-- White panels below and striped paper above, like in the shop.
	kit.add("Panel", Vector3.new(width, 3.8, 0.2), middle * CFrame.new(0, 1.9, 0), WHITE)
	kit.add("PanelRail", Vector3.new(width, 0.35, 0.6), middle * CFrame.new(0, 3.8, 0), WHITE)
	kit.add("Skirting", Vector3.new(width, 0.8, 0.4), middle * CFrame.new(0, 0.4, 0), WHITE)
	kit.add(
		"Molding",
		Vector3.new(width, 0.5, 0.6),
		middle * CFrame.new(0, HEIGHT - 0.25, 0),
		WHITE
	)
	local stripes = math.max(1, math.round(width / 3.2))
	for index = 1, stripes do
		local x = (index - 0.5) * width / stripes - width / 2
		local isAtWindow = false
		for _, window in windows do
			isAtWindow = isAtWindow or math.abs(window - x) < WINDOWS.width / 2 + 0.8
		end
		local bottom = if isAtWindow then high else 3.8
		local strip = Vector3.new(1.6, HEIGHT - bottom, 0.06)
		kit.add("Wallpaper", strip, middle * CFrame.new(x, (bottom + HEIGHT) / 2, 0), STRIPE)
	end
end

-- Rows of boards that lie a bit over each other, on both sides of a low ridge.
local function buildRoof(kit: Kit, depth: number)
	local long = depth + 2.2
	local middle = FROM - long / 2
	local rise = RIDGE - EAVE
	local slope = math.atan2(rise, EAVE_X)
	local wide = math.sqrt(rise * rise + EAVE_X * EAVE_X) / ROWS
	for _, side in { -1, 1 } do
		local ridge = CFrame.new(0, RIDGE, middle) * CFrame.Angles(0, 0, -side * slope)
		for row = 1, ROWS do
			local at = ridge * CFrame.new(side * (row - 0.5) * wide, 0.1, 0)
			local tilt = CFrame.Angles(0, 0, side * math.rad(3))
			local size = Vector3.new(wide + 0.5, 0.5, long)
			kit.roof(
				kit.add("ExtensionRoof", size, at * tilt, WHITE),
				if row % 2 == 0 then 1.03 else 0.96
			)
		end
		-- The end of the roof: a wall up to it, and a white board along its edge.
		local half = Vector3.new(0.8, rise - 0.3, WALL_X + THICK)
		local gable = CFrame.new(side * half.Z / 2, HEIGHT + half.Y / 2, FROM - depth - THICK + 0.4)
		local wedge =
			kit.wall(kit.add("ExtensionGable", half, gable * turn(0, side * -90, 0), WHITE))
		wedge.Shape = Enum.PartType.Wedge
		local edge = ridge * CFrame.new(side * wide * ROWS / 2, -0.2, -long / 2)
		kit.add("ExtensionTrim", Vector3.new(wide * ROWS + 0.4, 0.9, 0.4), edge, WHITE)
	end
	kit.roof(
		kit.add(
			"ExtensionRidge",
			Vector3.new(1.6, 0.6, long),
			CFrame.new(0, RIDGE + 0.45, middle),
			WHITE
		),
		0.93
	)
end

local function buildLamp(kit: Kit, x: number, behind: number)
	local lamp = spot(x, behind) * CFrame.new(0, HEIGHT - 3.6, 0)
	kit.disc("Cord", 0.12, 3.4, lamp * CFrame.new(0, 1.8, 0), WHITE)
	kit.model("Lamp", lamp * CFrame.new(0, 0.3, 0))
	local bulb = kit.glow(kit.ball("LampBulb", 1, lamp * CFrame.new(0, -0.6, 0), GLOW))
	local light = Instance.new("PointLight")
	light.Color = WARM
	light.Brightness = 0.4
	light.Range = 15
	light.Parent = bulb
end

-- A small café behind the shelves.
local function buildCafe(kit: Kit)
	for _, x in { -9.5, 9.5 } do
		InteriorBuilder.buildTable(kit, spot(x, 6.6) * turn(0, 180, 0))
	end
	-- On the back of the wall in the middle, so it faces the new room.
	local board = kit.add(
		"CafeSign",
		Vector3.new(16, 3, 0.2),
		CFrame.new(0, 10.4, FROM - 0.12) * turn(0, 180, 0),
		WHITE
	)
	Parts.sign(board, "♥ Cozy Café ♥", ROSE)
	kit.add("SignFrame", Vector3.new(16.6, 3.6, 0.1), CFrame.new(0, 10.4, FROM - 0.03), GOLD)
end

-- Shelves full of presents on both side walls. Flat, because the camera comes this near a wall.
local function buildPresents(kit: Kit)
	local colors = { PINK, MINT, BUTTER, LILAC }
	for _, side in { -1, 1 } do
		local rack = CFrame.new(side * WALL_X, 0, FROM - 14.4) * turn(0, side * -90, 0)
		kit.solid("RackBack", Vector3.new(5.4, 9, 0.3), rack * CFrame.new(0, 4.5, 0.2), WHITE)
		for _, x in { -2.7, 2.7 } do
			kit.solid("RackSide", Vector3.new(0.3, 9, 1.1), rack * CFrame.new(x, 4.5, 0.6), WHITE)
		end
		for level = 0, 3 do
			local board = rack * CFrame.new(0, 0.3 + level * 2.85, 0.6)
			kit.add("RackBoard", Vector3.new(5.4, 0.3, 1.1), board, WOOD)
			for index = -1, 1 do
				if level < 3 then
					local wrap = colors[(index + level * 2 + side + 4) % #colors + 1]
					local size = Vector3.new(0.68, if index == 0 then 1.05 else 0.8, 0.48)
					local at = board * CFrame.new(index * 1.65, 0.15, 0)
					kit.model("Gift", at, size, { wrap = wrap, lid = wrap:Lerp(WHITE, 0.35) })
				end
			end
		end
	end
end

-- A cupcake as big as a player, on a round stand.
local function buildCupcake(kit: Kit)
	local at = spot(0, 24)
	kit.disc("StandRug", 12, 0.1, at * CFrame.new(0, 0.05, 0), WHITE)
	kit.roof(kit.disc("StandRug", 11, 0.1, at * CFrame.new(0, 0.08, 0), WHITE), 1.15)
	kit.disc("Stand", 7, 0.9, at * CFrame.new(0, 0.45, 0), WHITE)
	kit.disc("Stand", 6, 0.6, at * CFrame.new(0, 1.2, 0), PINK)
	kit.glow(kit.disc("StandLight", 7.1, 0.16, at * CFrame.new(0, 0.86, 0), GLOW))
	kit.blocker(7, 7, at)
	ItemModels.build("Cupcake", kit.origin * at * CFrame.new(0, 1.5, 0), 4, kit.folder)
end

local function buildSofa(kit: Kit, at: CFrame)
	kit.solid("SofaSeat", Vector3.new(8, 1.5, 3.2), at * CFrame.new(0, 0.95, 0), ROSE)
	kit.solid("SofaBack", Vector3.new(8, 3.6, 1), at * CFrame.new(0, 1.9, -1.6), ROSE)
	for _, side in { -1, 1 } do
		kit.solid(
			"SofaArm",
			Vector3.new(1.1, 2.4, 3.6),
			at * CFrame.new(side * 4.1, 1.3, -0.1),
			ROSE
		)
		local cushion = at * CFrame.new(side * 1.85, 1.95, 0.15)
		kit.egg("Cushion", Vector3.new(3.6, 0.9, 2.9), cushion, PINK)
		local pillow = at * CFrame.new(side * 2.6, 2.9, -0.75) * turn(-15, side * -12, side * 8)
		kit.egg("Pillow", Vector3.new(1.9, 1.7, 0.7), pillow, if side == 1 then MINT else BUTTER)
	end
end

-- Two sofas at a low table, to rest from all the packing.
local function buildLounge(kit: Kit)
	local middle = spot(0, 32)
	kit.disc("LoungeRug", 7, 0.1, middle * CFrame.new(0, 0.05, 0), WHITE)
	kit.disc("LoungeRug", 6.4, 0.1, middle * CFrame.new(0, 0.08, 0), LILAC)
	for _, side in { -1, 1 } do
		buildSofa(kit, middle * CFrame.new(side * 7, 0, 0) * turn(0, side * -90, 0))
	end
	kit.disc("LowTable", 3.6, 0.3, middle * CFrame.new(0, 1.5, 0), WHITE)
	kit.disc("LowTableFoot", 1, 1.4, middle * CFrame.new(0, 0.7, 0), WOOD)
	kit.blocker(3.6, 1.6, middle)
	kit.model("Bouquet", middle * CFrame.new(0, 1.65, 0))
end

-- What comes with each step of the room: how deep it must be, and what is built then.
local THINGS: { { depth: number, build: (Kit) -> () } } = {
	{ depth = 12, build = buildCafe },
	{ depth = 20, build = buildPresents },
	{ depth = 28, build = buildCupcake },
	{ depth = 36, build = buildLounge },
}
-- Windows in the side walls, and lamps: how far behind the shop.
local SIDE_WINDOWS = { 6, 24, 32.5 }
local LAMPS = { 6, 16, 24, 32 }

-- depth is how many studs the room is deeper than the shop alone; more than 0.
function ExtensionBuilder.build(kit: Kit, depth: number)
	local full = (WALL_X + THICK) * 2
	local floorAt = CFrame.new(0, -0.42, FROM - (depth + THICK) / 2)
	local floor = Vector3.new(full, 0.85, depth + THICK)
	kit.solid("ExtensionFloor", floor, floorAt, WOOD)
	for index = 1, depth // 2.8 do
		local seam = Vector3.new(WALL_X * 2, 0.04, 0.09)
		kit.add("FloorSeam", seam, spot(0, index * 2.8) * CFrame.new(0, 0.01, 0), SEAM)
	end
	kit.add(
		"ExtensionCeiling",
		Vector3.new(full, 0.3, depth + THICK),
		CFrame.new(0, HEIGHT + 0.15, floorAt.Z),
		CREAM
	)

	buildWall(kit, spot(0, depth), WALL_X * 2, { -18, 0, 18 })
	for _, side in { -1, 1 } do
		local windows = {}
		for _, behind in SIDE_WINDOWS do
			if behind + 3.5 < depth then
				-- Along the wall, whose +X points another way on each side.
				table.insert(windows, side * (depth / 2 - behind))
			end
		end
		table.sort(windows)
		local at = CFrame.new(side * WALL_X, 0, FROM - depth / 2) * turn(0, side * -90, 0)
		buildWall(kit, at, depth, windows)
		-- The corner between the two walls.
		local corner = CFrame.new(side * (WALL_X + THICK / 2), HEIGHT / 2, FROM - depth - THICK / 2)
		kit.wall(kit.solid("Corner", Vector3.new(THICK + 0.3, HEIGHT, THICK + 0.3), corner, WHITE))
		InteriorBuilder.buildTallPlant(kit, spot(side * (WALL_X - 2.4), depth - 2.2))
		-- A white frame around the way in.
		local inner, outer = MIDDLE / 2, WALL_X
		local lintel = Vector3.new(outer - inner, 0.8, THICK + 0.5)
		local way = CFrame.new(side * (inner + outer) / 2, HEIGHT - 0.4, FROM + THICK / 2)
		kit.add("WayFrame", lintel, way, WHITE)
		local post = CFrame.new(side * (inner + 0.2), HEIGHT / 2, FROM + THICK / 2)
		kit.add("WayFrame", Vector3.new(0.8, HEIGHT, THICK + 0.5), post, WHITE)
	end
	buildRoof(kit, depth)
	for _, behind in LAMPS do
		if behind < depth then
			buildLamp(kit, -12, behind)
			buildLamp(kit, 12, behind)
		end
	end
	for _, thing in THINGS do
		if depth >= thing.depth then
			thing.build(kit)
		end
	end
end

return ExtensionBuilder
