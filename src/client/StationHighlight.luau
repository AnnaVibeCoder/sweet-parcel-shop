--!strict
-- Outlines the part of the player's own shop they should click next.

local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Types = require(ReplicatedStorage.Shared.Types)

-- Names given by the server's StudioBuilder.
local STATIONS: { [Types.Stage]: string } = {
	Scoop = "Jar",
	Gather = "Shelves",
	Tissue = "Parcel",
	Tape = "Parcel",
}

local StationHighlight = {}

-- The returned function takes the order's stage, or nil when there is no order.
function StationHighlight.new(userId: number): (Types.Stage?) -> ()
	local highlight = Instance.new("Highlight")
	highlight.FillTransparency = 1
	highlight.OutlineColor = Color3.fromRGB(255, 120, 165)
	highlight.Parent = Workspace

	local studio: Instance? = nil
	local function findStudio(): Instance?
		if not studio or not studio.Parent then
			studio = nil
			for _, child in Workspace:GetChildren() do
				if child:GetAttribute("OwnerId") == userId then
					studio = child
				end
			end
		end
		return studio
	end

	return function(stage: Types.Stage?)
		local mine = findStudio()
		local name = if stage then STATIONS[stage] else "Computer"
		highlight.Adornee = if mine and name then mine:FindFirstChild(name) else nil
		highlight.Enabled = highlight.Adornee ~= nil
	end
end

return StationHighlight
