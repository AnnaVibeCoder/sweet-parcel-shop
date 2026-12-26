--!strict
-- The shop: Fresh deals, treats, packing looks, room lights, upgrades.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CoinIcon = require(ReplicatedStorage.Shared.CoinIcon)
local GameConfig = require(ReplicatedStorage.Shared.Config.GameConfig)
local Helpers = require(ReplicatedStorage.Shared.Config.Helpers)
local Stock = require(ReplicatedStorage.Shared.Stock)
local Styles = require(ReplicatedStorage.Shared.Config.Styles)
local Sweets = require(ReplicatedStorage.Shared.Config.Sweets)
local Types = require(ReplicatedStorage.Shared.Types)
local Upgrades = require(ReplicatedStorage.Shared.Config.Upgrades)
local Widgets = require(script.Parent.Widgets)

export type ShopView = {
	update: (Types.ProfileView) -> (),
	tick: () -> (), -- call about once a second, for the Fresh countdown
	openTab: (Tab) -> (),
	close: () -> (),
	currentTab: () -> Tab?, -- nil while closed
}

export type Tab = "Fresh" | "Treats" | "Packing" | "Room" | "House" | "Upgrades" | "Helpers"

-- What one row shows. price nil means it is not for sale (any more).
type Card = {
	title: string,
	detail: string,
	color: Types.Color?,
	rarity: Types.Rarity?,
	price: number?,
	button: string,
	press: (() -> ())?, -- nil makes the button look switched off
}
type Row = {
	frame: Frame,
	swatch: Frame,
	title: TextLabel,
	detail: TextLabel,
	button: TextButton,
	coin: ImageLabel, -- on the button, next to a price
	press: (() -> ())?,
}

local TABS: { Tab } = { "Fresh", "Treats", "Packing", "Room", "House", "Upgrades", "Helpers" }
local INTROS: { [Tab]: string } = {
	Fresh = "", -- replaced by the countdown
	Treats = "New treats make every parcel worth more.",
	Packing = "Collect boxes, tissue and tape, then pick your look.",
	Room = "Choose a cozy light for your shop.",
	House = "Paint your roof and walls. Everyone in the garden can see it!",
	Upgrades = "Make your shop work better.",
	Helpers = `They earn while you play, and {GameConfig.AwayRate * 100}% for up to `
		.. `{GameConfig.AwayMinutes // 60} hours while you are away.`,
}
local TAB_OF_KIND: { [Types.StyleKind]: Tab } = {
	Box = "Packing",
	Tissue = "Packing",
	Tape = "Packing",
	Room = "Room",
	Roof = "House",
	Wall = "House",
}
local ROW_HEIGHT = 62
local ROW_GAP = 8
local PANEL_SIZE = UDim2.fromOffset(560, 480)

local ShopView = {}

local function buildRow(index: number, parent: Instance): Row
	local frame = Instance.new("Frame")
	frame.Name = `Row{index}`
	frame.LayoutOrder = index
	frame.Size = UDim2.new(1, -14, 0, ROW_HEIGHT)
	frame.BackgroundColor3 = Widgets.Colors.Row
	frame.BorderSizePixel = 0
	frame.Parent = parent
	Widgets.round(frame)

	local swatch = Instance.new("Frame")
	swatch.Name = "Swatch"
	swatch.Position = UDim2.fromOffset(10, 11)
	swatch.Size = UDim2.fromOffset(40, 40)
	swatch.BorderSizePixel = 0
	swatch.Parent = frame
	Widgets.round(swatch)

	local title =
		Widgets.label("Title", UDim2.fromOffset(62, 6), UDim2.new(1, -212, 0, 26), frame, 18)
	title.Font = Enum.Font.GothamBold
	local detail =
		Widgets.label("Detail", UDim2.fromOffset(62, 32), UDim2.new(1, -212, 0, 22), frame, 14)
	local button =
		Widgets.button("Button", UDim2.new(1, -140, 0, 10), UDim2.new(0, 130, 1, -20), frame, 16)

	local row: Row = {
		frame = frame,
		swatch = swatch,
		title = title,
		detail = detail,
		button = button,
		coin = CoinIcon.new(button, UDim2.fromOffset(14, 5), 32),
		press = nil,
	}
	button.Activated:Connect(function()
		local press = row.press
		if press then
			row.press = nil -- until the server answers
			Widgets.setEnabled(button, false)
			press()
		end
	end)
	return row
end

local function showCard(row: Row, card: Card)
	local color = card.color
	row.frame.Visible = true
	row.swatch.Visible = color ~= nil
	if color then
		row.swatch.BackgroundColor3 = Color3.fromRGB(color[1], color[2], color[3])
	end
	row.title.Text = card.title
	row.detail.Text = if card.rarity then `{card.rarity} · {card.detail}` else card.detail
	row.detail.TextColor3 = if card.rarity
		then Widgets.RarityColors[card.rarity]
		else Widgets.Colors.Text
	row.button.Text = card.button
	row.press = card.press
	local isSale = card.price ~= nil
	row.coin.Visible = isSale
	Widgets.setEnabled(
		row.button,
		card.press ~= nil,
		if isSale then Widgets.Colors.Buy else Widgets.Colors.Button
	)
end

-- now must follow the server's clock, or Fresh deals would not match.
function ShopView.new(
	parent: Instance,
	now: () -> number,
	onBuy: (Types.BuyRequest) -> (),
	onEquip: (string) -> ()
): ShopView
	local panel = Widgets.panel(
		"ShopPanel",
		Vector2.new(0.5, 0.5),
		UDim2.fromScale(0.5, 0.5),
		PANEL_SIZE,
		parent
	)
	panel.Visible = false
	panel.ZIndex = 5
	local heading =
		Widgets.label("Heading", UDim2.fromOffset(16, 8), UDim2.new(1, -80, 0, 40), panel, 24)
	heading.Font = Enum.Font.GothamBold
	heading.Text = "Shop"
	Widgets.closeButton(panel)
	local intro =
		Widgets.label("Intro", UDim2.fromOffset(16, 98), UDim2.new(1, -32, 0, 26), panel, 15)

	local list = Instance.new("ScrollingFrame")
	list.Name = "List"
	list.Position = UDim2.fromOffset(14, 130)
	list.Size = UDim2.new(1, -28, 1, -142)
	list.BackgroundTransparency = 1
	list.BorderSizePixel = 0
	list.ScrollBarThickness = 8
	list.ScrollBarImageColor3 = Widgets.Colors.Button
	list.Parent = panel
	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, ROW_GAP)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = list

	local rows: { Row } = {}
	local tabButtons: { [string]: TextButton } = {}
	local tab: Tab = "Fresh"
	local profile: Types.ProfileView? = nil

	-- shownPrice is the price on the button; the server refuses to charge more.
	local function saleButton(
		kind: Types.BuyKind,
		key: string,
		shownPrice: number,
		money: number
	): (string, (() -> ())?)
		local press = if money >= shownPrice
			then function()
				onBuy({ kind = kind, key = key, price = shownPrice })
			end
			else nil
		return tostring(shownPrice), press
	end

	local function sweetCard(sweet: Sweets.Sweet, own: Types.ProfileView): Card
		local owned = Sweets.isUnlocked(sweet, own.sweets)
		local price = Stock.price("Sweet", sweet.key, sweet.price, now())
		local text, press = saleButton("Sweet", sweet.key, price, own.coins)
		return {
			title = sweet.name,
			detail = `worth {sweet.value} coins`,
			color = sweet.color,
			rarity = sweet.rarity,
			price = if owned then nil else price,
			button = if owned then "Unlocked" else text,
			press = if owned then nil else press,
		}
	end

	local function styleCard(style: Styles.Style, own: Types.ProfileView): Card
		local card: Card = {
			title = style.name,
			detail = if style.kind == "Room" then "room light" else string.lower(style.kind),
			color = style.color,
			rarity = style.rarity,
			price = nil,
			button = "Using",
			press = nil,
		}
		if not Styles.isOwned(style, own.styles) then
			local price = Stock.price("Style", style.key, style.price, now())
			card.price = price
			card.button, card.press = saleButton("Style", style.key, price, own.coins)
		elseif Styles.equipped(style.kind, own.equipped) ~= style then
			card.button = "Use"
			card.press = function()
				onEquip(style.key)
			end
		end
		return card
	end

	local function upgradeCard(upgrade: Upgrades.Upgrade, own: Types.ProfileView): Card
		local level = own.levels[upgrade.key] or 0
		local price = upgrade.prices[level + 1]
		local card: Card = {
			title = upgrade.name,
			detail = `{upgrade.description} (level {level}/{#upgrade.prices})`,
			color = nil,
			rarity = nil,
			price = price,
			button = "Maxed",
			press = nil,
		}
		if price then
			card.button, card.press = saleButton("Upgrade", upgrade.key, price, own.coins)
		end
		return card
	end

	local function helperCard(helper: Helpers.Helper, own: Types.ProfileView): Card
		local isHired = own.helpers[helper.key] == true
		local text, press = saleButton("Helper", helper.key, helper.price, own.coins)
		return {
			title = helper.name,
			detail = `+{helper.perMinute} coins a minute`,
			color = helper.color,
			rarity = helper.rarity,
			price = if isHired then nil else helper.price,
			button = if isHired then "Hired" else text,
			press = if isHired then nil else press,
		}
	end

	local function cardsFor(own: Types.ProfileView): { Card }
		local cards: { Card } = {}
		if tab == "Fresh" then
			for _, offer in Stock.offers(Stock.period(now())) do
				local sweet = Sweets.find(offer.key)
				local style = Styles.find(offer.key)
				if offer.kind == "Sweet" and sweet then
					table.insert(cards, sweetCard(sweet, own))
				elseif style then
					table.insert(cards, styleCard(style, own))
				end
			end
		elseif tab == "Treats" then
			for _, sweet in Sweets.List do
				table.insert(cards, sweetCard(sweet, own))
			end
		elseif tab == "Helpers" then
			for _, helper in Helpers.List do
				table.insert(cards, helperCard(helper, own))
			end
		elseif tab == "Upgrades" then
			for _, upgrade in Upgrades.List do
				table.insert(cards, upgradeCard(upgrade, own))
			end
		else
			for _, style in Styles.List do
				if TAB_OF_KIND[style.kind] == tab then
					table.insert(cards, styleCard(style, own))
				end
			end
		end
		return cards
	end

	local function introText(): string
		if tab ~= "Fresh" then
			return INTROS[tab]
		end
		local left = Stock.secondsLeft(now())
		local time = string.format("%d:%02d", left // 60, left % 60)
		return `{GameConfig.FreshDiscount * 100}% off! New finds in {time}`
	end

	local function render()
		for name, button in tabButtons do
			button.BackgroundColor3 = if name == tab
				then Widgets.Colors.Button
				else Widgets.Colors.Disabled
		end
		intro.Text = introText()
		local own = profile
		if not own then
			return
		end
		local cards = cardsFor(own)
		for index, card in cards do
			local row = rows[index] or buildRow(index, list)
			rows[index] = row
			showCard(row, card)
		end
		for index = #cards + 1, #rows do
			rows[index].frame.Visible = false
		end
		list.CanvasSize = UDim2.fromOffset(0, #cards * (ROW_HEIGHT + ROW_GAP))
	end

	local function openTab(name: Tab)
		tab = name
		list.CanvasPosition = Vector2.zero
		panel.Visible = true
		render()
	end

	for index, name in TABS do
		local button = Widgets.button(
			name,
			UDim2.fromOffset(14 + (index - 1) * 76, 54),
			UDim2.fromOffset(73, 36),
			panel,
			13
		)
		tabButtons[name] = button
		button.Activated:Connect(function()
			openTab(name)
		end)
	end
	render()

	local shownPeriod = Stock.period(now())
	return {
		update = function(own: Types.ProfileView)
			profile = own
			render()
		end,
		openTab = openTab,
		close = function()
			panel.Visible = false
		end,
		currentTab = function(): Tab?
			return if panel.Visible then tab else nil
		end,
		tick = function()
			if not panel.Visible then
				return
			end
			-- Redrawing everything would wake buttons that are waiting for the server.
			intro.Text = introText()
			local period = Stock.period(now())
			if period ~= shownPeriod then
				shownPeriod = period
				render()
			end
		end,
	}
end

return ShopView
