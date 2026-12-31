--!strict
-- Takes a model that was imported in Studio out of the saved place file, and makes it ready for
-- the game: small, coloured, and measured from 0, 0, 0. Steps for a new model:
--   1. Make its file: run its Blender script in art/blender, tools/pack-models for the garden
--      and the shop, or tools/grow-garden for the tree and the grass.
--      Import that file in Studio (File, Import).
--   2. Save the place in Studio, then run: lune run tools/take-model cupcake
--      It reads sweet-parcel-shop.rbxlx, or the file named after the model.
--   3. Build the place again with Rojo.

local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")

type Rgb = { number }
type Recipe = {
	file: string,
	scale: number, -- how many times too big it arrives; Blender's normal files are in centimetres
	centres: string?, -- where each piece belongs; without it the lowest piece stands on 0, 0, 0
	colors: { [string]: Rgb }?, -- by the name of the mesh, without its group; else from centres
	isGrouped: boolean?, -- names like Tree_bark become the piece "bark" of the model "Tree"
	glows: { [string]: boolean }?,
	isThin: boolean?, -- made of thin sheets, except for bark
}

local LEAF, WHITE = { 105, 165, 105 }, { 255, 252, 250 }
-- By the name of the model in Studio.
local RECIPES: { [string]: Recipe } = {
	cupcake = {
		file = "assets/models/Cupcake.rbxm",
		scale = 100,
		colors = {
			Cup = { 222, 170, 110 },
			Sponge = { 240, 200, 140 },
			Icing = { 130, 220, 180 },
			IcingCore = { 130, 220, 180 },
			Cherry = { 225, 50, 75 },
			Stem = LEAF,
			SprinklesPink = { 250, 130, 175 },
			SprinklesWhite = { 255, 255, 255 },
		},
	},
	cottage = {
		file = "assets/Cottage.rbxm",
		scale = 1,
		centres = "art/blender/cottage-centres.json",
		colors = {
			-- HouseBuilder paints these four in the colours of the house.
			TilesLight = WHITE,
			TilesDark = WHITE,
			Ridge = WHITE,
			ArchWall = WHITE,
			Trim = WHITE,
			DoorGlow = { 225, 185, 125 },
			LeafCore = { 80, 130, 82 },
			Leaves = LEAF,
			LeavesLight = { 135, 190, 118 },
			Petals1 = { 250, 155, 195 },
			Petals2 = { 255, 204, 224 },
			Petals3 = { 255, 247, 247 },
			FlowerHeart = { 255, 210, 102 },
		},
		glows = { DoorGlow = true },
	},
	shop = {
		file = "assets/Shop.rbxm",
		scale = 1,
		centres = "art/sculta/shop-centres.json",
		isGrouped = true,
	},
	extra = {
		file = "assets/Shop.rbxm", -- added to the shop's own models
		scale = 1,
		centres = "art/sculta/extra-centres.json",
		isGrouped = true,
	},
	bench = {
		file = "assets/Shop.rbxm", -- added to the shop's own models
		scale = 1,
		centres = "art/sculta/bench-centres.json",
		isGrouped = true,
	},
	house = {
		file = "assets/Shop.rbxm", -- added to the shop's own models
		scale = 1,
		centres = "art/sculta/house-centres.json",
		isGrouped = true,
	},
	pettower = {
		file = "assets/Shop.rbxm", -- added to the shop's own models
		scale = 1,
		centres = "art/blender/pettower-centres.json",
		isGrouped = true,
	},
	helpergirl = {
		file = "assets/Shop.rbxm", -- added to the shop's own models
		scale = 1,
		centres = "art/blender/helpergirl-centres.json",
		isGrouped = true,
	},
	tree = { -- made by tools/grow-garden
		file = "assets/Garden.rbxm", -- added to the garden's other models
		scale = 1,
		centres = "art/nature/tree-centres.json",
		isGrouped = true,
		isThin = true,
	},
	nature = { -- the grass and the petals on it, made by tools/grow-garden
		file = "assets/Garden.rbxm", -- added to the garden's other models
		scale = 1,
		centres = "art/nature/nature-centres.json",
		isGrouped = true,
		isThin = true,
	},
	stones = { -- the paths, made by tools/grow-garden
		file = "assets/Garden.rbxm", -- added to the garden's other models
		scale = 1,
		centres = "art/nature/stones-centres.json",
		isGrouped = true,
		isThin = true, -- the grass between them
	},
	garden = {
		file = "assets/Garden.rbxm",
		scale = 1,
		centres = "art/sculta/garden-centres.json",
		isGrouped = true,
		colors = {
			stone = { 247, 232, 222 },
			pink_stone = { 250, 194, 214 },
			heart = { 242, 107, 158 },
			water = { 115, 204, 242 },
			bark = { 153, 107, 82 },
			blossom = { 250, 178, 209 },
			blossom_light = { 255, 209, 227 },
			blossom_white = { 255, 242, 247 },
			wood = { 237, 184, 128 },
			iron = { 255, 247, 245 },
			soil = { 140, 102, 84 },
			leaf = LEAF,
			leaf_light = { 140, 196, 125 },
			petal_pink = { 250, 128, 178 },
			petal_yellow = { 255, 209, 107 },
			petal_white = { 255, 247, 247 },
		},
	},
}

local source = process.args[1]
local recipe = assert(RECIPES[source], `add {source} to the recipes in this script first`)
local place = roblox.deserializePlace(fs.readFile(process.args[2] or "sweet-parcel-shop.rbxlx"))
local model = place:GetService("Workspace"):FindFirstChild(source) :: any
assert(model, `there is no {source} in the saved place`)
local centres = if recipe.centres then serde.decode("json", fs.readFile(recipe.centres)) else nil

local parts: { any } = {}
for _, part in model:GetDescendants() do
	if part:IsA("BasePart") then
		assert(part.ClassName == "MeshPart", `{part.Name} is not a mesh`)
		part.Name = string.match(part.Name, "^[^.]+") -- Blender may add .001 to a name
		table.insert(parts, part)
	end
end

local function lowestPoint(): any
	local foot: any = nil
	for _, part in parts do
		if
			not foot
			or part.CFrame.Position.Y - part.Size.Y / 2
				< foot.CFrame.Position.Y - foot.Size.Y / 2
		then
			foot = part
		end
	end
	return foot.CFrame.Position - roblox.Vector3.new(0, foot.Size.Y / 2, 0)
end

local origin = lowestPoint()
local result = roblox.Instance.new("Model") :: any
result.Name = string.match(recipe.file, "(%w+)%.rbxm$")
for name in centres or recipe.colors or {} do
	assert(model:FindFirstChild(name, true), `{name} was not imported`)
end
for _, part in parts do
	local group, name = "", part.Name
	if recipe.isGrouped then
		group, name = string.match(part.Name, "^(%a+)_(.+)$")
	end
	local known = if recipe.colors then recipe.colors[name] else centres[part.Name].color
	local color: Rgb = assert(known, `{part.Name} has no colour`)
	local copy = part:Clone()
	copy.Name = name
	copy.Size = part.Size / recipe.scale
	local at = (part.CFrame.Position - origin) / recipe.scale
	if centres then
		local centre = centres[part.Name]
		at = roblox.Vector3.new(table.unpack(centre.at))
		local difference = (copy.Size - roblox.Vector3.new(table.unpack(centre.size))).Magnitude
		assert(difference < 0.05, `{part.Name} has another size than when it was made: {copy.Size}`)
	end
	copy.CFrame = part.CFrame - part.CFrame.Position + at
	if centres then
		-- Studio turns a model so that its front faces -Z; our houses face +Z.
		copy.CFrame *= roblox.CFrame.Angles(0, math.pi, 0)
	end
	copy.Color = roblox.Color3.fromRGB(color[1], color[2], color[3])
	copy.Material = if recipe.glows and recipe.glows[part.Name]
		then roblox.Enum.Material.Neon
		else roblox.Enum.Material.SmoothPlastic
	copy.Anchored = true
	copy.CanCollide = false
	copy.CanQuery = false -- never in the way of clicks
	copy.CanTouch = false
	-- Petals and leaves are thin sheets, and Roblox normally skips the back of a sheet.
	copy.DoubleSided = string.find(name, "^Petals") ~= nil
		or string.find(name, "^Leaves") ~= nil
		or (recipe.isThin == true and name ~= "bark")
	copy.CollisionFidelity = roblox.Enum.CollisionFidelity.Box
	local parent = if group == "" then result else result:FindFirstChild(group)
	if not parent then
		parent = roblox.Instance.new("Model") :: any
		parent.Name = group
		parent.Parent = result
	end
	copy.Parent = parent
	print(part.Name, copy.CFrame, part.MeshId)
end
-- Other models in the same file stay.
if recipe.isGrouped and fs.isFile(recipe.file) then
	for _, old in roblox.deserializeModel(fs.readFile(recipe.file))[1]:GetChildren() do
		if not result:FindFirstChild(old.Name) then
			old:Clone().Parent = result
		end
	end
end
fs.writeFile(recipe.file, roblox.serializeModel({ result }))
