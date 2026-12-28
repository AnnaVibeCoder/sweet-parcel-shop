--!strict
-- The tutorial: says what to do next until the first parcel is shipped. It can be skipped.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local OrderLogic = require(ReplicatedStorage.Shared.OrderLogic)
local Types = require(ReplicatedStorage.Shared.Types)
local Widgets = require(script.Parent.Widgets)

export type TutorialView = {
	setOpen: (boolean) -> (),
	update: (Types.Order?, hands: number) -> (),
}

local STEPS = 7
local NUMBERS: { [Types.Stage]: number } =
	{ Scoop = 2, Gather = 3, Tissue = 4, Tape = 5, Label = 6, Post = 7, Done = 7 }

local TutorialView = {}

-- What to do next, and which step that is.
function TutorialView.describe(order: Types.Order?, hands: number): (string, number)
	if not order then
		return "Follow the arrow to the computer and press E to take an order.", 1
	end
	local text
	if order.stage == "Scoop" then
		text = "Go to the big cup and press E to scoop the beads."
	elseif order.stage == "Gather" then
		local found = 0
		for _, candy in order.candies do
			found += if candy.packed or candy.held then 1 else 0
		end
		text = if OrderLogic.mustPutDown(order, hands)
			then "Carry them to the packing table and press E."
			else `Each bead is a treat! Click the one under the arrow. {found} / {#order.candies}`
	elseif order.stage == "Tissue" then
		text = "Go to the packing table and press E. Pick a paper you like!"
	elseif order.stage == "Tape" then
		text = "Press E at the packing table and pick a tape."
	elseif order.stage == "Label" then
		text = `Press E at the packing table and pick the label for {order.customer}.`
	elseif order.stage == "Post" then
		text = "Carry the parcel outside and post it in the mailbox!"
	else
		text = "Your first parcel is on its way!"
	end
	return text, NUMBERS[order.stage]
end

function TutorialView.new(parent: Instance, onSkip: () -> ()): TutorialView
	local banner = Widgets.panel(
		"Tutorial",
		Vector2.new(0.5, 1),
		UDim2.new(0.5, 0, 1, -14),
		UDim2.fromOffset(600, 66),
		parent
	)
	banner.Visible = false
	local stroke = Instance.new("UIStroke")
	stroke.Color = Widgets.Colors.Button
	stroke.Thickness = 3
	stroke.Parent = banner
	local step =
		Widgets.label("Step", UDim2.fromOffset(16, 7), UDim2.new(1, -32, 0, 18), banner, 13)
	step.Font = Enum.Font.GothamBold
	step.TextColor3 = Widgets.Colors.Button
	step.TextXAlignment = Enum.TextXAlignment.Center
	local text =
		Widgets.label("Text", UDim2.fromOffset(16, 26), UDim2.new(1, -32, 0, 32), banner, 18)
	text.Font = Enum.Font.GothamBold
	text.TextXAlignment = Enum.TextXAlignment.Center

	-- Left of the gear, see SettingsView.
	local skipPanel = Widgets.panel(
		"Skip",
		Vector2.new(1, 0),
		UDim2.new(1, -66, 0, 12),
		UDim2.fromOffset(150, 44),
		parent
	)
	skipPanel.Visible = false
	local skip = Widgets.button("Button", UDim2.new(), UDim2.fromScale(1, 1), skipPanel, 17)
	skip.Text = "Skip tutorial"
	skip.BackgroundColor3 = Widgets.Colors.Panel
	skip.TextColor3 = Widgets.Colors.Text
	skip.Activated:Connect(onSkip)

	local function update(order: Types.Order?, hands: number)
		local words, number = TutorialView.describe(order, hands)
		text.Text = words
		step.Text = `Step {number} of {STEPS}`
	end
	update(nil, 1)

	return {
		setOpen = function(open: boolean)
			banner.Visible = open
			skipPanel.Visible = open
		end,
		update = update,
	}
end

return TutorialView
