--!strict
-- The first screen: pick one of the free houses.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Houses = require(ReplicatedStorage.Shared.Config.Houses)
local Types = require(ReplicatedStorage.Shared.Types)
local Widgets = require(script.Parent.Widgets)

export type HouseView = {
	refresh: () -> (), -- call when houses may have been taken or freed
	setOpen: (boolean) -> (),
}

local CARD_WIDTH, CARD_HEIGHT = 176, 236
local GAP = 12
local WHITE = Color3.fromRGB(255, 252, 250)
local WINDOW = Color3.fromRGB(255, 232, 190)

local HouseView = {}

local function rgb(color: Types.Color): Color3
	return Color3.fromRGB(color[1], color[2], color[3])
end

local function box(
	parent: Instance,
	x: number,
	y: number,
	width: number,
	height: number,
	color: Color3
): Frame
	local frame = Instance.new("Frame")
	frame.Position = UDim2.fromOffset(x, y)
	frame.Size = UDim2.fromOffset(width, height)
	frame.BackgroundColor3 = color
	frame.BorderSizePixel = 0
	frame.Parent = parent
	return frame
end

-- A little drawing of the house, 140 by 110 pixels.
local function drawHouse(parent: Instance, house: Houses.House)
	local roof, wall = rgb(house.roof), rgb(house.wall)
	local picture = box(parent, 18, 14, 140, 110, WHITE)
	picture.Name = "Drawing"
	picture.BackgroundTransparency = 1
	box(picture, 8, 52, 124, 56, wall)
	box(picture, 0, 34, 140, 20, roof)
	-- The gable: a square on its corner, with its lower half behind the wall.
	for _, layer in { { size = 58, color = roof }, { size = 46, color = wall } } do
		local gable = box(
			picture,
			70 - layer.size / 2,
			50 - layer.size / 2,
			layer.size,
			layer.size,
			layer.color
		)
		gable.Rotation = 45
	end
	box(picture, 38, 54, 64, 54, wall)
	for _, x in { 16, 104 } do
		box(picture, x, 64, 20, 24, WHITE)
		box(picture, x + 3, 67, 14, 18, WINDOW)
	end
	box(picture, 56, 66, 28, 42, WHITE)
	box(picture, 60, 70, 20, 38, WINDOW)
	box(picture, 48, 54, 44, 8, roof)
end

function HouseView.new(
	parent: Instance,
	isFree: (slot: number) -> boolean,
	onChoose: (slot: number) -> ()
): HouseView
	local panel = Widgets.panel(
		"HousePanel",
		Vector2.new(0.5, 0.5),
		UDim2.fromScale(0.5, 0.5),
		UDim2.fromOffset(20 + #Houses * (CARD_WIDTH + GAP) + 8, CARD_HEIGHT + 116),
		parent
	)
	panel.Visible = false
	panel.ZIndex = 7
	local title =
		Widgets.label("Title", UDim2.fromOffset(20, 14), UDim2.new(1, -40, 0, 36), panel, 28)
	title.Font = Enum.Font.FredokaOne
	title.TextXAlignment = Enum.TextXAlignment.Center
	title.Text = "Pick your house!"
	local hint =
		Widgets.label("Hint", UDim2.fromOffset(20, 52), UDim2.new(1, -40, 0, 22), panel, 15)
	hint.TextXAlignment = Enum.TextXAlignment.Center
	hint.Text = "You can paint the roof and walls later, in the shop."

	local buttons: { TextButton } = {}
	for slot, house in Houses do
		local card = box(
			panel,
			20 + (slot - 1) * (CARD_WIDTH + GAP),
			92,
			CARD_WIDTH,
			CARD_HEIGHT,
			Widgets.Colors.Row
		)
		card.Name = `House{slot}`
		Widgets.round(card)
		drawHouse(card, house)
		local name =
			Widgets.label("Name", UDim2.fromOffset(4, 134), UDim2.new(1, -8, 0, 40), card, 16)
		name.Font = Enum.Font.GothamBold
		name.TextXAlignment = Enum.TextXAlignment.Center
		name.Text = house.name
		local button =
			Widgets.button("Choose", UDim2.fromOffset(18, 182), UDim2.new(1, -36, 0, 42), card, 17)
		button.Activated:Connect(function()
			if button.Active then
				Widgets.setEnabled(button, false) -- until the houses change or the next refresh
				onChoose(slot)
			end
		end)
		buttons[slot] = button
	end

	local function refresh()
		for slot, button in buttons do
			local free = isFree(slot)
			button.Text = if free then "Choose" else "Taken"
			Widgets.setEnabled(button, free, Widgets.Colors.Buy)
		end
	end
	return {
		refresh = refresh,
		setOpen = function(open: boolean)
			if open then
				refresh()
			end
			panel.Visible = open
		end,
	}
end

return HouseView
