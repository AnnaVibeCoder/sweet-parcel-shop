--!strict
-- The pet's screen: a picture, its level, four trait cards, the latest rolls, and two buttons.
-- A roll shows its traits one after another.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Format = require(ReplicatedStorage.Shared.Format)
local GameConfig = require(ReplicatedStorage.Shared.Config.GameConfig)
local Pets = require(ReplicatedStorage.Shared.Config.Pets)
local PetModels = require(ReplicatedStorage.Shared.PetModels)
local Types = require(ReplicatedStorage.Shared.Types)
local Widgets = require(script.Parent.Widgets)

export type PetView = {
	update: (Types.ProfileView) -> (),
	tick: () -> (), -- call about once a second, for the countdown
	setOpen: (boolean) -> (),
	isOpen: () -> boolean,
}

type Card = {
	stroke: UIStroke,
	tag: TextLabel,
	icon: TextLabel,
	name: TextLabel,
	detail: TextLabel,
}
type Thumb = {
	button: TextButton,
	stroke: UIStroke,
	picture: ViewportFrame,
	tag: TextLabel,
	dots: { Frame },
}

local WIDTH, HEIGHT = 780, 404
local PICTURE = 226
local RIGHT = 262 -- where the right half starts
local CARD_WIDTH, CARD_HEIGHT = 244, 62
local STEP_SECONDS = 0.1
local STEPS = math.round(GameConfig.PetRollSeconds / STEP_SECONDS)
local FIRST_REVEAL, REVEAL_EVERY = 8, 5 -- in steps
local ANSWER_SECONDS = 2 -- the roll button sleeps this long while the server answers

local PURPLE = Color3.fromRGB(135, 90, 235)
local GREEN = Color3.fromRGB(65, 185, 120)
local PALE = Color3.fromRGB(255, 225, 236)
local HIDDEN = Color3.fromRGB(238, 205, 220)
local WHITE = Color3.fromRGB(255, 255, 255)

-- Coat and Eyes show their own colour instead of a symbol.
local ICONS: { [Pets.Slot]: string } = { Coat = "", Eyes = "", Heart = "♥", Star = "★" }
local KINDS: { [Pets.Slot]: string } =
	{ Coat = "Coat", Eyes = "Eyes", Heart = "Character", Star = "Character" }

local PetView = {}

local function pill(
	name: string,
	at: UDim2,
	size: UDim2,
	color: Color3,
	parent: Instance
): TextLabel
	local label = Widgets.label(name, at, size, parent, 12)
	label.BackgroundTransparency = 0
	label.BackgroundColor3 = color
	label.TextColor3 = WHITE
	label.Font = Enum.Font.GothamBold
	label.TextXAlignment = Enum.TextXAlignment.Center
	label.ZIndex = 3
	Widgets.round(label)
	return label
end

local function outline(parent: GuiObject, thickness: number): UIStroke
	local stroke = Instance.new("UIStroke")
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Thickness = thickness
	stroke.Color = HIDDEN
	stroke.Parent = parent
	return stroke
end

local function buildPicture(name: string, at: UDim2, size: number, parent: Instance): ViewportFrame
	local picture = Instance.new("ViewportFrame")
	picture.Name = name
	picture.Position = at
	picture.Size = UDim2.fromOffset(size, size)
	picture.BackgroundColor3 = PALE
	picture.BorderSizePixel = 0
	picture.Ambient = Color3.fromRGB(190, 180, 190)
	picture.LightColor = Color3.fromRGB(255, 250, 245)
	picture.LightDirection = Vector3.new(0.4, -1, 1)
	picture.Parent = parent
	Widgets.round(picture)
	return picture
end

-- Shows a look, or nothing for "". Close-ups show just the face.
local function showPicture(picture: ViewportFrame, look: string, isCloseUp: boolean)
	if picture:GetAttribute("Look") == look then
		return
	end
	picture:SetAttribute("Look", look)
	for _, child in picture:GetChildren() do
		if child:IsA("Model") or child:IsA("Camera") then
			child:Destroy()
		end
	end
	local pet = Pets.read(look)
	if not pet then
		return
	end
	PetModels.build(pet, CFrame.new(), 1, picture)
	local camera = Instance.new("Camera")
	camera.FieldOfView = 30
	local target = if isCloseUp then Vector3.new(0, 2.75, 0) else Vector3.new(0, 2, 0)
	local from = if isCloseUp then Vector3.new(0, 2.8, -6.5) else Vector3.new(-2.2, 3, -9)
	camera.CFrame = CFrame.lookAt(from, target)
	camera.Parent = picture
	picture.CurrentCamera = camera
end

local function buildCard(index: number, slot: Pets.Slot, parent: Instance): Card
	local column, row = (index - 1) % 2, (index - 1) // 2
	local frame = Instance.new("Frame")
	frame.Name = `{slot}Card`
	frame.Position =
		UDim2.fromOffset(RIGHT + column * (CARD_WIDTH + 14), 122 + row * (CARD_HEIGHT + 18))
	frame.Size = UDim2.fromOffset(CARD_WIDTH, CARD_HEIGHT)
	frame.BackgroundColor3 = WHITE
	frame.BorderSizePixel = 0
	frame.Parent = parent
	Widgets.round(frame)
	local icon =
		Widgets.label("Icon", UDim2.fromOffset(10, 12), UDim2.fromOffset(42, 42), frame, 28)
	icon.BackgroundTransparency = 0
	icon.BackgroundColor3 = PALE
	icon.TextXAlignment = Enum.TextXAlignment.Center
	Widgets.round(icon)
	local name =
		Widgets.label("Name", UDim2.fromOffset(62, 12), UDim2.new(1, -70, 0, 24), frame, 19)
	name.Font = Enum.Font.GothamBold
	local detail =
		Widgets.label("Detail", UDim2.fromOffset(62, 36), UDim2.new(1, -70, 0, 18), frame, 13)
	return {
		stroke = outline(frame, 2.5),
		tag = pill("Rarity", UDim2.fromOffset(14, -10), UDim2.fromOffset(86, 20), HIDDEN, frame),
		icon = icon,
		name = name,
		detail = detail,
	}
end

local function showCard(card: Card, slot: Pets.Slot, trait: any)
	local color = Widgets.RarityColors[trait.rarity]
	card.stroke.Color = color
	card.tag.Visible = true
	card.tag.Text = trait.rarity
	card.tag.BackgroundColor3 = color
	card.name.Text = trait.key
	card.name.TextTransparency = 0
	card.detail.Text = `{KINDS[slot]} · {trait.chance}% chance`
	card.icon.Text = ICONS[slot]
	local tint = trait.base or trait.right
	card.icon.TextColor3 = color
	card.icon.BackgroundColor3 = if tint then Color3.fromRGB(tint[1], tint[2], tint[3]) else PALE
end

local function hideCard(card: Card, slot: Pets.Slot, guess: string)
	card.stroke.Color = HIDDEN
	card.tag.Visible = false
	card.name.Text = guess
	card.name.TextTransparency = 0.5
	card.detail.Text = KINDS[slot]
	card.icon.Text = "?"
	card.icon.BackgroundColor3 = PALE
	card.icon.TextColor3 = Widgets.Colors.Button
end

local function buildThumb(index: number, parent: Instance): Thumb
	local size = 48
	local button = Widgets.button(
		`Look{index}`,
		UDim2.fromOffset(18 + (index - 1) * (size + 10), 282),
		UDim2.fromOffset(size, size),
		parent
	)
	button.Text = ""
	button.BackgroundColor3 = WHITE
	local picture = buildPicture("Face", UDim2.new(), size, button)
	picture.Active = false
	local dots: { Frame } = {}
	for dot = 1, #Pets.Slots do
		local frame = Instance.new("Frame")
		frame.Name = `Dot{dot}`
		frame.Position = UDim2.fromOffset(2 + (dot - 1) * 12, size + 7)
		frame.Size = UDim2.fromOffset(8, 8)
		frame.BorderSizePixel = 0
		frame.Parent = button
		Widgets.round(frame)
		dots[dot] = frame
	end
	local tag = pill("Tag", UDim2.fromOffset(-3, -12), UDim2.fromOffset(54, 18), GREEN, button)
	return {
		button = button,
		stroke = outline(button, 2.5),
		picture = picture,
		tag = tag,
		dots = dots,
	}
end

local function showThumb(thumb: Thumb, look: string, isChosen: boolean, tag: string)
	local pet = Pets.read(look)
	Widgets.setEnabled(thumb.button, pet ~= nil, WHITE)
	thumb.button.BackgroundColor3 = WHITE
	thumb.stroke.Color = if isChosen then Widgets.Colors.Button else HIDDEN
	thumb.picture.Visible = pet ~= nil
	showPicture(thumb.picture, look, true)
	thumb.tag.Visible = tag ~= ""
	thumb.tag.Text = tag
	thumb.tag.BackgroundColor3 = if tag == "New" then Widgets.Colors.Button else GREEN
	for index, slot in Pets.Slots do
		thumb.dots[index].Visible = pet ~= nil
		if pet then
			thumb.dots[index].BackgroundColor3 = Widgets.RarityColors[(pet :: any)[slot].rarity]
		end
	end
end

local function guessTrait(slot: Pets.Slot, step: number): string
	local traits = Pets.Traits[slot]
	return traits[(step * 5 + #slot) % #traits + 1].key
end

-- Every possible trait and its chance. Roblox requires this before a paid roll.
local function buildDetails(parent: Instance): Frame
	local details = Instance.new("Frame")
	details.Name = "Details"
	details.Size = UDim2.fromScale(1, 1)
	details.BackgroundColor3 = Widgets.Colors.Panel
	details.BorderSizePixel = 0
	details.Visible = false
	details.ZIndex = 10
	details.Active = true -- keeps clicks away from what is below
	details.Parent = parent
	Widgets.round(details)
	local title =
		Widgets.label("Title", UDim2.fromOffset(20, 12), UDim2.fromOffset(600, 34), details, 24)
	title.Font = Enum.Font.GothamBold
	title.Text = "What can a roll give?"
	Widgets.label("Rules", UDim2.fromOffset(20, 48), UDim2.new(1, -40, 0, 40), details, 14).Text = "Every roll, free or bought, gives a cat (50%) or a dog (50%) and one trait from each list, "
		.. `with these chances. Your last {GameConfig.PetRecent} other looks are kept.`
	for index, slot in Pets.Slots do
		local x = 20 + (index - 1) * 188
		local heading = Widgets.label(
			`{slot}Heading`,
			UDim2.fromOffset(x, 100),
			UDim2.fromOffset(176, 24),
			details,
			17
		)
		heading.Font = Enum.Font.GothamBold
		heading.Text = if slot == "Heart"
			then "Character ♥"
			elseif slot == "Star" then "Character ★"
			else KINDS[slot]
		for row, trait in Pets.Traits[slot] do
			local line = Widgets.label(
				`{slot}{row}`,
				UDim2.fromOffset(x, 100 + row * 30),
				UDim2.fromOffset(176, 28),
				details,
				15
			)
			line.TextColor3 = Widgets.RarityColors[trait.rarity]
			line.Font = Enum.Font.GothamBold
			line.Text = `{trait.key}: {trait.chance}%`
		end
	end
	Widgets.closeButton(details)
	return details
end

-- canBuy says whether this player may buy rolls. onRoll uses the free roll or asks to buy one;
-- the server decides which.
function PetView.new(
	parent: Instance,
	now: () -> number,
	canBuy: () -> boolean,
	onRoll: () -> (),
	onUse: (look: string) -> ()
): PetView
	local panel = Widgets.panel(
		"PetPanel",
		Vector2.new(0.5, 0.5),
		UDim2.fromScale(0.5, 0.5),
		UDim2.fromOffset(WIDTH, HEIGHT),
		parent
	)
	panel.Visible = false
	panel.ZIndex = 5
	Widgets.closeButton(panel)

	local picture = buildPicture("Picture", UDim2.fromOffset(18, 18), PICTURE, panel)
	local mystery = Widgets.label(
		"Mystery",
		UDim2.fromOffset(18, 18),
		UDim2.fromOffset(PICTURE, PICTURE),
		panel,
		110
	)
	mystery.Font = Enum.Font.GothamBlack
	mystery.TextColor3 = Widgets.Colors.Button
	mystery.TextXAlignment = Enum.TextXAlignment.Center
	mystery.ZIndex = 2
	mystery.Text = "?"
	Widgets.label("RollsTitle", UDim2.fromOffset(18, 250), UDim2.fromOffset(200, 16), panel, 12).Text =
		"LAST ROLLS"

	local title =
		Widgets.label("Title", UDim2.fromOffset(RIGHT, 16), UDim2.fromOffset(250, 36), panel, 30)
	title.Font = Enum.Font.FredokaOne
	local bonus = pill(
		"Bonus",
		UDim2.fromOffset(WIDTH - 194, 18),
		UDim2.fromOffset(130, 32),
		Color3.fromRGB(218, 248, 228),
		panel
	)
	bonus.TextColor3 = Color3.fromRGB(35, 140, 90)
	bonus.TextSize = 16
	local growth =
		Widgets.label("Growth", UDim2.fromOffset(RIGHT, 56), UDim2.fromOffset(500, 18), panel, 13)
	growth.Font = Enum.Font.GothamBold
	local track = Instance.new("Frame")
	track.Name = "Track"
	track.Position = UDim2.fromOffset(RIGHT, 82)
	track.Size = UDim2.fromOffset(424, 14)
	track.BackgroundColor3 = PALE
	track.BorderSizePixel = 0
	track.Parent = panel
	Widgets.round(track)
	local fill = track:Clone()
	fill.Name = "Fill"
	fill.Position = UDim2.new()
	fill.BackgroundColor3 = Widgets.Colors.Button
	fill.Parent = track
	local count = Widgets.label(
		"Count",
		UDim2.fromOffset(RIGHT + 430, 78),
		UDim2.fromOffset(72, 22),
		panel,
		15
	)
	count.Font = Enum.Font.GothamBold
	count.TextXAlignment = Enum.TextXAlignment.Right

	local cards: { Card } = {}
	for index, slot in Pets.Slots do
		cards[index] = buildCard(index, slot, panel)
	end
	local thumbs: { Thumb } = {}
	for index = 1, GameConfig.PetRecent + 1 do
		thumbs[index] = buildThumb(index, panel)
	end

	local buttonSize = UDim2.fromOffset(CARD_WIDTH, 60)
	local roll = Widgets.button("Roll", UDim2.fromOffset(RIGHT, 298), buttonSize, panel, 22)
	local use =
		Widgets.button("Use", UDim2.fromOffset(RIGHT + CARD_WIDTH + 14, 298), buttonSize, panel, 22)
	local hint =
		Widgets.label("Hint", UDim2.fromOffset(RIGHT, 364), UDim2.fromOffset(390, 24), panel, 14)
	local details = buildDetails(panel)
	local showDetails = Widgets.button(
		"DetailsButton",
		UDim2.fromOffset(WIDTH - 122, 364),
		UDim2.fromOffset(106, 28),
		panel,
		14
	)
	showDetails.Text = "Details"
	showDetails.Activated:Connect(function()
		details.Visible = true
	end)

	local profile: Types.ProfileView? = nil
	local chosen = "" -- the look on show
	local newest = "" -- the look rolled last while this screen was used
	local isRolling = false
	local isAsking = false -- waiting for the server, or for a purchase
	local shownRolls: number? = nil -- rolls already revealed

	local function renderGrowth(own: Types.ProfileView)
		local hasPet = own.petLook ~= ""
		title.Text = if hasPet then own.petName else "Your first pet"
		bonus.Visible = hasPet
		local level, nextLevel = Pets.level(own.petOrders)
		bonus.Text = `+{math.round(level.bonus * 100)}% coins`
		if nextLevel then
			growth.Text = string.upper(
				`{level.name} · next: {nextLevel.name} +{math.round(nextLevel.bonus * 100)}% coins from orders`
			)
			fill.Size = UDim2.fromScale(math.min(1, own.petOrders / nextLevel.orders), 1)
			count.Text = `{own.petOrders} / {nextLevel.orders}`
		else
			growth.Text = string.upper(`{level.name} · fully grown`)
			fill.Size = UDim2.fromScale(1, 1)
			count.Text = tostring(own.petOrders)
		end
	end

	-- The roll button and the line below it, which change as time passes.
	local function renderRollButton(own: Types.ProfileView)
		local wait = Pets.freeRollIn(own.petFreeAt, now())
		local isFree = wait == 0
		roll.Text = if isFree
			then "Roll for free"
			elseif canBuy() then `Roll: {GameConfig.PetRollRobux} Robux`
			else `Free in {Format.wait(wait)}`
		Widgets.setEnabled(roll, not isAsking and (isFree or canBuy()), PURPLE)
		hint.Text = if own.petLook == ""
			then "Roll to meet your first cat or dog!"
			elseif isFree then "Your free roll is ready!"
			else `Next free roll in {Format.wait(wait)}`
	end

	local function render()
		local own = profile
		if not own then
			return
		end
		renderGrowth(own)
		local looks = { own.petLook, table.unpack(own.petRecent) }
		if not table.find(looks, chosen) then
			chosen = own.petLook
		end
		for index, thumb in thumbs do
			local look = looks[index] or ""
			local tag = if look == ""
				then ""
				elseif index == 1 then "Yours"
				elseif look == newest then "New"
				else ""
			showThumb(thumb, look, look ~= "" and look == chosen, tag)
		end

		local pet = Pets.read(chosen)
		mystery.Visible = pet == nil
		showPicture(picture, chosen, false)
		for index, slot in Pets.Slots do
			if pet then
				showCard(cards[index], slot, (pet :: any)[slot])
			else
				hideCard(cards[index], slot, "???")
			end
		end

		renderRollButton(own)
		local isYours = chosen == own.petLook
		use.Text = if pet and isYours then "Your look" else "Use this look"
		Widgets.setEnabled(use, pet ~= nil and not isYours, GREEN)
	end

	-- Shows the traits found so far and flickers through names for the rest.
	local function renderRoll(look: string, revealed: number, step: number)
		local pet = Pets.read(look)
		mystery.Visible = revealed == 0
		showPicture(picture, if revealed > 0 then look else "", false)
		for index, slot in Pets.Slots do
			if pet and index <= revealed then
				showCard(cards[index], slot, (pet :: any)[slot])
			else
				hideCard(cards[index], slot, guessTrait(slot, step))
			end
		end
	end

	local function spin(look: string, step: number)
		if step >= STEPS then
			isRolling = false
			chosen, newest = look, look
			render()
			return
		end
		local revealed = (step - FIRST_REVEAL) // REVEAL_EVERY + 1
		renderRoll(look, math.clamp(revealed, 0, #Pets.Slots), step)
		task.delay(STEP_SECONDS, spin, look, step + 1)
	end

	-- A new roll has arrived, free or bought: show it bit by bit.
	local function startRoll(own: Types.ProfileView)
		isRolling = true
		details.Visible = false
		Widgets.setEnabled(roll, false)
		Widgets.setEnabled(use, false)
		for _, thumb in thumbs do
			thumb.button.Active = false
		end
		hint.Text = "Rolling..."
		spin(own.petRecent[1] or own.petLook, 1)
	end

	roll.Activated:Connect(function()
		if not roll.Active then
			return
		end
		isAsking = true
		Widgets.setEnabled(roll, false)
		onRoll()
		task.delay(ANSWER_SECONDS, function()
			isAsking = false
			if profile and not isRolling then
				renderRollButton(profile)
			end
		end)
	end)
	use.Activated:Connect(function()
		if use.Active then
			Widgets.setEnabled(use, false) -- until the server answers
			newest = ""
			onUse(chosen)
		end
	end)
	for index, thumb in thumbs do
		thumb.button.Activated:Connect(function()
			local own = profile
			if thumb.button.Active and own then
				chosen = if index == 1 then own.petLook else own.petRecent[index - 1] or chosen
				render()
			end
		end)
	end

	return {
		update = function(own: Types.ProfileView)
			profile = own
			local isNewRoll = shownRolls ~= nil and own.petRolls > shownRolls
			shownRolls = own.petRolls
			if isNewRoll and not isRolling then
				startRoll(own)
			elseif not isRolling then
				render()
			end
		end,
		tick = function()
			if profile and panel.Visible and not isRolling then
				renderRollButton(profile)
			end
		end,
		setOpen = function(open: boolean)
			panel.Visible = open
			details.Visible = false
		end,
		isOpen = function(): boolean
			return panel.Visible
		end,
	}
end

return PetView
