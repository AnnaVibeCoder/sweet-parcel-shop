--!strict
-- The 7-day bonus: six cards with more and more coins, and a big one for the last day. Opens by
-- itself once when a bonus becomes ready; the menu opens it any time.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Candy = require(script.Parent.Candy)
local Daily = require(ReplicatedStorage.Shared.Daily)
local Format = require(ReplicatedStorage.Shared.Format)
local GameConfig = require(ReplicatedStorage.Shared.Config.GameConfig)
local Types = require(ReplicatedStorage.Shared.Types)
local Widgets = require(script.Parent.Widgets)

export type DailyView = {
	update: (Types.ProfileView) -> (),
	tick: () -> (),
	isReady: () -> boolean,
	setOpen: (boolean) -> (),
	isOpen: () -> boolean,
}

type Card = {
	frame: Frame,
	edge: UIStroke,
	color: Color3, -- of the edge
	today: TextLabel,
	check: TextLabel,
	fade: Frame, -- over a day that is done
	growth: UIScale,
}

local WHITE = Color3.fromRGB(255, 255, 255)
local BROWN = Candy.Colors.Words
local PINK, PINK_EDGE = Color3.fromRGB(255, 168, 200), Color3.fromRGB(214, 96, 142)
local GREEN = Color3.fromRGB(112, 200, 150)
local GREEN_EDGE = Color3.fromRGB(62, 146, 104)
local WAITING, WAITING_EDGE = Color3.fromRGB(226, 212, 212), Color3.fromRGB(176, 156, 158)

-- Six small cards in two rows, and the last day beside them, as high as both rows.
local COLUMNS = 3
local CARD = Vector2.new(116, 112)
local GAP, SIDE, TOP = 12, 24, 84
local LAST_WIDTH = 176
local LAST_HEIGHT = CARD.Y * 2 + GAP
local WIDTH = SIDE * 2 + COLUMNS * (CARD.X + GAP) + LAST_WIDTH
local HEIGHT = TOP + LAST_HEIGHT + 92
local CORNER = 20
local EDGE, TODAY_EDGE = 2, 4

local COLORS: { { fill: Color3, edge: Color3 } } = {
	{ fill = Color3.fromRGB(255, 205, 220), edge = Color3.fromRGB(214, 128, 158) },
	{ fill = Color3.fromRGB(255, 218, 190), edge = Color3.fromRGB(210, 146, 110) },
	{ fill = Color3.fromRGB(255, 237, 176), edge = Color3.fromRGB(210, 166, 84) },
	{ fill = Color3.fromRGB(196, 240, 217), edge = Color3.fromRGB(106, 172, 138) },
	{ fill = Color3.fromRGB(200, 224, 255), edge = Color3.fromRGB(118, 150, 206) },
	{ fill = Color3.fromRGB(222, 208, 255), edge = Color3.fromRGB(150, 126, 204) },
	{ fill = Color3.fromRGB(255, 214, 120), edge = Color3.fromRGB(216, 148, 48) },
}
-- Where the coins of each day lie, from the middle of its card: x, y and size.
local PILES: { { { number } } } = {
	{ { 0, 0, 50 } },
	{ { 13, -5, 42 }, { -12, 4, 46 } },
	{ { 0, -11, 40 }, { 18, 5, 42 }, { -17, 5, 42 } },
	{ { -14, -10, 38 }, { 15, -10, 38 }, { 19, 8, 40 }, { -17, 8, 42 } },
	{ { 0, -14, 38 }, { -23, -3, 38 }, { 23, -3, 38 }, { 13, 10, 40 }, { -12, 10, 42 } },
	{
		{ -12, -15, 36 },
		{ 14, -15, 36 },
		{ -29, 0, 38 },
		{ 29, 0, 38 },
		{ 14, 9, 42 },
		{ -13, 9, 44 },
	},
}
local PULSE = TweenInfo.new(0.75, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true)

local DailyView = {}

local function words(
	name: string,
	text: string,
	position: UDim2,
	size: UDim2,
	parent: Instance,
	textSize: number
): TextLabel
	local label = Widgets.label(name, position, size, parent, textSize)
	label.Font = Enum.Font.FredokaOne
	label.TextColor3 = BROWN
	label.TextXAlignment = Enum.TextXAlignment.Center
	label.Text = text
	label.ZIndex = 3
	return label
end

local function buildCard(day: number, coins: number, isLast: boolean, parent: Instance): Card
	local column, row = (day - 1) % COLUMNS, (day - 1) // COLUMNS
	local size = if isLast then Vector2.new(LAST_WIDTH, LAST_HEIGHT) else CARD
	local left = if isLast then SIDE + COLUMNS * (CARD.X + GAP) else SIDE + column * (CARD.X + GAP)
	local top = if isLast then TOP else TOP + row * (CARD.Y + GAP)
	local colors = COLORS[math.min(day, #COLORS)]

	local frame = Instance.new("Frame")
	frame.Name = `Day{day}`
	frame.AnchorPoint = Vector2.new(0.5, 0.5) -- so that it grows from its middle
	frame.Position = UDim2.fromOffset(left + size.X / 2, top + size.Y / 2)
	frame.Size = UDim2.fromOffset(size.X, size.Y)
	frame.BorderSizePixel = 0
	frame.Parent = parent
	Candy.corner(frame, CORNER)
	Candy.shade(frame, colors.fill)
	local edge = Candy.outline(frame, colors.edge, EDGE)
	Candy.shine(frame, CORNER)
	local growth = Instance.new("UIScale")
	growth.Parent = frame

	local wide = UDim2.new(1, 0, 0, 24)
	words("Title", `Day {day}`, UDim2.fromOffset(0, 8), wide, frame, if isLast then 24 else 17)
	if isLast then
		local middle = UDim2.new(0.5, 0, 0, 112)
		Candy.picture(Candy.Images.Coin, middle + UDim2.fromOffset(-44, 38), 52, frame).ZIndex = 2
		Candy.picture(Candy.Images.Present, middle, 122, frame).ZIndex = 2
		Candy.picture(Candy.Images.Coin, middle + UDim2.fromOffset(46, 42), 56, frame).ZIndex = 2
		Candy.sparkle(middle + UDim2.fromOffset(-66, -34), 20, WHITE, frame)
		Candy.sparkle(middle + UDim2.fromOffset(68, -22), 15, WHITE, frame)
		Candy.sparkle(middle + UDim2.fromOffset(-70, 14), 12, WHITE, frame)
		words("Amount", `{coins}`, UDim2.new(0, 0, 1, -52), UDim2.new(1, 0, 0, 40), frame, 38)
	else
		local middle = UDim2.new(0.5, 0, 0, 58)
		for _, coin in PILES[math.min(day, #PILES)] do
			local at = middle + UDim2.fromOffset(coin[1], coin[2])
			Candy.picture(Candy.Images.Coin, at, coin[3], frame)
		end
		Candy.sparkle(middle + UDim2.fromOffset(-46, -14), 12, WHITE, frame)
		Candy.sparkle(middle + UDim2.fromOffset(47, 10), 10, WHITE, frame)
		words("Amount", `{coins}`, UDim2.new(0, 0, 1, -30), wide, frame, 22)
	end

	local fade = Instance.new("Frame")
	fade.Name = "Fade"
	fade.Size = UDim2.fromScale(1, 1)
	fade.BackgroundColor3 = Candy.Colors.Cream
	fade.BackgroundTransparency = 0.4
	fade.BorderSizePixel = 0
	fade.ZIndex = 4
	fade.Visible = false
	fade.Parent = frame
	Candy.corner(fade, CORNER)

	local tick = UDim2.fromOffset(32, 32)
	local check = Candy.pill("Check", "✓", UDim2.new(1, -24, 0, -8), tick, GREEN, frame)
	check.TextSize = 21
	check.ZIndex = 5
	check.Visible = false
	local tag = UDim2.fromOffset(66, 26)
	local today = Candy.pill(
		"Today",
		"Today!",
		UDim2.new(0.5, -33, 0, -16),
		tag,
		Color3.fromRGB(230, 62, 88),
		frame
	)
	today.ZIndex = 5
	today.Visible = false
	Candy.rays(UDim2.fromScale(1, 0), 45, today)
	return {
		frame = frame,
		edge = edge,
		color = colors.edge,
		today = today,
		check = check,
		fade = fade,
		growth = growth,
	}
end

-- A ribbon over the top edge, with a present on one side and a coin on the other.
local function buildTitle(panel: Frame)
	local ribbon = Instance.new("Frame")
	ribbon.Name = "Ribbon"
	ribbon.AnchorPoint = Vector2.new(0.5, 0.5)
	ribbon.Position = UDim2.new(0.5, 0, 0, 4)
	ribbon.Size = UDim2.fromOffset(300, 58)
	ribbon.BorderSizePixel = 0
	ribbon.ZIndex = 3
	ribbon.Parent = panel
	Candy.corner(ribbon, 26)
	Candy.shade(ribbon, PINK)
	Candy.outline(ribbon, PINK_EDGE, EDGE)
	Candy.shine(ribbon, 26)
	words("Title", "Daily bonus", UDim2.new(), UDim2.fromScale(1, 1), ribbon, 32)
	Candy.picture(Candy.Images.Present, UDim2.fromOffset(4, 22), 74, ribbon).ZIndex = 4
	Candy.picture(Candy.Images.Coin, UDim2.new(1, -4, 0, 24), 66, ribbon).ZIndex = 4
	Candy.rays(UDim2.fromOffset(-34, 0), -55, ribbon)
	Candy.rays(UDim2.new(1, 32, 0, 0), 55, ribbon)
end

function DailyView.new(parent: Instance, now: () -> number, onClaim: () -> ()): DailyView
	local panel = Widgets.panel(
		"DailyPanel",
		Vector2.new(0.5, 0.5),
		UDim2.new(0.5, 0, 0.5, 14),
		UDim2.fromOffset(WIDTH, HEIGHT),
		parent
	)
	panel.Visible = false
	panel.ZIndex = 6
	local round = panel:FindFirstChildOfClass("UICorner") :: UICorner
	round.CornerRadius = UDim.new(0, 30)
	Candy.shade(panel, Color3.fromRGB(255, 240, 238))
	Candy.outline(panel, PINK_EDGE, 3)
	Candy.shine(panel, 30)
	buildTitle(panel)
	local hint = "Come back every day: the gifts grow! Miss a day, and they start again."
	words("Hint", hint, UDim2.fromOffset(20, 40), UDim2.new(1, -40, 0, 24), panel, 16)

	Widgets.closeButton(panel)
	local close = panel:FindFirstChild("X") :: TextButton
	close.Position = UDim2.new(1, -30, 0, -14)
	close.Size = UDim2.fromOffset(44, 44)
	close.Font = Enum.Font.FredokaOne
	close.TextSize = 22
	close.ZIndex = 4
	(close:FindFirstChildOfClass("UICorner") :: UICorner).CornerRadius = UDim.new(0.5, 0)
	Candy.outline(close, PINK_EDGE, EDGE)

	local cards: { Card } = {}
	for day, coins in GameConfig.DailyCoins do
		cards[day] = buildCard(day, coins, day == #GameConfig.DailyCoins, panel)
	end

	local claim =
		Widgets.button("Claim", UDim2.new(0.5, -150, 1, -74), UDim2.fromOffset(300, 56), panel, 28);
	(claim:FindFirstChildOfClass("UICorner") :: UICorner).CornerRadius = UDim.new(0, 24)
	claim.Font = Enum.Font.FredokaOne
	local claimEdge = Candy.outline(claim, GREEN_EDGE, EDGE)
	Candy.shine(claim, 24)
	claim.Activated:Connect(function()
		if claim.Active then
			Widgets.setEnabled(claim, false) -- until the server answers
			onClaim()
		end
	end)

	local profile: Types.ProfileView? = nil
	local shown: number? = nil -- the bonus day ready when last drawn
	local pulse: Tween? = nil

	local function readyDay(): number?
		local own = profile
		return if own then Daily.ready(own.lastClaim, own.lastBonusDay, Daily.today(now())) else nil
	end

	local function setPulse(day: number?)
		if pulse then
			pulse:Cancel()
			pulse = nil
		end
		for index, card in cards do
			card.growth.Scale = 1
			if index == day then
				pulse = TweenService:Create(card.growth, PULSE, { Scale = 1.05 })
			end
		end
		if pulse then
			pulse:Play()
		end
	end

	local function showClaim()
		local ready = readyDay()
		claim.Text = if ready
			then `Claim {GameConfig.DailyCoins[ready]} coins!`
			else `Next gift in {Format.wait((Daily.today(now()) + 1) * 86400 - now())}`
		claim.TextSize = if ready then 28 else 22
	end

	local function render()
		local ready = readyDay()
		if ready ~= shown then
			shown = ready
			panel.Visible = ready ~= nil
			setPulse(ready)
		end
		-- With nothing to claim, everything up to the last claimed day is done.
		local done = if ready then ready - 1 elseif profile then profile.lastBonusDay else 0
		for day, card in cards do
			local isToday = day == ready
			card.today.Visible = isToday
			card.check.Visible = day <= done
			card.fade.Visible = day <= done
			card.edge.Color = if isToday then Candy.Colors.Gold else card.color
			card.edge.Thickness = if isToday then TODAY_EDGE else EDGE
			card.frame.ZIndex = if isToday then 2 else 1 -- it grows over the others
		end
		showClaim()
	end

	local function wake()
		local isReady = readyDay() ~= nil
		Widgets.setEnabled(claim, isReady, GREEN)
		if not isReady then
			claim.BackgroundColor3 = WAITING
		end
		claim.TextColor3 = if isReady then WHITE else BROWN
		claimEdge.Color = if isReady then GREEN_EDGE else WAITING_EDGE
	end

	return {
		update = function(own: Types.ProfileView)
			profile = own
			render()
			wake()
		end,
		tick = function() -- midnight may pass while playing
			if readyDay() ~= shown then
				render()
				wake()
			elseif panel.Visible then
				showClaim()
			end
		end,
		isReady = function(): boolean
			return readyDay() ~= nil
		end,
		setOpen = function(open: boolean)
			panel.Visible = open
			if open then
				showClaim()
			end
		end,
		isOpen = function(): boolean
			return panel.Visible
		end,
	}
end

return DailyView
