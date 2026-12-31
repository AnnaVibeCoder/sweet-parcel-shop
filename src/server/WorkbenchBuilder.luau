--!strict
-- The players' packing table, in the theme of the house: see src/shared/Config/Workbenches.luau.
-- Only to look at; StudioBuilder adds the box, the button and what stops people.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Houses = require(ReplicatedStorage.Shared.Config.Houses)
local ShopModels = require(ReplicatedStorage.Shared.ShopModels)
local Types = require(ReplicatedStorage.Shared.Types)
local Workbenches = require(ReplicatedStorage.Shared.Config.Workbenches)
local Parts = require(script.Parent.Parts)

local SIGN = CFrame.new(0.4, 7.75, -2.93) -- the words on the board above the shelf
local SIGN_SIZE = Vector3.new(4.9, 0.8, 0.1)

local WorkbenchBuilder = {}

local function toColor(rgb: Types.Color): Color3
	return Color3.fromRGB(rgb[1], rgb[2], rgb[3])
end

local function toColors(colors: Workbenches.Colors?): { [string]: Color3 }
	local list = {}
	for part, rgb in colors or {} :: Workbenches.Colors do
		list[part] = toColor(rgb)
	end
	return list
end

-- origin is the middle of the table, on the floor; its front faces +Z.
function WorkbenchBuilder.build(model: Model, origin: CFrame, slot: number)
	local theme = Workbenches[Houses[slot].topping]
	local bench = Parts.group("Workbench", "Model", model) :: Model
	ShopModels.copy("WorkTable", origin, bench, nil, toColors(theme.table))
	for _, thing in theme.things do
		local at = CFrame.new(thing.at[1], thing.at[2], thing.at[3])
			* CFrame.Angles(0, math.rad(thing.turn or 0), 0)
		local size = Vector3.one * (thing.size or 1)
		ShopModels.copy(thing.model, origin * at, bench, size, toColors(thing.colors))
	end
	local board = Parts.block(bench, "Name", SIGN_SIZE, origin * SIGN, Color3.new(1, 1, 1))
	board.Transparency = 1
	board.CanCollide = false
	board.CanQuery = false
	board.CastShadow = false
	Parts.sign(board, theme.name, toColor(theme.ink))
end

return WorkbenchBuilder
