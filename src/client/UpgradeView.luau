--!strict
-- The Upgrades window: Hands, Income, Helper and Studio. Every card shows what the player has
-- now and what they would get. Along the bottom are the levels of the Studio, with a gift at each;
-- the bar fills up with the coins for the next one. The first time, it points at what to buy.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CoinIcon = require(ReplicatedStorage.Shared.CoinIcon)
local Format = require(ReplicatedStorage.Shared.Format)
local Helpers = require(ReplicatedStorage.Shared.Config.Helpers)
local Types = require(ReplicatedStorage.Shared.Types)
local Unlocks = require(ReplicatedStorage.Shared.Unlocks)
local Upgrades = require(ReplicatedStorage.Shared.Config.Upgrades)
local ShopPictures = require(script.Parent.ShopPictures)
local Widgets = require(script.Parent.Widgets)

export type UpgradeView = {
	update: (Types.ProfileView) -> (),
	setOpen: (boolean) -> (),
	isOpen: () -> boolean,
}
export type Name = "Hands" | "Income" | "Helper" | "Studio"

-- What one card shows. price nil means there is nothing to buy (yet), and note says why.
export type Card = {
	name: Name,
	change: string, -- "3 → 4 treats in hand"
	level: number,
	picture: { key: string, color: Types.Color? },
	verb: string, -- on the button, before the price
	price: number?,
	note: string,
	request: Types.BuyRequest?,
}
type Slot = {
	frame: Frame,
	picture: ViewportFrame,
	change: TextLabel,
	level: TextLabel,
	button: TextButton,
	stroke: UIStroke,
	verb: TextLabel,
	price: TextLabel,
	coin: ImageLabel,
	shade: Frame,
	request: Types.BuyRequest?,
}
type Step = { circle: TextLabel, gift: TextLabel, free: TextLabel, name: TextLabel }

local CARD_WIDTH, CARD_HEIGHT, GAP = 196, 316, 12
local MARGIN = 20
local CARDS = 4
local WIDTH = MARGIN * 2 + CARDS * (CARD_WIDTH + GAP) - GAP
local BAR_TOP = 70 + CARD_HEIGHT + 12
local BAR_HEIGHT = 84
local LEVELS = #Upgrades.Studios
local ARROW = "→"
local WHITE = Color3.fromRGB(255, 255, 255)
local INK = Color3.fromRGB(60, 30, 75)
local GREEN = Color3.fromRGB(70, 200, 120)
local RED = Color3.fromRGB(205, 45, 85)
local PALE = Color3.fromRGB(238, 232, 238)
local GOLD = Color3.fromRGB(240, 165, 45)
local TRACK = Color3.fromRGB(236, 220, 230)
local FILL = Color3.fromRGB(250, 165, 185)
local TINTS: { [string]: Color3 } = {
	Hands = Color3.fromRGB(255, 236, 242),
	Income = Color3.fromRGB(255, 246, 220),
	Helper = Color3.fromRGB(234, 232, 255),
	Studio = Color3.fromRGB(250, 236, 226),
}

local UpgradeView = {}

local function upgradeCard(key: Upgrades.Key, change: string, verb: string, levels: any): Card
	local price = Upgrades.nextPrice(key, levels)
	local isCapped = Upgrades.mustExpand(key, levels)
	local shown = if isCapped then nil else price
	return {
		name = key,
		change = change,
		level = Upgrades.level(key, levels),
		picture = { key = key },
		verb = verb,
		price = shown,
		note = if price then "Expand first" else "Maxed",
		request = if shown then { kind = "Upgrade", key = key, price = shown } else nil,
	}
end

-- Helpers are hired one after another, from the first in the list to the last.
local function helperCard(own: Types.ProfileView): Card
	local nextHelper: Helpers.Helper? = nil
	for _, helper in Helpers.List do
		if not own.helpers[helper.key] and not nextHelper then
			nextHelper = helper
		end
	end
	local hired = Helpers.hired(own.helpers)
	local pay = Upgrades.pay(own.levels)
	local now = Helpers.perMinute(own.helpers) * pay
	local left = Unlocks.ordersLeft("Helpers", own)
	local isCapped = Upgrades.mustExpandToHire(hired, own.levels)
	local price = if nextHelper and left == 0 and not isCapped then nextHelper.price else nil
	local shown = nextHelper or Helpers.List[#Helpers.List]
	return {
		name = "Helper",
		change = if nextHelper
			then `{now} {ARROW} {now + nextHelper.perMinute * pay} coins / min`
			else `{now} coins / min`,
		level = hired + 1,
		picture = { key = shown.key, color = shown.color },
		verb = "Hire",
		price = price,
		note = if left > 0
			then Unlocks.more(left)
			elseif nextHelper then "Expand first"
			else "All hired",
		request = if price then { kind = "Helper", key = shown.key, price = price } else nil,
	}
end

function UpgradeView.cards(own: Types.ProfileView): { Card }
	local levels = own.levels
	local function change(now: string, after: string?, unit: string): string
		return if after then `{now} {ARROW} {after}{unit}` else `{now}{unit}`
	end
	local hands, moreHands = Upgrades.hands(levels), Upgrades.nextHands(levels)
	local pay, morePay = Upgrades.pay(levels), Upgrades.nextPay(levels)
	local studio = Upgrades.level("Studio", levels)
	local bigger = Upgrades.Studios[studio + 1]
	return {
		upgradeCard(
			"Hands",
			change(
				tostring(hands),
				if moreHands then tostring(moreHands) else nil,
				" treats in hand"
			),
			"Upgrade",
			levels
		),
		upgradeCard(
			"Income",
			"Pay " .. change(`×{pay}`, if morePay then `×{morePay}` else nil, ""),
			"Upgrade",
			levels
		),
		helperCard(own),
		upgradeCard(
			"Studio",
			if bigger then bigger.perks else "The best studio there is!",
			"Expand",
			levels
		),
	}
end

-- How many of the cards the player can pay for right now.
function UpgradeView.affordable(own: Types.ProfileView): number
	local count = 0
	for _, card in UpgradeView.cards(own) do
		count += if card.price and own.coins >= card.price then 1 else 0
	end
	return count
end

-- What a new player should buy: a helper as soon as they can, and then their first Income.
function UpgradeView.suggestion(own: Types.ProfileView): (Name?, string)
	local isNew = (own.levels.Income or 0) + (own.levels.Studio or 0) == 0
	for _, card in UpgradeView.cards(own) do
		if card.price and own.coins >= card.price then
			if card.name == "Helper" and card.level == 1 then
				return "Helper", "Hire a helper!"
			elseif card.name == "Income" and isNew and next(own.helpers) ~= nil then
				return "Income", "Buy this one!"
			end
		end
	end
	return nil, ""
end

local function buildSlot(
	index: number,
	name: string,
	parent: Instance,
	onBuy: (Types.BuyRequest) -> ()
): Slot
	local frame = Instance.new("Frame")
	frame.Name = `{name}Card`
	frame.Position = UDim2.fromOffset(MARGIN + (index - 1) * (CARD_WIDTH + GAP), 70)
	frame.Size = UDim2.fromOffset(CARD_WIDTH, CARD_HEIGHT)
	frame.BackgroundColor3 = TINTS[name]
	frame.BorderSizePixel = 0
	frame.Parent = parent
	Widgets.round(frame)
	local function centered(label: string, y: number, height: number, size: number): TextLabel
		local at = UDim2.fromOffset(6, y)
		local new = Widgets.label(label, at, UDim2.new(1, -12, 0, height), frame, size)
		new.TextXAlignment = Enum.TextXAlignment.Center
		return new
	end
	local picture = ShopPictures.new(UDim2.fromOffset(18, 6), UDim2.new(1, -36, 0, 124), frame)
	local title = centered("Title", 132, 32, 24)
	title.Font = Enum.Font.FredokaOne
	title.TextColor3 = INK
	title.Text = name
	local change = centered("Change", 166, 40, 15)
	change.Font = Enum.Font.GothamBold
	local level = centered("Level", 212, 28, 16)
	level.AnchorPoint = Vector2.new(0.5, 0)
	level.Position = UDim2.new(0.5, 0, 0, 212)
	level.Size = UDim2.fromOffset(66, 28)
	level.BackgroundTransparency = 0
	level.BackgroundColor3 = Color3.fromRGB(255, 212, 228)
	level.TextColor3 = RED
	level.Font = Enum.Font.FredokaOne
	Widgets.round(level)

	local button = Widgets.button("Buy", UDim2.new(0, 10, 1, -62), UDim2.new(1, -20, 0, 50), frame)
	button.Font = Enum.Font.FredokaOne
	local stroke = Instance.new("UIStroke")
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Thickness = 2
	stroke.Parent = button
	local verb =
		Widgets.label("Verb", UDim2.fromOffset(10, 0), UDim2.new(0.5, -12, 1, 0), button, 18)
	verb.Font = Enum.Font.FredokaOne
	verb.TextXAlignment = Enum.TextXAlignment.Right
	local coin = CoinIcon.new(button, UDim2.new(0.5, 2, 0, 10), 30)
	local price =
		Widgets.label("Price", UDim2.new(0.5, 34, 0, 0), UDim2.new(0.5, -36, 1, 0), button, 18)
	price.Font = Enum.Font.FredokaOne

	local shade = Instance.new("Frame")
	shade.Name = "Shade"
	shade.Size = UDim2.fromScale(1, 1)
	shade.BackgroundColor3 = INK
	shade.BackgroundTransparency = 0.45
	shade.BorderSizePixel = 0
	shade.ZIndex = 4
	shade.Active = false -- only darkens; the button below still works
	shade.Visible = false
	shade.Parent = frame
	Widgets.round(shade)

	local slot: Slot = {
		frame = frame,
		picture = picture,
		change = change,
		level = level,
		button = button,
		stroke = stroke,
		verb = verb,
		price = price,
		coin = coin,
		shade = shade,
		request = nil,
	}
	button.Activated:Connect(function()
		local request = slot.request
		if request then
			slot.request = nil -- until the server answers
			Widgets.setEnabled(button, false)
			onBuy(request)
		end
	end)
	return slot
end

local function showCard(slot: Slot, card: Card, coins: number)
	local price = card.price
	local canPay = price ~= nil and coins >= price
	slot.change.Text = card.change
	slot.level.Text = `Lvl {card.level}`
	local kind: ShopPictures.Kind = if card.name == "Helper" then "Helper" else "Upgrade"
	ShopPictures.show(slot.picture, false, kind, card.picture.key, card.picture.color)
	slot.button.Text = if price then "" else card.note
	slot.button.TextColor3 = Widgets.Colors.Disabled
	slot.verb.Visible, slot.price.Visible, slot.coin.Visible =
		price ~= nil, price ~= nil, price ~= nil
	slot.verb.Text = card.verb
	slot.price.Text = if price then Format.short(price) else ""
	slot.verb.TextColor3 = if canPay then WHITE else INK
	slot.price.TextColor3 = if canPay then WHITE else RED
	slot.request = if canPay then card.request else nil
	slot.button.Active = canPay
	slot.button.AutoButtonColor = canPay
	slot.button.BackgroundColor3 = if canPay then GREEN elseif price then WHITE else PALE
	slot.stroke.Color = if canPay
		then Color3.fromRGB(45, 150, 90)
		elseif price then Color3.fromRGB(240, 190, 210)
		else Color3.fromRGB(215, 205, 215)
end

-- The levels of the Studio. Returns what shows them.
local function buildLevels(parent: Instance): (level: number, share: number) -> ()
	local box = Instance.new("Frame")
	box.Name = "Levels"
	box.Position = UDim2.fromOffset(MARGIN, BAR_TOP)
	box.Size = UDim2.new(1, -MARGIN * 2, 0, BAR_HEIGHT)
	box.BackgroundColor3 = Color3.fromRGB(255, 238, 244)
	box.BorderSizePixel = 0
	box.Parent = parent
	Widgets.round(box)
	local left, right = 52, WIDTH - MARGIN * 2 - 52
	local gap = (right - left) / (LEVELS - 1)
	local function bar(name: string, color: Color3): Frame
		local frame = Instance.new("Frame")
		frame.Name = name
		frame.Position = UDim2.fromOffset(left, 30)
		frame.Size = UDim2.fromOffset(right - left, 10)
		frame.BackgroundColor3 = color
		frame.BorderSizePixel = 0
		frame.Parent = box
		Widgets.round(frame)
		return frame
	end
	bar("Track", TRACK)
	local fill = bar("Fill", FILL)

	local steps: { Step } = {}
	for index = 1, LEVELS do
		local x = left + (index - 1) * gap
		local function piece(name: string, width: number, height: number, y: number, size: number)
			local at = UDim2.fromOffset(x - width / 2, y)
			local label = Widgets.label(name, at, UDim2.fromOffset(width, height), box, size)
			label.TextXAlignment = Enum.TextXAlignment.Center
			label.Font = Enum.Font.FredokaOne
			return label
		end
		local circle = piece(`Circle{index}`, 36, 36, 17, 18)
		circle.BackgroundTransparency = 0
		circle.TextColor3 = WHITE
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0.5, 0)
		corner.Parent = circle
		local gift = piece(`Gift{index}`, 50, 44, 6, 36)
		gift.TextColor3 = WHITE -- emoji are tinted by the text colour
		gift.Text = "🎁"
		local free = piece(`Free{index}`, 48, 18, 40, 13)
		free.BackgroundTransparency = 0
		free.BackgroundColor3 = GOLD
		free.TextColor3 = WHITE
		free.Text = "FREE"
		free.ZIndex = 2
		Widgets.round(free)
		steps[index] = {
			circle = circle,
			gift = gift,
			free = free,
			name = piece(`Name{index}`, 90, 18, 61, 14),
		}
	end

	return function(level: number, share: number)
		fill.Size = UDim2.fromOffset((level - 1 + share) * gap, 10)
		for index, step in steps do
			local isReached = index <= level
			step.circle.Visible = isReached
			step.gift.Visible, step.free.Visible = not isReached, not isReached
			step.circle.Text = if index == level then tostring(index) else "✓"
			step.circle.BackgroundColor3 = if index == level then Widgets.Colors.Button else GREEN
			step.name.Text = `Level {index}`
			step.name.TextColor3 = if index == level then RED else Widgets.Colors.Disabled
		end
	end
end

function UpgradeView.new(parent: Instance, onBuy: (Types.BuyRequest) -> ()): UpgradeView
	local panel = Widgets.panel(
		"UpgradePanel",
		Vector2.new(0.5, 0.5),
		UDim2.fromScale(0.5, 0.5),
		UDim2.fromOffset(WIDTH, BAR_TOP + BAR_HEIGHT + 16),
		parent
	)
	panel.Visible = false
	panel.ZIndex = 5
	local title =
		Widgets.label("Title", UDim2.new(0.5, -150, 0, 12), UDim2.fromOffset(300, 46), panel, 32)
	title.Font = Enum.Font.FredokaOne
	title.TextXAlignment = Enum.TextXAlignment.Center
	title.TextColor3 = INK
	title.Text = "⭐ Upgrades"
	local purse = Instance.new("Frame")
	purse.Name = "Purse"
	purse.Position = UDim2.new(1, -226, 0, 13)
	purse.Size = UDim2.fromOffset(160, 44)
	purse.BackgroundColor3 = WHITE
	purse.BorderSizePixel = 0
	purse.Parent = panel
	Widgets.round(purse)
	CoinIcon.new(purse, UDim2.fromOffset(6, 4), 36)
	local balance =
		Widgets.label("Money", UDim2.fromOffset(46, 0), UDim2.new(1, -56, 1, 0), purse, 22)
	balance.Font = Enum.Font.FredokaOne
	balance.TextColor3 = INK
	balance.TextXAlignment = Enum.TextXAlignment.Center
	Widgets.closeButton(panel)

	local slots: { Slot } = {}
	for index, name in { "Hands", "Income", "Helper", "Studio" } do
		slots[index] = buildSlot(index, name, panel, onBuy)
	end
	local showLevels = buildLevels(panel)

	-- Points at the card a new player should buy; the others are darker.
	local pointer = Instance.new("Frame")
	pointer.Name = "Pointer"
	pointer.Size = UDim2.fromOffset(250, 62)
	pointer.BackgroundColor3 = WHITE
	pointer.BorderSizePixel = 0
	pointer.ZIndex = 6
	pointer.Parent = panel
	Widgets.round(pointer)
	local edge = Instance.new("UIStroke")
	edge.Color = Widgets.Colors.Button
	edge.Thickness = 3
	edge.Parent = pointer
	local words = Widgets.label("Words", UDim2.new(), UDim2.fromScale(1, 1), pointer, 24)
	words.Font = Enum.Font.FredokaOne
	words.TextColor3 = INK
	words.TextXAlignment = Enum.TextXAlignment.Center
	words.ZIndex = 6
	local tip =
		Widgets.label("Tip", UDim2.new(0.5, -25, 0, -38), UDim2.fromOffset(50, 40), pointer, 38)
	tip.TextColor3 = Widgets.Colors.Button
	tip.TextXAlignment = Enum.TextXAlignment.Center
	tip.Text = "▲"
	tip.ZIndex = 6

	return {
		update = function(own: Types.ProfileView)
			balance.Text = Format.short(own.coins)
			local wanted, text = UpgradeView.suggestion(own)
			pointer.Visible = wanted ~= nil
			words.Text = text
			for index, card in UpgradeView.cards(own) do
				local slot = slots[index]
				showCard(slot, card, own.coins)
				slot.shade.Visible = wanted ~= nil and wanted ~= card.name
				if wanted == card.name then
					local middle = MARGIN + (index - 1) * (CARD_WIDTH + GAP) + CARD_WIDTH / 2
					pointer.Position = UDim2.fromOffset(middle - 125, BAR_TOP + 16)
				end
			end
			local price = Upgrades.nextPrice("Studio", own.levels)
			local share = if price then math.min(1, own.coins / price) else 0
			showLevels(Upgrades.level("Studio", own.levels), share)
		end,
		setOpen = function(open: boolean)
			panel.Visible = open
		end,
		isOpen = function(): boolean
			return panel.Visible
		end,
	}
end

return UpgradeView
