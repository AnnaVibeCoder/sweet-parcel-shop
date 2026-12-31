--!strict
-- The main menu: coins on top, then one big button and four small ones. The icons are 3D models
-- from art/sculta/menu. While one of them is not in assets/Shop.rbxm, an emoji takes its place.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local CoinIcon = require(ReplicatedStorage.Shared.CoinIcon)
local Format = require(ReplicatedStorage.Shared.Format)
local GameConfig = require(ReplicatedStorage.Shared.Config.GameConfig)
local Pets = require(ReplicatedStorage.Shared.Config.Pets)
local ShopModels = require(ReplicatedStorage.Shared.ShopModels)
local ShopPictures = require(script.Parent.ShopPictures)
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
	model: string, -- in ReplicatedStorage.ShopModels
	turn: number, -- degrees; more shows more of its left side
	emoji: string,
	key: string,
	color: Color3,
	edge: Color3,
	sparkle: Color3,
	at: Vector2,
	size: Vector2,
}

local WHITE = Color3.fromRGB(255, 255, 255)
local CREAM = Color3.fromRGB(255, 249, 244)
local BROWN = Color3.fromRGB(104, 58, 56)
local GOLD = Color3.fromRGB(255, 190, 80)
local RAY = Color3.fromRGB(255, 236, 160)
local SMALL = Vector2.new(110, 88)
local WIDTH = 232

local SETUPS: { Setup } = {
	{
		item = "Shop",
		model = "CakeSlice",
		turn = 14,
		emoji = "🍰",
		key = "R",
		color = Color3.fromRGB(255, 182, 211),
		edge = Color3.fromRGB(205, 105, 145),
		sparkle = WHITE,
		at = Vector2.new(0, 60),
		size = Vector2.new(WIDTH, 80),
	},
	{
		item = "Style",
		model = "Palette",
		turn = 0,
		emoji = "🎨",
		key = "C",
		color = Color3.fromRGB(255, 214, 182),
		edge = Color3.fromRGB(205, 135, 100),
		sparkle = GOLD,
		at = Vector2.new(0, 154),
		size = SMALL,
	},
	{
		item = "Upgrades",
		model = "Star",
		turn = 12,
		emoji = "⭐",
		key = "T",
		color = Color3.fromRGB(255, 233, 160),
		edge = Color3.fromRGB(205, 155, 70),
		sparkle = GOLD,
		at = Vector2.new(WIDTH - SMALL.X, 154),
		size = SMALL,
	},
	{
		item = "Collection",
		model = "Book",
		turn = 0,
		emoji = "📖",
		key = "J",
		color = Color3.fromRGB(212, 194, 255),
		edge = Color3.fromRGB(140, 115, 195),
		sparkle = WHITE,
		at = Vector2.new(0, 256),
		size = SMALL,
	},
	{
		item = "Rewards",
		model = "Present",
		turn = 24,
		emoji = "🎁",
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

local function corner(target: GuiObject, radius: number)
	local round = Instance.new("UICorner")
	round.CornerRadius = UDim.new(0, radius)
	round.Parent = target
end

local function outline(target: GuiObject, color: Color3, thickness: number): UIStroke
	local stroke = Instance.new("UIStroke")
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Color = color
	stroke.Thickness = thickness
	stroke.Parent = target
	return stroke
end

-- Light from above, and a darker lip at the bottom, as if it were soft and thick.
local function shade(target: GuiObject, color: Color3)
	target.BackgroundColor3 = WHITE
	local shades = Instance.new("UIGradient")
	shades.Rotation = 90
	shades.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, color:Lerp(WHITE, 0.4)),
		ColorSequenceKeypoint.new(0.45, color),
		ColorSequenceKeypoint.new(0.88, color),
		ColorSequenceKeypoint.new(1, color:Lerp(Color3.fromRGB(190, 90, 100), 0.22)),
	})
	shades.Parent = target
end

local function pill(
	name: string,
	text: string,
	position: UDim2,
	size: UDim2,
	color: Color3,
	parent: Instance
): TextLabel
	local label = Widgets.label(name, position, size, parent, 15)
	label.BackgroundTransparency = 0
	label.BackgroundColor3 = color
	label.TextColor3 = WHITE
	label.Font = Enum.Font.FredokaOne
	label.TextXAlignment = Enum.TextXAlignment.Center
	label.Text = text
	label.ZIndex = 3
	corner(label, 13)
	outline(label, color:Lerp(BROWN, 0.45), 1.5)
	return label
end

-- Three short lines that fan out from something new. turn: degrees, 0 points up.
local function rays(middle: UDim2, turn: number, parent: Instance)
	for index = -1, 1 do
		local angle = turn + index * 32
		local ray = Instance.new("Frame")
		ray.Name = "Ray"
		ray.AnchorPoint = Vector2.new(0.5, 0.5)
		ray.Position = middle
			+ UDim2.fromOffset(math.sin(math.rad(angle)) * 11, -math.cos(math.rad(angle)) * 11)
		ray.Size = UDim2.fromOffset(4, if index == 0 then 11 else 9)
		ray.Rotation = angle
		ray.BackgroundColor3 = RAY
		ray.BorderSizePixel = 0
		ray.Parent = parent
		corner(ray, 2)
	end
end

local function heart(at: UDim2, size: number, parent: Instance)
	local label = Widgets.label("Heart", at, UDim2.fromOffset(size, size), parent, size)
	label.AnchorPoint = Vector2.new(0.5, 0.5)
	label.TextXAlignment = Enum.TextXAlignment.Center
	label.TextWrapped = false
	label.TextColor3 = Color3.fromRGB(250, 125, 165)
	label.Text = "♥"
end

-- A star with four points, put together from frames: Roblox's fonts have none.
local function sparkle(at: UDim2, size: number, color: Color3, parent: Instance)
	local function piece(width: number, height: number, turn: number)
		local frame = Instance.new("Frame")
		frame.Name = "Sparkle"
		frame.AnchorPoint = Vector2.new(0.5, 0.5)
		frame.Position = at
		frame.Size = UDim2.fromOffset(width, height)
		frame.Rotation = turn
		frame.BackgroundColor3 = color
		frame.BorderSizePixel = 0
		frame.Parent = parent
		corner(frame, 1)
	end
	piece(2, size, 0)
	piece(size, 2, 0)
	piece(size * 0.4, size * 0.4, 45)
end

-- A 3D model around this middle, or nil while there is no such model.
local function picture(
	model: string,
	turn: number,
	middle: UDim2,
	size: UDim2,
	parent: Instance
): ViewportFrame?
	if not ShopModels.find(model) then
		return nil
	end
	local frame = ShopPictures.new(middle, size, parent)
	frame.AnchorPoint = Vector2.new(0.5, 0.5)
	frame.ZIndex = 2
	ShopPictures.showIcon(frame, model, turn)
	return frame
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
	shade(button, setup.color)
	local edge = outline(button, setup.edge, EDGE)
	button.Activated:Connect(function()
		onOpen(setup.item)
	end)

	-- A thin line of light just inside the edge.
	local shine = Instance.new("Frame")
	shine.Name = "Shine"
	shine.Position = UDim2.fromOffset(4, 4)
	shine.Size = UDim2.new(1, -8, 1, -8)
	shine.BackgroundTransparency = 1
	shine.Parent = button
	corner(shine, CORNER - 4)
	outline(shine, WHITE, 1.5).Transparency = 0.45

	local isWide = setup.size.X > setup.size.Y * 2
	local middle = if isWide then UDim2.fromOffset(58, 38) else UDim2.new(0.5, 0, 0, 34)
	local size = if isWide then UDim2.fromOffset(104, 78) else UDim2.fromOffset(94, 62)
	local spread = if isWide then 48 else 40
	sparkle(middle + UDim2.fromOffset(-spread, 6), 14, setup.sparkle, button)
	sparkle(middle + UDim2.fromOffset(spread, 12), 11, setup.sparkle, button)
	if isWide then
		heart(middle + UDim2.fromOffset(-34, -20), 14, button)
		heart(middle + UDim2.fromOffset(44, -18), 19, button)
	end

	local icon: GuiObject? = picture(setup.model, setup.turn, middle, size, button)
	if not icon then
		local emoji = Widgets.label("Icon", middle, size, button, if isWide then 52 else 38)
		emoji.AnchorPoint = Vector2.new(0.5, 0.5)
		emoji.TextXAlignment = Enum.TextXAlignment.Center
		emoji.TextColor3 = WHITE -- emoji are tinted by the text colour
		emoji.Text = setup.emoji
		emoji.ZIndex = 2
		icon = emoji
	end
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
		local key = pill("Key", setup.key, at, UDim2.fromOffset(25, 25), CREAM, button)
		key.TextColor3 = BROWN
	end
	local new = pill(
		"New",
		"New",
		UDim2.new(1, -42, 0, -9),
		UDim2.fromOffset(46, 26),
		Color3.fromRGB(230, 62, 88),
		button
	)
	new.Visible = false
	rays(UDim2.fromScale(1, 0), 45, new)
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
	corner(bar, 16)
	shade(bar, CREAM)
	outline(bar, Color3.fromRGB(190, 145, 140), EDGE)
	rays(UDim2.fromOffset(-10, 16), -75, bar)
	if not picture("BowCoin", 14, UDim2.fromOffset(22, 18), UDim2.fromOffset(78, 64), bar) then
		CoinIcon.new(bar, UDim2.fromOffset(-10, -12), 64)
	end
	local coins = Widgets.label("Coins", UDim2.fromOffset(56, 0), UDim2.new(1, -66, 1, 0), bar, 27)
	coins.Font = Enum.Font.FredokaOne
	coins.TextColor3 = BROWN
	coins.TextXAlignment = Enum.TextXAlignment.Center
	coins.Text = "..."
	local bonus = pill(
		"Bonus",
		"",
		UDim2.new(1, -50, 0, -14),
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
