--!strict
-- The first screen: pick one of the free houses. The houses themselves are the picture, see
-- HouseTour; this has only the title, and the buttons below.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Houses = require(ReplicatedStorage.Shared.Config.Houses)
local Types = require(ReplicatedStorage.Shared.Types)
local Widgets = require(script.Parent.Widgets)

export type HouseView = {
	refresh: () -> (), -- call when houses may have been taken or freed
	setOpen: (boolean) -> (),
}

local WIDTH, HEIGHT = 560, 160
local ARROW = 72
local DOT, DOT_GAP = 34, 10

local HouseView = {}

local function toColor(rgb: Types.Color): Color3
	return Color3.fromRGB(rgb[1], rgb[2], rgb[3])
end

-- onLook gets the house to show, also after every refresh.
function HouseView.new(
	parent: Instance,
	isFree: (slot: number) -> boolean,
	onLook: (slot: number) -> (),
	onChoose: (slot: number) -> ()
): HouseView
	local top = Widgets.panel(
		"HouseTitle",
		Vector2.new(0.5, 0),
		UDim2.new(0.5, 0, 0, 8),
		UDim2.fromOffset(330, 46),
		parent
	)
	top.Visible = false
	top.ZIndex = 7
	local title = Widgets.label("Title", UDim2.fromOffset(0, 6), UDim2.new(1, 0, 0, 34), top, 28)
	title.Font = Enum.Font.FredokaOne
	title.TextXAlignment = Enum.TextXAlignment.Center
	title.Text = "Pick your house!"

	local panel = Widgets.panel(
		"HousePanel",
		Vector2.new(0.5, 1),
		UDim2.new(0.5, 0, 1, -12),
		UDim2.fromOffset(WIDTH, HEIGHT),
		parent
	)
	panel.Visible = false
	panel.ZIndex = 7
	local name =
		Widgets.label("Name", UDim2.fromOffset(100, 8), UDim2.new(1, -200, 0, 36), panel, 28)
	name.Font = Enum.Font.FredokaOne
	name.TextXAlignment = Enum.TextXAlignment.Center

	local current: number? = nil -- the house on the screen
	local dots: { TextButton } = {}
	local rings: { UIStroke } = {}
	local choose =
		Widgets.button("Choose", UDim2.fromOffset(110, 102), UDim2.new(1, -220, 0, 46), panel, 20)

	local function refresh()
		local shown = current
		if not shown then
			return
		end
		name.Text = Houses[shown].name
		for slot, dot in dots do
			dot.Text = if isFree(slot) then "" else "X" -- somebody lives there
			rings[slot].Enabled = slot == shown
		end
		local free = isFree(shown)
		choose.Text = if free then "Choose this house" else "Taken"
		Widgets.setEnabled(choose, free, Widgets.Colors.Buy)
		onLook(shown)
	end
	local function look(slot: number)
		current = (slot - 1) % #Houses + 1 -- after the last one comes the first
		refresh()
	end

	local left = (WIDTH - #Houses * (DOT + DOT_GAP) + DOT_GAP) / 2
	for slot, house in Houses do
		local at = UDim2.fromOffset(left + (slot - 1) * (DOT + DOT_GAP), 54)
		local dot = Widgets.button(`House{slot}`, at, UDim2.fromOffset(DOT, DOT), panel, 18)
		dot.BackgroundColor3 = toColor(house.roof)
		local corner = dot:FindFirstChildOfClass("UICorner")
		if corner then
			corner.CornerRadius = UDim.new(0.5, 0)
		end
		local ring = Instance.new("UIStroke")
		ring.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		ring.Color = Widgets.Colors.Text
		ring.Thickness = 4
		ring.Parent = dot
		dot.Activated:Connect(function()
			look(slot)
		end)
		dots[slot], rings[slot] = dot, ring
	end

	local function arrow(arrowName: string, text: string, x: UDim, step: number)
		local at = UDim2.new(x, UDim.new(0, 44))
		local button = Widgets.button(arrowName, at, UDim2.fromOffset(ARROW, ARROW), panel, 40)
		button.Text = text
		button.Activated:Connect(function()
			look((current or 1) + step)
		end)
	end
	arrow("Previous", "<", UDim.new(0, 14), -1)
	arrow("Next", ">", UDim.new(1, -14 - ARROW), 1)

	choose.Activated:Connect(function()
		if choose.Active and current then
			Widgets.setEnabled(choose, false) -- until the houses change or the next refresh
			onChoose(current)
		end
	end)

	local function firstFree(): number
		for slot in Houses do
			if isFree(slot) then
				return slot
			end
		end
		return 1
	end
	return {
		refresh = refresh,
		setOpen = function(open: boolean)
			if open then
				current = current or firstFree()
				refresh()
			else
				current = nil
			end
			top.Visible = open
			panel.Visible = open
		end,
	}
end

return HouseView
