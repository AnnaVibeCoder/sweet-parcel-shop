--!strict
-- Everything in a shop that is only there to be pretty: the awning over the shelves, cupboards,
-- lamps, windows, plants and a little table. None of it catches clicks, and only the pieces
-- made with solid() stop people. There are two sets of tools: "room" measures from the middle
-- of the floor, "stations" from where StudioBuilder puts the shelves and counters.

local HouseBuilder = require(script.Parent.HouseBuilder)
local ItemModels = require(script.Parent.ItemModels)
local Parts = require(script.Parent.Parts)

local WALL_X = HouseBuilder.Room.halfWidth
local WALL_Z = HouseBuilder.Room.halfDepth
local HEIGHT = HouseBuilder.Room.height
local WINDOWS = HouseBuilder.SideWindows
local OUTSIDE = WALL_X - HouseBuilder.Room.outerWidth -- from the inner to the outer face of a side wall
local BACK = -14 -- the back wall, measured from the stations
local PANEL = 5 -- height of the white panels on the walls
local LAMP_BEAM = CFrame.new(0, HEIGHT - 1.6, -1) -- from the stations
local RUG_BEAM = CFrame.new(0, HEIGHT - 1.6, 9) -- from the room

local WHITE = Color3.fromRGB(255, 252, 250)
local CREAM = Color3.fromRGB(255, 243, 226)
local PINK = Color3.fromRGB(255, 205, 220)
local STRIPE = Color3.fromRGB(255, 226, 232)
local MINT = Color3.fromRGB(190, 232, 214)
local WOOD = Color3.fromRGB(226, 184, 140)
local SEAM = Color3.fromRGB(208, 164, 122)
local GOLD = Color3.fromRGB(235, 190, 110)
local GLOW = Color3.fromRGB(235, 200, 145) -- Neon looks brighter than its colour
local SKY = Color3.fromRGB(196, 228, 250)
local LEAF = Color3.fromRGB(105, 165, 105)
local LEAF_LIGHT = Color3.fromRGB(140, 195, 125)
local BLOOM = Color3.fromRGB(250, 165, 195)
local KRAFT = Color3.fromRGB(214, 176, 132)
local WARM = Color3.fromRGB(255, 214, 165) -- light from the lamps

local InteriorBuilder = {}

type Kit = {
	folder: Folder,
	origin: CFrame,
	add: (name: string, size: Vector3, at: CFrame, color: Color3) -> Part,
	solid: (name: string, size: Vector3, at: CFrame, color: Color3) -> Part,
	disc: (name: string, width: number, height: number, at: CFrame, color: Color3) -> Part,
	-- A disc whose flat side faces +Z.
	face: (name: string, width: number, depth: number, at: CFrame, color: Color3) -> Part,
	ball: (name: string, width: number, at: CFrame, color: Color3) -> Part,
	egg: (name: string, size: Vector3, at: CFrame, color: Color3) -> Part,
	glow: (part: Part) -> Part,
	roof: (part: Part, shade: number?) -> Part, -- painted in the roof colour
}

local function turn(x: number, y: number, z: number): CFrame
	return CFrame.Angles(math.rad(x), math.rad(y), math.rad(z))
end

-- A spot on a side wall, with +Z pointing into the room.
local function onWall(side: number, y: number, z: number): CFrame
	return CFrame.new(side * WALL_X, y, z) * turn(0, side * -90, 0)
end

local function buildSurfaces(kit: Kit)
	for index = 1, WALL_Z * 2 // 2.8 do
		local at = CFrame.new(0, 0.01, -WALL_Z + index * 2.8)
		kit.add("FloorSeam", Vector3.new(WALL_X * 2, 0.04, 0.09), at, SEAM)
	end
	-- White panels below and striped paper above, on the two sides and the back.
	-- windows: the middles of the openings, from the middle of the wall.
	local function dressWall(middle: CFrame, width: number, windows: { number })
		local function piece(name: string, size: Vector3, x: number, y: number, color: Color3)
			kit.add(name, size, middle * CFrame.new(x, y, 0), color)
		end
		piece("Panel", Vector3.new(width, PANEL, 0.2), 0, PANEL / 2, WHITE)
		piece("PanelRail", Vector3.new(width, 0.35, 0.6), 0, PANEL, WHITE)
		piece("Skirting", Vector3.new(width, 0.8, 0.4), 0, 0.4, WHITE)
		piece("Molding", Vector3.new(width, 0.6, 0.6), 0, HEIGHT - 0.3, WHITE)
		local paper = HEIGHT - PANEL
		local stripes = math.round(width / 3.2)
		for index = 1, stripes do
			local x = (index - 0.5) * width / stripes - width / 2
			piece("Batten", Vector3.new(0.2, PANEL, 0.35), x, PANEL / 2, CREAM)
			local function strip(from: number, to: number, low: number, high: number)
				if to - from > 0.01 then
					local size = Vector3.new(to - from, high - low, 0.06)
					piece("Wallpaper", size, (from + to) / 2, (low + high) / 2, STRIPE)
				end
			end
			-- A strip that meets a window goes on below, above and beside it.
			local left, right = x - 0.8, x + 0.8
			local window: number? = nil
			for _, at in windows do
				if math.abs(at - x) < WINDOWS.width / 2 + 0.8 then
					window = at
				end
			end
			if window then
				strip(left, right, PANEL, WINDOWS.low)
				strip(left, right, WINDOWS.high, HEIGHT)
				strip(left, math.min(right, window - WINDOWS.width / 2), WINDOWS.low, WINDOWS.high)
				strip(math.max(left, window + WINDOWS.width / 2), right, WINDOWS.low, WINDOWS.high)
			else
				strip(left, right, PANEL, PANEL + paper)
			end
		end
	end
	for _, side in { -1, 1 } do
		local windows = {}
		for _, z in WINDOWS.middles do
			table.insert(windows, side * z)
		end
		dressWall(onWall(side, 0, 0), WALL_Z * 2, windows)
	end
	dressWall(CFrame.new(0, 0, -WALL_Z), WALL_X * 2, {})
	-- A round rug in front of the counters, one ring on top of the other.
	local rug = CFrame.new(0, 0, 8)
	kit.disc("Rug", 12, 0.1, rug * CFrame.new(0, 0.06, 0), WHITE)
	kit.roof(kit.disc("Rug", 11, 0.1, rug * CFrame.new(0, 0.09, 0), PINK), 1.15)
	kit.disc("Rug", 8.6, 0.1, rug * CFrame.new(0, 0.12, 0), CREAM)
	for index = 1, 16 do
		local at = rug * turn(0, index * 22.5, 0) * CFrame.new(0, 0.03, 6)
		kit.disc("RugEdge", 1.7, 0.1, at, WHITE)
	end
	-- A paw print in the middle.
	kit.disc("Paw", 2.6, 0.1, rug * CFrame.new(0, 0.15, 0.7), BLOOM)
	for index, x in { -1.9, -0.7, 0.7, 1.9 } do
		local z = if index == 1 or index == 4 then -0.8 else -1.6
		kit.disc("Paw", 1.1, 0.1, rug * CFrame.new(x, 0.15, z), BLOOM)
	end
end

-- The frame, lights, cupboards and awning around the shelves of treats.
local function buildShelfWall(kit: Kit)
	kit.add("ShelfBack", Vector3.new(33.6, 10.2, 0.2), CFrame.new(0, 7.4, BACK + 0.1), CREAM)
	for index = 0, 4 do
		local x = -16.8 + index * 8.4
		kit.add("Upright", Vector3.new(0.5, 12.4, 2.8), CFrame.new(x, 6.2, -12.6), WHITE)
		kit.ball("Knob", 0.75, CFrame.new(x, 11.2, -11.1), GOLD)
	end
	for column = 0, 3 do
		local x = -12.6 + column * 8.4
		local cupboard = CFrame.new(x, 1.15, -12.6)
		kit.solid("Cupboard", Vector3.new(7.9, 2.3, 2.6), cupboard, MINT)
		for _, side in { -1, 1 } do
			local door = cupboard * CFrame.new(side * 1.95, 0, 1.35)
			kit.add("CupboardDoor", Vector3.new(3.6, 1.9, 0.15), door, WHITE)
			kit.add("CupboardDoor", Vector3.new(3, 1.3, 0.1), door * CFrame.new(0, 0, 0.07), MINT)
			kit.ball("Handle", 0.35, door * CFrame.new(side * -1.45, 0.1, 0.2), GOLD)
		end
		-- Warm strips that light the treats from behind.
		for _, y in { 7.2, 11.3 } do
			local strip = CFrame.new(x, y, BACK + 0.35)
			kit.glow(kit.add("ShelfLight", Vector3.new(7.4, 0.16, 0.16), strip, GLOW))
		end
	end

	-- The striped awning, in the colour of the roof.
	local stripes = 16
	local width = 34 / stripes
	for index = 1, stripes do
		local top = CFrame.new(-17 + (index - 0.5) * width, 13.4, BACK) * turn(22, 0, 0)
		local isColored = index % 2 == 1
		local cloth =
			kit.add("Awning", Vector3.new(width, 0.2, 4), top * CFrame.new(0, 0, 2), WHITE)
		local edge = top * CFrame.new(0, 0, 4) * turn(-22, 0, 0)
		local pieces = {
			cloth,
			kit.add(
				"AwningEdge",
				Vector3.new(width, 0.5, 0.2),
				edge * CFrame.new(0, -0.2, 0),
				WHITE
			),
		}
		for _, side in { -1, 1 } do
			local scallop = edge * CFrame.new(side * width / 4, -0.45, 0)
			table.insert(pieces, kit.face("AwningEdge", width / 2, 0.2, scallop, WHITE))
		end
		if isColored then
			for _, piece in pieces do
				kit.roof(piece, 1.1)
			end
		end
	end
end

-- Icing that drips over the front of a counter 3 studs high. front is where its front is.
local function dressCounter(kit: Kit, x: number, width: number, back: number, front: number)
	local depth = front - back
	local top = CFrame.new(x, 2.87, (front + back) / 2)
	kit.add("Worktop", Vector3.new(width + 0.4, 0.3, depth + 0.4), top, WHITE)
	kit.add("Plinth", Vector3.new(width + 0.1, 0.4, 0.2), CFrame.new(x, 0.2, front), WHITE)
	local drips = math.floor(width / 0.9)
	local step = width / drips
	for index = 1, drips do
		local length = if index % 3 == 0 then 0.9 elseif index % 3 == 1 then 0.35 else 0.6
		local at = CFrame.new(x - width / 2 + (index - 0.5) * step, 2.75, front + 0.05)
		local drip = Vector3.new(step, length, 0.2)
		kit.add("Icing", drip, at * CFrame.new(0, -length / 2, 0), WHITE)
		kit.face("Icing", step, 0.2, at * CFrame.new(0, -length, 0), WHITE)
	end
end

-- A string of little lights that hangs down a bit between two points.
local function buildFairyLights(kit: Kit, from: Vector3, to: Vector3, sag: number, bulbs: number)
	local function point(index: number): Vector3
		local along = index / bulbs
		return from:Lerp(to, along) - Vector3.new(0, 4 * sag * along * (1 - along), 0)
	end
	for index = 1, bulbs do
		local a, b = point(index - 1), point(index)
		local wire = CFrame.lookAt((a + b) / 2, b)
		kit.add("Wire", Vector3.new(0.07, 0.07, (b - a).Magnitude), wire, WHITE)
		if index < bulbs then
			local color = if index % 2 == 0 then GLOW else BLOOM
			kit.glow(kit.ball("Bulb", 0.38, CFrame.new(b - Vector3.new(0, 0.2, 0)), color))
		end
	end
end

-- A wooden beam from wall to wall, with lamps and strings of little lights.
local function buildBeam(kit: Kit, beam: CFrame, lamps: { number }, drop: number)
	kit.add("Beam", Vector3.new(WALL_X * 2, 0.8, 0.8), beam, WOOD)
	for _, x in lamps do
		local lamp = beam * CFrame.new(x, -drop, 0)
		kit.disc("Cord", 0.12, drop, lamp * CFrame.new(0, drop / 2, 0), WHITE)
		kit.roof(kit.disc("Shade", 0.9, 0.4, lamp * CFrame.new(0, 0.3, 0), PINK))
		kit.roof(kit.disc("Shade", 1.7, 0.35, lamp, PINK))
		kit.roof(kit.disc("Shade", 2.4, 0.3, lamp * CFrame.new(0, -0.3, 0), PINK))
		local bulb = kit.glow(kit.ball("LampBulb", 1, lamp * CFrame.new(0, -0.5, 0), GLOW))
		local light = Instance.new("PointLight")
		light.Color = WARM
		light.Brightness = 0.15
		light.Range = 26
		light.Parent = bulb
	end
	local span = WALL_X / 2
	for index = 0, 3 do
		local from = (beam * CFrame.new((index - 2) * span, -0.3, 0.5)).Position
		buildFairyLights(kit, from, from + Vector3.new(span, 0, 0), 1.4, 9)
	end
end

-- The frame, curtains and sill around an opening in a side wall.
local function buildWindow(kit: Kit, side: number, z: number)
	local middle = onWall(side, (WINDOWS.low + WINDOWS.high) / 2, z)
	local width, height = WINDOWS.width, WINDOWS.high - WINDOWS.low
	for _, edge in { -1, 1 } do
		local post = middle * CFrame.new(edge * width / 2, 0, 0.15)
		kit.add("WindowFrame", Vector3.new(0.4, height + 0.4, 0.4), post, WHITE)
		local rail = middle * CFrame.new(0, edge * height / 2, 0.15)
		kit.add("WindowFrame", Vector3.new(width + 0.4, 0.4, 0.4), rail, WHITE)
		-- The same frame on the outside of the house.
		local outer = CFrame.new(0, 0, OUTSIDE - 0.15)
		local tall = Vector3.new(0.6, height + 0.6, 0.4)
		kit.add("WindowFrame", tall, post * outer, WHITE)
		kit.add("WindowFrame", Vector3.new(width + 0.6, 0.6, 0.4), rail * outer, WHITE)
		-- Curtains: a few soft folds, tied back with gold.
		for fold = 0, 2 do
			local at = middle * CFrame.new(edge * (width / 2 + 0.7 - fold * 0.55), 0.1, 0.4)
			local curtain = kit.disc("Curtain", 0.65, height + 1 - fold * 0.25, at, PINK)
			kit.roof(curtain, if fold == 1 then 1.18 else 1.1)
		end
		local tie = middle * CFrame.new(edge * (width / 2 + 0.15), -1, 0.4)
		kit.add("CurtainTie", Vector3.new(1.85, 0.25, 0.75), tie, GOLD)
		kit.ball("RodEnd", 0.5, middle * CFrame.new(edge * 4.4, height / 2 + 0.6, 0.4), GOLD)
	end
	kit.add("WindowBar", Vector3.new(0.18, height, 0.3), middle * CFrame.new(0, 0, 0.12), WHITE)
	kit.add("WindowBar", Vector3.new(width, 0.18, 0.3), middle * CFrame.new(0, 0, 0.12), WHITE)
	local ledge = middle * CFrame.new(0, -height / 2 - 0.4, OUTSIDE - 0.3)
	kit.add("Sill", Vector3.new(width + 1.4, 0.4, 1), ledge, WHITE)
	local rod = middle * CFrame.new(0, height / 2 + 0.6, 0.4)
	kit.add("Rod", Vector3.new(8.8, 0.18, 0.18), rod, GOLD)
	local sill = middle * CFrame.new(0, -height / 2 - 0.3, 0.6)
	kit.add("Sill", Vector3.new(width + 1.4, 0.3, 1.3), sill, WHITE)
	for index, x in { -1.6, 0, 1.6 } do
		local pot = sill * CFrame.new(x, 0.45, 0.1)
		kit.disc("SmallPot", 0.8, 0.6, pot, if index == 2 then MINT else PINK)
		kit.ball("SmallPlant", 0.9, pot * CFrame.new(0, 0.55, 0), LEAF)
		kit.ball("Bloom", 0.4, pot * CFrame.new(0.2, 0.95, 0.2), BLOOM)
		kit.ball("Bloom", 0.35, pot * CFrame.new(-0.25, 0.8, 0.3), WHITE)
	end
end

-- Leaves that spread out from one point.
local function buildLeaves(kit: Kit, at: CFrame, count: number, length: number, lift: number)
	for index = 1, count do
		local isLow = index % 2 == 0
		local leaf = at
			* turn(0, index * 360 / count, 0)
			* turn(if isLow then lift * 0.4 else lift, 0, 0)
			* CFrame.new(0, 0, -length * 0.5)
		local size = Vector3.new(length * 0.42, 0.14, length)
		kit.egg("Leaf", size, leaf, if isLow then LEAF else LEAF_LIGHT)
	end
end

local function buildTallPlant(kit: Kit, at: CFrame)
	local pot = kit.disc("Pot", 2, 1.6, at * CFrame.new(0, 0.8, 0), WHITE)
	pot.CanCollide = true
	kit.roof(kit.disc("PotRim", 2.3, 0.35, at * CFrame.new(0, 1.6, 0), PINK), 1.1)
	kit.disc("Stem", 0.3, 3.2, at * CFrame.new(0, 3, 0), LEAF)
	buildLeaves(kit, at * CFrame.new(0, 2.3, 0), 6, 2, 45)
	buildLeaves(kit, at * CFrame.new(0, 3.4, 0) * turn(0, 30, 0), 6, 2.1, 45)
	buildLeaves(kit, at * CFrame.new(0, 4.5, 0), 6, 1.8, 65)
end

local function buildHangingPlant(kit: Kit, x: number)
	local pot = RUG_BEAM * CFrame.new(x, -6, 0)
	kit.disc("Cord", 0.1, 6, pot * CFrame.new(0, 3, 0), WHITE)
	kit.disc("HangingPot", 1.5, 0.9, pot, WHITE)
	kit.ball("Greens", 1.6, pot * CFrame.new(0, 0.5, 0), LEAF)
	for index = 1, 6 do
		local vine = pot * turn(0, index * 60, 0) * CFrame.new(0, 0.3, 0.85)
		for leaf = 1, 2 + index % 3 do
			local at = vine * CFrame.new(0, -leaf * 0.5, 0.04 * leaf)
			local color = if leaf % 2 == 0 then LEAF_LIGHT else LEAF
			kit.egg("Leaf", Vector3.new(0.45, 0.6, 0.25), at, color)
		end
	end
end

local function buildPictures(kit: Kit)
	for index, z in { 5.6 - WALL_Z, 9.6 - WALL_Z } do
		local picture = onWall(-1, 10, z)
		kit.add("PictureFrame", Vector3.new(3, 3.4, 0.3), picture, GOLD)
		kit.add("Picture", Vector3.new(2.5, 2.9, 0.36), picture, if index == 1 then MINT else WHITE)
		if index == 1 then
			-- A cupcake.
			local cake = picture * CFrame.new(0, -0.5, 0.05)
			kit.add("Drawing", Vector3.new(1, 0.8, 0.36), cake, KRAFT)
			kit.face("Drawing", 1.3, 0.38, cake * CFrame.new(0, 0.65, 0), BLOOM)
			kit.face("Drawing", 0.9, 0.4, cake * CFrame.new(0, 1.15, 0), WHITE)
			kit.face("Drawing", 0.35, 0.44, cake * CFrame.new(0, 1.55, 0), BLOOM)
		else
			-- A heart: two circles and a square on its corner.
			local heart = picture * CFrame.new(0, -0.05, 0.05)
			local size = Vector3.new(1, 1, 0.36)
			kit.add("Drawing", size, heart * turn(0, 0, 45), BLOOM)
			for _, side in { -1, 1 } do
				kit.face("Drawing", 1, 0.36, heart * CFrame.new(side * 0.354, 0.354, 0), BLOOM)
			end
		end
	end
end

-- A shelf on the right wall with books, a jar and a trailing plant.
local function buildWallShelf(kit: Kit)
	local shelf = onWall(1, 9, 8.6 - WALL_Z) * CFrame.new(0, 0, 0.8)
	kit.add("WallShelf", Vector3.new(6.4, 0.3, 1.5), shelf, WOOD)
	for _, x in { -2.5, 2.5 } do
		kit.add("Bracket", Vector3.new(0.25, 0.9, 1), shelf * CFrame.new(x, -0.6, -0.25), GOLD)
	end
	for index, color in { BLOOM, MINT, WHITE, GOLD } do
		local height = if index % 2 == 0 then 1.6 else 1.35
		local book = shelf * CFrame.new(-2.8 + index * 0.42, 0.15 + height / 2, 0)
		kit.add("Book", Vector3.new(0.36, height, 1), book, color)
	end
	kit.disc("Jar", 1, 1.1, shelf * CFrame.new(0.4, 0.7, 0), PINK)
	kit.disc("JarLid", 1.1, 0.25, shelf * CFrame.new(0.4, 1.35, 0), GOLD)
	local pot = shelf * CFrame.new(2.2, 0.55, 0)
	kit.disc("SmallPot", 1, 0.8, pot, WHITE)
	kit.ball("Greens", 1.3, pot * CFrame.new(0, 0.7, 0), LEAF)
	for index = 1, 4 do
		local at = pot * CFrame.new(-0.6 + index * 0.3, 0.6 - index * 0.55, 0.75)
		kit.egg("Leaf", Vector3.new(0.45, 0.65, 0.3), at, LEAF_LIGHT)
	end
end

-- The words in lights above the awning.
local function buildWallSign(kit: Kit)
	local board =
		kit.add("WallSign", Vector3.new(26, 4.7, 0.2), CFrame.new(0, 17.6, BACK + 0.3), WHITE)
	board.Transparency = 1
	local label = Parts.sign(board, "Sweet Parcel", Color3.fromRGB(245, 130, 180))
	local stroke = Instance.new("UIStroke")
	stroke.Color = WHITE
	stroke.Thickness = 9
	stroke.Parent = label
end

-- A tall cabinet with jars of sweets, behind the computer.
local function buildCabinet(kit: Kit, x: number)
	local base = CFrame.new(x, 0, BACK + 1.3)
	kit.solid("Cabinet", Vector3.new(6.4, 2.8, 2.4), base * CFrame.new(0, 1.4, 0), WHITE)
	kit.add("CabinetBack", Vector3.new(6.4, 8.4, 0.3), base * CFrame.new(0, 7, -1), CREAM)
	for _, side in { -1, 1 } do
		local post = base * CFrame.new(side * 3.05, 7, 0)
		kit.add("CabinetSide", Vector3.new(0.3, 8.4, 2.2), post, WHITE)
		local door = base * CFrame.new(side * 1.5, 1.4, 1.22)
		kit.roof(kit.add("CabinetDoor", Vector3.new(2.7, 2.2, 0.1), door, PINK), 1.1)
		kit.ball("Handle", 0.35, door * CFrame.new(side * -1.05, 0, 0.12), GOLD)
	end
	kit.roof(
		kit.add("CabinetTop", Vector3.new(7, 0.5, 2.8), base * CFrame.new(0, 11.4, 0), PINK),
		1.1
	)
	local colors = { BLOOM, MINT, SKY, GLOW, PINK }
	for row = 0, 2 do
		local y = 2.9 + row * 2.8
		kit.add("CabinetShelf", Vector3.new(6, 0.2, 2.1), base * CFrame.new(0, y, 0), WHITE)
		for index = -1, 1 do
			local jar = base * CFrame.new(index * 1.9, y + 0.8, 0.2)
			local color = colors[(row * 2 + index + 1) % #colors + 1]
			kit.disc("Jar", 1.3, 1.4, jar, color)
			kit.disc("JarLabel", 1.34, 0.5, jar, WHITE)
			kit.disc("JarLid", 1.1, 0.3, jar * CFrame.new(0, 0.8, 0), GOLD)
		end
	end
end

-- Around the pet's perch: a rug, a bowl and a ball.
local function buildPetCorner(kit: Kit)
	local middle = CFrame.new(-22.2, 0, -0.4)
	kit.disc("PetRug", 9, 0.1, middle * CFrame.new(0, 0.06, 0), WHITE)
	kit.roof(kit.disc("PetRug", 8.2, 0.1, middle * CFrame.new(0, 0.09, 0), PINK), 1.15)
	local bowl = middle * CFrame.new(-1.8, 0, 2.6)
	kit.disc("Bowl", 1.5, 0.45, bowl * CFrame.new(0, 0.35, 0), MINT)
	kit.disc("Food", 1.2, 0.1, bowl * CFrame.new(0, 0.56, 0), KRAFT)
	kit.ball("ToyBall", 1, middle * CFrame.new(-3, 0.6, 0.9), BLOOM)
end

-- A round table for two, with a cupcake and flowers.
local function buildTable(kit: Kit, at: CFrame)
	kit.disc("TableFoot", 1.8, 0.25, at * CFrame.new(0, 0.13, 0), WHITE)
	kit.disc("TableLeg", 0.4, 2.4, at * CFrame.new(0, 1.3, 0), WHITE)
	kit.disc("TableTop", 3.6, 0.3, at * CFrame.new(0, 2.6, 0), WHITE).CanCollide = true
	kit.roof(kit.disc("TableCloth", 2.8, 0.06, at * CFrame.new(0, 2.77, 0), PINK), 1.15)
	for _, side in { -1, 1 } do
		local stool = at * CFrame.new(side * 2.5, 0, 0.5)
		kit.disc("StoolLeg", 0.4, 1.4, stool * CFrame.new(0, 0.7, 0), WHITE)
		kit.disc("StoolFoot", 1.3, 0.2, stool * CFrame.new(0, 0.1, 0), WHITE)
		kit.roof(kit.disc("Stool", 1.7, 0.5, stool * CFrame.new(0, 1.6, 0), PINK)).CanCollide = true
	end
	kit.disc("Plate", 1.3, 0.1, at * CFrame.new(0.7, 2.83, 0.4), WHITE)
	ItemModels.build("Cupcake", kit.origin * at * CFrame.new(0.7, 2.88, 0.4), 0.7, kit.folder)
	local vase = at * CFrame.new(-0.6, 3.2, -0.3)
	kit.disc("Vase", 0.6, 0.8, vase, MINT)
	for index, color in { BLOOM, WHITE, PINK } do
		local flower = vase * turn(0, index * 120, 0) * CFrame.new(0, 0.9, 0.3)
		kit.ball("Bloom", 0.55, flower, color)
		kit.ball("Greens", 0.45, flower * CFrame.new(0.2, -0.35, -0.1), LEAF)
	end
end

-- Parcels waiting for the post, tied with ribbon.
local function buildParcels(kit: Kit, at: CFrame)
	for _, parcel in
		{
			{
				x = -1.2,
				y = 0,
				z = 0,
				turned = 6,
				size = Vector3.new(2.8, 1.9, 2.4),
				color = KRAFT,
			},
			{
				x = 1.7,
				y = 0,
				z = 0.3,
				turned = -12,
				size = Vector3.new(2.1, 1.5, 2),
				color = MINT,
			},
			{
				x = -1.1,
				y = 1.9,
				z = 0,
				turned = -10,
				size = Vector3.new(2, 1.3, 1.8),
				color = PINK,
			},
		}
	do
		local size = parcel.size
		local middle = at
			* CFrame.new(parcel.x, parcel.y + size.Y / 2, parcel.z)
			* turn(0, parcel.turned, 0)
		kit.solid("PostParcel", size, middle, parcel.color)
		kit.add("Ribbon", Vector3.new(0.3, size.Y + 0.05, size.Z + 0.05), middle, WHITE)
		kit.add("Ribbon", Vector3.new(size.X + 0.05, size.Y + 0.05, 0.3), middle, WHITE)
		for _, side in { -1, 1 } do
			local bow = middle
				* CFrame.new(side * 0.3, size.Y / 2 + 0.15, 0)
				* turn(0, 0, side * 25)
			kit.egg("Bow", Vector3.new(0.7, 0.35, 0.45), bow, WHITE)
		end
	end
end

local function newKit(folder: Folder, origin: CFrame, house: HouseBuilder.House): Kit
	local kit = { folder = folder, origin = origin } :: any
	local function decorate(part: Part): Part
		part.CanCollide = false
		part.CanQuery = false
		part.CanTouch = false
		part.CastShadow = false
		return part
	end
	function kit.add(name: string, size: Vector3, at: CFrame, color: Color3): Part
		return decorate(Parts.block(folder, name, size, origin * at, color))
	end
	function kit.solid(name: string, size: Vector3, at: CFrame, color: Color3): Part
		local part = kit.add(name, size, at, color)
		part.CanCollide = true
		return part
	end
	function kit.disc(name: string, width: number, height: number, at: CFrame, color: Color3): Part
		return decorate(Parts.disc(folder, name, width, height, origin * at, color))
	end
	function kit.face(name: string, width: number, depth: number, at: CFrame, color: Color3): Part
		return kit.disc(name, width, depth, at * turn(90, 0, 0), color)
	end
	function kit.ball(name: string, width: number, at: CFrame, color: Color3): Part
		local part = kit.add(name, Vector3.one * width, at, color)
		part.Shape = Enum.PartType.Ball
		return part
	end
	function kit.egg(name: string, size: Vector3, at: CFrame, color: Color3): Part
		local part = kit.add(name, size, at, color)
		local mesh = Instance.new("SpecialMesh")
		mesh.MeshType = Enum.MeshType.Sphere
		mesh.Parent = part
		return part
	end
	function kit.glow(part: Part): Part
		part.Material = Enum.Material.Neon
		return part
	end
	function kit.roof(part: Part, shade: number?): Part
		table.insert(house.painted, { part = part, isRoof = true, shade = shade or 1 })
		return part
	end

	return kit
end

function InteriorBuilder.build(
	model: Model,
	origin: CFrame,
	stationsAt: CFrame,
	house: HouseBuilder.House
)
	local folder = Parts.group("Decor", "Folder", model)
	local room = newKit(folder, origin, house)
	local stations = newKit(folder, stationsAt, house)

	buildShelfWall(stations)
	buildWallSign(stations)
	dressCounter(stations, -7, 11, -3.5, 1.5)
	dressCounter(stations, 7, 9, -3.5, 1.5)
	dressCounter(stations, 16.4, 8, -3.5, 1.5)
	buildBeam(stations, LAMP_BEAM, { -12, 12 }, 8)
	for _, x in { 20.6, 27.1 } do
		buildCabinet(stations, x)
	end
	buildPetCorner(stations)

	buildSurfaces(room)
	buildBeam(room, RUG_BEAM, { -10, 10 }, 7)
	for _, side in { -1, 1 } do
		for _, z in WINDOWS.middles do
			buildWindow(room, side, z)
		end
		buildTallPlant(room, CFrame.new(side * (WALL_X - 2.2), 0, WALL_Z - 2.2))
		buildHangingPlant(room, side * 17)
	end
	buildPictures(room)
	buildWallShelf(room)
	buildTable(room, CFrame.new(7.7 - WALL_X, 0, WALL_Z - 9.1))
	buildParcels(room, CFrame.new(WALL_X - 6.7, 0, WALL_Z - 9.1))
end

return InteriorBuilder
