--!strict
-- Every treat, look, helper, pet coat and pet eyes in the game, with the ones the player owns in colour.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Helpers = require(ReplicatedStorage.Shared.Config.Helpers)
local Pets = require(ReplicatedStorage.Shared.Config.Pets)
local Styles = require(ReplicatedStorage.Shared.Config.Styles)
local Sweets = require(ReplicatedStorage.Shared.Config.Sweets)
local Types = require(ReplicatedStorage.Shared.Types)
local Widgets = require(script.Parent.Widgets)

export type CollectionView = {
	update: (Types.ProfileView) -> (),
	setOpen: (boolean) -> (),
	isOpen: () -> boolean,
}

type Entry = { name: string, color: Types.Color, owned: (Types.ProfileView) -> boolean }

local COLUMNS = 8
local VISIBLE_ROWS = 5 -- the rest scrolls
local CELL_WIDTH, CELL_HEIGHT = 92, 90

local entries: { Entry } = {}
for _, sweet in Sweets.List do
	table.insert(entries, {
		name = sweet.name,
		color = sweet.color,
		owned = function(own: Types.ProfileView): boolean
			return Sweets.isUnlocked(sweet, own.sweets)
		end,
	})
end
for _, style in Styles.List do
	table.insert(entries, {
		name = style.name,
		color = style.color,
		owned = function(own: Types.ProfileView): boolean
			return Styles.isOwned(style, own.styles)
		end,
	})
end

for _, helper in Helpers.List do
	table.insert(entries, {
		name = helper.name,
		color = helper.color,
		owned = function(own: Types.ProfileView): boolean
			return own.helpers[helper.key] == true
		end,
	})
end

local function addPetTrait(key: string, kind: string, color: Types.Color)
	table.insert(entries, {
		name = `{key} {kind}`,
		color = color,
		owned = function(own: Types.ProfileView): boolean
			return own.petFinds[key] == true
		end,
	})
end
for _, coat in Pets.Coats do
	addPetTrait(coat.key, "Coat", coat.base)
end
for _, eyes in Pets.Eyes do
	addPetTrait(eyes.key, "Eyes", eyes.right)
end

local CollectionView = {}

function CollectionView.new(parent: Instance): CollectionView
	local rows = math.ceil(#entries / COLUMNS)
	local panel = Widgets.panel(
		"CollectionPanel",
		Vector2.new(0.5, 0.5),
		UDim2.fromScale(0.5, 0.5),
		UDim2.fromOffset(COLUMNS * CELL_WIDTH + 32, VISIBLE_ROWS * CELL_HEIGHT + 72),
		parent
	)
	panel.Visible = false
	panel.ZIndex = 5
	local title =
		Widgets.label("Title", UDim2.fromOffset(16, 10), UDim2.new(1, -80, 0, 40), panel, 24)
	title.Font = Enum.Font.GothamBold
	Widgets.closeButton(panel)
	local list = Instance.new("ScrollingFrame")
	list.Name = "List"
	list.Position = UDim2.fromOffset(12, 60)
	list.Size = UDim2.new(1, -20, 1, -68)
	list.CanvasSize = UDim2.fromOffset(0, rows * CELL_HEIGHT)
	list.BackgroundTransparency = 1
	list.BorderSizePixel = 0
	list.ScrollBarThickness = 8
	list.ScrollBarImageColor3 = Widgets.Colors.Button
	list.Parent = panel

	local cells: { { swatch: TextLabel, name: TextLabel } } = {}
	for index in entries do
		local x = (index - 1) % COLUMNS * CELL_WIDTH
		local y = (index - 1) // COLUMNS * CELL_HEIGHT
		local swatch = Widgets.label(
			`Item{index}`,
			UDim2.fromOffset(x + 23, y),
			UDim2.fromOffset(46, 46),
			list,
			24
		)
		swatch.BackgroundTransparency = 0
		swatch.TextXAlignment = Enum.TextXAlignment.Center
		swatch.Font = Enum.Font.GothamBold
		swatch.TextColor3 = Widgets.Colors.ButtonText
		Widgets.round(swatch)
		local name = Widgets.label(
			"Name",
			UDim2.fromOffset(x + 2, y + 48),
			UDim2.fromOffset(CELL_WIDTH - 4, 34),
			list,
			13
		)
		name.TextXAlignment = Enum.TextXAlignment.Center
		cells[index] = { swatch = swatch, name = name }
	end

	return {
		update = function(own: Types.ProfileView)
			local count = 0
			for index, entry in entries do
				local isOwned = entry.owned(own)
				local cell = cells[index]
				count += if isOwned then 1 else 0
				cell.swatch.BackgroundColor3 = if isOwned
					then Color3.fromRGB(entry.color[1], entry.color[2], entry.color[3])
					else Widgets.Colors.Disabled
				cell.swatch.Text = if isOwned then "" else "?"
				cell.name.Text = entry.name
				cell.name.TextTransparency = if isOwned then 0 else 0.4
			end
			title.Text = `Collection: {count} of {#entries}`
		end,
		setOpen = function(open: boolean)
			panel.Visible = open
		end,
		isOpen = function(): boolean
			return panel.Visible
		end,
	}
end

return CollectionView
