--!strict
-- The paper, lid, tape and label of a parcel. The server builds them for everyone to see, and
-- the packing screen builds them to show what a paper or tape would look like.
-- base is the middle of the bottom of the box; the player stands on its +Z side.

local ShopModels = require("./ShopModels")
local Styles = require("./Config/Styles")
local Types = require("./Types")

local ParcelModels = {}

local WIDTH, DEPTH = 4.96, 3.36 -- of the space inside the box
local LID_HEIGHT = 1.14 -- of its top
local TAPE_LENGTH, TAPE_WIDTH = 5.54, 0.7
local PAPER_WHITE = Color3.fromRGB(255, 250, 245)
local INK = Color3.fromRGB(95, 65, 80)
local PIXELS = 50 -- per stud

-- Looking at a box from the front and above.
ParcelModels.VIEW = CFrame.lookAt(Vector3.new(0, 9.6, 5.2), Vector3.new(0, 0, -0.35))

local function toColor(rgb: Types.Color): Color3
	return Color3.fromRGB(rgb[1], rgb[2], rgb[3])
end

local function piece(parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false -- never in the way of a click
	part.Size = size
	part.CFrame = cf
	part.Color = color
	part.Material = Enum.Material.SmoothPlastic
	part.Parent = parent
	return part
end

-- A thin sheet lying down. Its +Z side is on top, so words on it can be read from the front.
local function sheet(
	parent: Instance,
	name: string,
	width: number,
	depth: number,
	at: CFrame,
	color: Color3
): Part
	local lying = at * CFrame.Angles(math.rad(-90), 0, 0)
	return piece(parent, name, Vector3.new(width, depth, 0.06), lying, color)
end

local function write(part: Part, text: string, color: Color3): TextLabel
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Back
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = PIXELS
	gui.Parent = part
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.FredokaOne
	label.TextColor3 = color
	label.TextScaled = true
	label.Text = text
	label.Parent = gui
	return label
end

-- Rows of little dots, hearts or stars; every other row is shifted.
local function print(part: Part, pattern: string?, columns: number, rows: number)
	if not pattern then
		return
	end
	local lines = {}
	for row = 1, rows do
		local count = if row % 2 == 1 then columns else columns - 1
		table.insert(lines, (string.rep(`{pattern}    `, count - 1) .. pattern))
	end
	write(part, table.concat(lines, "\n"), PAPER_WHITE).TextTransparency = 0.1
end

-- A printed sheet on the bottom, with crumpled edges that stick out of the box.
function ParcelModels.paper(parent: Instance, base: CFrame, style: Styles.Style)
	local color = toColor(style.color)
	local floor = sheet(parent, "Tissue", WIDTH, DEPTH, base * CFrame.new(0, 0.24, 0), color)
	print(floor, style.pattern, 8, 7)
	local pale = color:Lerp(PAPER_WHITE, 0.3)
	ShopModels.copy("Ruffle", base, parent, nil, { paper = color, paper_light = pale })
end

-- height is how far it still is above the box.
function ParcelModels.lid(parent: Instance, base: CFrame, color: Color3, height: number)
	ShopModels.copy("Lid", base * CFrame.new(0, height, 0), parent, nil, { card = color })
end

-- share is how much of it has been rolled out, from the left.
function ParcelModels.tape(parent: Instance, base: CFrame, style: Styles.Style, share: number)
	local color = toColor(style.color)
	local length = math.max(0.1, TAPE_LENGTH * share)
	local top = LID_HEIGHT + 0.03
	local at = base * CFrame.new(-TAPE_LENGTH / 2 + length / 2, top, 0)
	local strip = sheet(parent, "Tape", length, TAPE_WIDTH, at, color)
	if share >= 1 then
		print(strip, style.pattern, 12, 1)
	end
	for _, side in { -1, 1 } do
		if side < 0 or share >= 1 then
			local edge = base * CFrame.new(side * TAPE_LENGTH / 2, top - 0.25, 0)
			piece(parent, "TapeEnd", Vector3.new(0.06, 0.55, TAPE_WIDTH), edge, color)
		end
	end
end

function ParcelModels.label(parent: Instance, base: CFrame, customer: string)
	local at = base * CFrame.new(0.95, LID_HEIGHT + 0.01, 1.08) * CFrame.Angles(0, math.rad(5), 0)
	ShopModels.copy("Tag", at, parent)
	local words = sheet(parent, "Words", 2, 0.94, at * CFrame.new(0.17, 0.06, 0), PAPER_WHITE)
	write(words, `Packed with love ♥\n{customer}`, INK)
end

return ParcelModels
