--!strict
-- The cottage around a shop. The front faces +Z. Every number here is multiplied by SCALE, so
-- changing that makes the whole house bigger or smaller; HouseBuilder.Room is the real size.
-- The folder Shell holds the front wall, the ceiling, the roof and everything near them. It never
-- blocks clicks or Roblox's camera; HouseCamera keeps the camera out of it, and hides the parts
-- of the roof that reach through the ceiling while the camera is in the room.
-- The roof tiles, window and door frames, leaves and flowers are meshes from assets/Cottage.rbxm
-- (made by art/blender/cottage.py) for these numbers and a SCALE of MODELLED_SCALE. They grow with
-- the house, but moving a window or the roof means making them again.

local ServerStorage = game:GetService("ServerStorage")

local Parts = require(script.Parent.Parts)

export type Colors = { roof: Color3, wall: Color3, door: Color3 }
type Painted = { part: BasePart, color: "roof" | "wall" | "door", shade: number }
export type House = { painted: { Painted } }

local SCALE = 1.7
local MODELLED_SCALE = 1.4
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
-- The arches of the door and the front windows were modelled this much higher than they are now.
local ARCH_DROP = 0.8
local WINDOW_LOW, WINDOW_HIGH = 2.8 - ARCH_DROP, 9.8 - ARCH_DROP -- the door is as high
local LOWERED = { ArchWall = true, Trim = true, DoorGlow = true } -- meshes with those arches

local WHITE = Color3.fromRGB(255, 252, 250)
local CREAM = Color3.fromRGB(255, 246, 232)
local WOOD = Color3.fromRGB(226, 184, 140)
local INK = Color3.fromRGB(110, 60, 95)
local GLOW = Color3.fromRGB(225, 185, 125) -- Neon looks brighter than its colour
local GLOW_WHITE = Color3.fromRGB(200, 185, 195)
local GLASS = Color3.fromRGB(255, 244, 225)
local PINK_GLOW = Color3.fromRGB(245, 150, 200)
local IRON = Color3.fromRGB(95, 80, 90)
local Wedge, Cylinder = Enum.PartType.Wedge, Enum.PartType.Cylinder

-- How much lighter or darker than the roof these meshes are.
local ROOF_SHADES: { [string]: number } = { TilesLight = 1.03, TilesDark = 0.97, Ridge = 0.93 }

local HouseBuilder = {}

-- The inside of the room in studs, from its middle to the walls.
HouseBuilder.Room = {
	halfWidth = HALF_WIDTH * SCALE,
	outerWidth = (HALF_WIDTH + 1.1) * SCALE, -- to the outside of the side walls
	halfDepth = HALF_DEPTH * SCALE,
	height = HEIGHT * SCALE,
}
-- From the middle to the front edge of the floor, which the garden's lawn touches.
HouseBuilder.FLOOR_FRONT = (HALF_DEPTH + 1) * SCALE
-- The openings in both side walls, in studs: their middles from back to front, and their edges.
-- InteriorBuilder puts the frames and curtains around them.
HouseBuilder.SideWindows = { middles = { -4, 5.5, 15 }, width = 6, low = 4.5, high = 11.5 }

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
	roof: <T>(part: T, shade: number?) -> T, -- marks it to be painted in the roof colour
	wall: <T>(part: T, shade: number?) -> T,
	door: <T>(part: T) -> T,
}

-- The pieces of a side wall around its windows: how long and high each is, and its middle.
local function sideWallPieces(length: number): { { size: Vector2, y: number, z: number } }
	local windows = HouseBuilder.SideWindows
	local low, high, width = windows.low / SCALE, windows.high / SCALE, windows.width / SCALE
	local pieces = {
		{ size = Vector2.new(length, low), y = low / 2, z = 0 },
		{ size = Vector2.new(length, HEIGHT - high), y = (high + HEIGHT) / 2, z = 0 },
	}
	local from = -length / 2
	local function pier(to: number)
		local size = Vector2.new(to - from, high - low)
		table.insert(pieces, { size = size, y = (low + high) / 2, z = (from + to) / 2 })
	end
	for _, middle in windows.middles do
		pier(middle / SCALE - width / 2)
		from = middle / SCALE + width / 2
	end
	pier(length / 2)
	return pieces
end

local function buildRoom(model: Instance, origin: CFrame, kit: Kit)
	local room = Parts.group("Room", "Folder", model)
	local function block(name: string, size: Vector3, at: CFrame, color: Color3): Part
		return Parts.block(room, name, size * SCALE, origin * scaled(at), color)
	end
	block("Floor", Vector3.new(WIDTH + 2, 0.5, DEPTH + 2), CFrame.new(0, -0.25, 0), WOOD)
	local backAt = CFrame.new(0, HEIGHT / 2, -FRONT)
	kit.wall(block("BackWall", Vector3.new(WIDTH + 2, HEIGHT, 1), backAt, WHITE))
	for _, side in { -1, 1 } do
		for _, piece in sideWallPieces(DEPTH) do
			local at = CFrame.new(side * (HALF_WIDTH + 0.5), piece.y, piece.z)
			block("SideWall", Vector3.new(1, piece.size.Y, piece.size.X), at, CREAM)
		end
		-- The outside of the side wall, in the wall colour.
		for _, piece in sideWallPieces(DEPTH + 2) do
			local out = CFrame.new(side * (HALF_WIDTH + 1.05), piece.y, piece.z)
			local size = Vector3.new(0.1, piece.size.Y, piece.size.X)
			kit.wall(block("Cladding", size, out, WHITE))
		end
		-- Players see through the glass, but cannot jump out.
		local windows = HouseBuilder.SideWindows
		for _, middle in windows.middles do
			local y = (windows.low + windows.high) / 2 / SCALE
			local at = CFrame.new(side * (HALF_WIDTH + 0.5), y, middle / SCALE)
			local height = (windows.high - windows.low) / SCALE
			local size = Vector3.new(0.12, height, windows.width / SCALE)
			local glass = block("Glass", size, at, GLASS)
			glass.Transparency = 0.85
			glass.CastShadow = false
		end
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

		-- An open glass door.
		local hinge = CFrame.new(side * (DOOR / 2 - 0.3), 3.8, FRONT + 0.5) * turn(0, side * 68, 0)
		local door = hinge * CFrame.new(side * -1.7, 0, 0)
		local pane = kit.add("DoorGlass", Vector3.new(2.6, 5.8, 0.12), door, GLASS)
		pane.Transparency = 0.7
		for _, x in { -1.55, 1.55 } do
			kit.door(kit.add("Door", Vector3.new(0.4, 7.2, 0.3), door * CFrame.new(x, 0, 0), WHITE))
		end
		for _, y in { -3.2, -0.6, 3.35 } do
			local size = Vector3.new(3.4, if y < -3 then 0.9 else 0.4, 0.3)
			kit.door(kit.add("Door", size, door * CFrame.new(0, y, 0), WHITE))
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
end

-- A sloped roof from the ridge down to a straight edge. The tiles on it are a mesh.
-- top is the middle of the ridge; the slope runs down towards its +Z.
local function buildSlope(kit: Kit, top: CFrame, width: number, reach: number, drop: number)
	local length = math.sqrt(reach * reach + drop * drop)
	local slope = top * CFrame.Angles(math.atan2(drop, reach), 0, 0) * CFrame.new(0, 0, length / 2)
	kit.roof(kit.add("Roof", Vector3.new(width, 0.7, length + 0.4), slope, WHITE))
end

local function buildRoof(kit: Kit)
	local ceiling = Vector3.new(WIDTH + 1, 0.3, DEPTH + 1)
	kit.add("Ceiling", ceiling, CFrame.new(0, HEIGHT + 0.15, 0), CREAM)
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
		kit.add("Logo", Vector3.new(7.6, 4.6, 0.1), CFrame.new(-2.1, 16.6, face + 0.2), WHITE)
	board.Transparency = 1
	local logo = Parts.sign(board, "Sweet\nParcel", PINK_GLOW)
	local stroke = Instance.new("UIStroke")
	stroke.Color = WHITE
	stroke.Thickness = 9 * SCALE
	stroke.Parent = logo
	buildBear(kit, CFrame.new(4, 16.6, face + 0.1), 3.6)
	buildAttic(kit, CFrame.new(0, 20.4, face), 2, false)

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
		for _, x in { DOOR / 2 + 1.4, HALF_WIDTH - 0.2 } do
			local pot = CFrame.new(side * x, 0, FRONT + 3)
			local base = kit.add(
				"Pot",
				Vector3.new(1.7, 1.7, 1.7),
				pot * CFrame.new(0, 0.85, 0) * turn(0, 0, 90),
				WHITE
			)
			base.Shape = Cylinder
		end
	end
	local mat = kit.roof(
		kit.add("Doormat", Vector3.new(6, 0.12, 2.4), CFrame.new(0, 0.1, FRONT + 2.2), WHITE),
		1.08
	)
	mat.Shape = Enum.PartType.Block
end

local function buildDetails(shell: Instance, origin: CFrame, kit: Kit)
	for _, item in ServerStorage.Cottage:GetChildren() do
		local part = item:Clone() :: MeshPart
		local growth = SCALE / MODELLED_SCALE
		part.Size *= growth
		local drop = if LOWERED[part.Name] then ARCH_DROP * SCALE else 0
		part.CFrame = origin
			* (part.CFrame + part.CFrame.Position * (growth - 1) - Vector3.new(0, drop, 0))
		part.CastShadow = false
		part.Parent = shell
		if ROOF_SHADES[part.Name] then
			kit.roof(part, ROOF_SHADES[part.Name])
		elseif part.Name == "ArchWall" then
			kit.wall(part)
		end
	end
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
	function kit.roof<T>(part: T, shade: number?): T
		table.insert(painted, { part = part :: any, color = "roof", shade = shade or 1 })
		return part
	end
	function kit.wall<T>(part: T, shade: number?): T
		table.insert(painted, { part = part :: any, color = "wall", shade = shade or 1 })
		return part
	end
	function kit.door<T>(part: T): T
		table.insert(painted, { part = part :: any, color = "door", shade = 1 })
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
		buildAttic(kit, dormer * CFrame.new(0, 1.6, 0), 2, true)
	end
	-- Where the white boards of a roof peak meet. Trim has caps too, but too low by ARCH_DROP.
	for _, cap in { Vector3.new(-15.2, 20.3, 15.5), Vector3.new(15.2, 20.3, 15.5) } do
		kit.add("GableCap", Vector3.new(0.95, 0.95, 0.45), CFrame.new(cap) * turn(0, 0, 45), WHITE)
	end
	local peak = CFrame.new(0, 24.4, 18.95) * turn(0, 0, 45)
	kit.add("GableCap", Vector3.new(1.7, 1.7, 0.45), peak, WHITE)
	buildSigns(kit, ownerSign)
	buildPlants(kit)
	buildDetails(shell, origin, kit)
	buildFence(parent, origin)

	local house: House = { painted = painted }
	HouseBuilder.paint(house, colors)
	return house
end

function HouseBuilder.paint(house: House, colors: Colors)
	for _, item in house.painted do
		local color = colors[item.color]
		local function channel(value: number): number
			return math.min(1, value * item.shade)
		end
		item.part.Color = Color3.new(channel(color.R), channel(color.G), channel(color.B))
	end
end

return HouseBuilder
