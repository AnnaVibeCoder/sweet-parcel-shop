--!strict
-- Keeps the camera on the same side of the walls as the player: out of the houses while they are
-- outside, and under the ceiling while they are in one. It may look through the open door.
-- Roblox's own camera only stops at parts that players bump into, and the fronts and roofs of the
-- houses are not.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Street = require(script.Parent.Street)

type Box = { low: Vector3, high: Vector3 }

-- Measured from the middle of the floor, in the numbers of HouseBuilder before its SCALE.
-- They reach a little past the walls and the roof, so the camera never touches those.
local FLOOR_WIDTH = 38
local WALLS: Box = { low = Vector3.new(-19.6, -1, -15.5), high = Vector3.new(19.6, 14, 16.3) }
local DOORSTEP = 14.2 -- from here on the player is outside
-- Where a player counts as inside, and where the camera may be then: in front of the awning over
-- the shelves, which would fill the view.
local INSIDE: Box = { low = Vector3.new(-18.5, -1, -14.5), high = Vector3.new(18.5, 14, DOORSTEP) }
local ROOM: Box = { low = Vector3.new(-17.4, 0.3, -11), high = Vector3.new(17.4, 13.4, 13.5) }
-- The free space between the open doors, and how near a player must be to be seen through it.
local DOOR_SIDE, DOOR_TOP, DOOR_NEAR = 3.2, 7.7, 21
local DOOR_BACK, DOOR_FRONT = 14, 17.4
-- The lanterns beside the door. Players walk under this one.
local LANTERNS: Box = { low = Vector3.new(-19.6, 5, 16), high = Vector3.new(19.6, 14, 17.4) }
local ROOF: Box = { low = Vector3.new(-21, 12.4, -18.9), high = Vector3.new(21, 26, 18.9) }

-- The room behind the shelves, once the Studio has grown: Floor has its depth as Deeper, in studs.
-- It is lower than the shop. Players walk into it on both sides of the shelves, from LANE_X on.
local BEHIND, BEHIND_TOP, BEHIND_ROOF = -14, 7.1, 12.4
local LANE_X = 10.1
local WALL_SPACE = 1.6 -- from the back of the room to where the camera may be

local REFRESH_SECONDS = 0.25 -- houses are built again when somebody picks one
local GLIDE = 8 -- how fast the camera moves back out; it moves in at once
-- These parts of the Shell reach down through the ceiling, so they are hidden from inside.
local ABOVE_CEILING = { Roof = true, TilesLight = true, TilesDark = true }
local HIDE_DISTANCE = 2 -- nearer than this, the camera would see the inside of the player's head

local HouseCamera = {}

local function contains(box: Box, point: Vector3): boolean
	local low, high = box.low, box.high
	return point.X > low.X
		and point.X < high.X
		and point.Y > low.Y
		and point.Y < high.Y
		and point.Z > low.Z
		and point.Z < high.Z
end

-- How much of the way from one point to another is free, from 0 to 1.
local function freeShare(box: Box, from: Vector3, to: Vector3): number
	local enter, leave = 0, 1
	local way = to - from
	for _, axis in
		{
			{ from.X, way.X, box.low.X, box.high.X },
			{ from.Y, way.Y, box.low.Y, box.high.Y },
			{ from.Z, way.Z, box.low.Z, box.high.Z },
		}
	do
		local start, step, low, high = axis[1], axis[2], axis[3], axis[4]
		if math.abs(step) < 1e-6 then
			if start <= low or start >= high then
				return 1
			end
		else
			local a, b = (low - start) / step, (high - start) / step
			enter = math.max(enter, math.min(a, b))
			leave = math.min(leave, math.max(a, b))
		end
	end
	return if enter < leave then enter else 1
end

-- How much of the way to another point stays in a box, from 0 to 1.
local function stayShare(box: Box, from: Vector3, to: Vector3): number
	local way = to - from
	local function limit(start: number, step: number, low: number, high: number): number
		if math.abs(step) < 1e-6 then
			return 1
		end
		return ((if step > 0 then high else low) - start) / step
	end
	local x = limit(from.X, way.X, box.low.X, box.high.X)
	local y = limit(from.Y, way.Y, box.low.Y, box.high.Y)
	local z = limit(from.Z, way.Z, box.low.Z, box.high.Z)
	return math.clamp(math.min(x, y, z), 0, 1)
end

local function deeper(floor: BasePart): number
	local studs = floor:GetAttribute("Deeper")
	return if type(studs) == "number" then studs / (floor.Size.X / FLOOR_WIDTH) else 0
end

-- The places inside a grown shop where the camera may be: the room behind, and the two ways into
-- it, which are open all the way to the front wall.
local function boxesBehind(depth: number): { Box }
	local back = BEHIND - 1 - depth + WALL_SPACE
	local side = ROOM.high.X
	return {
		{ low = Vector3.new(-side, 0.3, back), high = Vector3.new(side, BEHIND_TOP, BEHIND - 1.4) },
		{
			low = Vector3.new(-side, 0.3, back),
			high = Vector3.new(-LANE_X, BEHIND_TOP, ROOM.high.Z),
		},
		{ low = Vector3.new(LANE_X, 0.3, back), high = Vector3.new(side, BEHIND_TOP, ROOM.high.Z) },
	}
end

local function isInside(point: Vector3, depth: number): boolean
	if contains(INSIDE, point) then
		return true
	end
	local low = Vector3.new(INSIDE.low.X, INSIDE.low.Y, BEHIND - 1 - depth)
	local high = Vector3.new(INSIDE.high.X, BEHIND_TOP + 0.5, BEHIND)
	return depth > 0 and contains({ low = low, high = high }, point)
end

local function goesThroughDoor(from: Vector3, to: Vector3): boolean
	local way = to - from
	if math.abs(way.Z) < 1e-6 then
		return false
	end
	for _, z in { DOOR_BACK, DOOR_FRONT } do
		local point = from + way * math.clamp((z - from.Z) / way.Z, 0, 1)
		if math.abs(point.X) > DOOR_SIDE or point.Y > DOOR_TOP then
			return false
		end
	end
	return true
end

-- How much of the way from the player to the camera is free of these houses, from 0 to 1.
function HouseCamera.freeShare(floors: { BasePart }, from: Vector3, to: Vector3): number
	local share = 1
	for _, floor in floors do
		local scale = floor.Size.X / FLOOR_WIDTH
		local start = floor.CFrame:PointToObjectSpace(from) / scale
		local finish = floor.CFrame:PointToObjectSpace(to) / scale
		local isAtWall = contains(WALLS, start)
		local depth = deeper(floor)
		if isInside(start, depth) then
			if finish.Z > ROOM.high.Z and goesThroughDoor(start, finish) then
				share = math.min(share, freeShare(ROOF, start, finish))
			else
				local isInShop = contains(INSIDE, start)
				local free = if isInShop then stayShare(ROOM, start, finish) else 0
				for _, box in if depth > 0 then boxesBehind(depth) else {} do
					if contains(box, start) then
						free = math.max(free, stayShare(box, start, finish))
					end
				end
				share = math.min(share, free)
			end
		elseif
			start.Z > DOORSTEP
			and start.Z < DOOR_NEAR
			and finish.Z < DOOR_FRONT
			and goesThroughDoor(start, finish)
		then
			share = math.min(share, stayShare(ROOM, start, finish), freeShare(ROOF, start, finish))
		elseif not isAtWall or start.Z > DOORSTEP then
			local walls = WALLS
			if isAtWall then -- so close that the player is in the box: the wall starts behind them
				local high = Vector3.new(WALLS.high.X, WALLS.high.Y, start.Z - 0.01)
				walls = { low = WALLS.low, high = high }
			end
			local solid = { walls, LANTERNS, ROOF }
			if depth > 0 then
				local low = Vector3.new(-21, -1, BEHIND - 3 - depth)
				table.insert(solid, { low = low, high = Vector3.new(21, BEHIND_ROOF, WALLS.low.Z) })
			end
			for _, box in solid do
				share = math.min(share, freeShare(box, start, finish))
			end
		end
	end
	return share
end

local function findFloors(): { BasePart }
	local floors: { BasePart } = {}
	for _, house in Street.houses() do
		local room = house:FindFirstChild("Room")
		local floor = room and room:FindFirstChild("Floor")
		if floor and floor:IsA("BasePart") then
			table.insert(floors, floor)
		end
	end
	return floors
end

-- The floor of the room this point is in.
function HouseCamera.roomAt(floors: { BasePart }, point: Vector3): BasePart?
	for _, floor in floors do
		local scale = floor.Size.X / FLOOR_WIDTH
		if isInside(floor.CFrame:PointToObjectSpace(point) / scale, deeper(floor)) then
			return floor
		end
	end
	return nil
end

local function setRoofHidden(floor: BasePart, isHidden: boolean)
	local house = floor.Parent and floor.Parent.Parent
	local shell = house and house:FindFirstChild("Shell")
	for _, item in if shell then shell:GetChildren() else {} do
		if item:IsA("BasePart") and ABOVE_CEILING[item.Name] then
			item.LocalTransparencyModifier = if isHidden then 1 else 0
		end
	end
end

local function setCharacterHidden(isHidden: boolean)
	local character = Players.LocalPlayer.Character
	for _, item in if character then character:GetDescendants() else {} do
		if item:IsA("BasePart") then
			item.LocalTransparencyModifier = if isHidden then 1 else 0
		end
	end
end

function HouseCamera.start()
	local floors: { BasePart } = {}
	local nextRefresh = 0
	local isHidden = false
	local room: BasePart? = nil -- the one the camera is in
	local distance = math.huge -- from the player to the camera, in the last frame
	-- Right after Roblox has placed the camera. It starts afresh every frame, so the camera moves
	-- back out by itself as soon as there is room.
	RunService:BindToRenderStep(
		"HouseCamera",
		Enum.RenderPriority.Camera.Value + 1,
		function(delta: number)
			local now = os.clock()
			if now >= nextRefresh then
				nextRefresh = now + REFRESH_SECONDS
				floors = findFloors()
			end
			local camera = Workspace.CurrentCamera
			if camera.CameraType ~= Enum.CameraType.Custom then
				return
			end
			local focus = camera.Focus.Position
			local way = camera.CFrame.Position - focus
			local wanted = way.Magnitude
			local free = wanted * HouseCamera.freeShare(floors, focus, focus + way)
			if free > distance + 0.05 then
				distance += (free - distance) * math.min(1, delta * GLIDE)
			else
				distance = free
			end
			if distance < wanted then
				camera.CFrame -= way * (1 - distance / wanted)
			end
			local newRoom = HouseCamera.roomAt(floors, camera.CFrame.Position)
			if newRoom ~= room then
				if room then
					setRoofHidden(room, false)
				end
				if newRoom then
					setRoofHidden(newRoom, true)
				end
				room = newRoom
			end
			local shouldHide = distance < wanted and distance < HIDE_DISTANCE
			-- Every frame, because Roblox's camera also sets this and would show the player half.
			if shouldHide or isHidden then
				isHidden = shouldHide
				setCharacterHidden(isHidden)
			end
		end
	)
end

return HouseCamera
