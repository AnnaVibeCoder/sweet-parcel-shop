--!strict
-- The hints: outlines the thing in the player's own shop they should use next, points an arrow
-- at it, and draws a path from the player to it.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local OrderLogic = require(ReplicatedStorage.Shared.OrderLogic)
local Street = require(script.Parent.Street)
local Types = require(ReplicatedStorage.Shared.Types)

-- Names given by the server's StudioBuilder.
local STATIONS: { [Types.Stage]: string } = {
	Scoop = "Cup",
	Tissue = "Parcel",
	Tape = "Parcel",
	Label = "Parcel",
	Post = "Mailbox",
}
local PINK = Color3.fromRGB(245, 75, 140)
local BOUNCE = TweenInfo.new(0.5, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true)
local FEET = Vector3.new(0, -2.6, 0) -- from the middle of the player
local OVER_TREAT = Vector3.new(0, -2, 0) -- lower than usual, or it would point from the shelf above

local StationHighlight = {}

local function buildArrow(): BillboardGui
	local arrow = Instance.new("BillboardGui")
	arrow.Name = "NextArrow"
	arrow.Size = UDim2.new(2.2, 22, 2.2, 22) -- studs, and pixels so it shows from far away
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
	stroke.Thickness = 3
	stroke.Parent = label
	local higher = { StudsOffsetWorldSpace = Vector3.new(0, 4.1, 0) }
	TweenService:Create(arrow, BOUNCE, higher):Play()
	return arrow
end

-- The middle one of the treats on the shelf that the next bead asks for.
local function nextTreat(house: Instance, order: Types.Order): Instance?
	local shelves = house:FindFirstChild("Shelves")
	for _, candy in order.candies do
		if not candy.packed and not candy.held then
			local shelf = shelves and shelves:FindFirstChild(candy.key)
			local treats = if shelf then shelf:GetChildren() else {}
			return treats[2] or treats[1]
		end
	end
	return nil
end

-- What to outline, and the part of it to point at. Nothing once the parcel is sent.
-- hands is how many treats the player can carry.
function StationHighlight.target(
	house: Instance,
	order: Types.Order?,
	hands: number
): (Instance?, BasePart?)
	local station: Instance?
	if order and OrderLogic.mustPutDown(order, hands) then
		station = house:FindFirstChild("Parcel")
	elseif order and order.stage == "Gather" then
		station = nextTreat(house, order)
	else
		local name = if order then STATIONS[order.stage] else "Computer"
		station = if name then house:FindFirstChild(name) else nil
	end
	if not station then
		return nil, nil
	end
	local part = station:FindFirstChild("ClickTarget")
		or station:FindFirstChildWhichIsA("BasePart", true)
	return station, if part and part:IsA("BasePart") then part else nil
end

-- A soft pink line. Its ends are moved by the function that is returned.
local function buildPath(): (BasePart?, BasePart?) -> ()
	local finish = Instance.new("Part")
	finish.Name = "HintPathEnd"
	finish.Size = Vector3.one * 0.2
	finish.Transparency = 1
	finish.Anchored = true
	finish.CanCollide = false
	finish.CanQuery = false
	finish.CanTouch = false
	finish.Parent = Workspace
	local to = Instance.new("Attachment")
	to.Parent = finish
	local from = Instance.new("Attachment")
	from.Name = "HintPathStart"
	from.Position = FEET
	local beam = Instance.new("Beam")
	beam.Name = "HintPath"
	beam.Attachment0 = from
	beam.Attachment1 = to
	beam.Color = ColorSequence.new(PINK)
	beam.Transparency = NumberSequence.new(0.15)
	beam.Width0 = 0.5
	beam.Width1 = 0.5
	beam.FaceCamera = true
	beam.LightInfluence = 0
	beam.Enabled = false
	beam.Parent = finish

	-- doorway: the way out, when the target is outside. It faces +Z, away from the room.
	return function(target: BasePart?, doorway: BasePart?)
		local character = Players.LocalPlayer.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if not target or not root or not root:IsA("BasePart") then
			beam.Enabled = false
			return
		end
		if from.Parent ~= root then -- first time, or a new character
			local old = from
			from = old:Clone()
			from.Parent = root
			beam.Attachment0 = from
			old:Destroy()
		end
		local here = root.CFrame.Position
		local isInside = doorway ~= nil and doorway.CFrame:PointToObjectSpace(here).Z < 0
		local at = (if isInside then doorway :: BasePart else target).CFrame.Position
		finish.CFrame = CFrame.new(at.X, root.CFrame.Position.Y + FEET.Y, at.Z)
		beam.Enabled = true
	end
end

-- The returned function takes the order, or nil when there is none, and whether to show hints.
-- Call it again now and then: the shop may arrive later than the order does.
function StationHighlight.new(userId: number, gui: Instance): (Types.Order?, boolean, number) -> ()
	local highlight = Instance.new("Highlight")
	highlight.FillTransparency = 1
	highlight.OutlineColor = PINK
	highlight.Parent = Workspace
	local arrow = buildArrow()
	arrow.Parent = gui
	local showPath = buildPath()

	return function(order: Types.Order?, isShown: boolean, hands: number)
		local mine = if isShown then Street.ownedBy(userId) else nil
		local station, part = nil :: Instance?, nil :: BasePart?
		if mine then
			station, part = StationHighlight.target(mine, order, hands)
		end
		highlight.Adornee = station
		highlight.Enabled = station ~= nil
		arrow.Adornee = part
		arrow.StudsOffset = if order
				and order.stage == "Gather"
				and station
				and station.Name ~= "Parcel"
			then OVER_TREAT
			else Vector3.zero
		arrow.Enabled = part ~= nil
		local door = if mine
				and order
				and order.stage == "Post"
			then mine:FindFirstChild("Doorway")
			else nil
		showPath(part, if door and door:IsA("BasePart") then door else nil)
	end
end

return StationHighlight
