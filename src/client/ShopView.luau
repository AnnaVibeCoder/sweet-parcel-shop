--!strict
-- The shop: a wide window of picture cards that scrolls sideways, with one tab for each kind of
-- thing: Fresh deals, treats, packing looks, room lights, house paint, upgrades, helpers, pets.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local CoinIcon = require(ReplicatedStorage.Shared.CoinIcon)
local Format = require(ReplicatedStorage.Shared.Format)
local GameConfig = require(ReplicatedStorage.Shared.Config.GameConfig)
local Helpers = require(ReplicatedStorage.Shared.Config.Helpers)
local Pets = require(ReplicatedStorage.Shared.Config.Pets)
local ShopTabs = require(ReplicatedStorage.Shared.Config.ShopTabs)
local Stock = require(ReplicatedStorage.Shared.Stock)
local Styles = require(ReplicatedStorage.Shared.Config.Styles)
local Sweets = require(ReplicatedStorage.Shared.Config.Sweets)
local Types = require(ReplicatedStorage.Shared.Types)
local Unlocks = require(ReplicatedStorage.Shared.Unlocks)
local Upgrades = require(ReplicatedStorage.Shared.Config.Upgrades)
local ShopPictures = require(script.Parent.ShopPictures)
local Widgets = require(script.Parent.Widgets)

export type ShopView = {
	update: (Types.ProfileView) -> (),
	tick: () -> (), -- call about once a second, for the Fresh countdown
	openTab: (Tab) -> (),
	close: () -> (),
	currentTab: () -> Tab?, -- nil while closed
}

export type Tab = ShopTabs.Tab

-- What one card shows. price nil means it is not for sale (any more).
type Card = {
	title: string,
	detail: string,
	picture: { kind: ShopPictures.Kind, key: string, color: Types.Color? },
	rarity: Types.Rarity?,
	price: number?,
	isDeal: boolean?, -- costs less than usual right now
	button: string,
	press: (() -> ())?, -- nil makes the button look switched off
}
type Row = {
	frame: Frame,
	stroke: UIStroke,
	picture: ViewportFrame,
	rarity: TextLabel,
	deal: TextLabel,
	title: TextLabel,
	detail: TextLabel,
	button: TextButton,
	coin: ImageLabel, -- on the button, next to a price
	press: (() -> ())?,
}

local EMPTY = "The shop is getting new things. Come back soon!"
local INTROS: { [Tab]: string } = {
	Fresh = "", -- replaced by the countdown
	Treats = "New treats make every parcel worth more.",
	Packing = "Collect boxes, tissue and tape, then pick your look.",
	Room = "Choose a cozy light for your shop.",
	House = "Paint your roof and walls. Everyone in the garden can see it!",
	Upgrades = "Make your shop work better.",
	Helpers = `They earn while you play, and {GameConfig.AwayRate * 100}% for up to `
		.. `{GameConfig.AwayMinutes // 60} hours while you are away.`,
	Pets = "Roll for a cat or a dog! They earn you extra coins, and grow with every order.",
}
local TAB_OF_KIND: { [Types.StyleKind]: Tab } = {
	Box = "Packing",
	Tissue = "Packing",
	Tape = "Packing",
	Room = "Room",
	Roof = "House",
	Wall = "House",
}
local PANEL_SIZE = UDim2.fromOffset(920, 500)
local LIST_WIDTH, LIST_HEIGHT = 888, 396
local GAP = 10
local MARGIN = 3 -- around the cards, or their outlines would be cut off
-- Few cards are big, in one row. Many are small, in two.
local BIG = Vector2.new(213, 380)
local SMALL = Vector2.new(213, 185)
local MOST_BIG = 4

local DEAL = Color3.fromRGB(215, 50, 90)
local TINTS: { [string]: Color3 } = {
	Common = Color3.fromRGB(255, 255, 255),
	Rare = Color3.fromRGB(228, 238, 255),
	Legendary = Color3.fromRGB(255, 240, 205),
}
-- The cat and dog on the Pets tab, when the player has none to show.
local SAMPLE_CAT, SAMPLE_DOG = "Cat:Marmalade:Minty:Chatty:Calm", "Dog:Cocoa:Button:Cuddly:Curious"

local ShopView = {}

-- A small coloured label in a corner of a card.
local function buildTag(name: string, position: UDim2, width: number, parent: Instance): TextLabel
	local tag = Widgets.label(name, position, UDim2.fromOffset(width, 20), parent, 12)
	tag.BackgroundTransparency = 0
	tag.TextColor3 = Widgets.Colors.ButtonText
	tag.Font = Enum.Font.GothamBold
	tag.TextXAlignment = Enum.TextXAlignment.Center
	tag.ZIndex = 2
	Widgets.round(tag)
	return tag
end

-- Works for big and small cards: the picture gets the room that the words leave.
local function buildRow(index: number, parent: Instance): Row
	local frame = Instance.new("Frame")
	frame.Name = `Row{index}`
	frame.LayoutOrder = index
	frame.BorderSizePixel = 0
	frame.Parent = parent
	Widgets.round(frame)
	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 2
	stroke.Transparency = 0.45
	stroke.Parent = frame

	local picture = ShopPictures.new(UDim2.fromOffset(8, 10), UDim2.new(1, -16, 1, -112), frame)
	local title =
		Widgets.label("Title", UDim2.new(0, 6, 1, -102), UDim2.new(1, -12, 0, 22), frame, 15)
	title.Font = Enum.Font.GothamBold
	title.TextXAlignment = Enum.TextXAlignment.Center
	local detail =
		Widgets.label("Detail", UDim2.new(0, 8, 1, -80), UDim2.new(1, -16, 0, 30), frame, 12)
	detail.TextXAlignment = Enum.TextXAlignment.Center
	local button =
		Widgets.button("Button", UDim2.new(0, 10, 1, -46), UDim2.new(1, -20, 0, 36), frame, 16)
	local deal = buildTag("Deal", UDim2.new(1, -54, 0, 8), 46, frame)
	deal.BackgroundColor3 = DEAL
	deal.Text = `-{GameConfig.FreshDiscount * 100}%`

	local row: Row = {
		frame = frame,
		stroke = stroke,
		picture = picture,
		rarity = buildTag("Rarity", UDim2.fromOffset(8, 8), 76, frame),
		deal = deal,
		title = title,
		detail = detail,
		button = button,
		coin = CoinIcon.new(button, UDim2.fromOffset(8, 4), 28),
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

local function showCard(row: Row, card: Card, isBig: boolean)
	local rarity = card.rarity
	local color = Widgets.RarityColors[rarity or "Common"]
	row.frame.Visible = true
	row.frame.BackgroundColor3 = TINTS[rarity or "Common"]
	row.stroke.Color = color
	row.rarity.Visible = rarity ~= nil
	row.rarity.Text = rarity or ""
	row.rarity.BackgroundColor3 = color
	row.deal.Visible = card.isDeal == true
	local picture = card.picture
	ShopPictures.show(row.picture, isBig, picture.kind, picture.key, picture.color)
	row.title.Text = card.title
	row.detail.Text = card.detail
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
	onEquip: (string) -> (),
	onPets: () -> ()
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
	local tabBar = Instance.new("Frame")
	tabBar.Name = "TabBar"
	tabBar.Position = UDim2.fromOffset(16, 12)
	tabBar.Size = UDim2.fromOffset(#ShopTabs * 79 + 6, 44)
	tabBar.Visible = #ShopTabs > 0
	tabBar.BackgroundColor3 = Widgets.Colors.Row
	tabBar.BorderSizePixel = 0
	tabBar.Parent = panel
	Widgets.round(tabBar)
	local purse = Instance.new("Frame")
	purse.Name = "Purse"
	purse.Position = UDim2.fromOffset(700, 12)
	purse.Size = UDim2.fromOffset(148, 44)
	purse.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
	purse.BorderSizePixel = 0
	purse.Parent = panel
	Widgets.round(purse)
	CoinIcon.new(purse, UDim2.fromOffset(6, 4), 36)
	local balance =
		Widgets.label("Balance", UDim2.fromOffset(46, 0), UDim2.new(1, -56, 1, 0), purse, 20)
	balance.Font = Enum.Font.GothamBlack
	balance.TextXAlignment = Enum.TextXAlignment.Center
	Widgets.closeButton(panel)
	local intro =
		Widgets.label("Intro", UDim2.fromOffset(20, 64), UDim2.new(1, -40, 0, 24), panel, 15)
	intro.Font = Enum.Font.GothamBold

	local list = Instance.new("ScrollingFrame")
	list.Name = "List"
	list.Position = UDim2.fromOffset(16, 94)
	list.Size = UDim2.fromOffset(LIST_WIDTH, LIST_HEIGHT)
	list.ScrollingDirection = Enum.ScrollingDirection.X
	list.BackgroundTransparency = 1
	list.BorderSizePixel = 0
	list.ScrollBarThickness = 6
	list.ScrollBarImageColor3 = Widgets.Colors.Button
	list.Parent = panel
	local padding = Instance.new("UIPadding")
	padding.PaddingLeft = UDim.new(0, MARGIN)
	padding.PaddingTop = UDim.new(0, MARGIN)
	padding.Parent = list
	local grid = Instance.new("UIGridLayout")
	grid.FillDirection = Enum.FillDirection.Vertical
	grid.CellPadding = UDim2.fromOffset(GAP, GAP)
	grid.SortOrder = Enum.SortOrder.LayoutOrder
	grid.Parent = list

	local function scroll(direction: number)
		local shown = list.AbsoluteWindowSize.X
		local furthest = math.max(0, list.AbsoluteCanvasSize.X - shown)
		local x = math.clamp(list.CanvasPosition.X + direction * shown * 0.8, 0, furthest)
		local goal = { CanvasPosition = Vector2.new(x, 0) }
		TweenService:Create(list, TweenInfo.new(0.3), goal):Play()
	end
	local arrows: { TextButton } = {}
	for _, setup in
		{
			{ name = "Previous", text = "<", x = -18, direction = -1 },
			{ name = "Next", text = ">", x = 898, direction = 1 },
		}
	do
		local arrow = Widgets.button(
			setup.name,
			UDim2.fromOffset(setup.x, 270),
			UDim2.fromOffset(40, 40),
			panel,
			20
		)
		arrow.Text = setup.text
		arrow.ZIndex = 3
		arrow.Activated:Connect(function()
			scroll(setup.direction)
		end)
		table.insert(arrows, arrow)
	end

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
			picture = { kind = "Sweet", key = sweet.key, color = sweet.color },
			rarity = sweet.rarity,
			price = if owned then nil else price,
			isDeal = not owned and price < sweet.price,
			button = if owned then "Unlocked" else text,
			press = if owned then nil else press,
		}
	end

	local function styleCard(style: Styles.Style, own: Types.ProfileView): Card
		local card: Card = {
			title = style.name,
			detail = if style.kind == "Room" then "room light" else string.lower(style.kind),
			picture = { kind = style.kind, key = style.key, color = style.color },
			rarity = style.rarity,
			price = nil,
			button = "Using",
			press = nil,
		}
		if not Styles.isOwned(style, own.styles) then
			local price = Stock.price("Style", style.key, style.price, now())
			card.price = price
			card.isDeal = price < style.price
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
			picture = { kind = "Upgrade", key = upgrade.key },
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
		local left = Unlocks.ordersLeft("Helpers", own)
		if left > 0 then
			text, press = `After {Unlocks.more(left)}`, nil
		end
		return {
			title = helper.name,
			detail = `+{helper.perMinute} coins a minute`,
			picture = { kind = "Helper", key = helper.key, color = helper.color },
			rarity = helper.rarity,
			price = if isHired or left > 0 then nil else helper.price,
			button = if isHired then "Hired" else text,
			press = if isHired then nil else press,
		}
	end

	-- The player's own pet, if any, then a cat and a dog. All of them open the pet screen, which
	-- shows the chances before anything is rolled.
	local function petCards(own: Types.ProfileView): { Card }
		local cards: { Card } = {}
		local function add(title: string, detail: string, look: string, button: string)
			table.insert(cards, {
				title = title,
				detail = detail,
				picture = { kind = "Pet", key = look },
				rarity = nil,
				price = nil,
				button = button,
				press = onPets,
			})
		end
		if Pets.read(own.petLook) then
			local percent = math.round(Pets.bonus(own.petLook, own.petOrders) * 100)
			add(own.petName, `Your pet · +{percent}% coins`, own.petLook, "See your pet")
		end
		local looks = `{#Pets.Coats} coats and {#Pets.Eyes} kinds of eyes`
		add("Cats", `Half of all rolls. {looks}`, SAMPLE_CAT, "Roll a pet")
		add("Dogs", `Half of all rolls. {looks}`, SAMPLE_DOG, "Roll a pet")
		return cards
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
		elseif tab == "Pets" then
			return petCards(own)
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
		if #ShopTabs == 0 then
			return EMPTY
		end
		if tab ~= "Fresh" then
			return INTROS[tab]
		end
		local left = Stock.secondsLeft(now())
		local time = string.format("%d:%02d", left // 60, left % 60)
		return `{GameConfig.FreshDiscount * 100}% off! New finds in {time}`
	end

	local function render()
		for name, button in tabButtons do
			local isOpen = name == tab
			button.BackgroundTransparency = if isOpen then 0 else 1
			button.TextColor3 = if isOpen then Widgets.Colors.ButtonText else Widgets.Colors.Text
		end
		intro.Text = introText()
		local own = profile
		if not own then
			return
		end
		balance.Text = Format.short(own.coins)
		local cards = if #ShopTabs == 0 then {} else cardsFor(own)
		local isBig = #cards <= MOST_BIG
		local size = if isBig then BIG else SMALL
		grid.CellSize = UDim2.fromOffset(size.X, size.Y)
		for index, card in cards do
			local row = rows[index] or buildRow(index, list)
			rows[index] = row
			showCard(row, card, isBig)
		end
		for index = #cards + 1, #rows do
			rows[index].frame.Visible = false
		end
		local columns = if isBig then #cards else math.ceil(#cards / 2)
		local width = columns * (size.X + GAP) - GAP + MARGIN * 2
		list.CanvasSize = UDim2.fromOffset(width, 0)
		local fits = width <= LIST_WIDTH
		grid.HorizontalAlignment = if fits
			then Enum.HorizontalAlignment.Center
			else Enum.HorizontalAlignment.Left
		for _, arrow in arrows do
			arrow.Visible = not fits
		end
	end

	local function openTab(name: Tab)
		tab = name
		list.CanvasPosition = Vector2.zero
		panel.Visible = true
		render()
	end

	for index, name in ShopTabs do
		local button = Widgets.button(
			name,
			UDim2.fromOffset(20 + (index - 1) * 79, 16),
			UDim2.fromOffset(77, 36),
			panel,
			14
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
