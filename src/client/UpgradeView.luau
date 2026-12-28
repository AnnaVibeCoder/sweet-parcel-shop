--!strict
-- The Upgrades window: one card for each upgrade, and one for hiring the next helper. Every
-- card shows what the player has now and what they would get.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CoinIcon = require(ReplicatedStorage.Shared.CoinIcon)
local Format = require(ReplicatedStorage.Shared.Format)
local GameConfig = require(ReplicatedStorage.Shared.Config.GameConfig)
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

-- What one card shows. price nil means there is nothing to buy (yet).
export type Card = {
	title: string,
	change: string, -- "3 → 4 treats in a parcel"
	level: string,
	picture: { kind: ShopPictures.Kind, key: string, color: Types.Color? },
	price: number?,
	note: string, -- on the button when there is no price
	request: Types.BuyRequest?,
}
type Slot = {
	picture: ViewportFrame,
	title: TextLabel,
	change: TextLabel,
	level: TextLabel,
	button: TextButton,
	coin: ImageLabel,
	request: Types.BuyRequest?,
}

local CARD_WIDTH, CARD_HEIGHT, GAP = 172, 320, 10
local CARDS = #Upgrades.List + 1
local ARROW = "→"
local TINTS = {
	Color3.fromRGB(255, 232, 238),
	Color3.fromRGB(228, 246, 236),
	Color3.fromRGB(255, 243, 212),
	Color3.fromRGB(255, 234, 216),
	Color3.fromRGB(232, 228, 255),
}

local UpgradeView = {}

-- The words for each upgrade, given how much it adds.
local VALUES: { [string]: { text: (number) -> string, unit: string } } = {
	Scoop = {
		text = function(added)
			return tostring(GameConfig.BaseOrderSize + added)
		end,
		unit = "treats in a parcel",
	},
	Swaps = {
		text = function(added)
			return tostring(GameConfig.BaseSwaps + added)
		end,
		unit = "bead swaps per order",
	},
	Paper = {
		text = function(added)
			return `+{math.round(added * 100)}%`
		end,
		unit = "coins per parcel",
	},
	Luck = {
		text = function(added)
			return `{GameConfig.GoldenChance + added}%`
		end,
		unit = "chance of a golden bead",
	},
}

local function upgradeCard(upgrade: Upgrades.Upgrade, own: Types.ProfileView): Card
	local level = own.levels[upgrade.key] or 0
	local price = upgrade.prices[level + 1]
	local value = VALUES[upgrade.key]
	local now = value.text(upgrade.step * level)
	return {
		title = upgrade.name,
		change = if price
			then `{now} {ARROW} {value.text(upgrade.step * (level + 1))}\n{value.unit}`
			else `{now}\n{value.unit}`,
		level = `Level {level} of {#upgrade.prices}`,
		picture = { kind = "Upgrade", key = upgrade.key },
		price = price,
		note = "Maxed",
		request = if price then { kind = "Upgrade", key = upgrade.key, price = price } else nil,
	}
end

-- Helpers are hired one after another, from the first in the list to the last.
local function helperCard(own: Types.ProfileView): Card
	local hired = 0
	local nextHelper: Helpers.Helper? = nil
	for _, helper in Helpers.List do
		if own.helpers[helper.key] then
			hired += 1
		elseif not nextHelper then
			nextHelper = helper
		end
	end
	local shown = nextHelper or Helpers.List[#Helpers.List]
	local left = Unlocks.ordersLeft("Helpers", own)
	local now = Helpers.perMinute(own.helpers)
	local price = if nextHelper and left == 0 then nextHelper.price else nil
	return {
		title = if nextHelper then nextHelper.name else "Helpers",
		change = if nextHelper
			then `{now} {ARROW} {now + nextHelper.perMinute}\ncoins a minute`
			else `{now}\ncoins a minute`,
		level = `{hired} of {#Helpers.List} hired`,
		picture = { kind = "Helper", key = shown.key, color = shown.color },
		price = price,
		note = if left > 0 then Unlocks.more(left) else "All hired",
		request = if price then { kind = "Helper", key = shown.key, price = price } else nil,
	}
end

function UpgradeView.cards(own: Types.ProfileView): { Card }
	local cards = {}
	for _, upgrade in Upgrades.List do
		table.insert(cards, upgradeCard(upgrade, own))
	end
	table.insert(cards, helperCard(own))
	return cards
end

local function buildSlot(index: number, parent: Instance, onBuy: (Types.BuyRequest) -> ()): Slot
	local frame = Instance.new("Frame")
	frame.Name = `Upgrade{index}`
	frame.Position = UDim2.fromOffset(16 + (index - 1) * (CARD_WIDTH + GAP), 70)
	frame.Size = UDim2.fromOffset(CARD_WIDTH, CARD_HEIGHT)
	frame.BackgroundColor3 = TINTS[(index - 1) % #TINTS + 1]
	frame.BorderSizePixel = 0
	frame.Parent = parent
	Widgets.round(frame)
	local function centered(name: string, y: number, height: number, size: number): TextLabel
		local at = UDim2.fromOffset(6, y)
		local label = Widgets.label(name, at, UDim2.new(1, -12, 0, height), frame, size)
		label.TextXAlignment = Enum.TextXAlignment.Center
		label.Font = Enum.Font.GothamBold
		return label
	end
	local picture = ShopPictures.new(UDim2.fromOffset(10, 8), UDim2.new(1, -20, 0, 118), frame)
	local title = centered("Title", 128, 40, 17)
	local change = centered("Change", 170, 48, 15)
	local level = centered("Level", 224, 24, 13)
	level.TextColor3 = Widgets.Colors.Button
	local button =
		Widgets.button("Buy", UDim2.new(0, 12, 1, -58), UDim2.new(1, -24, 0, 46), frame, 17)
	local slot: Slot = {
		picture = picture,
		title = title,
		change = change,
		level = level,
		button = button,
		coin = CoinIcon.new(button, UDim2.fromOffset(8, 7), 32),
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

function UpgradeView.new(parent: Instance, onBuy: (Types.BuyRequest) -> ()): UpgradeView
	local panel = Widgets.panel(
		"UpgradePanel",
		Vector2.new(0.5, 0.5),
		UDim2.fromScale(0.5, 0.5),
		UDim2.fromOffset(CARDS * (CARD_WIDTH + GAP) - GAP + 32, CARD_HEIGHT + 86),
		parent
	)
	panel.Visible = false
	panel.ZIndex = 5
	local title =
		Widgets.label("Title", UDim2.fromOffset(20, 12), UDim2.fromOffset(300, 44), panel, 28)
	title.Font = Enum.Font.FredokaOne
	title.Text = "⭐ Upgrades"
	CoinIcon.new(panel, UDim2.new(1, -210, 0, 14), 38)
	local balance =
		Widgets.label("Money", UDim2.new(1, -166, 0, 12), UDim2.fromOffset(100, 44), panel, 22)
	balance.Font = Enum.Font.GothamBlack
	Widgets.closeButton(panel)

	local slots: { Slot } = {}
	for index = 1, CARDS do
		slots[index] = buildSlot(index, panel, onBuy)
	end

	return {
		update = function(own: Types.ProfileView)
			balance.Text = Format.short(own.coins)
			for index, card in UpgradeView.cards(own) do
				local slot = slots[index]
				local price = card.price
				local canPay = price ~= nil and own.coins >= price
				slot.title.Text = card.title
				slot.change.Text = card.change
				slot.level.Text = card.level
				local picture = card.picture
				ShopPictures.show(slot.picture, false, picture.kind, picture.key, picture.color)
				slot.button.Text = if price then tostring(price) else card.note
				slot.coin.Visible = price ~= nil
				slot.request = if canPay then card.request else nil
				Widgets.setEnabled(slot.button, canPay, Widgets.Colors.Buy)
			end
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
