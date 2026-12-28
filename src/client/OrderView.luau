--!strict
-- The order card: who it is for, what to do next, and the scooped beads.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local OrderLogic = require(ReplicatedStorage.Shared.OrderLogic)
local Sweets = require(ReplicatedStorage.Shared.Config.Sweets)
local Types = require(ReplicatedStorage.Shared.Types)
local Widgets = require(script.Parent.Widgets)

export type OrderView = { update: (Types.OrderUpdate) -> () }

local INSTRUCTIONS: { [Types.Stage]: string } = {
	Scoop = "Press E at the big cup of beads.",
	Gather = "Click the matching treats on the shelves.",
	Tissue = "Click the box to tuck in the tissue.",
	Tape = "Click the box to tape it shut.",
	Label = "Pick the right address label.",
	Done = "On its way!",
}
local CARD_WIDTH = 330
local WAITING_HEIGHT = 74
local ROW_HEIGHT = 34
local ROWS_TOP = 160
local MAX_ROWS = 6
local LABEL_CHOICES = 3

type Row = { frame: Frame, dot: Frame, text: TextLabel, swap: TextButton }

local OrderView = {}

local function sweetName(key: string): string
	local sweet = Sweets.find(key)
	return if sweet then sweet.name else key
end

local function buildRow(index: number, parent: Instance, onSwap: (number) -> ()): Row
	local frame = Instance.new("Frame")
	frame.Name = `Candy{index}`
	frame.Position = UDim2.fromOffset(12, ROWS_TOP + (index - 1) * ROW_HEIGHT)
	frame.Size = UDim2.new(1, -24, 0, ROW_HEIGHT - 4)
	frame.BackgroundColor3 = Widgets.Colors.Row
	frame.BorderSizePixel = 0
	frame.Parent = parent
	Widgets.round(frame)

	local dot = Instance.new("Frame")
	dot.Name = "Dot"
	dot.Position = UDim2.fromOffset(6, 5)
	dot.Size = UDim2.fromOffset(20, 20)
	dot.BorderSizePixel = 0
	dot.Parent = frame
	Widgets.round(dot)

	local text = Widgets.label("Text", UDim2.fromOffset(34, 0), UDim2.new(1, -100, 1, 0), frame, 15)
	local swap = Widgets.button("Swap", UDim2.new(1, -62, 0, 2), UDim2.new(0, 60, 1, -4), frame, 14)
	swap.Activated:Connect(function()
		onSwap(index)
	end)
	return { frame = frame, dot = dot, text = text, swap = swap }
end

local function updateRow(row: Row, candy: Types.Candy?, canSwap: boolean)
	row.frame.Visible = candy ~= nil
	if not candy then
		return
	end
	local sweet = Sweets.find(candy.key)
	if sweet then
		row.dot.BackgroundColor3 = Color3.fromRGB(sweet.color[1], sweet.color[2], sweet.color[3])
	end
	local prefix = if candy.packed then "✓ " else ""
	local suffix = if candy.golden then " ★" else ""
	row.text.Text = prefix .. sweetName(candy.key) .. suffix
	row.text.TextTransparency = if candy.packed then 0.4 else 0
	row.swap.Visible = canSwap
end

function OrderView.new(parent: Instance, onSwap: (number) -> (), onLabel: (string) -> ()): OrderView
	local card = Widgets.panel(
		"OrderCard",
		Vector2.new(1, 0), -- the chat window owns the left side
		UDim2.new(1, -12, 0, 66), -- under the gear
		UDim2.fromOffset(CARD_WIDTH, ROWS_TOP),
		parent
	)
	card.Visible = false

	local width = UDim2.new(1, -24, 0, 26)
	local customer = Widgets.label("Customer", UDim2.fromOffset(12, 10), width, card, 20)
	customer.Font = Enum.Font.GothamBold
	local wish = Widgets.label("Wish", UDim2.fromOffset(12, 38), width, card, 15)
	local streak = Widgets.label("Streak", UDim2.fromOffset(12, 64), width, card, 15)
	local step = Widgets.label("Step", UDim2.fromOffset(12, 94), UDim2.new(1, -24, 0, 56), card, 18)
	step.Font = Enum.Font.GothamBold

	local rows: { Row } = {}
	for index = 1, MAX_ROWS do
		rows[index] = buildRow(index, card, onSwap)
	end

	local labels = Widgets.panel(
		"Labels",
		Vector2.new(0.5, 1),
		UDim2.new(0.5, 0, 1, -90),
		UDim2.fromOffset(560, 64),
		parent
	)
	labels.Visible = false
	local labelButtons: { TextButton } = {}
	for index = 1, LABEL_CHOICES do
		local button = Widgets.button(
			`Label{index}`,
			UDim2.fromOffset(10 + (index - 1) * 182, 10),
			UDim2.fromOffset(176, 44),
			labels,
			16
		)
		button.Activated:Connect(function()
			onLabel(button.Text)
		end)
		labelButtons[index] = button
	end

	local function update(state: Types.OrderUpdate)
		local order = state.order
		if not order then
			card.Visible = true
			card.Size = UDim2.fromOffset(CARD_WIDTH, WAITING_HEIGHT)
			customer.Text = "Ready for an order?"
			wish.Text = "Press E at the computer."
			streak.Text = ""
			step.Text = ""
			for _, row in rows do
				row.frame.Visible = false
			end
			labels.Visible = false
			return
		end
		local canSwap = OrderLogic.canSwap(order)
		-- Packed candies are done with; hiding them keeps the box in view on narrow screens.
		local candies = if order.stage == "Gather" then order.candies else {}
		card.Visible = true
		card.Size = UDim2.fromOffset(CARD_WIDTH, ROWS_TOP + #candies * ROW_HEIGHT + 4)
		customer.Text = `Parcel for {order.customer}`
		wish.Text = `Loves: {sweetName(order.wish)} (+50% each)`
		streak.Text = `{order.rarity} order · perfect streak: {state.streak}`
		streak.TextColor3 = Widgets.RarityColors[order.rarity]
		step.Text = INSTRUCTIONS[order.stage]
			.. (if canSwap then ` Swaps left: {order.swapsLeft}` else "")
		for index, row in rows do
			updateRow(row, candies[index], canSwap)
		end
		labels.Visible = order.stage == "Label"
		for index, button in labelButtons do
			button.Text = order.addresses[index] or ""
		end
	end

	return { update = update }
end

return OrderView
