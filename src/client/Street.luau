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

-- Only the owner sees the E button on a pet perch; guests cannot use it anyway.
function Street.hideGuestPrompts(userId: number)
	for _, house in Street.houses() do
		local perch = house:FindFirstChild("Perch")
		local prompt = perch and perch:FindFirstChildWhichIsA("ProximityPrompt", true)
		if prompt and prompt:IsA("ProximityPrompt") then
			prompt.Enabled = house:GetAttribute("OwnerId") == userId
		end
	end
end

return Street
