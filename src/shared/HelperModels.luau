--!strict
-- The girls who help in the shop, made by art/blender/helpergirl.py. They face +Z and stand on
-- the floor. Their arms are models of their own, which HelperMotion moves while they work.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Helpers = require(ReplicatedStorage.Shared.Config.Helpers)
local ShopModels = require(ReplicatedStorage.Shared.ShopModels)
local Types = require(ReplicatedStorage.Shared.Types)

local SHOULDER = Vector3.new(0.66, 3.12, 0) -- from her feet; the other one is at -X
local ARMS: { [string]: number } = { GirlArmLeft = -1, GirlArmRight = 1 }

local HelperModels = {}

local function rgb(color: Types.Color): Color3
	return Color3.fromRGB(color[1], color[2], color[3])
end

-- size is how many times bigger.
function HelperModels.build(
	helper: Helpers.Helper,
	feet: CFrame,
	parent: Instance,
	size: number?
): Model
	local growth = size or 1
	local colors = {
		hair = rgb(helper.hair),
		knit = rgb(helper.color),
		bow = rgb(helper.bow),
		skirt = rgb(helper.bow),
	}
	local model = Instance.new("Model")
	model.Name = helper.key
	ShopModels.copy("Girl", feet, model, Vector3.one * growth, colors)
	for name in ARMS do
		ShopModels.copy(name, feet, model, Vector3.one * growth, colors)
	end
	model.Parent = parent
	return model
end

-- Where each arm belongs when she stands at feet: turned around its shoulder. The hands take
-- turns, and now and then she lifts both, as if she looks at the parcel.
function HelperModels.arms(feet: CFrame, time: number): { [string]: CFrame }
	local places = {}
	local lift = math.max(0, math.sin(time * 0.7) - 0.8) * 2
	for name, side in ARMS do
		local work = math.max(0, math.sin(time * 5 + side * math.pi / 2)) * 0.55 * (1 - lift)
		local shoulder = Vector3.new(SHOULDER.X * side, SHOULDER.Y, SHOULDER.Z)
		local turn = CFrame.Angles(-work - lift * 0.6, side * work * 0.4, 0)
		places[name] = feet * CFrame.new(shoulder) * turn * CFrame.new(-shoulder)
	end
	return places
end

return HelperModels
