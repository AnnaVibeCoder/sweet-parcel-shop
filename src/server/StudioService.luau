--!strict
-- Gives every player their own shop on the street and makes them spawn in it.

local Workspace = game:GetService("Workspace")

local StudioBuilder = require(script.Parent.StudioBuilder)

local SPACING = 50

local StudioService = {}

local studios: { [Player]: StudioBuilder.Studio } = {}
local slots: { [number]: Player } = {}

local function freeSlot(): number
	local slot = 1
	while slots[slot] do
		slot += 1
	end
	return slot
end

function StudioService.addPlayer(player: Player): StudioBuilder.Studio
	local slot = freeSlot()
	slots[slot] = player
	local origin = CFrame.new((slot - 1) * SPACING, 0, 0)
	local studio = StudioBuilder.build(origin, player.DisplayName, Workspace)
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
	for slot, owner in slots do
		if owner == player then
			slots[slot] = nil
		end
	end
end

return StudioService
