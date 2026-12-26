--!strict
-- Makes pets hop after their owner in the shop, and go back to bed when the owner leaves.
-- Just for show, so clients do it. The server keeps every pet at its bed.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Tags = require(ReplicatedStorage.Shared.Tags)

-- Positions are measured from the bed, turned like the shop: +Z is out through the open front.
type Walker = {
	bed: CFrame,
	at: Vector3, -- flat
	facing: Vector3,
	ownerId: number,
	isResting: boolean,
}

local SPEED = 11
local GAP = 4.5 -- studs kept from the owner
local START_GAP = 6.5 -- how far the owner must get before the pet moves again
local HOP_HEIGHT = 0.3
local HOPS_PER_SECOND = 3
local BED_HEIGHT_RANGE = 2 -- within this distance of home the pet steps up into the bed
-- The open floor in front of the counters.
local MIN_X, MAX_X = -27, 5
local MIN_Z, MAX_Z = -1.5, 6

local OUT = Vector3.new(0, 0, 1)
local FLAT = Vector3.new(1, 0, 1)

local PetMotion = {}

local function ownerSpot(walker: Walker): Vector3?
	local owner = Players:GetPlayerByUserId(walker.ownerId)
	local character = owner and owner.Character
	if not character then
		return nil
	end
	local offset = walker.bed:PointToObjectSpace(character:GetPivot().Position) * FLAT
	local isInside = offset.X > MIN_X - 2
		and offset.X < MAX_X + 2
		and offset.Z > MIN_Z - 14
		and offset.Z < MAX_Z + 4
	return if isInside then offset else nil
end

-- Where to walk to, or nil to stay.
local function goalFor(walker: Walker): Vector3?
	local owner = ownerSpot(walker)
	if not owner then
		return Vector3.zero
	end
	local away = walker.at - owner
	if away.Magnitude < (if walker.isResting then START_GAP else GAP) then
		return nil
	end
	local offset = owner + away.Unit * GAP
	return Vector3.new(math.clamp(offset.X, MIN_X, MAX_X), 0, math.clamp(offset.Z, MIN_Z, MAX_Z))
end

local function step(model: Model, walker: Walker, seconds: number)
	local goal = goalFor(walker)
	local path = if goal then goal - walker.at else Vector3.zero
	if path.Magnitude < 0.1 then
		if walker.isResting then
			return
		end
		walker.isResting = true
	else
		walker.isResting = false
		walker.at += path.Unit * math.min(path.Magnitude, SPEED * seconds)
		walker.facing = path.Unit
	end

	local distance = walker.at.Magnitude
	if walker.isResting and distance < 0.2 then
		walker.facing = OUT
	end
	-- The floor is at height 0 in the world, so the bed is its own height above it.
	local lift = -walker.bed.Y * math.clamp(distance / BED_HEIGHT_RANGE, 0, 1)
	if not walker.isResting then
		lift += math.abs(math.sin(os.clock() * HOPS_PER_SECOND * math.pi)) * HOP_HEIGHT
	end
	local position = Vector3.new(walker.at.X, lift, walker.at.Z)
	model:PivotTo(walker.bed * CFrame.lookAt(position, position + walker.facing))
end

function PetMotion.start()
	local walkers: { [Model]: Walker } = {}

	local function add(instance: Instance)
		if instance:IsA("Model") then
			walkers[instance] = {
				bed = instance:GetPivot() * CFrame.Angles(0, math.pi, 0),
				at = Vector3.zero,
				facing = OUT,
				ownerId = instance:GetAttribute("OwnerId") :: number,
				isResting = true,
			}
		end
	end
	CollectionService:GetInstanceAddedSignal(Tags.Pet):Connect(add)
	CollectionService:GetInstanceRemovedSignal(Tags.Pet):Connect(function(instance: Instance)
		walkers[instance :: Model] = nil
	end)
	for _, instance in CollectionService:GetTagged(Tags.Pet) do
		add(instance)
	end

	RunService.Heartbeat:Connect(function(seconds: number)
		for model, walker in walkers do
			step(model, walker, seconds)
		end
	end)
end

return PetMotion
