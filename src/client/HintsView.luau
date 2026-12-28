--!strict
-- Asks once, after the tutorial, whether to play with hints. The gear can change it later.

local Widgets = require(script.Parent.Widgets)

export type HintsView = { setOpen: (boolean) -> () }

type Choice = { name: string, icon: string, title: string, detail: string, isOn: boolean }

local CHOICES: { Choice } = {
	{
		name = "WithHints",
		icon = "💡",
		title = "With hints",
		detail = "Arrows show you what to do next.",
		isOn = true,
	},
	{
		name = "NoHints",
		icon = "🎀",
		title = "No hints",
		detail = "No arrows. You find your own way.",
		isOn = false,
	},
}
local CARD_WIDTH, CARD_HEIGHT = 250, 236
local GAP = 16

local HintsView = {}

function HintsView.new(parent: Instance, onChoose: (isOn: boolean) -> ()): HintsView
	local panel = Widgets.panel(
		"HintsPanel",
		Vector2.new(0.5, 0.5),
		UDim2.fromScale(0.5, 0.5),
		UDim2.fromOffset(CARD_WIDTH * 2 + GAP * 3, CARD_HEIGHT + 126),
		parent
	)
	panel.Visible = false
	panel.ZIndex = 8
	local title =
		Widgets.label("Title", UDim2.fromOffset(16, 14), UDim2.new(1, -32, 0, 40), panel, 28)
	title.Font = Enum.Font.FredokaOne
	title.TextXAlignment = Enum.TextXAlignment.Center
	title.Text = "How do you like to play?"

	for index, choice in CHOICES do
		local card = Instance.new("Frame")
		card.Name = choice.name
		card.Position = UDim2.fromOffset(GAP + (index - 1) * (CARD_WIDTH + GAP), 66)
		card.Size = UDim2.fromOffset(CARD_WIDTH, CARD_HEIGHT)
		card.BackgroundColor3 = Widgets.Colors.Row
		card.BorderSizePixel = 0
		card.Parent = panel
		Widgets.round(card)
		local icon =
			Widgets.label("Icon", UDim2.fromOffset(0, 12), UDim2.new(1, 0, 0, 84), card, 64)
		icon.TextXAlignment = Enum.TextXAlignment.Center
		icon.TextColor3 = Widgets.Colors.ButtonText -- emoji are tinted by the text colour
		icon.Text = choice.icon
		local detail =
			Widgets.label("Detail", UDim2.fromOffset(12, 104), UDim2.new(1, -24, 0, 56), card, 17)
		detail.TextXAlignment = Enum.TextXAlignment.Center
		detail.Text = choice.detail
		local button =
			Widgets.button("Choose", UDim2.fromOffset(16, 172), UDim2.new(1, -32, 0, 48), card, 20)
		button.Text = choice.title
		button.BackgroundColor3 = if choice.isOn then Widgets.Colors.Buy else Widgets.Colors.Button
		button.Activated:Connect(function()
			panel.Visible = false
			onChoose(choice.isOn)
		end)
	end

	local note =
		Widgets.label("Note", UDim2.new(0, 16, 1, -46), UDim2.new(1, -32, 0, 32), panel, 15)
	note.TextXAlignment = Enum.TextXAlignment.Center
	note.Text = "You can always change this with the gear in the corner."

	return {
		setOpen = function(open: boolean)
			panel.Visible = open
		end,
	}
end

return HintsView
