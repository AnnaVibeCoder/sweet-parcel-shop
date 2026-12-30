--!strict
-- The first screen: pick one of the free houses.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Houses = require(ReplicatedStorage.Shared.Config.Houses)
local HousePicture = require(script.Parent.HousePicture)
local Widgets = require(script.Parent.Widgets)

export type HouseView = {
	refresh: () -> (), -- call when houses may have been taken or freed
	setOpen: (boolean) -> (),
}

local CARD_WIDTH, CARD_HEIGHT = 240, 250
local PICTURE_HEIGHT = 150
local GAP = 12
local PER_ROW = 4
local TOP = 84 -- of the first row

local HouseView = {}

function HouseView.new(
	parent: Instance,
	isFree: (slot: number) -> boolean,
	findHouse: (slot: number) -> Instance?,
	onChoose: (slot: number) -> ()
): HouseView
	local rows = math.ceil(#Houses / PER_ROW)
	local width = 20 + math.min(#Houses, PER_ROW) * (CARD_WIDTH + GAP) + 8
	local panel = Widgets.panel(
		"HousePanel",
		Vector2.new(0.5, 0.5),
		UDim2.fromScale(0.5, 0.5),
		UDim2.fromOffset(width, TOP + rows * (CARD_HEIGHT + GAP) + 8),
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
	local pictures: { HousePicture.HousePicture } = {}
	for slot, house in Houses do
		local row = (slot - 1) // PER_ROW
		local inRow = math.min(PER_ROW, #Houses - row * PER_ROW)
		local left = (width - inRow * (CARD_WIDTH + GAP) + GAP) / 2 -- a short row is centred
		local column = (slot - 1) % PER_ROW
		local card = Instance.new("Frame")
		card.Name = `House{slot}`
		card.Position =
			UDim2.fromOffset(left + column * (CARD_WIDTH + GAP), TOP + row * (CARD_HEIGHT + GAP))
		card.Size = UDim2.fromOffset(CARD_WIDTH, CARD_HEIGHT)
		card.BackgroundColor3 = Widgets.Colors.Row
		card.BorderSizePixel = 0
		card.Parent = panel
		Widgets.round(card)
		pictures[slot] =
			HousePicture.new(UDim2.fromOffset(10, 10), UDim2.new(1, -20, 0, PICTURE_HEIGHT), card)
		local name =
			Widgets.label("Name", UDim2.fromOffset(4, 164), UDim2.new(1, -8, 0, 30), card, 18)
		name.Font = Enum.Font.GothamBold
		name.TextXAlignment = Enum.TextXAlignment.Center
		name.Text = house.name
		local button =
			Widgets.button("Choose", UDim2.fromOffset(18, 198), UDim2.new(1, -36, 0, 42), card, 17)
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
			pictures[slot].show(findHouse(slot))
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
			else
				for _, picture in pictures do
					picture.clear() -- so many whole houses are a lot to keep around
				end
			end
			panel.Visible = open
		end,
	}
end

return HouseView
