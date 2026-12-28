--!strict
-- Outlines the part of the player's own shop they should use next, and points an arrow at the
-- cup of beads, which stands in a corner.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Street = require(script.Parent.Street)
local Types = require(ReplicatedStorage.Shared.Types)

-- Names given by the server's StudioBuilder.
local STATIONS: { [Types.Stage]: string } = {
	Scoop = "Cup",
	Gather = "Shelves",
	Tissue = "Parcel",
	Tape = "Parcel",
}
local PINK = Color3.fromRGB(255, 120, 165)
local BOUNCE = TweenInfo.new(0.5, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true)

local StationHighlight = {}

local function buildArrow(): BillboardGui
	local arrow = Instance.new("BillboardGui")
	arrow.Name = "NextArrow"
	arrow.Size = UDim2.fromScale(2, 2) -- studs
	arrow.StudsOffsetWorldSpace = Vector3.new(0, 3.4, 0)
	arrow.AlwaysOnTop = true
	arrow.ResetOnSpawn = false
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.FredokaOne
	label.Text = "▼"
	label.TextScaled = true
	label.TextColor3 = PINK
	label.Parent = arrow
	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.new(1, 1, 1)
	stroke.Thickness = 4
	stroke.Parent = label
	local higher = { StudsOffsetWorldSpace = Vector3.new(0, 4.1, 0) }
	TweenService:Create(arrow, BOUNCE, higher):Play()
	return arrow
end

-- The returned function takes the order's stage, or nil when there is no order. Call it again
-- now and then: the shop may arrive later than the order does. isHidden: during a close-up.
function StationHighlight.new(userId: number, gui: Instance): (Types.Stage?, boolean) -> ()
	local highlight = Instance.new("Highlight")
	highlight.FillTransparency = 1
	highlight.OutlineColor = PINK
	highlight.Parent = Workspace
	local arrow = buildArrow()
	arrow.Parent = gui

	return function(stage: Types.Stage?, isHidden: boolean)
		local mine = Street.ownedBy(userId)
		local name = if stage then STATIONS[stage] else "Computer"
		local station = if mine and name and not isHidden then mine:FindFirstChild(name) else nil
		highlight.Adornee = station
		highlight.Enabled = station ~= nil
		local target = if stage == "Scoop" and station
			then station:FindFirstChild("ClickTarget")
			else nil
		arrow.Adornee = if target and target:IsA("BasePart") then target else nil
		arrow.Enabled = target ~= nil
	end
end

return StationHighlight
