--!strict
-- Four houses around the garden. Each player gets one and spawns in the garden, facing it.
-- The others stand empty until somebody joins.

local Workspace = game:GetService("Workspace")

local GardenBuilder = require(script.Parent.GardenBuilder)
local HouseBuilder = require(script.Parent.HouseBuilder)
local Parts = require(script.Parent.Parts)
local StudioBuilder = require(script.Parent.StudioBuilder)

local HOUSES = #HouseBuilder.Colors
local DISTANCE = 44 -- from the middle of the garden to the middle of each house

local StudioService = {}

local studios: { [Player]: StudioBuilder.Studio } = {}
local slots: { [number]: Player } = {}
local emptyHouses: { [number]: Model } = {}

-- Turned so the open front faces the garden.
local function originOf(slot: number): CFrame
	return CFrame.Angles(0, math.rad(90 * (slot - 1)), 0) * CFrame.new(0, 0, -DISTANCE)
end

local function buildEmptyHouse(slot: number)
	local house = Parts.group("EmptyHouse", "Model", Workspace)
	HouseBuilder.build(house, originOf(slot), "Shop for rent", HouseBuilder.Colors[slot])
	emptyHouses[slot] = house
end

function StudioService.start()
	GardenBuilder.build(Workspace)
	for slot = 1, HOUSES do
		buildEmptyHouse(slot)
	end
end

-- nil when every house is taken.
function StudioService.addPlayer(player: Player): StudioBuilder.Studio?
	local slot = 1
	while slots[slot] do
		slot += 1
	end
	if slot > HOUSES then
		return nil
	end
	slots[slot] = player
	emptyHouses[slot]:Destroy()
	local colors = HouseBuilder.Colors[slot]
	local studio = StudioBuilder.build(originOf(slot), player.DisplayName, colors, Workspace)
	studio.model:SetAttribute("OwnerId", player.UserId) -- the client looks for this
	studios[player] = studio

	player.RespawnLocation = studio.spawn
	local character = player.Character
	if character then
		-- Spawned before the shop existed.
		character:PivotTo(studio.spawn.CFrame + Vector3.new(0, 4, 0))
	end
	return studio
end

function StudioService.removePlayer(player: Player)
	local studio = studios[player]
	if studio then
		studio.model:Destroy()
		studios[player] = nil
	end
	for slot = 1, HOUSES do
		if slots[slot] == player then
			slots[slot] = nil
			buildEmptyHouse(slot)
		end
	end
end

return StudioService
