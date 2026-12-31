--!strict
-- The main menu: coins on top, then one big button and four small ones. The icons are pictures of
-- the 3D models in art/sculta/menu, drawn by tools/draw-icons.luau: live ones have jagged edges.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Candy = require(script.Parent.Candy)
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
	image: string, -- the number Roblox gave it; the originals are in art/icons
	imageSize: number, -- pixels
	key: string,
	color: Color3,
	edge: Color3,
	sparkle: Color3,
	at: Vector2,
	size: Vector2,
}

local WHITE = Color3.fromRGB(255, 255, 255)
local CREAM, BROWN = Candy.Colors.Cream, Candy.Colors.Words
local GOLD = Candy.Colors.Gold
local SMALL = Vector2.new(110, 88)
local WIDTH = 232

local SETUPS: { Setup } = {
	{
		item = "Shop",
		image = "rbxassetid://140520427425400",
		imageSize = 98,
		key = "R",
		color = Color3.fromRGB(255, 182, 211),
		edge = Color3.fromRGB(205, 105, 145),
		sparkle = WHITE,
		at = Vector2.new(0, 60),
		size = Vector2.new(WIDTH, 80),
	},
	{
		item = "Style",
		image = "rbxassetid://88723651287511",
		imageSize = 74,
		key = "C",
		color = Color3.fromRGB(255, 214, 182),
		edge = Color3.fromRGB(205, 135, 100),
		sparkle = GOLD,
		at = Vector2.new(0, 154),
		size = SMALL,
	},
	{
		item = "Upgrades",
		image = "rbxassetid://133270652343473",
		imageSize = 58,
		key = "T",
		color = Color3.fromRGB(255, 233, 160),
		edge = Color3.fromRGB(205, 155, 70),
		sparkle = GOLD,
		at = Vector2.new(WIDTH - SMALL.X, 154),
		size = SMALL,
	},
	{
		item = "Collection",
		image = "rbxassetid://138613986358043",
		imageSize = 74,
		key = "J",
		color = Color3.fromRGB(212, 194, 255),
		edge = Color3.fromRGB(140, 115, 195),
		sparkle = WHITE,
		at = Vector2.new(0, 256),
		size = SMALL,
	},
	{
		item = "Rewards",
		image = "rbxassetid://99245555356696",
		imageSize = 60,
		key = "G",
		color = Color3.fromRGB(180, 238, 208),
		edge = Color3.fromRGB(95, 165, 130),
		sparkle = WHITE,
		at = Vector2.new(WIDTH - SMALL.X, 256),
		size = SMALL,
	},
}

local EDGE = 2 -- pixels
local GUIDE_EDGE = 5
local CORNER = 20
local GROW = TweenInfo.new(0.22, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
local GAIN_SECONDS = 2

local MenuView = {}

-- Which item a key opens, by Enum.KeyCode name.
MenuView.Keys = {} :: { [string]: Item }
for _, setup in SETUPS do
	MenuView.Keys[setup.key] = setup.item
end

-- Returns the button, its edge, and its "New" badge.
local function buildItem(
	setup: Setup,
	parent: Instance,
	onOpen: (Item) -> ()
): (TextButton, UIStroke, TextLabel)
	local button = Widgets.button(
		setup.item,
		UDim2.fromOffset(setup.at.X, setup.at.Y),
		UDim2.fromOffset(setup.size.X, setup.size.Y),
		parent
	)
	button.Text = ""
	local round = button:FindFirstChildOfClass("UICorner") :: UICorner
	round.CornerRadius = UDim.new(0, CORNER)
	Candy.shade(button, setup.color)
	local edge = Candy.outline(button, setup.edge, EDGE)
	button.Activated:Connect(function()
		onOpen(setup.item)
	end)

	Candy.shine(button, CORNER)

	local isWide = setup.size.X > setup.size.Y * 2
	local middle = if isWide then UDim2.fromOffset(58, 38) else UDim2.new(0.5, 0, 0, 34)
	local spread = if isWide then 48 else 40
	Candy.sparkle(middle + UDim2.fromOffset(-spread, 6), 14, setup.sparkle, button)
	Candy.sparkle(middle + UDim2.fromOffset(spread, 12), 11, setup.sparkle, button)
	if isWide then
		Candy.heart(middle + UDim2.fromOffset(-34, -20), 14, button)
		Candy.heart(middle + UDim2.fromOffset(44, -18), 19, button)
	end

	local icon = Candy.picture(setup.image, middle, setup.imageSize, button)
	local growth = Instance.new("UIScale")
	growth.Parent = icon
	button.MouseEnter:Connect(function()
		TweenService:Create(growth, GROW, { Scale = 1.15 }):Play()
	end)
	button.MouseLeave:Connect(function()
		TweenService:Create(growth, GROW, { Scale = 1 }):Play()
	end)

	local name = Widgets.label(
		"Name",
		if isWide then UDim2.fromOffset(112, 0) else UDim2.new(0, 0, 1, -28),
		if isWide then UDim2.new(1, -122, 1, 0) else UDim2.new(1, 0, 0, 22),
		button,
		if isWide then 38 else 18
	)
	name.Font = Enum.Font.FredokaOne
	name.TextColor3 = BROWN
	name.TextXAlignment = Enum.TextXAlignment.Center
	name.Text = setup.item
	name.ZIndex = 2

	if not isWide then
		local at = UDim2.fromOffset(-6, -6)
		local key = Candy.pill("Key", setup.key, at, UDim2.fromOffset(25, 25), CREAM, button)
		key.TextColor3 = BROWN
	end
	local new = Candy.pill(
		"New",
		"New",
		UDim2.new(1, -42, 0, -9),
		UDim2.fromOffset(46, 26),
		Color3.fromRGB(230, 62, 88),
		button
	)
	new.Visible = false
	Candy.rays(UDim2.fromScale(1, 0), 45, new)
	return button, edge, new
end

function MenuView.new(parent: Instance, onOpen: (Item) -> ()): MenuView
	local menu = Widgets.panel(
		"Menu",
		Vector2.new(0, 0.5),
		UDim2.new(0, 20, 0.6, 0),
		UDim2.fromOffset(WIDTH, 344),
		parent
	)
	menu.BackgroundTransparency = 1
	menu.Visible = false -- until the tutorial is over

	local bar = Instance.new("Frame")
	bar.Name = "CoinBar"
	bar.Position = UDim2.fromOffset(14, 4)
	bar.Size = UDim2.new(1, -34, 0, 42)
	bar.BorderSizePixel = 0
	bar.Parent = menu
	Candy.corner(bar, 16)
	Candy.shade(bar, CREAM)
	Candy.outline(bar, Color3.fromRGB(190, 145, 140), EDGE)
	Candy.rays(UDim2.fromOffset(-10, 16), -75, bar)
	Candy.picture(Candy.Images.Coin, UDim2.fromOffset(20, 16), 64, bar)
	local coins = Widgets.label("Coins", UDim2.fromOffset(56, 0), UDim2.new(1, -66, 1, 0), bar, 27)
	coins.Font = Enum.Font.FredokaOne
	coins.TextColor3 = BROWN
	coins.TextXAlignment = Enum.TextXAlignment.Center
	coins.Text = "..."
	local bonus = Candy.pill(
		"Bonus",
		"",
		UDim2.new(1, -50, 0, -14),
		UDim2.fromOffset(60, 22),
		Color3.fromRGB(35, 125, 85),
		bar
	)

	local gain = Candy.pill(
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
	local edges: { [string]: UIStroke } = {}
	for _, setup in SETUPS do
		local item = setup.item
		buttons[item], edges[item], badges[item] = buildItem(setup, menu, onOpen)
	end

	local dim = Widgets.dim(menu)
	dim.ZIndex = 4
	local upgrades = buttons.Upgrades
	local pointer, words =
		Widgets.pointer(UDim2.fromOffset(330, 64), "◀", UDim2.new(0, -86, 0.5, -45), menu)
	pointer.Position = upgrades.Position + UDim2.fromOffset(200, 12)
	pointer.ZIndex = 5
	local edge = edges.Upgrades
	local edgeColor = edge.Color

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
			dim.Visible, pointer.Visible = isShown, isShown
			edge.Color = if isShown then WHITE else edgeColor
			edge.Thickness = if isShown then GUIDE_EDGE else EDGE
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
