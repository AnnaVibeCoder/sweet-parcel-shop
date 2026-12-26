--!strict
-- Finds the houses around the garden, by the attributes StudioService gives them.

local Workspace = game:GetService("Workspace")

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

function Street.isFree(slot: number): boolean
	for _, house in Street.houses() do
		if house:GetAttribute("Slot") == slot then
			return house:GetAttribute("OwnerId") == nil
		end
	end
	return false
end

return Street
