--!strict
-- Where a pet is at any moment. It rests on its perch, hops down, visits a few places in front
-- of the counters, and goes back. Only the time decides, so every player sees the same.

export type Path = { at: (time: number) -> CFrame, isAtHome: (time: number) -> boolean }

type Leg = { from: Vector3, to: Vector3, starts: number, walk: number, rest: number }

local SPEED = 4.5 -- studs a second
local HOME_SECONDS, REST_SECONDS = 14, 5
local TURN_SECONDS = 0.4 -- to look the other way before it sets off
local HOP_LENGTH, HOP_HEIGHT = 1.8, 0.5
-- From the middle of the floor. Keep them, and the lines between them, clear of the furniture.
local PLACES = {
	Vector3.new(-15, 0, -3),
	Vector3.new(-3, 0, 5),
	Vector3.new(10, 0, -2),
	Vector3.new(14, 0, 11),
	Vector3.new(1, 0, 17),
	Vector3.new(-12, 0, 8),
}

local PetPath = {}

local function heading(leg: Leg): CFrame
	local flat = (leg.to - leg.from) * Vector3.new(1, 0, 1)
	return CFrame.lookAt(Vector3.zero, flat)
end

local function walking(leg: Leg, share: number): CFrame
	local hops = math.max(1, math.round((leg.to - leg.from).Magnitude / HOP_LENGTH))
	local flat = leg.from:Lerp(leg.to, share)
	-- The whole height of the perch goes into the first hop down, or the last one up.
	local down = math.min(1, share * hops)
	local up = math.max(0, 1 - (1 - share) * hops)
	local ground = leg.from.Y * (1 - down * down) + leg.to.Y * math.sin(up * math.pi / 2)
	local hop = HOP_HEIGHT * math.abs(math.sin(math.pi * share * hops))
	return CFrame.new(flat.X, ground + hop, flat.Z) * heading(leg)
end

-- home is where the pet sits on its perch, measured from the middle of the floor.
function PetPath.new(home: CFrame): Path
	local stops = table.clone(PLACES)
	table.insert(stops, home.Position)
	local legs: { Leg } = {}
	local from, total = home.Position, HOME_SECONDS
	for index, to in stops do
		local walk = (to - from).Magnitude / SPEED
		local rest = if index < #stops then REST_SECONDS else 0
		table.insert(legs, { from = from, to = to, starts = total, walk = walk, rest = rest })
		total += walk + rest
		from = to
	end

	local function at(time: number): CFrame
		local now = time % total
		if now < HOME_SECONDS then
			local turned = math.max(0, 1 - (HOME_SECONDS - now) / TURN_SECONDS)
			return home:Lerp(CFrame.new(home.Position) * heading(legs[1]), turned)
		end
		for index, leg in legs do
			local passed = now - leg.starts
			if passed < leg.walk then
				return walking(leg, passed / leg.walk)
			elseif passed < leg.walk + leg.rest then
				local left = leg.walk + leg.rest - passed
				local turned = math.max(0, 1 - left / TURN_SECONDS)
				local turn = heading(leg):Lerp(heading(legs[index + 1]), turned)
				return CFrame.new(leg.to) * turn
			end
		end
		return home
	end

	return {
		at = at,
		isAtHome = function(time: number): boolean
			return time % total < HOME_SECONDS
		end,
	}
end

return PetPath
