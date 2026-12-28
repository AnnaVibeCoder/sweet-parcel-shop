--!strict
-- Builds the treats: copies of the models in assets/models (made in Blender) and art/sculta/shop.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local ShopModels = require(ReplicatedStorage.Shared.ShopModels)
local Sweets = require(ReplicatedStorage.Shared.Config.Sweets)

local WHITE = Color3.fromRGB(255, 255, 255)
local ItemModels = {}

function ItemModels.candyColor(key: string): Color3
	local sweet = Sweets.find(key)
	return if sweet then Color3.fromRGB(sweet.color[1], sweet.color[2], sweet.color[3]) else WHITE
end

-- The models stand on 0, 0, 0.
local function copyDetailed(source: Instance, base: CFrame, scale: number): Model
	local model = source:Clone() :: Model
	for _, item in model:GetChildren() do
		local part = item :: BasePart
		local at = part.CFrame
		part.Size *= scale
		part.CFrame = base * (at + at.Position * (scale - 1))
	end
	return model
end

-- base is where the bottom middle of the treat goes.
function ItemModels.build(key: string, base: CFrame, scale: number, parent: Instance): Model
	local detailed = ServerStorage.Models:FindFirstChild(key)
	if detailed then
		local copy = copyDetailed(detailed, base, scale)
		copy.Parent = parent
		return copy
	end
	return ShopModels.copy(key, base, parent, Vector3.one * scale)
end

return ItemModels
