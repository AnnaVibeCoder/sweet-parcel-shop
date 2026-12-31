--!strict
-- What is on the shop's computer: a whole little desktop, with the customers' orders to pick
-- from, and buttons to other screens along the bottom.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CoinIcon = require(ReplicatedStorage.Shared.CoinIcon)
local Format = require(ReplicatedStorage.Shared.Format)
local GameConfig = require(ReplicatedStorage.Shared.Config.GameConfig)
local Sweets = require(ReplicatedStorage.Shared.Config.Sweets)
local Types = require(ReplicatedStorage.Shared.Types)
local Widgets = require(script.Parent.Widgets)

export type App = "Collection" | "Pet"
export type BoardView = {
	update: ({ Types.Order }?) -> (), -- nil while packing, which also closes it
	setOpen: (boolean) -> (),
	isOpen: () -> boolean,
	setCoins: (number) -> (),
	tick: () -> (), -- the clock
}

type Card = {
	frame: Frame,
	edge: UIStroke,
	rarity: TextLabel,
	face: TextLabel,
	avatar: ImageLabel, -- over the face, for a real person
	tag: TextLabel,
	name: TextLabel,
	wishDot: Frame,
	wish: TextLabel,
	size: TextLabel,
	pay: TextLabel,
	take: TextButton,
}

local WINDOW_WIDTH, WINDOW_HEIGHT = 1010, 420
local CARD_WIDTH = 232
local MOST_CARDS = 4 -- with the biggest Studio, see Upgrades
local CARDS_TOP, CARD_HEIGHT, CARD_GAP = 100, 300, 14
local EDGE = 14 -- of the pink frame around the screen, in pixels
local BAR_HEIGHT = 44
local WHITE = Color3.fromRGB(255, 255, 255)
local FRAME = Color3.fromRGB(255, 190, 212)
local WALLPAPER = {
	Color3.fromRGB(255, 200, 218),
	Color3.fromRGB(255, 242, 224),
	Color3.fromRGB(206, 226, 255),
}
-- Customers have no pictures, so each always gets the same animal.
local FACES = { "🐰", "🐻", "🦊", "🐱", "🐼", "🐨", "🐹", "🐸", "🐶", "🐥" }
local FACE_COLORS = {
	Color3.fromRGB(255, 214, 226),
	Color3.fromRGB(255, 232, 196),
	Color3.fromRGB(206, 240, 224),
	Color3.fromRGB(222, 212, 255),
}
local CARD_COLORS: { [Types.Rarity]: Color3 } = {
	Common = Color3.fromRGB(255, 247, 249),
	Rare = Color3.fromRGB(232, 242, 255),
	Legendary = Color3.fromRGB(255, 244, 212),
}
local APPS: { { app: App, icon: string } } = {
	{ app = "Collection", icon = "📖" },
	{ app = "Pet", icon = "🐾" },
}

local BoardView = {}

local function newFrame(
	name: string,
	position: UDim2,
	size: UDim2,
	color: Color3,
	parent: Instance
): Frame
	local frame = Instance.new("Frame")
	frame.Name = name
	frame.Position = position
	frame.Size = size
	frame.BackgroundColor3 = color
	frame.BorderSizePixel = 0
	frame.Parent = parent
	return frame
end

local function makeCircle(target: GuiObject)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.5, 0)
	corner.Parent = target
end

local function centered(
	name: string,
	y: number,
	height: number,
	parent: Instance,
	textSize: number
): TextLabel
	local label =
		Widgets.label(name, UDim2.fromOffset(8, y), UDim2.new(1, -16, 0, height), parent, textSize)
	label.TextXAlignment = Enum.TextXAlignment.Center
	return label
end

local function buildCard(index: number, parent: Instance): Card
	local size = UDim2.fromOffset(CARD_WIDTH, CARD_HEIGHT)
	local frame = newFrame(`Offer{index}`, UDim2.new(), size, WHITE, parent)
	Widgets.round(frame)
	local edge = Instance.new("UIStroke")
	edge.Thickness = 3
	edge.Parent = frame

	local rarity = centered("Rarity", 12, 26, frame, 16)
	rarity.AnchorPoint = Vector2.new(0.5, 0)
	rarity.Position = UDim2.new(0.5, 0, 0, 12)
	rarity.Size = UDim2.fromOffset(130, 26)
	rarity.BackgroundTransparency = 0
	rarity.TextColor3 = WHITE
	rarity.Font = Enum.Font.FredokaOne
	makeCircle(rarity)

	local face = centered("Face", 48, 84, frame, 52)
	face.AnchorPoint = Vector2.new(0.5, 0)
	face.Position = UDim2.new(0.5, 0, 0, 48)
	face.Size = UDim2.fromOffset(84, 84)
	face.BackgroundTransparency = 0
	face.TextColor3 = WHITE -- emoji are tinted by the text colour
	makeCircle(face)

	local avatar = Widgets.avatar(UDim2.new(), 84, face)
	local tag = centered("Tag", 118, 20, frame, 13)
	tag.AnchorPoint = Vector2.new(0.5, 0)
	tag.Position = UDim2.new(0.5, 0, 0, 118)
	tag.Size = UDim2.fromOffset(92, 20)
	tag.BackgroundTransparency = 0
	tag.TextColor3 = WHITE
	tag.Font = Enum.Font.FredokaOne
	tag.ZIndex = 2
	makeCircle(tag)

	local name = centered("Customer", 138, 28, frame, 20)
	name.TextTruncate = Enum.TextTruncate.AtEnd
	name.Font = Enum.Font.FredokaOne
	local wish = centered("Wish", 166, 22, frame, 14)
	local wishDot =
		newFrame("WishDot", UDim2.fromOffset(16, 200), UDim2.fromOffset(18, 18), WHITE, frame)
	makeCircle(wishDot)
	local count =
		Widgets.label("Size", UDim2.fromOffset(40, 196), UDim2.fromOffset(90, 26), frame, 15)
	CoinIcon.new(frame, UDim2.new(1, -124, 0, 195), 28)
	local pay = Widgets.label("Pay", UDim2.new(1, -92, 0, 196), UDim2.fromOffset(84, 26), frame, 16)
	pay.Font = Enum.Font.GothamBold
	local take =
		Widgets.button("Take", UDim2.new(0, 14, 1, -62), UDim2.new(1, -28, 0, 48), frame, 24)
	take.Font = Enum.Font.FredokaOne
	take.BackgroundColor3 = Widgets.Colors.Buy
	return {
		frame = frame,
		edge = edge,
		rarity = rarity,
		face = face,
		avatar = avatar,
		tag = tag,
		name = name,
		wishDot = wishDot,
		wish = wish,
		size = count,
		pay = pay,
		take = take,
	}
end

local function showOrder(card: Card, order: Types.Order)
	local sweet = Sweets.find(order.wish)
	local color = Widgets.RarityColors[order.rarity]
	local who = table.find(GameConfig.Customers, order.customer) or 1
	card.edge.Color = color
	card.rarity.Text = order.rarity
	card.rarity.BackgroundColor3 = color
	card.frame.BackgroundColor3 = CARD_COLORS[order.rarity]
	card.face.Text = FACES[(who - 1) % #FACES + 1]
	card.face.BackgroundColor3 = FACE_COLORS[(who - 1) % #FACE_COLORS + 1]
	local guest = order.guest
	Widgets.showAvatar(card.avatar, if guest then guest.userId else nil)
	card.tag.Visible = guest ~= nil
	if guest then
		local isFriend = guest.kind == "Friend"
		card.tag.Text = if isFriend then "Friend ♥" else "Here now"
		card.tag.BackgroundColor3 = if isFriend then Widgets.Colors.Button else Widgets.Colors.Buy
	end
	card.name.Text = order.customer
	card.wish.Text = `Loves: {if sweet then sweet.name else order.wish}`
	if sweet then
		local rgb = sweet.color
		card.wishDot.BackgroundColor3 = Color3.fromRGB(rgb[1], rgb[2], rgb[3])
	end
	card.size.Text = `{order.size} beads`
	card.pay.Text = `pays {GameConfig.OrderPay[order.rarity]}x`
	card.pay.TextColor3 = color
end

-- onApp opens another screen. onClosed runs whenever the computer is switched off.
function BoardView.new(
	parent: Instance,
	onTake: (string) -> (),
	onApp: (App) -> (),
	onClosed: () -> ()
): BoardView
	-- The computer's pink frame fills the player's screen, with the desktop in it.
	local root = newFrame("OrderBoard", UDim2.new(), UDim2.fromScale(1, 1), FRAME, parent)
	root.Visible = false
	root.Active = true -- keeps clicks away from the shop behind it
	local desktop = newFrame(
		"Desktop",
		UDim2.fromOffset(EDGE, EDGE),
		UDim2.new(1, -EDGE * 2, 1, -EDGE * 2),
		WHITE,
		root
	)
	Widgets.round(desktop)
	local shades = Instance.new("UIGradient")
	shades.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, WALLPAPER[1]),
		ColorSequenceKeypoint.new(0.5, WALLPAPER[2]),
		ColorSequenceKeypoint.new(1, WALLPAPER[3]),
	})
	shades.Rotation = 25
	shades.Parent = desktop

	-- Roblox's own buttons cover the left end of the bar.
	local bar = newFrame("Bar", UDim2.new(), UDim2.new(1, 0, 0, BAR_HEIGHT), WHITE, desktop)
	bar.BackgroundTransparency = 0.35
	Widgets.round(bar)
	local function barLabel(name: string, x: UDim, width: number, text: string): TextLabel
		local size = UDim2.new(0, width, 1, 0)
		local label = Widgets.label(name, UDim2.new(x, UDim.new()), size, bar, 18)
		label.Font = Enum.Font.FredokaOne
		label.Text = text
		return label
	end
	barLabel("Brand", UDim.new(0, 220), 200, "🌸 Sweet Desk")
	CoinIcon.new(bar, UDim2.new(1, -240, 0, 7), 30)
	local coins = barLabel("Coins", UDim.new(1, -204), 100, "")
	local clock = barLabel("Clock", UDim.new(1, -84), 70, "")

	local window = Widgets.panel(
		"Orders",
		Vector2.new(0.5, 0.5),
		UDim2.new(0.5, 0, 0.5, -22),
		UDim2.fromOffset(WINDOW_WIDTH, WINDOW_HEIGHT),
		desktop
	)
	local icon =
		Widgets.label("Icon", UDim2.fromOffset(22, 18), UDim2.fromOffset(60, 60), window, 46)
	icon.Text = "📋"
	icon.TextColor3 = WHITE
	local title =
		Widgets.label("Title", UDim2.fromOffset(88, 16), UDim2.fromOffset(500, 40), window, 34)
	title.Font = Enum.Font.FredokaOne
	title.Text = "Orders"
	local subtitle =
		Widgets.label("Subtitle", UDim2.fromOffset(90, 56), UDim2.fromOffset(500, 24), window, 15)
	subtitle.Text = "Pick who to pack for next. Taken orders make room for new ones."

	local isOpen = false
	local function setOpen(open: boolean)
		if open == isOpen then
			return
		end
		isOpen = open
		root.Visible = open
		if not open then
			onClosed()
		end
	end

	local ids: { string } = {}
	local cards: { Card } = {}
	for index = 1, MOST_CARDS do
		local card = buildCard(index, window)
		card.take.Activated:Connect(function()
			local id = ids[index]
			if id then
				onTake(id)
			end
		end)
		cards[index] = card
	end

	-- The dock: this list, the other screens, and off.
	local dock = Widgets.panel(
		"Dock",
		Vector2.new(0.5, 1),
		UDim2.new(0.5, 0, 1, -12),
		UDim2.fromOffset(88 + (#APPS + 1) * 72, 76),
		desktop
	)
	local function dockButton(name: string, text: string, place: number, color: Color3): TextButton
		local at = UDim2.fromOffset(12 + (place - 1) * 72, 9)
		local button = Widgets.button(name, at, UDim2.fromOffset(58, 58), dock, 34)
		button.Text = text
		button.BackgroundColor3 = color
		return button
	end
	local orders = dockButton("OrdersApp", "📋", 1, FRAME)
	local badge =
		Widgets.label("Badge", UDim2.new(1, -18, 0, -8), UDim2.fromOffset(26, 26), orders, 15)
	badge.BackgroundTransparency = 0
	badge.BackgroundColor3 = Widgets.Colors.Bad
	badge.TextColor3 = WHITE
	badge.Font = Enum.Font.GothamBold
	badge.TextXAlignment = Enum.TextXAlignment.Center
	makeCircle(badge)
	for index, setup in APPS do
		local button = dockButton(`{setup.app}App`, setup.icon, index + 1, WHITE)
		button.Activated:Connect(function()
			setOpen(false)
			onApp(setup.app)
		end)
	end
	local off = dockButton("Off", "X", #APPS + 2, Widgets.Colors.Button)
	off.Font = Enum.Font.FredokaOne
	off.Activated:Connect(function()
		setOpen(false)
	end)

	return {
		setOpen = setOpen,
		isOpen = function(): boolean
			return isOpen
		end,
		setCoins = function(amount: number)
			coins.Text = Format.short(amount)
		end,
		tick = function()
			clock.Text = os.date("%H:%M") :: string
		end,
		update = function(board: { Types.Order }?)
			if not board then
				setOpen(false)
			end
			badge.Text = tostring(if board then #board else 0)
			local count = if board then #board else 0
			local left = (WINDOW_WIDTH - count * (CARD_WIDTH + CARD_GAP) + CARD_GAP) / 2
			for index, card in cards do
				local x = left + (index - 1) * (CARD_WIDTH + CARD_GAP)
				card.frame.Position = UDim2.fromOffset(x, CARDS_TOP)
				local order = if board then board[index] else nil
				card.frame.Visible = order ~= nil
				ids[index] = if order then order.id else nil :: any
				if order then
					showOrder(card, order)
				end
			end
		end,
	}
end

return BoardView
