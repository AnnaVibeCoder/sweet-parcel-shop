--!strict
-- The girl who helps in the shop, made by art/blender/helpergirl.py. She faces +Z and stands on
-- the floor. Her arms are models of their own, which HelperMotion moves while she works.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local HelperPath = require(ReplicatedStorage.Shared.HelperPath)
local ShopModels = require(ReplicatedStorage.Shared.ShopModels)

local SHOULDER = Vector3.new(0.66, 3.12, 0) -- from her feet; the other one is at -X
local ARMS: { [string]: number } = { GirlArmLeft = -1, GirlArmRight = 1 }
local STEP_SPEED = 9
-- The arms are modelled stretched out to the front. These turn them up (-) or down (+).
local HANGING, SWING, HOLDING, REACHING = 0.95, 0.35, -0.25, -1.1

local HelperModels = {}

HelperModels.TRAY = CFrame.new(0, 3.24, 1.5) -- from her feet; what she carries stands on it

-- size is how many times bigger.
function HelperModels.build(feet: CFrame, parent: Instance, size: number?): Model
	local growth = Vector3.one * (size or 1)
	local model = Instance.new("Model")
	model.Name = "Helper"
	ShopModels.copy("Girl", feet, model, growth)
	for name in ARMS do
		ShopModels.copy(name, feet, model, growth)
	end
	model.Parent = parent
	return model
end

-- How far an arm is turned up or down, and to the side.
local function turnOf(side: number, moment: HelperPath.Moment, time: number): (number, number)
	if moment.task == "Pack" and moment.carried == 0 then
		-- The hands take turns in the parcel.
		local work = math.max(0, math.sin(time * 5 + side * math.pi / 2)) * 0.55
		return -work, side * work * 0.4
	elseif moment.task == "Reach" then
		local reach = math.sin(moment.share * math.pi)
		local rest = if moment.carried > 0 then HOLDING else 0
		-- One hand takes the treat, the other one holds the tray.
		return rest + (if side > 0 then REACHING * reach * 0.7 else 0), 0
	elseif moment.carried > 0 then
		return HOLDING, 0
	end
	return HANGING + math.sin(time * STEP_SPEED) * side * SWING, 0
end

-- Where each arm belongs when she stands at feet: turned around its shoulder.
function HelperModels.arms(
	feet: CFrame,
	moment: HelperPath.Moment,
	time: number
): { [string]: CFrame }
	local places = {}
	for name, side in ARMS do
		local up, across = turnOf(side, moment, time)
		local shoulder = Vector3.new(SHOULDER.X * side, SHOULDER.Y, SHOULDER.Z)
		local turn = CFrame.Angles(up, across, 0)
		places[name] = feet * CFrame.new(shoulder) * turn * CFrame.new(-shoulder)
	end
	return places
end

-- She bounces and leans from foot to foot when she walks, and sways a little when she stands.
function HelperModels.body(moment: HelperPath.Moment, time: number): CFrame
	if moment.task == "Walk" then
		local step = math.sin(time * STEP_SPEED)
		return CFrame.new(0, math.abs(step) * 0.2, 0) * CFrame.Angles(0, 0, step * 0.06)
	end
	local lean = math.sin(time * 1.7) * 0.028
	return CFrame.Angles(0, lean, lean)
end

return HelperModels
