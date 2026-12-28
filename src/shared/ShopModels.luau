--!strict
-- Copies of the models in ReplicatedStorage.ShopModels, made from art/sculta/shop. They face
-- +Z and stand on 0, 0, 0. Their parts are named after their material, such as "leaf" or "card".

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ShopModels = {}

function ShopModels.find(name: string): Instance?
	return ReplicatedStorage.ShopModels:FindFirstChild(name)
end

-- size is how many times bigger; colors are by the name of the part.
function ShopModels.copy(
	name: string,
	at: CFrame,
	parent: Instance,
	size: Vector3?,
	colors: { [string]: Color3 }?
): Model
	local source = assert(ShopModels.find(name), `there is no model of a {name}`)
	local growth = size or Vector3.one
	local model = source:Clone() :: Model
	for _, item in model:GetChildren() do
		local part = item :: BasePart
		local place = part.CFrame
		part.Size *= growth
		part.CFrame = at * (place + (place.Position * growth - place.Position))
		part.CastShadow = false
		local color = if colors then colors[part.Name] else nil
		if color then
			part.Color = color
		end
	end
	model.Parent = parent
	return model
end

return ShopModels
