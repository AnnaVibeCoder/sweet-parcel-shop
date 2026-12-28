--!strict
-- Builds one player's shop and redraws the parts of it that change during an order.
-- The open front faces +Z. The client finds Computer, Jar, Shelves and Parcel by name to highlight them.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CoinIcon = require(ReplicatedStorage.Shared.CoinIcon)
local Helpers = require(ReplicatedStorage.Shared.Config.Helpers)
local ItemModels = require(script.Parent.ItemModels)
local Houses = require(ReplicatedStorage.Shared.Config.Houses)
local HouseBuilder = require(script.Parent.HouseBuilder)
local InteriorBuilder = require(script.Parent.InteriorBuilder)
local Parts = require(script.Parent.Parts)
local PerchBuilder = require(script.Parent.PerchBuilder)
local Styles = require(ReplicatedStorage.Shared.Config.Styles)
local Sweets = require(ReplicatedStorage.Shared.Config.Sweets)
local Tags = require(ReplicatedStorage.Shared.Tags)
local Types = require(ReplicatedStorage.Shared.Types)

export type Look = { box: Color3, tissue: Color3, tape: Color3 }

type Shelf = {
	click: ClickDetector,
	label: TextLabel,
	coin: ImageLabel,
	display: Folder,
	base: CFrame,
}

export type Studio = {
	model: Model,
	origin: CFrame, -- middle of the floor, at floor height
	stations: CFrame, -- the same, but moved back so the shelves stand against the wall
	slot: number, -- which of the houses it is in
	house: HouseBuilder.House,
	computerClick: ClickDetector,
	screen: TextLabel,
	jarClick: ClickDetector,
	parcelClick: ClickDetector,
	parcel: Model,
	shelves: { [string]: Shelf },
	tray: Folder,
	contents: Folder,
	helpers: Folder,
	petPrompt: ProximityPrompt,
	petHome: CFrame, -- where the pet sits
	pet: Folder,
}

local CLICK_DISTANCE = 40
local SHELVES_BACK = 14 -- how far the back of the shelves is behind the middle of the stations
-- Where each helper stands: free corners of the counters, in the order of Helpers.List.
local HELPER_SPOTS =
	{ Vector3.new(3.4, 3, 0.7), Vector3.new(10.7, 3, 0.7), Vector3.new(-7, 3, 0.8) }
local SIGN_COIN = 43 -- pixels, on signs 45 pixels high
local GRID_COLUMNS = 3 -- candies on the tray and treats in the box

local PINK = Color3.fromRGB(255, 205, 220)
local CREAM = Color3.fromRGB(255, 246, 232)
local WOOD = Color3.fromRGB(226, 184, 140)
local MINT = Color3.fromRGB(190, 232, 214)
local KRAFT = Color3.fromRGB(205, 165, 120)
local LOCKED = Color3.fromRGB(150, 140, 150)
local INK = Color3.fromRGB(95, 65, 80)

local block, group, sign = Parts.block, Parts.group, Parts.sign

local StudioBuilder = {}

-- An invisible box that is easier to click than the small things inside it.
-- Keep it tight: a big one on a counter would cover the shelves behind it.
local function clickTarget(parent: Instance, size: Vector3, cf: CFrame): ClickDetector
	local target = block(parent, "ClickTarget", size, cf, CREAM)
	target.Transparency = 1
	target.CanCollide = false
	local click = Instance.new("ClickDetector")
	click.MaxActivationDistance = CLICK_DISTANCE
	click.Parent = target
	return click
end

local function gridOffset(index: number, spacing: number): Vector3
	local column = (index - 1) % GRID_COLUMNS
	local row = (index - 1) // GRID_COLUMNS
	return Vector3.new((column - 1) * spacing, 0, (row - 0.5) * spacing)
end

local function buildShelves(model: Model, origin: CFrame): { [string]: Shelf }
	local rack = group("Shelves", "Model", model)
	local shelves: { [string]: Shelf } = {}
	for index, sweet in Sweets.List do
		local column = (index - 1) % 4
		local row = (index - 1) // 4
		local base = origin * CFrame.new(-12.6 + column * 8.4, 3.5 + row * 4.5, -12.5)
		block(rack, "Board", Vector3.new(7.6, 0.4, 3), base * CFrame.new(0, -0.2, 0), WOOD)
		local plate =
			block(rack, "Plate", Vector3.new(7.2, 0.9, 0.2), base * CFrame.new(0, -0.6, 1.6), CREAM)
		local label = sign(plate, sweet.name, INK)
		shelves[sweet.key] = {
			click = clickTarget(rack, Vector3.new(7.6, 4, 3.6), base * CFrame.new(0, 1.2, 0)),
			label = label,
			coin = CoinIcon.new(label.Parent :: SurfaceGui, UDim2.fromOffset(14, 1), SIGN_COIN),
			display = group(sweet.key, "Folder", rack),
			base = base,
		}
	end
	return shelves
end

local function buildJar(model: Model, origin: CFrame): (ClickDetector, Folder)
	block(model, "JarCounter", Vector3.new(11, 3, 5), origin * CFrame.new(-7, 1.5, -1), PINK)
	local jar = group("Jar", "Model", model)
	local center = origin * CFrame.new(-9.7, 5, -1)
	local glass = block(
		jar,
		"Glass",
		Vector3.new(4, 4, 4),
		center * CFrame.Angles(0, 0, math.rad(90)),
		Color3.fromRGB(225, 245, 255)
	)
	glass.Shape = Enum.PartType.Cylinder
	glass.Transparency = 0.7
	for index = 1, 24 do
		local sweet = Sweets.List[(index - 1) % #Sweets.List + 1]
		local angle = index * 2.4
		local radius = 0.35 + 0.95 * ((index * 7) % 10) / 10
		local ball = block(
			jar,
			"Candy",
			Vector3.new(0.9, 0.9, 0.9),
			center
				* CFrame.new(
					math.cos(angle) * radius,
					-1.5 + ((index - 1) // 6) * 0.65,
					math.sin(angle) * radius
				),
			ItemModels.candyColor(sweet.key)
		)
		ball.Shape = Enum.PartType.Ball
		ball.CanCollide = false
	end
	block(model, "TrayBase", Vector3.new(4.6, 0.2, 3.4), origin * CFrame.new(-4.2, 3.1, -1), CREAM)
	return clickTarget(jar, Vector3.new(4, 4, 4), center), group("Tray", "Folder", model)
end

local function buildComputer(model: Model, origin: CFrame): (ClickDetector, TextLabel)
	block(model, "Desk", Vector3.new(4.4, 3, 4), origin * CFrame.new(14.6, 1.5, -1), WOOD)
	local computer = group("Computer", "Model", model)
	local base = origin * CFrame.new(14.6, 3, -1)
	block(computer, "Foot", Vector3.new(1.6, 0.2, 1), base * CFrame.new(0, 0.1, -0.6), CREAM)
	block(computer, "Neck", Vector3.new(0.4, 0.8, 0.3), base * CFrame.new(0, 0.6, -0.7), CREAM)
	block(computer, "Case", Vector3.new(4, 2.6, 0.4), base * CFrame.new(0, 2.2, -0.6), PINK)
	local display = block(
		computer,
		"Display",
		Vector3.new(3.6, 2.2, 0.1),
		base * CFrame.new(0, 2.2, -0.37),
		INK
	)
	block(
		computer,
		"Keyboard",
		Vector3.new(2.6, 0.15, 0.9),
		base * CFrame.new(-0.4, 0.08, 1),
		CREAM
	)
	block(computer, "Mouse", Vector3.new(0.4, 0.2, 0.6), base * CFrame.new(1.5, 0.1, 1), PINK)
	local screen = sign(display, "", INK)
	screen.TextColor3 = CREAM
	return clickTarget(computer, Vector3.new(4.4, 3.8, 3.4), base * CFrame.new(0, 1.8, 0)), screen
end

local function buildParcel(model: Model, origin: CFrame): (ClickDetector, Model, Folder)
	block(model, "PackingTable", Vector3.new(9, 3, 5), origin * CFrame.new(7, 1.5, -1), MINT)
	local parcel = group("Parcel", "Model", model)
	local base = origin * CFrame.new(7, 3, -1)
	block(parcel, "Bottom", Vector3.new(5.4, 0.2, 3.8), base * CFrame.new(0, 0.1, 0), KRAFT)
	for _, side in { -1, 1 } do
		local z = base * CFrame.new(0, 0.55, side * 1.8)
		local x = base * CFrame.new(side * 2.6, 0.55, 0)
		block(parcel, "Side", Vector3.new(5.4, 0.9, 0.2), z, KRAFT)
		block(parcel, "Side", Vector3.new(0.2, 0.9, 3.4), x, KRAFT)
	end
	return clickTarget(parcel, Vector3.new(5.6, 1.4, 4), base * CFrame.new(0, 0.7, 0)),
		parcel,
		group("Contents", "Folder", model)
end

-- The house's own colours, unless the player painted over them.
function StudioBuilder.houseColors(
	slot: number,
	equipped: { [string]: string }
): HouseBuilder.Colors
	local function color(kind: Types.StyleKind, original: Types.Color): Color3
		local style = Styles.equipped(kind, equipped)
		local rgb = if style.price == 0 then original else style.color
		return Color3.fromRGB(rgb[1], rgb[2], rgb[3])
	end
	local house = Houses[slot]
	return { roof = color("Roof", house.roof), wall = color("Wall", house.wall) }
end

function StudioBuilder.paintHouse(studio: Studio, equipped: { [string]: string })
	HouseBuilder.paint(studio.house, StudioBuilder.houseColors(studio.slot, equipped))
end

function StudioBuilder.build(
	origin: CFrame,
	slot: number,
	ownerName: string,
	parent: Instance
): Studio
	local model = group("Studio", "Model", parent)
	local ownerSign = `{ownerName}'s Sweet Parcel Shop`
	local house = HouseBuilder.build(model, origin, ownerSign, StudioBuilder.houseColors(slot, {}))
	local stations = origin * CFrame.new(0, 0, SHELVES_BACK - HouseBuilder.Room.halfDepth)
	local shelves = buildShelves(model, stations)
	local computerClick, screen = buildComputer(model, stations)
	local jarClick, tray = buildJar(model, stations)
	local parcelClick, parcel, contents = buildParcel(model, stations)
	InteriorBuilder.build(model, origin, stations, house)
	HouseBuilder.paint(house, StudioBuilder.houseColors(slot, {})) -- the decorations too

	local petPrompt, petHome = PerchBuilder.build(model, stations)

	return {
		model = model,
		origin = origin,
		stations = stations,
		slot = slot,
		house = house,
		computerClick = computerClick,
		screen = screen,
		jarClick = jarClick,
		parcelClick = parcelClick,
		parcel = parcel,
		shelves = shelves,
		tray = tray,
		contents = contents,
		helpers = group("Helpers", "Folder", model),
		petPrompt = petPrompt,
		petHome = petHome,
		pet = group("Pet", "Folder", model),
	}
end

local function buildHelper(helper: Helpers.Helper, feet: CFrame, parent: Instance)
	local color = Color3.fromRGB(helper.color[1], helper.color[2], helper.color[3])
	local model = group(helper.key, "Model", parent) :: Model
	model.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	local function piece(shape: Enum.PartType, size: Vector3, at: Vector3, tint: Color3)
		local part = block(model, "Piece", size, feet * CFrame.new(at), tint)
		part.Shape = shape
		part.CanCollide = false
		part.CanQuery = false -- never in the way of a click
	end
	local Ball, Block = Enum.PartType.Ball, Enum.PartType.Block
	piece(Block, Vector3.new(0.8, 0.9, 0.6), Vector3.new(0, 0.6, 0), color)
	piece(Block, Vector3.new(0.6, 0.6, 0.1), Vector3.new(0, 0.55, 0.32), CREAM) -- apron
	piece(Ball, Vector3.new(1.1, 1.1, 1.1), Vector3.new(0, 1.5, 0), color)
	piece(Block, Vector3.new(0.7, 0.35, 0.7), Vector3.new(0, 2.15, 0), CREAM) -- chef's hat
	for _, side in { -1, 1 } do
		piece(Ball, Vector3.new(0.3, 0.3, 0.3), Vector3.new(side * 0.2, 0.15, 0), color) -- foot
		piece(Ball, Vector3.new(0.3, 0.3, 0.3), Vector3.new(side * 0.5, 0.75, 0.1), color) -- hand
		piece(Ball, Vector3.new(0.14, 0.14, 0.14), Vector3.new(side * 0.2, 1.6, 0.5), INK) -- eye
	end
	model.WorldPivot = feet
	model:AddTag(Tags.Helper)
end

function StudioBuilder.showHelpers(studio: Studio, owned: { [string]: boolean })
	for index, helper in Helpers.List do
		if owned[helper.key] and not studio.helpers:FindFirstChild(helper.key) then
			buildHelper(helper, studio.stations * CFrame.new(HELPER_SPOTS[index]), studio.helpers)
		end
	end
end

function StudioBuilder.showPet(studio: Studio, look: string, name: string, orders: number)
	PerchBuilder.showPet(studio.pet, studio.petHome, studio.origin, look, name, orders)
end

function StudioBuilder.showShelves(studio: Studio, owned: { [string]: boolean })
	for _, sweet in Sweets.List do
		local shelf = studio.shelves[sweet.key]
		local unlocked = Sweets.isUnlocked(sweet, owned)
		shelf.label.Text = if unlocked then sweet.name else `Locked: {sweet.price}`
		shelf.coin.Visible = not unlocked
		local margin = if unlocked then 0 else SIGN_COIN + 18 -- keeps the text off the coin
		shelf.label.Position = UDim2.fromOffset(margin, 0)
		shelf.label.Size = UDim2.new(1, -margin, 1, 0)
		shelf.display:ClearAllChildren()
		for _, x in { -2.3, 0, 2.3 } do
			local at = shelf.base * CFrame.new(x, 0, 0)
			local treat = ItemModels.build(sweet.key, at, 1.15, shelf.display)
			if not unlocked then
				for _, part in treat:GetChildren() do
					(part :: BasePart).Color = LOCKED
				end
			end
		end
	end
end

local function drawTray(studio: Studio, order: Types.Order)
	studio.tray:ClearAllChildren()
	for index, candy in order.candies do
		if not candy.packed then
			local at = studio.stations
				* CFrame.new(-4.2, 3.7, -1)
				* CFrame.new(gridOffset(index, 1.3))
			local color = ItemModels.candyColor(candy.key)
			local ball = block(studio.tray, "Candy", Vector3.one, at, color)
			ball.Shape = Enum.PartType.Ball
			ball.CanCollide = false
			ball.CanQuery = false -- never in the way of the shelves behind
			if candy.golden then
				local sparkle = Instance.new("Sparkles")
				sparkle.SparkleColor = Color3.fromRGB(255, 205, 80)
				sparkle.Parent = ball
			end
		end
	end
end

local function paintBox(studio: Studio, look: Look)
	for _, part in studio.parcel:GetChildren() do
		if part:IsA("BasePart") then
			part.Color = look.box
		end
	end
end

local function drawContents(studio: Studio, order: Types.Order, look: Look)
	local contents = studio.contents
	local base = studio.stations * CFrame.new(7, 3, -1)
	contents:ClearAllChildren()
	paintBox(studio, look)

	local stage = order.stage
	if stage == "Gather" or stage == "Tissue" then
		for index, candy in order.candies do
			if candy.packed then
				local at = base * CFrame.new(0, 0.2, 0) * CFrame.new(gridOffset(index, 1.6))
				ItemModels.build(candy.key, at, 0.85, contents)
			end
		end
	elseif stage == "Tape" then
		block(
			contents,
			"Tissue",
			Vector3.new(5, 0.3, 3.4),
			base * CFrame.new(0, 0.9, 0),
			look.tissue
		)
	elseif stage == "Label" or stage == "Done" then
		block(contents, "Lid", Vector3.new(5.5, 0.2, 3.9), base * CFrame.new(0, 1.1, 0), look.box)
		block(
			contents,
			"Tape",
			Vector3.new(5.6, 0.1, 0.7),
			base * CFrame.new(0, 1.22, 0),
			look.tape
		)
	end
	if stage == "Done" then
		block(contents, "Label", Vector3.new(2, 0.1, 1.2), base * CFrame.new(1.2, 1.3, 0.9), CREAM)
	end
end

local function screenText(board: { Types.Order }): string
	for _, rarity in { "Legendary", "Rare" } :: { Types.Rarity } do
		for _, order in board do
			if order.rarity == rarity then
				return `★ {rarity} order!`
			end
		end
	end
	return `{#board} new orders`
end

-- Between orders: an empty tray, an open, empty box, and orders waiting on the computer.
function StudioBuilder.showEmpty(studio: Studio, board: { Types.Order }, look: Look)
	studio.screen.Text = screenText(board)
	studio.tray:ClearAllChildren()
	studio.contents:ClearAllChildren()
	paintBox(studio, look)
end

function StudioBuilder.showOrder(studio: Studio, order: Types.Order, look: Look)
	studio.screen.Text = "Packing..."
	drawTray(studio, order)
	drawContents(studio, order, look)
end

return StudioBuilder
