--!strict
-- The screen of the shop's computer: pick which customer to pack for next.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CoinIcon = require(ReplicatedStorage.Shared.CoinIcon)
local GameConfig = require(ReplicatedStorage.Shared.Config.GameConfig)
local Sweets = require(ReplicatedStorage.Shared.Config.Sweets)
local Types = require(ReplicatedStorage.Shared.Types)
local Widgets = require(script.Parent.Widgets)

export type BoardView = {
	update: ({ Types.Order }?) -> (), -- nil while packing, which also closes it
	setOpen: (boolean) -> (),
}

type Card = { frame: Frame, name: TextLabel, wish: TextLabel, pay: TextLabel, take: TextButton }

local CARD_HEIGHT = 84
local CARDS_TOP = 58

local BoardView = {}

local function buildCard(index: number, parent: Instance): Card
	local frame = Instance.new("Frame")
	frame.Name = `Offer{index}`
	frame.Position = UDim2.fromOffset(10, CARDS_TOP + (index - 1) * (CARD_HEIGHT + 8))
	frame.Size = UDim2.new(1, -20, 0, CARD_HEIGHT)
	frame.BackgroundColor3 = Widgets.Colors.Row
	frame.BorderSizePixel = 0
	frame.Parent = parent
	Widgets.round(frame)
	local width = UDim2.new(1, -96, 0, 24)
	local name = Widgets.label("Customer", UDim2.fromOffset(10, 6), width, frame, 17)
	name.Font = Enum.Font.GothamBold
	local wish = Widgets.label("Wish", UDim2.fromOffset(10, 30), width, frame, 14)
	local pay = Widgets.label("Pay", UDim2.fromOffset(38, 54), width, frame, 14)
	CoinIcon.new(frame, UDim2.fromOffset(8, 53), 26)
	pay.Font = Enum.Font.GothamBold
	local take =
		Widgets.button("Take", UDim2.new(1, -82, 0, 20), UDim2.fromOffset(72, 44), frame, 16)
	return { frame = frame, name = name, wish = wish, pay = pay, take = take }
end

function BoardView.new(parent: Instance, onTake: (string) -> ()): BoardView
	local count = GameConfig.BoardOrders
	local panel = Widgets.panel(
		"OrderBoard",
		Vector2.new(0.5, 0.5),
		UDim2.fromScale(0.5, 0.5),
		UDim2.fromOffset(420, CARDS_TOP + count * (CARD_HEIGHT + 8) + 2),
		parent
	)
	panel.Visible = false
	panel.ZIndex = 5
	Widgets.closeButton(panel)
	local title =
		Widgets.label("Title", UDim2.fromOffset(14, 8), UDim2.new(1, -80, 0, 42), panel, 24)
	title.Font = Enum.Font.GothamBold
	title.Text = "Pick an order"

	local ids: { string } = {}
	local cards: { Card } = {}
	for index = 1, count do
		local card = buildCard(index, panel)
		card.take.Activated:Connect(function()
			local id = ids[index]
			if id then
				onTake(id)
			end
		end)
		cards[index] = card
	end

	return {
		setOpen = function(open: boolean)
			panel.Visible = open
		end,
		update = function(board: { Types.Order }?)
			if not board then
				panel.Visible = false
			end
			for index, card in cards do
				local order = if board then board[index] else nil
				card.frame.Visible = order ~= nil
				ids[index] = if order then order.id else nil :: any
				if order then
					local sweet = Sweets.find(order.wish)
					local pay = GameConfig.OrderPay[order.rarity]
					card.name.Text = order.customer
					card.wish.Text = `Loves: {if sweet then sweet.name else order.wish}`
					card.pay.Text = `{order.rarity} · pays {pay}x`
					card.pay.TextColor3 = Widgets.RarityColors[order.rarity]
				end
			end
		end,
	}
end

return BoardView
