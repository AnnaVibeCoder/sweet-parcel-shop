--!strict
-- How stirring the big cup fills the ring around it. No Roblox APIs, so tests can run it.

local TURNS = 1.75 -- full circles until the spoon is full
local MOST_AT_ONCE = 0.7 -- radians; so jumping across the cup does not count as stirring
local HOLD_SECONDS = 1.8 -- when a key is held instead

local Stir = {}

-- The shortest way from one angle to another, in radians.
function Stir.between(from: number, to: number): number
	return (to - from + math.pi) % (2 * math.pi) - math.pi
end

-- Both take how full the ring is, from 0 to 1, and return how full it is now. Either way round
-- counts.
function Stir.move(progress: number, from: number, to: number): number
	local moved = math.min(math.abs(Stir.between(from, to)), MOST_AT_ONCE)
	return math.min(1, progress + moved / (2 * math.pi * TURNS))
end

function Stir.hold(progress: number, seconds: number): number
	return math.min(1, progress + seconds / HOLD_SECONDS)
end

return Stir
