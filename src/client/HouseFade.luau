--!strict
-- Hides a house's front and roof (its Shell) for a player who is inside, so they can see the
-- shop. Everybody else still sees the whole house.

local Players = game:GetService("Players")

local Street = require(script.Parent.Street)

local CHECK_SECONDS = 0.15
local WALL, HEIGHT = 1.1, 19.6 -- how far the floor reaches under the walls; height of the room

local HouseFade = {}

local function setHidden(house: Instance, isHidden: boolean)
	local shell = house:FindFirstChild("Shell")
	for _, item in if shell then shell:GetDescendants() else {} do
		if item:IsA("BasePart") then
			item.LocalTransparencyModifier = if isHidden then 1 else 0
		elseif item:IsA("SurfaceGui") then
			item.Enabled = not isHidden
		end
	end
end

local function isInside(house: Instance, position: Vector3): boolean
	local room = house:FindFirstChild("Room")
	local floor = room and room:FindFirstChild("Floor")
	if not floor or not floor:IsA("BasePart") then
		return false
	end
	local offset = floor.CFrame:PointToObjectSpace(position)
	return math.abs(offset.X) < floor.Size.X / 2 - WALL
		and math.abs(offset.Z) < floor.Size.Z / 2 - WALL
		and offset.Y > 0
		and offset.Y < HEIGHT
end

-- Runs forever.
function HouseFade.run()
	local hidden: Instance? = nil
	while true do
		local character = Players.LocalPlayer.Character
		local around: Instance? = nil
		if character then
			local position = character:GetPivot().Position
			for _, house in Street.houses() do
				if isInside(house, position) then
					around = house
				end
			end
		end
		if around ~= hidden then
			if hidden then
				setHidden(hidden, false)
			end
			if around then
				setHidden(around, true)
			end
			hidden = around
		end
		task.wait(CHECK_SECONDS)
	end
end

return HouseFade
