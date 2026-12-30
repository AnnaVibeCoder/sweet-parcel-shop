--!strict
-- Builds one player's shop and redraws the parts of it that change during an order.
-- The open front faces +Z. The client finds Computer, Cup, Shelves, Parcel and Mailbox by name to
-- highlight them.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ComputerBuilder = require(script.Parent.ComputerBuilder)
local CoinIcon = require(ReplicatedStorage.Shared.CoinIcon)
local ItemModels = require(script.Parent.ItemModels)
local Houses = require(ReplicatedStorage.Shared.Config.Houses)
local ExtensionBuilder = require(script.Parent.ExtensionBuilder)
local HelperModels = require(ReplicatedStorage.Shared.HelperModels)
local HelperPath = require(ReplicatedStorage.Shared.HelperPath)
local HouseBuilder = require(script.Parent.HouseBuilder)
local InteriorBuilder = require(script.Parent.InteriorBuilder)
local MailboxBuilder = require(script.Parent.MailboxBuilder)
local Parts = require(script.Parent.Parts)
local ParcelModels = require(ReplicatedStorage.Shared.ParcelModels)
local PerchBuilder = require(script.Parent.PerchBuilder)
local ScoopBuilder = require(script.Parent.ScoopBuilder)
local ScoopLayout = require(ReplicatedStorage.Shared.ScoopLayout)
local Shapes = require(script.Parent.Shapes)
local ShopModels = require(ReplicatedStorage.Shared.ShopModels)
local Styles = require(ReplicatedStorage.Shared.Config.Styles)
local Sweets = require(ReplicatedStorage.Shared.Config.Sweets)
local Tags = require(ReplicatedStorage.Shared.Tags)
local Types = require(ReplicatedStorage.Shared.Types)
local Unlocks = require(ReplicatedStorage.Shared.Unlocks)

export type Look = { box: Color3, tissue: Styles.Style, tape: Styles.Style }

type Shelf = {
	click: ClickDetector,
	label: TextLabel,
	coin: ImageLabel,
	display: Folder,
	base: CFrame,
}

export type Mailbox = {
	click: ClickDetector,
	prompt: ProximityPrompt,
	slot: CFrame, -- where parcels go in
	hearts: ParticleEmitter,
}

export type Studio = {
	model: Model,
	origin: CFrame, -- middle of the floor, at floor height
	tableAt: CFrame, -- the middle of the packing table, on the floor; its front faces +Z
	slot: number, -- which of the houses it is in
	house: HouseBuilder.House,
	back: Folder, -- the back wall, and the room behind it
	backHouse: HouseBuilder.House, -- what is painted there
	depth: number, -- of the room behind, see showSize; -1 before anything is built
	computer: ComputerBuilder.Computer,
	scoop: ScoopBuilder.Station,
	parcelClick: ClickDetector,
	parcelPrompt: ProximityPrompt,
	parcel: Model,
	shelves: { [string]: Shelf },
	tray: Folder,
	contents: Folder,
	mailbox: Mailbox,
	helpers: Folder, -- the helper and her table, once she is hired
	helperSign: BillboardGui, -- where the first helper will work, until she is hired
	helperMark: Folder, -- on the floor there
	petPrompt: ProximityPrompt,
	petHome: CFrame, -- where the pet sits
	pet: Folder,
}

local CLICK_DISTANCE = 40
local SHELVES_BACK = 14 -- how far the back of the shelves is behind the middle of the stations
-- What lies on the packing table, from its middle.
local TABLE_THINGS: { { name: string, at: CFrame } } = {
	{ name = "CuttingMat", at = CFrame.new(0, 3, -1) },
	{ name = "Dispenser", at = CFrame.new(4.9, 3.05, -1.9) * CFrame.Angles(0, math.rad(-25), 0) },
	{ name = "Pencils", at = CFrame.new(3.6, 3, -3) },
	{ name = "Scissors", at = CFrame.new(4.5, 3.05, 0.1) * CFrame.Angles(0, math.rad(20), 0) },
	{ name = "Spools", at = CFrame.new(-4.9, 3.05, -1) * CFrame.Angles(0, math.rad(20), 0) },
}
local SIGN_COIN = 43 -- pixels, on signs 45 pixels high
local GRID_COLUMNS = 3 -- treats in the box
-- The working corner, on the right when you come in, from the middle of the floor. The packing
-- table stands along the front wall, beside the door, and the beads are on the side wall.
local ROOM = HouseBuilder.Room
local TO_LEFT = CFrame.Angles(0, math.rad(-90), 0) -- with the back against the right wall
local TO_RIGHT = CFrame.Angles(0, math.rad(90), 0) -- with the back against the left wall
local TABLE = CFrame.new(16.3, 0, ROOM.halfDepth - 3.9) * CFrame.Angles(0, math.rad(180), 0)
local SCOOP = CFrame.new(ROOM.halfWidth - 3, 0, 0.9) * TO_LEFT
-- On the left when you come in: the pet tower beside the door, in front of the window, and the
-- desk with the computer on the side wall under the first window.
local PET_TOWER = CFrame.new(-14.5, 0, ROOM.halfDepth - 2.9) * CFrame.Angles(0, math.rad(180), 0)
local DESK = CFrame.new(-ROOM.halfWidth, 0, HouseBuilder.SideWindows.middles[3]) * TO_RIGHT
-- Where the helper works: a spot at the foot of the wall, with her table in front of her. She
-- stands at HelperPath.HOME.
local HELPER_SPOT = CFrame.new(ROOM.halfWidth, 0, 12.2) * TO_LEFT
local HELPER_TABLE = 3.7 -- from the wall to its middle
local HELPER_TREAT = 0.45 -- size of the treats on her tray
-- Just outside the gate, between the path and the flower bed, from the middle of the floor. Its
-- front looks at the door.
local MAILBOX = CFrame.new(-8.2, 0, 43) * CFrame.Angles(0, math.rad(150), 0)
local MAILBOX_SIZE = Vector3.new(2.6, 5.4, 2.6)
local PARCEL = CFrame.new(0, 3, -1) -- from the middle of the packing table; on its top

local CREAM = Color3.fromRGB(255, 246, 232)
local WOOD = Color3.fromRGB(226, 184, 140)
local PINK = Color3.fromRGB(245, 160, 195)
local MINT = Color3.fromRGB(190, 232, 214)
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

local function buildParcel(
	model: Model,
	origin: CFrame
): (ClickDetector, ProximityPrompt, Model, Folder)
	block(model, "PackingTable", Vector3.new(13, 3, 5), origin * CFrame.new(0, 1.5, -1), MINT)
	local parcel = group("Parcel", "Model", model)
	local base = origin * PARCEL
	-- The packing screen finds the box by this part; the models around it have no fixed middle.
	block(parcel, "Bottom", Vector3.new(5, 0.2, 3.4), base * CFrame.new(0, 0.1, 0), CREAM).Transparency =
		1
	ShopModels.copy("Box", base, parcel)
	ShopModels.copy("Flaps", base, parcel)
	for _, thing in TABLE_THINGS do
		ShopModels.copy(thing.name, origin * thing.at, model)
	end
	local click = clickTarget(parcel, Vector3.new(5.6, 1.4, 4), base * CFrame.new(0, 0.7, 0))
	-- The E button floats in front of the table.
	local spot = Instance.new("Attachment")
	spot.Name = "ButtonSpot"
	spot.CFrame = CFrame.new(0, -1.6, 3)
	spot.Parent = click.Parent
	local prompt = Instance.new("ProximityPrompt")
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt.ActionText = "Pack the order"
	prompt.MaxActivationDistance = 11
	prompt.RequiresLineOfSight = false
	prompt.Parent = spot
	return click, prompt, parcel, group("Contents", "Folder", model)
end

-- Switched off until there is something to celebrate.
local function buildHearts(parent: BasePart): ParticleEmitter
	local hearts = Instance.new("ParticleEmitter")
	hearts.Name = "Hearts"
	hearts.Enabled = false
	hearts.Rate = 26
	hearts.Lifetime = NumberRange.new(0.8, 1.4)
	hearts.Speed = NumberRange.new(4, 7)
	hearts.SpreadAngle = Vector2.new(35, 35)
	hearts.Size = NumberSequence.new(0.6, 0)
	hearts.Color = ColorSequence.new(Color3.fromRGB(255, 130, 175))
	hearts.LightEmission = 0.5
	hearts.Parent = parent
	return hearts
end

local function buildMailbox(model: Model, origin: CFrame, slotOfHouse: number): Mailbox
	local at = origin * MAILBOX
	local mailbox = group("Mailbox", "Model", model) :: Model
	MailboxBuilder.build(mailbox, at, slotOfHouse)
	local click = clickTarget(mailbox, MAILBOX_SIZE, at * CFrame.new(0, MAILBOX_SIZE.Y / 2, 0))
	local target = click.Parent :: Part
	target.CanCollide = true
	local prompt = Instance.new("ProximityPrompt")
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt.ActionText = "Post the parcel"
	prompt.MaxActivationDistance = 11
	prompt.RequiresLineOfSight = false
	prompt.Parent = target
	local hearts = buildHearts(target)
	-- The path to the mailbox leads through here, not through a wall.
	local door = CFrame.new(0, 1, HouseBuilder.Room.halfDepth + 3)
	local doorway = block(model, "Doorway", Vector3.one, origin * door, CREAM)
	doorway.Transparency = 1
	doorway.CanCollide = false
	doorway.CanQuery = false
	local slot = at * CFrame.new(0, 3.35, 0.9)
	return { click = click, prompt = prompt, slot = slot, hearts = hearts }
end

-- The mailbox of a house where nobody lives yet: only to look at, but as solid as the others.
function StudioBuilder.buildEmptyMailbox(model: Model, origin: CFrame, slotOfHouse: number)
	local at = origin * MAILBOX
	local mailbox = group("Mailbox", "Model", model)
	MailboxBuilder.build(mailbox, at, slotOfHouse)
	local wall =
		block(mailbox, "Wall", MAILBOX_SIZE, at * CFrame.new(0, MAILBOX_SIZE.Y / 2, 0), CREAM)
	wall.Transparency = 1
	wall.CastShadow = false
end

local function buildHelperMark(model: Model, spot: CFrame): Folder
	local mark = group("HelperMark", "Folder", model)
	local kit = Shapes.new(mark, spot * CFrame.new(0, 0, HELPER_TABLE))
	kit.disc("Mark", 5, 0.06, CFrame.new(0, 0.05, 0), PINK)
	kit.disc("Mark", 4.6, 0.06, CFrame.new(0, 0.06, 0), CREAM)
	kit.add("Mark", Vector3.new(1.6, 0.06, 0.45), CFrame.new(0, 0.08, 0), PINK)
	kit.add("Mark", Vector3.new(0.45, 0.06, 1.6), CFrame.new(0, 0.08, 0), PINK)
	return mark
end

local function buildHelperSign(model: Model, helperAt: CFrame): BillboardGui
	local at = helperAt * CFrame.new(0, 3.4, HELPER_TABLE) -- over the mark
	local spot = block(model, "HelperSpot", Vector3.one, at, CREAM)
	spot.Transparency = 1
	spot.CanCollide = false
	spot.CanQuery = false -- never in the way of a click
	local gui = Instance.new("BillboardGui")
	gui.Name = "HelperSign"
	gui.Size = UDim2.fromScale(4.6, 1.3) -- studs
	gui.MaxDistance = 45
	gui.Parent = spot
	local label = Instance.new("TextLabel")
	label.Name = "Text"
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundColor3 = CREAM
	label.Font = Enum.Font.GothamBold
	label.TextColor3 = INK
	label.TextScaled = true
	label.Parent = gui
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.3, 0)
	corner.Parent = label
	local padding = Instance.new("UIPadding")
	padding.PaddingLeft, padding.PaddingRight = UDim.new(0.06, 0), UDim.new(0.06, 0)
	padding.PaddingTop, padding.PaddingBottom = UDim.new(0.1, 0), UDim.new(0.1, 0)
	padding.Parent = label
	return gui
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
	return {
		roof = color("Roof", house.roof),
		wall = color("Wall", house.wall),
		door = Color3.fromRGB(house.door[1], house.door[2], house.door[3]),
	}
end

function StudioBuilder.paintHouse(studio: Studio, equipped: { [string]: string })
	local colors = StudioBuilder.houseColors(studio.slot, equipped)
	HouseBuilder.paint(studio.house, colors)
	HouseBuilder.paint(studio.backHouse, colors)
end

-- How many studs the shop is deeper than at first. Paint the house after it changes. Clients read
-- the attribute, to keep the camera inside.
function StudioBuilder.showSize(studio: Studio, depth: number)
	if studio.depth == depth then
		return
	end
	studio.depth = depth
	studio.back:ClearAllChildren()
	studio.backHouse.painted = {}
	local room = studio.model:FindFirstChild("Room") :: Folder
	local wall = room:FindFirstChild("BackWall") :: BasePart
	local isOpen = depth > 0
	wall.Transparency = if isOpen then 1 else 0
	wall.CanCollide, wall.CanQuery = not isOpen, not isOpen
	wall.CastShadow = not isOpen
	local kit = InteriorBuilder.newKit(studio.back, studio.origin, studio.backHouse)
	InteriorBuilder.buildBack(kit, isOpen)
	if isOpen then
		ExtensionBuilder.build(kit, depth)
	end
	local floor = room:FindFirstChild("Floor") :: BasePart
	floor:SetAttribute("Deeper", depth)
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
	local tableAt = origin * TABLE
	local computer = ComputerBuilder.build(model, origin * DESK)
	local scoop = ScoopBuilder.build(model, origin * SCOOP)
	local parcelClick, parcelPrompt, parcel, contents = buildParcel(model, tableAt)
	InteriorBuilder.build(model, origin, stations, tableAt, house)

	local petPrompt, petHome = PerchBuilder.build(model, origin * PET_TOWER)

	local studio: Studio = {
		model = model,
		origin = origin,
		tableAt = tableAt,
		slot = slot,
		house = house,
		back = group("Back", "Folder", model),
		backHouse = { painted = {} },
		depth = -1,
		computer = computer,
		scoop = scoop,
		parcelClick = parcelClick,
		parcelPrompt = parcelPrompt,
		parcel = parcel,
		shelves = shelves,
		tray = group("Tray", "Folder", model),
		contents = contents,
		mailbox = buildMailbox(model, origin, slot),
		helpers = group("Helpers", "Folder", model),
		helperSign = buildHelperSign(model, origin * HELPER_SPOT),
		helperMark = buildHelperMark(model, origin * HELPER_SPOT),
		petPrompt = petPrompt,
		petHome = petHome,
		pet = group("Pet", "Folder", model),
	}
	StudioBuilder.showSize(studio, 0)
	StudioBuilder.paintHouse(studio, {}) -- the decorations too
	return studio
end

-- The girl behind her own table. Only she is tagged: clients make her walk and work. What she
-- carries is on her all the time; clients hide it while her hands are empty.
local function buildHelper(origin: CFrame, parent: Instance)
	local place = group("Helper", "Model", parent)
	place.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	local tableAt = origin * HELPER_SPOT * CFrame.new(0, 0, HELPER_TABLE)
	ShopModels.copy("HelperDesk", tableAt, place)

	local feet = origin * HELPER_SPOT.Rotation + origin:VectorToWorldSpace(HelperPath.HOME)
	local girl = HelperModels.build(feet, place)
	local load = group("Load", "Folder", girl)
	local tray = feet * HelperModels.TRAY
	Shapes.new(group("Tray", "Model", load), tray)
		.slab("Plate", Vector3.new(2.1, 1, 0.1), 0.2, CFrame.Angles(math.rad(-90), 0, 0), CREAM)
	for index, key in HelperPath.TREATS do
		local at = tray * CFrame.new((index - 2) * 0.66, 0.05, 0)
		ItemModels.build(key, at, HELPER_TREAT, load):SetAttribute("Number", index)
	end
	girl.WorldPivot = feet
	for _, piece in girl:GetChildren() do
		if piece:IsA("Model") then
			piece.WorldPivot = feet
		end
	end
	girl:SetAttribute("Floor", origin)
	girl:AddTag(Tags.Helper)

	-- Stops people at the table, but never clicks.
	local blocker =
		block(place, "Blocker", Vector3.new(5.8, 3, 2.5), tableAt * CFrame.new(0, 1.5, 0), CREAM)
	blocker.Transparency = 1
	blocker.CanQuery = false
	buildHearts(blocker)
end

-- ordersLeft: until the first helper can be hired, see Unlocks.
function StudioBuilder.showHelper(studio: Studio, owned: { [string]: boolean }, ordersLeft: number)
	studio.helperSign.Enabled = next(owned) == nil
	if next(owned) ~= nil then
		studio.helperMark:ClearAllChildren()
	end
	local label = studio.helperSign:FindFirstChild("Text") :: TextLabel
	label.Text = if ordersLeft > 0
		then `Hire a helper\nOpens after {Unlocks.more(ordersLeft)}`
		else "Hire a helper!\nOpen Upgrades"
	if next(owned) ~= nil and #studio.helpers:GetChildren() == 0 then
		buildHelper(studio.origin, studio.helpers)
	end
end

function StudioBuilder.showPet(studio: Studio, look: string, name: string, orders: number)
	PerchBuilder.showPet(studio.pet, studio.petHome, studio.origin, look, name, orders)
end

function StudioBuilder.showShelves(studio: Studio, owned: { [string]: boolean })
	ScoopBuilder.showColors(studio.scoop, owned)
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
		if not candy.packed and not candy.held then
			local at = studio.scoop.origin * CFrame.new(ScoopLayout.trayBead(index))
			local color = ItemModels.candyColor(candy.key)
			local ball = block(studio.tray, "Bead", Vector3.one * ScoopLayout.BEAD, at, color)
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
	for _, part in studio.parcel:GetDescendants() do
		if part:IsA("BasePart") and part.Name == "card" then
			part.Color = look.box
		end
	end
end

-- The flaps are part of the lid once the box is shut.
local function showFlaps(studio: Studio, isOpen: boolean)
	local flaps = studio.parcel:FindFirstChild("Flaps") :: Model
	for _, part in flaps:GetChildren() do
		(part :: BasePart).Transparency = if isOpen then 0 else 1
	end
end

local function drawContents(studio: Studio, order: Types.Order, look: Look)
	local contents = studio.contents
	local base = studio.tableAt * PARCEL
	contents:ClearAllChildren()
	paintBox(studio, look)

	local stage = order.stage
	showFlaps(studio, stage ~= "Label")
	if stage == "Gather" or stage == "Tissue" or stage == "Tape" then
		for index, candy in order.candies do
			if candy.packed then
				local at = base * CFrame.new(0, 0.2, 0) * CFrame.new(gridOffset(index, 1.6))
				ItemModels.build(candy.key, at, 0.85, contents)
			end
		end
	elseif stage == "Label" then
		ParcelModels.lid(contents, base, look.box, 0)
		ParcelModels.tape(contents, base, look.tape, 1)
	end
	if stage == "Tape" then
		ParcelModels.paper(contents, base, look.tissue)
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
	return `{#board} new orders waiting`
end

-- Between orders: an empty tray, an open, empty box, and orders waiting on the computer.
function StudioBuilder.showEmpty(studio: Studio, board: { Types.Order }, look: Look)
	studio.computer.screen.Text = screenText(board)
	studio.computer.count.Text = tostring(#board)
	studio.computer.bubble.Enabled = #board > 0
	studio.tray:ClearAllChildren()
	studio.contents:ClearAllChildren()
	paintBox(studio, look)
	showFlaps(studio, true)
end

function StudioBuilder.showOrder(studio: Studio, order: Types.Order, look: Look)
	studio.computer.screen.Text = if order.stage == "Post" then "Post it!" else "Packing..."
	studio.computer.bubble.Enabled = false
	drawTray(studio, order)
	drawContents(studio, order, look)
end

return StudioBuilder
