--!strict
-- Takes a model that was imported in Studio out of the saved place file, and makes it ready for
-- the game: small, coloured, and measured from 0, 0, 0. Steps for a new model:
--   1. Run its Blender script in art/blender, and import the .fbx in Studio (File, Import).
--   2. Save the place in Studio, then run: lune run tools/take-model cupcake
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
	colors: { [string]: Rgb }, -- by the name of the object in Blender
	glows: { [string]: boolean }?,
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
}

local source = process.args[1]
local recipe = assert(RECIPES[source], `add {source} to the recipes in this script first`)
local place = roblox.deserializePlace(fs.readFile("sweet-parcel-shop.rbxlx"))
local model = place:GetService("Workspace"):FindFirstChild(source) :: any
assert(model, `there is no {source} in the saved place`)
local centres = if recipe.centres then serde.decode("json", fs.readFile(recipe.centres)) else nil

local function lowestPoint(): any
	local foot: any = nil
	for _, part in model:GetChildren() do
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

for _, part in model:GetChildren() do
	part.Name = string.match(part.Name, "^[^.]+") -- Blender may add .001 to a name
end
local origin = lowestPoint()
local result = roblox.Instance.new("Model") :: any
result.Name = string.match(recipe.file, "(%w+)%.rbxm$")
for name in recipe.colors do
	assert(model:FindFirstChild(name), `{name} was not imported`)
end
for _, part in model:GetChildren() do
	assert(part.ClassName == "MeshPart", `{part.Name} is not a mesh`)
	local color = assert(recipe.colors[part.Name], `{part.Name} has no colour`)
	local copy = part:Clone()
	copy.Size = part.Size / recipe.scale
	local at = (part.CFrame.Position - origin) / recipe.scale
	if centres then
		local centre = centres[part.Name]
		at = roblox.Vector3.new(table.unpack(centre.at))
		local difference = (copy.Size - roblox.Vector3.new(table.unpack(centre.size))).Magnitude
		assert(difference < 0.05, `{part.Name} has another size than in Blender: {copy.Size}`)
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
	copy.DoubleSided = string.find(part.Name, "^Petals") ~= nil
		or string.find(part.Name, "^Leaves") ~= nil
	copy.CollisionFidelity = roblox.Enum.CollisionFidelity.Box
	copy.Parent = result
	print(part.Name, copy.CFrame, part.MeshId)
end
fs.writeFile(recipe.file, roblox.serializeModel({ result }))
