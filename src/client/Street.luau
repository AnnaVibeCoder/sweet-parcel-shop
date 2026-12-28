--!strict
-- Finds the houses around the garden, by the attributes StudioService gives them.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Types = require(ReplicatedStorage.Shared.Types)

local Street = {}

function Street.houses(): { Instance }
	local houses = {}
	for _, child in Workspace:GetChildren() do
		if child:GetAttribute("Slot") then
			table.insert(houses, child)
		end
	end
	return houses
end

function Street.ownedBy(userId: number): Instance?
	for _, house in Street.houses() do
		if house:GetAttribute("OwnerId") == userId then
			return house
		end
	end
	return nil
end

function Street.at(slot: number): Instance?
	for _, house in Street.houses() do
		if house:GetAttribute("Slot") == slot then
			return house
		end
	end
	return nil
end

function Street.isFree(slot: number): boolean
	local house = Street.at(slot)
	return house ~= nil and house:GetAttribute("OwnerId") == nil
end

-- Only the owner sees the E buttons in a shop; guests cannot use them anyway. The computer's
-- is there between orders, the one at the cup of beads when it is time to scoop, and the one
-- at the packing table when all the treats are in the box.
function Street.showPrompts(userId: number, stage: Types.Stage?)
	for _, house in Street.houses() do
		local isMine = house:GetAttribute("OwnerId") == userId
		local function show(name: string, isWanted: boolean)
			local place = house:FindFirstChild(name)
			local prompt = place and place:FindFirstChildWhichIsA("ProximityPrompt", true)
			if prompt and prompt:IsA("ProximityPrompt") then
				prompt.Enabled = isMine and isWanted
			end
		end
		show("Perch", true)
		show("Computer", stage == nil)
		show("Cup", stage == "Scoop")
		show("Parcel", stage == "Tissue" or stage == "Tape" or stage == "Label")
	end
end

return Street
