--!strict
-- What the helper is doing at any moment. She walks to the shelves with an empty tray, takes a
-- treat from each of three shelves, and packs them at her own table; then she starts again. Only
-- the time decides, so every player sees the same. Her pay does not depend on it, see Helpers.

export type Task = "Walk" | "Reach" | "Pack"
export type Moment = {
	place: CFrame, -- her feet, from the middle of the floor; she looks to +Z
	task: Task,
	share: number, -- how much of the task is done, from 0 to 1
	carried: number, -- treats on her tray
}
type Step = {
	from: Vector3,
	to: Vector3,
	look: Vector3,
	task: Task,
	seconds: number,
	carried: number,
}

local HelperPath = {}

HelperPath.ROUND = 30 -- seconds for one parcel
-- From the middle of the floor. Behind her table, and the way around its end to the open floor.
-- Keep them, and the lines between them, clear of the furniture.
HelperPath.HOME = Vector3.new(31.7, 0, 12.2)
local WAY_OUT = { Vector3.new(31.7, 0, 7.9), Vector3.new(26.2, 0, 7.9) }
-- In front of the shelves with the three treats every player starts with; see buildShelves in
-- StudioBuilder. In the order she visits them.
local SHELVES =
	{ Vector3.new(4.2, 0, -21.1), Vector3.new(-4.2, 0, -21.1), Vector3.new(-12.6, 0, -21.1) }
HelperPath.TREATS = { "Tart", "Cupcake", "Macaron" } -- what she takes there

local SPEED = 7.5 -- studs a second
local REACH_SECONDS = 1.5
local TURN_SECONDS = 0.35
local UNPACKED = 0.4 -- share of the packing after which the tray is empty
local TO_ROOM, TO_SHELF = Vector3.new(-1, 0, 0), Vector3.new(0, 0, -1)

local steps: { Step } = {}
local length = 0
local function add(to: Vector3, look: Vector3?, task: Task, seconds: number?, carried: number)
	local from = if #steps > 0 then steps[#steps].to else HelperPath.HOME
	local way = to - from
	table.insert(steps, {
		from = from,
		to = to,
		look = look or way.Unit,
		task = task,
		seconds = seconds or way.Magnitude / SPEED,
		carried = carried,
	})
	length += steps[#steps].seconds
end
for _, spot in WAY_OUT do
	add(spot, nil, "Walk", nil, 0)
end
for index, spot in SHELVES do
	add(spot, nil, "Walk", nil, index - 1)
	add(spot, TO_SHELF, "Reach", REACH_SECONDS, index - 1)
end
for index = #WAY_OUT, 1, -1 do
	add(WAY_OUT[index], nil, "Walk", nil, #SHELVES)
end
add(HelperPath.HOME, nil, "Walk", nil, #SHELVES)
add(HelperPath.HOME, TO_ROOM, "Pack", HelperPath.ROUND - length, #SHELVES)

local function facing(look: Vector3): CFrame
	return CFrame.lookAt(Vector3.zero, -look) -- the model looks to +Z
end

local function carriedAt(step: Step, share: number): number
	if step.task == "Reach" then
		return step.carried + (if share > 0.5 then 1 else 0)
	elseif step.task == "Pack" then
		return math.ceil(step.carried * math.max(0, 1 - share / UNPACKED))
	end
	return step.carried
end

function HelperPath.at(time: number): Moment
	local left = time % HelperPath.ROUND
	for index, step in steps do
		if left < step.seconds or index == #steps then
			local share = math.min(1, left / step.seconds)
			local before = steps[if index == 1 then #steps else index - 1]
			local turned = math.min(1, left / TURN_SECONDS)
			local turn = facing(before.look):Lerp(facing(step.look), turned)
			return {
				place = CFrame.new(step.from:Lerp(step.to, share)) * turn,
				task = step.task,
				share = share,
				carried = carriedAt(step, share),
			}
		end
		left -= step.seconds
	end
	error("the helper has nothing to do")
end

return HelperPath
