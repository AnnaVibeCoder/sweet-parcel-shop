--!strict
-- The main menu: coins on top, then one big button and four small ones. Icons are emoji, so
-- the game needs no uploaded images; to use your own art, swap the icon label for an ImageLabel.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CoinIcon = require(ReplicatedStorage.Shared.CoinIcon)
local Format = require(ReplicatedStorage.Shared.Format)
local GameConfig = require(ReplicatedStorage.Shared.Config.GameConfig)
local Pets = require(ReplicatedStorage.Shared.Config.Pets)
local Types = require(ReplicatedStorage.Shared.Types)
local Widgets = require(script.Parent.Widgets)

export type Item = "Shop" | "Style" | "Upgrades" | "Collection" | "Rewards"
export type MenuView = {
	update: (Types.ProfileView) -> (),
	setStreak: (number) -> (),
	setNew: (Item, boolean) -> (), -- the red "New" badge
	setCount: (Item, number) -> (), -- the same badge with a number, hidden at 0
	-- Darkens the screen and points at the Upgrades button with these words; nil ends it.
	guide: (string?) -> (),
	setOpen: (boolean) -> (),
}

type Setup = {
	item: Item,
	icon: string,
	key: string,
	color: Color3,
	x: number,
	y: number,
	width: number,
	height: number,
}

local SETUPS: { Setup } = {
	{
		item = "Shop",
		icon = "🍰",
		key = "R",
		color = Color3.fromRGB(255, 205, 222),
		x = 0,
		y = 62,
		width = 220,
		height = 82,
	},
	{
		item = "Style",
		icon = "🎨",
		key = "C",
		color = Color3.fromRGB(255, 220, 195),
		x = 0,
		y = 156,
		width = 104,
		height = 88,
	},
	{
		item = "Upgrades",
		icon = "⭐",
		key = "T",
		color = Color3.fromRGB(255, 238, 180),
		x = 116,
		y = 156,
		width = 104,
		height = 88,
	},
	{
		item = "Collection",
		icon = "📖",
		key = "J",
		color = Color3.fromRGB(222, 208, 255),
		x = 0,
		y = 256,
		width = 104,
		height = 88,
	},
	{
		item = "Rewards",
		icon = "🎁",
		key = "G",
		color = Color3.fromRGB(195, 240, 222),
		x = 116,
		y = 256,
		width = 104,
		height = 88,
	},
}

local GAIN_SECONDS = 2

local MenuView = {}

-- Which item a key opens, by Enum.KeyCode name.
MenuView.Keys = {} :: { [string]: Item }
for _, setup in SETUPS do
	MenuView.Keys[setup.key] = setup.item
end

local function pill(
	name: string,
	text: string,
	position: UDim2,
	size: UDim2,
	color: Color3,
	parent: Instance
): TextLabel
	local label = Widgets.label(name, position, size, parent, 13)
	label.BackgroundTransparency = 0
	label.BackgroundColor3 = color
	label.TextColor3 = Widgets.Colors.ButtonText
	label.Font = Enum.Font.GothamBold
	label.TextXAlignment = Enum.TextXAlignment.Center
	label.Text = text
	label.ZIndex = 3
	Widgets.round(label)
	return label
end

-- Returns the button, and its "New" badge.
local function buildItem(
	setup: Setup,
	parent: Instance,
	onOpen: (Item) -> ()
): (TextButton, TextLabel)
	local button = Widgets.button(
		setup.item,
		UDim2.fromOffset(setup.x, setup.y),
		UDim2.fromOffset(setup.width, setup.height),
		parent
	)
	button.Text = ""
	button.BackgroundColor3 = setup.color
	button.Activated:Connect(function()
		onOpen(setup.item)
	end)

	local isWide = setup.width > setup.height * 2
	local icon = Widgets.label(
		"Icon",
		if isWide then UDim2.fromOffset(10, 8) else UDim2.fromOffset(0, 6),
		if isWide then UDim2.new(0, 70, 1, -16) else UDim2.new(1, 0, 1, -34),
		button,
		if isWide then 52 else 38
	)
	icon.TextXAlignment = Enum.TextXAlignment.Center
	icon.TextColor3 = Widgets.Colors.ButtonText -- emoji are tinted by the text colour
	icon.Text = setup.icon
	local name = Widgets.label(
		"Name",
		if isWide then UDim2.fromOffset(86, 0) else UDim2.new(0, 0, 1, -28),
		if isWide then UDim2.new(1, -92, 1, 0) else UDim2.new(1, 0, 0, 24),
		button,
		if isWide then 28 else 15
	)
	name.Font = Enum.Font.GothamBold
	name.TextXAlignment = Enum.TextXAlignment.Center
	name.Text = setup.item

	local key = pill(
		"Key",
		setup.key,
		UDim2.fromOffset(-5, -5),
		UDim2.fromOffset(22, 22),
		Widgets.Colors.Panel,
		button
	)
	key.TextColor3 = Widgets.Colors.Text
	local new = pill(
		"New",
		"New",
		UDim2.new(1, -44, 0, -8),
		UDim2.fromOffset(50, 24),
		Color3.fromRGB(215, 50, 90),
		button
	)
	new.Visible = false
	return button, new
end

function MenuView.new(parent: Instance, onOpen: (Item) -> ()): MenuView
	local menu = Widgets.panel(
		"Menu",
		Vector2.new(0, 0.5),
		UDim2.new(0, 14, 0.6, 0),
		UDim2.fromOffset(220, 344),
		parent
	)
	menu.BackgroundTransparency = 1
	menu.Visible = false -- until the tutorial is over

	local bar = Instance.new("Frame")
	bar.Name = "CoinBar"
	bar.Size = UDim2.new(1, 0, 0, 50)
	bar.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
	bar.BorderSizePixel = 0
	bar.Parent = menu
	Widgets.round(bar)
	CoinIcon.new(bar, UDim2.fromOffset(-5, -8), 66)
	local coins = Widgets.label("Coins", UDim2.fromOffset(62, 0), UDim2.new(1, -72, 1, 0), bar, 26)
	coins.Font = Enum.Font.GothamBlack
	coins.TextXAlignment = Enum.TextXAlignment.Center
	coins.Text = "..."
	local bonus = pill(
		"Bonus",
		"",
		UDim2.new(0.5, -28, 0, -14),
		UDim2.fromOffset(60, 22),
		Color3.fromRGB(35, 125, 85),
		bar
	)

	local gain = pill(
		"Gain",
		"",
		UDim2.new(1, 6, 0, 12),
		UDim2.fromOffset(74, 26),
		Color3.fromRGB(35, 125, 85),
		bar
	)
	gain.Visible = false
	local lastCoins: number? = nil
	local gains = 0
	local function showGain(coinsNow: number)
		local before = lastCoins
		lastCoins = coinsNow
		if not before or coinsNow <= before then
			return
		end
		gains += 1
		local mine = gains
		gain.Text = `+{Format.short(coinsNow - before)}`
		gain.Visible = true
		task.delay(GAIN_SECONDS, function()
			if gains == mine then
				gain.Visible = false
			end
		end)
	end

	local badges: { [string]: TextLabel } = {}
	local buttons: { [string]: TextButton } = {}
	for _, setup in SETUPS do
		buttons[setup.item], badges[setup.item] = buildItem(setup, menu, onOpen)
	end

	local dim = Widgets.dim(menu)
	dim.ZIndex = 4
	local upgrades = buttons.Upgrades
	local pointer, words =
		Widgets.pointer(UDim2.fromOffset(330, 64), "◀", UDim2.new(0, -86, 0.5, -45), menu)
	pointer.Position = upgrades.Position + UDim2.fromOffset(192, 12)
	pointer.ZIndex = 5
	local ring = Instance.new("UIStroke")
	ring.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	ring.Color = Widgets.Colors.ButtonText
	ring.Thickness = 5
	ring.Enabled = false
	ring.Parent = upgrades

	local steadyBonus, streak = 0, 0 -- steady: from the pet
	local function showBonus()
		local streakBonus = math.min(streak * GameConfig.StreakBonus, GameConfig.MaxStreakBonus)
		local percent = math.floor((steadyBonus + streakBonus) * 100 + 0.5)
		bonus.Text = `+{percent}%`
		bonus.Visible = percent > 0
	end
	showBonus()

	return {
		update = function(profile: Types.ProfileView)
			coins.Text = Format.short(profile.coins)
			showGain(profile.coins)
			steadyBonus = Pets.bonus(profile.petLook, profile.petOrders)
			showBonus()
		end,
		setStreak = function(count: number)
			streak = count
			showBonus()
		end,
		setNew = function(item: Item, isNew: boolean)
			badges[item].Visible = isNew
		end,
		setCount = function(item: Item, count: number)
			badges[item].Text = tostring(count)
			badges[item].Visible = count > 0
		end,
		guide = function(text: string?)
			local isShown = text ~= nil
			dim.Visible, pointer.Visible, ring.Enabled = isShown, isShown, isShown
			words.Text = text or ""
			upgrades.ZIndex = if isShown then 5 else 1
			menu.ZIndex = if isShown then 4 else 1 -- above the order card, below the windows
		end,
		setOpen = function(open: boolean)
			menu.Visible = open
		end,
	}
end

return MenuView
