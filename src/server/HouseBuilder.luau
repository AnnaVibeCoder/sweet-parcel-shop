--!strict
-- The cottage around a shop. The front faces +Z. Every number here is multiplied by SCALE, so
-- changing that makes the whole house bigger or smaller; HouseBuilder.Room is the real size.
-- The folder Shell holds the front wall, the roof and everything near them. Clients hide it
-- while they are inside (see HouseFade), and it never blocks clicks or the camera.

local Parts = require(script.Parent.Parts)

export type Colors = { roof: Color3, wall: Color3 }
type Painted = { part: BasePart, isRoof: boolean, shade: number }
export type House = { painted: { Painted } }

local SCALE = 1.4
local WIDTH, DEPTH, HEIGHT = 36, 28, 14
local HALF_WIDTH, HALF_DEPTH = WIDTH / 2, DEPTH / 2
local FRONT = HALF_DEPTH + 0.5 -- middle of the front wall
local EAVE = 13.7 -- height of the roof's lower edge
local RIDGE = 24
local OVERHANG = 17 -- how far the roof reaches, from the middle to front and back
-- The big front gable: its foot, its peak, half its width, and how far forward it stands.
local GABLE_FOOT, GABLE_PEAK, GABLE_REACH, GABLE_FRONT = 12.7, 25, 13, 17.6
local DOOR = 10 -- width
local WINDOW_X, WINDOW_WIDTH = 11.6, 9
local WINDOW_LOW, WINDOW_HIGH = 2.8, 9.8

local WHITE = Color3.fromRGB(255, 252, 250)
local CREAM = Color3.fromRGB(255, 246, 232)
local WOOD = Color3.fromRGB(226, 184, 140)
local INK = Color3.fromRGB(110, 60, 95)
local GLOW = Color3.fromRGB(225, 185, 125) -- Neon looks brighter than its colour
local GLOW_WHITE = Color3.fromRGB(200, 185, 195)
local GLASS = Color3.fromRGB(255, 244, 225)
local PINK_GLOW = Color3.fromRGB(245, 150, 200)
local LEAF = Color3.fromRGB(105, 165, 105)
local BLOOM = Color3.fromRGB(250, 165, 195)
local IRON = Color3.fromRGB(95, 80, 90)
local Ball, Wedge, Cylinder = Enum.PartType.Ball, Enum.PartType.Wedge, Enum.PartType.Cylinder

local HouseBuilder = {}

-- The inside of the room in studs, from its middle to the walls.
HouseBuilder.Room = {
	halfWidth = HALF_WIDTH * SCALE,
	halfDepth = HALF_DEPTH * SCALE,
	height = HEIGHT * SCALE,
}

-- Moves a place away from the middle of the floor as the house grows.
local function scaled(at: CFrame): CFrame
	return at + at.Position * (SCALE - 1)
end

local function turn(x: number, y: number, z: number): CFrame
	return CFrame.Angles(math.rad(x), math.rad(y), math.rad(z))
end

type Kit = {
	-- Adds a decorative part to the shell: seen, but never touched or clicked.
	add: (name: string, size: Vector3, at: CFrame, color: Color3) -> Part,
	glow: (name: string, size: Vector3, at: CFrame, color: Color3) -> Part,
	round: (name: string, width: number, depth: number, at: CFrame, color: Color3) -> Part,
	roof: (part: Part, shade: number?) -> Part, -- marks it to be painted in the roof colour
	wall: (part: Part, shade: number?) -> Part,
}

local function buildRoom(model: Instance, origin: CFrame, kit: Kit)
	local room = Parts.group("Room", "Folder", model)
	local function block(name: string, size: Vector3, at: CFrame, color: Color3): Part
		return Parts.block(room, name, size * SCALE, origin * scaled(at), color)
	end
	block("Floor", Vector3.new(WIDTH + 2, 0.5, DEPTH + 2), CFrame.new(0, -0.25, 0), WOOD)
	local backAt = CFrame.new(0, HEIGHT / 2, -FRONT)
	kit.wall(block("BackWall", Vector3.new(WIDTH + 2, HEIGHT, 1), backAt, WHITE))
	for _, side in { -1, 1 } do
		local at = CFrame.new(side * (HALF_WIDTH + 0.5), HEIGHT / 2, 0)
		block("SideWall", Vector3.new(1, HEIGHT, DEPTH), at, CREAM)
		-- The outside of the side wall, in the wall colour.
		local out = CFrame.new(side * (HALF_WIDTH + 1.05), HEIGHT / 2, 0)
		kit.wall(block("Cladding", Vector3.new(0.1, HEIGHT, DEPTH + 2), out, WHITE))
		-- Low enough to click over from behind, high enough to keep people out.
		local width = HALF_WIDTH + 1 - DOOR / 2
		local rail = CFrame.new(side * (DOOR / 2 + width / 2), 1.3, FRONT)
		block("Rail", Vector3.new(width, 2.6, 1), rail, WHITE).Transparency = 1
	end
end

local function buildWindow(kit: Kit, x: number)
	local height = WINDOW_HIGH - WINDOW_LOW
	local middle = CFrame.new(x, (WINDOW_LOW + WINDOW_HIGH) / 2, FRONT)
	local glass = kit.add("Glass", Vector3.new(WINDOW_WIDTH, height, 0.2), middle, GLASS)
	glass.Transparency = 0.75
	for _, side in { -1, 1 } do
		local post = middle * CFrame.new(side * WINDOW_WIDTH / 2, 0, 0.35)
		kit.add("Frame", Vector3.new(0.6, height + 0.6, 0.7), post, WHITE)
		-- Corner pieces turn the square top into an arch.
		local corner = middle
			* CFrame.new(side * (WINDOW_WIDTH / 2 - 1.3), height / 2 - 0.7, 0.05)
			* turn(180, side * 90, 0)
		kit.wall(kit.add("Arch", Vector3.new(0.9, 1.4, 2.6), corner, WHITE)).Shape = Wedge
		local slope = middle
			* CFrame.new(side * (WINDOW_WIDTH / 2 - 1.3), height / 2 - 0.7, 0.4)
			* turn(0, 0, side * -28.3)
		kit.add("Frame", Vector3.new(3, 0.4, 0.6), slope, WHITE)
		kit.add(
			"Bar",
			Vector3.new(0.2, height, 0.3),
			middle * CFrame.new(side * 1.5, 0, 0.2),
			WHITE
		)
	end
	for _, y in { -height / 2, height / 2 } do
		local bar = Vector3.new(WINDOW_WIDTH + 1.2, 0.6, 0.8)
		kit.add("Frame", bar, middle * CFrame.new(0, y, 0.4), WHITE)
	end
	for _, y in { -1.1, 1.4 } do
		kit.add("Bar", Vector3.new(WINDOW_WIDTH, 0.2, 0.3), middle * CFrame.new(0, y, 0.2), WHITE)
	end
end

local function buildFront(kit: Kit)
	local function wall(left: number, right: number, low: number, high: number)
		local at = CFrame.new((left + right) / 2, (low + high) / 2, FRONT)
		kit.wall(kit.add("FrontWall", Vector3.new(right - left, high - low, 0.9), at, WHITE))
	end
	local outer = HALF_WIDTH + 1
	local near, far = WINDOW_X - WINDOW_WIDTH / 2, WINDOW_X + WINDOW_WIDTH / 2
	wall(-outer, outer, WINDOW_HIGH, HEIGHT)
	for _, side in { -1, 1 } do
		local function part(from: number, to: number, low: number, high: number)
			wall(math.min(side * from, side * to), math.max(side * from, side * to), low, high)
		end
		part(DOOR / 2, outer, 0, WINDOW_LOW)
		part(DOOR / 2, near, WINDOW_LOW, WINDOW_HIGH)
		part(far, outer, WINDOW_LOW, WINDOW_HIGH)
		buildWindow(kit, side * WINDOW_X)

		-- The doorway: a glowing edge, an arch and an open glass door.
		local edge = CFrame.new(side * (DOOR / 2 + 0.1), WINDOW_HIGH / 2 - 0.6, FRONT + 0.6)
		kit.add("DoorFrame", Vector3.new(0.9, WINDOW_HIGH - 1.2, 0.5), edge, WHITE)
		kit.glow(
			"DoorGlow",
			Vector3.new(0.25, WINDOW_HIGH - 1.4, 0.3),
			edge * CFrame.new(0, 0, 0.3),
			GLOW
		)
		local corner = CFrame.new(side * (DOOR / 2 - 1.5), WINDOW_HIGH - 0.8, FRONT + 0.05)
			* turn(180, side * 90, 0)
		kit.wall(kit.add("Arch", Vector3.new(0.9, 1.6, 3), corner, WHITE)).Shape = Wedge
		local slope = CFrame.new(side * (DOOR / 2 - 1.45), WINDOW_HIGH - 0.75, FRONT + 0.6)
			* turn(0, 0, side * -28)
		kit.add("DoorFrame", Vector3.new(3.6, 0.8, 0.5), slope, WHITE)
		kit.glow("DoorGlow", Vector3.new(3.5, 0.25, 0.3), slope * CFrame.new(0, 0, 0.3), GLOW)

		local hinge = CFrame.new(side * (DOOR / 2 - 0.3), 4.2, FRONT + 0.5) * turn(0, side * 68, 0)
		local door = hinge * CFrame.new(side * -1.7, 0, 0)
		local pane = kit.add("DoorGlass", Vector3.new(2.6, 6.6, 0.12), door, GLASS)
		pane.Transparency = 0.7
		for _, x in { -1.55, 1.55 } do
			kit.add("Door", Vector3.new(0.4, 8, 0.3), door * CFrame.new(x, 0, 0), WHITE)
		end
		for _, y in { -3.6, -0.6, 3.75 } do
			kit.add(
				"Door",
				Vector3.new(3.4, if y < -3 then 0.9 else 0.4, 0.3),
				door * CFrame.new(0, y, 0),
				WHITE
			)
		end

		for _, x in { DOOR / 2 + 1.35, outer - 0.6 } do
			local column = CFrame.new(side * x, EAVE / 2, FRONT + 0.8)
			kit.add("Column", Vector3.new(1.3, EAVE, 1.3), column, WHITE)
			kit.add(
				"Column",
				Vector3.new(1.8, 1.2, 1.8),
				column * CFrame.new(0, 0.6 - EAVE / 2, 0),
				WHITE
			)
			kit.add(
				"Column",
				Vector3.new(1.8, 0.7, 1.8),
				column * CFrame.new(0, EAVE / 2 - 0.7, 0),
				WHITE
			)
		end
		-- A lantern on the inner column.
		local lamp = CFrame.new(side * (DOOR / 2 + 1.35), 7.4, FRONT + 1.9)
		kit.glow("Lantern", Vector3.new(0.7, 1.1, 0.7), lamp, GLOW)
		kit.add("LanternCap", Vector3.new(1, 0.25, 1), lamp * CFrame.new(0, 0.65, 0), IRON)
		kit.add("LanternCap", Vector3.new(0.9, 0.2, 0.9), lamp * CFrame.new(0, -0.6, 0), IRON)
	end
	local top = CFrame.new(0, WINDOW_HIGH, FRONT + 0.6)
	kit.add("DoorFrame", Vector3.new(4.6, 0.8, 0.5), top, WHITE)
	kit.glow("DoorGlow", Vector3.new(4.5, 0.25, 0.3), top * CFrame.new(0, 0, 0.3), GLOW)
end

-- A sloped roof from the ridge down to a straight edge, with rows of tiles.
-- top is the middle of the ridge; the slope runs down towards its +Z.
local function buildSlope(kit: Kit, top: CFrame, width: number, reach: number, drop: number)
	local length = math.sqrt(reach * reach + drop * drop)
	local slope = top * CFrame.Angles(math.atan2(drop, reach), 0, 0) * CFrame.new(0, 0, length / 2)
	kit.roof(kit.add("Roof", Vector3.new(width, 0.7, length + 0.4), slope, WHITE))
	local rows = math.floor(length / 2.4)
	for row = 1, rows do
		local at = slope
			* CFrame.new(0, 0.42, -length / 2 + (row - 0.35) * length / rows)
			* turn(4, 0, 0)
		local shade = if row % 2 == 0 then 0.97 else 1.03
		local size = Vector3.new(width + 0.1, 0.3, length / rows)
		kit.roof(kit.add("Tiles", size, at, WHITE), shade)
	end
end

local function buildRoof(kit: Kit)
	local drop = RIDGE - EAVE
	for _, side in { 0, 180 } do
		buildSlope(kit, turn(0, side, 0) * CFrame.new(0, RIDGE, 0), WIDTH + 5, OVERHANG, drop)
		for _, x in { -1, 1 } do
			local at = turn(0, side + 180, 0)
				* CFrame.new(x * (HALF_WIDTH + 0.6), EAVE + drop / 2 - 0.4, -(OVERHANG - 0.4) / 2)
			kit.wall(kit.add("SideGable", Vector3.new(0.9, drop - 0.6, OVERHANG - 0.4), at, WHITE)).Shape =
				Wedge
		end
	end
	kit.roof(
		kit.add(
			"RidgeCap",
			Vector3.new(WIDTH + 5.2, 0.8, 1.2),
			CFrame.new(0, RIDGE + 0.35, 0),
			WHITE
		),
		0.9
	)
	local eave = CFrame.new(0, EAVE - 0.3, OVERHANG + 0.1)
	kit.add("Eave", Vector3.new(WIDTH + 5, 0.8, 0.5), eave, WHITE)
	kit.glow("EaveGlow", Vector3.new(WIDTH + 4.6, 0.22, 0.3), eave * CFrame.new(0, -0.5, 0), GLOW)

	local chimney = CFrame.new(13.5, RIDGE - 0.5, -4)
	kit.wall(kit.add("Chimney", Vector3.new(3.2, 8, 3.2), chimney, WHITE), 0.97)
	kit.add("ChimneyCap", Vector3.new(4, 0.8, 4), chimney * CFrame.new(0, 4.2, 0), WHITE)
end

-- A roof peak that looks out of the main roof. front is the bottom middle of its face.
local function buildGable(
	kit: Kit,
	front: CFrame,
	reach: number,
	height: number,
	depth: number,
	trim: number
)
	local length = math.sqrt(reach * reach + height * height)
	local angle = math.deg(math.atan2(height, reach))
	for _, side in { -1, 1 } do
		local face = front * CFrame.new(side * reach / 2, height / 2, -0.6) * turn(0, side * -90, 0)
		kit.wall(kit.add("Gable", Vector3.new(0.8, height, reach), face, WHITE), 1.02).Shape = Wedge
		local slope = front
			* CFrame.new(side * reach / 2, height / 2 + 0.3, 0)
			* turn(0, 0, side * -angle)
			* CFrame.new(side * 0.35, 0, 0)
		local size = Vector3.new(length + 1.4, 0.7, depth)
		kit.roof(kit.add("Roof", size, slope * CFrame.new(0, 0, 0.7 - depth / 2), WHITE))
		local rows = math.max(2, math.floor(length / 2.4))
		for row = 1, rows do
			local along = -size.X / 2 + (row - 0.5) * size.X / rows
			local at = slope
				* CFrame.new(side * along, 0.42, 0.7 - depth / 2)
				* turn(0, 0, side * -4)
			local tile = Vector3.new(size.X / rows, 0.3, depth + 0.05)
			kit.roof(kit.add("Tiles", tile, at, WHITE), if row % 2 == 0 then 0.97 else 1.03)
		end
		local board = slope * CFrame.new(0, -trim / 2 - 0.2, 0.75)
		kit.add("Trim", Vector3.new(length + 0.5, trim, 0.4), board, WHITE)
		kit.glow(
			"TrimGlow",
			Vector3.new(length - 0.9, 0.22, 0.3),
			board * CFrame.new(0, -trim / 2, 0.1),
			GLOW
		)
	end
end

-- A small lit window with a rounded top.
local function buildAttic(kit: Kit, at: CFrame, size: number, shutters: boolean)
	kit.round("AtticFrame", size + 0.7, 0.3, at * CFrame.new(0, size * 0.2, 0), WHITE)
	kit.add(
		"AtticFrame",
		Vector3.new(size + 0.7, size * 0.9, 0.3),
		at * CFrame.new(0, -size * 0.25, 0),
		WHITE
	)
	kit.round("AtticGlass", size, 0.36, at * CFrame.new(0, size * 0.2, 0), GLOW)
	kit.add(
		"AtticGlass",
		Vector3.new(size, size * 0.75, 0.36),
		at * CFrame.new(0, -size * 0.2, 0),
		GLOW
	)
	kit.add("Bar", Vector3.new(0.14, size * 1.3, 0.44), at * CFrame.new(0, size * 0.05, 0), WHITE)
	kit.add("Bar", Vector3.new(size, 0.14, 0.44), at, WHITE)
	kit.add(
		"Sill",
		Vector3.new(size + 1.2, 0.35, 0.8),
		at * CFrame.new(0, -size * 0.75, 0.2),
		WHITE
	)
	for _, side in if shutters then { -1, 1 } else {} do
		local shutter = at * CFrame.new(side * (size / 2 + 0.75), -0.05, 0.05)
		kit.roof(kit.add("Shutter", Vector3.new(0.7, size * 1.15, 0.25), shutter, WHITE), 0.95)
	end
end

-- The bear on the sign, about size studs wide.
local function buildBear(kit: Kit, at: CFrame, size: number)
	for _, layer in
		{ { grow = 0.1, z = 0, tint = GLOW_WHITE }, { grow = 0, z = 0.08, tint = PINK_GLOW } }
	do
		local function piece(x: number, y: number, width: number)
			local place = at * CFrame.new(x * size, y * size, layer.z)
			local part = kit.round("Bear", (width + layer.grow) * size, 0.2, place, layer.tint)
			if layer.tint == GLOW_WHITE then
				part.Material = Enum.Material.Neon
			end
		end
		piece(0, -0.05, 0.8)
		piece(-0.3, 0.32, 0.3)
		piece(0.3, 0.32, 0.3)
	end
	kit.round("Muzzle", size * 0.3, 0.2, at * CFrame.new(0, -0.18 * size, 0.14), WHITE)
	kit.round("Nose", size * 0.1, 0.2, at * CFrame.new(0, -0.13 * size, 0.2), INK)
	for _, side in { -1, 1 } do
		kit.round(
			"Eye",
			size * 0.09,
			0.2,
			at * CFrame.new(side * 0.17 * size, 0.02 * size, 0.14),
			WHITE
		)
	end
end

local function buildSigns(kit: Kit, ownerSign: string)
	local face = GABLE_FRONT + 0.55
	local board =
		kit.add("Logo", Vector3.new(7.6, 4.6, 0.1), CFrame.new(-2.1, 17, face + 0.2), WHITE)
	board.Transparency = 1
	local logo = Parts.sign(board, "Sweet\nParcel", PINK_GLOW)
	local stroke = Instance.new("UIStroke")
	stroke.Color = WHITE
	stroke.Thickness = 9 * SCALE
	stroke.Parent = logo
	buildBear(kit, CFrame.new(4, 17, face + 0.1), 3.6)
	buildAttic(kit, CFrame.new(0, 20.9, face), 2, false)

	local plate = CFrame.new(0, 12.9, face + 0.35)
	kit.glow("PlateGlow", Vector3.new(17.4, 2.3, 0.4), plate, GLOW_WHITE)
	local sign = kit.roof(
		kit.add("Plate", Vector3.new(17, 1.9, 0.5), plate * CFrame.new(0, 0, 0.05), WHITE),
		1.12
	)
	local owner = Parts.sign(sign, `♥ {ownerSign} ♥`, WHITE)
	local outline = Instance.new("UIStroke")
	outline.Color = INK
	outline.Thickness = 4 * SCALE
	outline.Parent = owner

	-- The little sign that hangs over the path on the left.
	local pole = CFrame.new(-HALF_WIDTH - 2.4, 11.2, FRONT + 0.6)
	kit.add("Pole", Vector3.new(3.6, 0.3, 0.3), pole, WHITE)
	kit.roof(
		kit.add("HangingSign", Vector3.new(2.8, 3.2, 0.3), pole * CFrame.new(-0.4, -2.1, 0), WHITE),
		1.05
	)
	buildBear(kit, pole * CFrame.new(-0.4, -2.1, 0.2), 2.1)
end

local function buildPlants(kit: Kit)
	for _, side in { -1, 1 } do
		local bed = CFrame.new(side * WINDOW_X, 0, FRONT + 1.9)
		kit.add("Planter", Vector3.new(9.4, 1.1, 1.8), bed * CFrame.new(0, 0.55, 0), WHITE)
		for index = 1, 8 do
			local x = (index - 4.5) * 1.15
			local bush =
				kit.add("Bush", Vector3.new(1.5, 1.5, 1.5), bed * CFrame.new(x, 1.35, 0), LEAF)
			bush.Shape = Ball
			for _, bloom in { { 0.25, 2.05, 0.35 }, { -0.35, 1.7, 0.65 } } do
				local at = bed * CFrame.new(x + bloom[1], bloom[2], bloom[3])
				kit.add("Bloom", Vector3.new(0.75, 0.75, 0.75), at, BLOOM).Shape = Ball
			end
		end
		for _, x in { DOOR / 2 + 1.4, HALF_WIDTH - 0.2 } do
			local pot = CFrame.new(side * x, 0, FRONT + 3)
			local base = kit.add(
				"Pot",
				Vector3.new(1.7, 1.7, 1.7),
				pot * CFrame.new(0, 0.85, 0) * turn(0, 0, 90),
				WHITE
			)
			base.Shape = Cylinder
			for layer, width in { 2.1, 1.65, 1.1 } do
				local tree = pot * CFrame.new(0, 1.4 + layer * 1.05, 0)
				kit.add("Topiary", Vector3.new(width, width, width), tree, LEAF).Shape = Ball
			end
		end
	end
	local mat = kit.roof(
		kit.add("Doormat", Vector3.new(6, 0.12, 2.4), CFrame.new(0, 0.1, FRONT + 2.2), WHITE),
		1.08
	)
	mat.Shape = Enum.PartType.Block
end

local function buildFence(model: Instance, origin: CFrame)
	local yard = Parts.group("Fence", "Folder", model)
	local z = FRONT + 8
	for _, side in { -1, 1 } do
		local function block(name: string, size: Vector3, x: number, y: number): Part
			local at = scaled(CFrame.new(side * x, y, z))
			return Parts.block(yard, name, size * SCALE, origin * at, WHITE)
		end
		for _, x in { 6.3, 17.7 } do
			block("Post", Vector3.new(1.5, 3, 1.5), x, 1.5)
			block("PostCap", Vector3.new(1.9, 0.3, 1.9), x, 3.1)
			local lamp = block("PostLamp", Vector3.new(0.9, 1, 0.9), x, 3.75)
			lamp.Color = GLOW
			lamp.Material = Enum.Material.Neon
			block("LampCap", Vector3.new(1.2, 0.2, 1.2), x, 4.35)
		end
		for _, y in { 0.9, 1.9 } do
			block("Bar", Vector3.new(10, 0.35, 0.3), 12, y)
		end
		for index = 1, 7 do
			block("Picket", Vector3.new(0.85, 2.4, 0.4), 6.6 + index * 1.35, 1.25)
		end
	end
end

-- origin is the middle of the floor, at floor height.
function HouseBuilder.build(
	parent: Instance,
	origin: CFrame,
	ownerSign: string,
	colors: Colors
): House
	local shell = Parts.group("Shell", "Folder", parent)
	local painted: { Painted } = {}
	local kit = {} :: any
	function kit.add(name: string, size: Vector3, at: CFrame, color: Color3): Part
		local part = Parts.block(shell, name, size * SCALE, origin * scaled(at), color)
		part.CanCollide = false
		part.CanQuery = false
		part.CanTouch = false
		part.CastShadow = false -- or the shop would be dark inside
		return part
	end
	function kit.glow(name: string, size: Vector3, at: CFrame, color: Color3): Part
		local part = kit.add(name, size, at, color)
		part.Material = Enum.Material.Neon
		return part
	end
	function kit.round(name: string, width: number, depth: number, at: CFrame, color: Color3): Part
		-- Cylinders lie along X, so this turns the flat side to the front.
		local part = kit.add(name, Vector3.new(depth, width, width), at * turn(0, 90, 0), color)
		part.Shape = Cylinder
		return part
	end
	function kit.roof(part: Part, shade: number?): Part
		table.insert(painted, { part = part, isRoof = true, shade = shade or 1 })
		return part
	end
	function kit.wall(part: Part, shade: number?): Part
		table.insert(painted, { part = part, isRoof = false, shade = shade or 1 })
		return part
	end

	buildRoom(parent, origin, kit)
	buildFront(kit)
	buildRoof(kit)
	buildGable(
		kit,
		CFrame.new(0, GABLE_FOOT, GABLE_FRONT + 0.6),
		GABLE_REACH,
		GABLE_PEAK - GABLE_FOOT,
		15,
		0.8
	)
	for _, side in { -1, 1 } do
		local dormer = CFrame.new(side * 15.2, EAVE + 1.4, FRONT + 0.2)
		local cheeks = Vector3.new(4.8, 3, 7)
		kit.wall(kit.add("Dormer", cheeks, dormer * CFrame.new(0, 1.5, -4.1), WHITE), 1.02)
		buildGable(kit, dormer * CFrame.new(0, 2.8, 0), 3.1, 2.7, 8, 0.45)
		buildAttic(kit, dormer * CFrame.new(0, 2, 0), 2, true)
	end
	buildSigns(kit, ownerSign)
	buildPlants(kit)
	buildFence(parent, origin)

	local house: House = { painted = painted }
	HouseBuilder.paint(house, colors)
	return house
end

function HouseBuilder.paint(house: House, colors: Colors)
	for _, item in house.painted do
		local color = if item.isRoof then colors.roof else colors.wall
		local function channel(value: number): number
			return math.min(1, value * item.shade)
		end
		item.part.Color = Color3.new(channel(color.R), channel(color.G), channel(color.B))
	end
end

return HouseBuilder
