--!strict
-- Four houses around the garden. Everyone spawns in the garden, picks a free house, and gets
-- their shop in it. The client finds houses by their Slot attribute, and whose they are by
-- OwnerId.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local GardenBuilder = require(script.Parent.GardenBuilder)
local HouseBuilder = require(script.Parent.HouseBuilder)
local Houses = require(ReplicatedStorage.Shared.Config.Houses)
local Parts = require(script.Parent.Parts)
local StudioBuilder = require(script.Parent.StudioBuilder)

-- From the middle of the garden to the middle of each house.
local DISTANCE = GardenBuilder.HALF_LAWN + HouseBuilder.FLOOR_FRONT

local StudioService = {}

local studios: { [Player]: StudioBuilder.Studio } = {}
local emptyHouses: { [number]: Model } = {}
local spawns: { SpawnLocation } = {}

-- Turned so the front faces the garden.
local function originOf(slot: number): CFrame
	return CFrame.Angles(0, math.rad(90 * (slot - 1)), 0) * CFrame.new(0, 0, -DISTANCE)
end

local function buildEmptyHouse(slot: number)
	local house = Parts.group("EmptyHouse", "Model", Workspace)
	local colors = StudioBuilder.houseColors(slot, {})
	HouseBuilder.build(house, originOf(slot), Houses[slot].name, colors)
	house:SetAttribute("Slot", slot)
	emptyHouses[slot] = house
end

function StudioService.start()
	spawns = GardenBuilder.build(Workspace)
	for slot in Houses do
		buildEmptyHouse(slot)
	end
end

function StudioService.has(player: Player): boolean
	return studios[player] ~= nil
end

-- nil if that house is taken or the player already has one.
function StudioService.choose(player: Player, slot: number): StudioBuilder.Studio?
	local empty = emptyHouses[slot]
	if not empty or studios[player] then
		return nil
	end
	emptyHouses[slot] = nil
	empty:Destroy()
	local studio = StudioBuilder.build(originOf(slot), slot, player.DisplayName, Workspace)
	studio.model:SetAttribute("Slot", slot)
	studio.model:SetAttribute("OwnerId", player.UserId)
	studios[player] = studio
	player.RespawnLocation = spawns[slot] -- in the garden, facing this house
	local character = player.Character
	if character then
		character:PivotTo(spawns[slot].CFrame + Vector3.new(0, 4, 0))
	end
	return studio
end

function StudioService.removePlayer(player: Player)
	local studio = studios[player]
	if studio then
		studio.model:Destroy()
		studios[player] = nil
		buildEmptyHouse(studio.slot)
	end
end

return StudioService
