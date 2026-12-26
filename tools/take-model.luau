--!strict
-- Takes a treat that was imported in Studio out of the saved place file, and makes it ready for
-- the game: small, coloured, and standing on 0, 0, 0. Steps for a new treat:
--   1. Run its Blender script in art/blender, and import the .fbx in Studio (File, Import).
--   2. Save the place in Studio, then run: lune run tools/take-model cupcake Cupcake
--   3. Build the place again with Rojo.
-- The first name is the model's in Studio, the second the treat's key in Sweets.luau.

local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")

local IMPORT_SCALE = 100 -- Blender writes centimetres, so models arrive this much too big

type Rgb = { number }
-- By treat, then by the name of the object in Blender.
local COLORS: { [string]: { [string]: Rgb } } = {
	Cupcake = {
		Cup = { 222, 170, 110 },
		Sponge = { 240, 200, 140 },
		Icing = { 130, 220, 180 },
		IcingCore = { 130, 220, 180 },
		Cherry = { 225, 50, 75 },
		Stem = { 105, 165, 105 },
		SprinklesPink = { 250, 130, 175 },
		SprinklesWhite = { 255, 255, 255 },
	},
}

local source, key = process.args[1], process.args[2]
local colors = assert(COLORS[key], `add the colours of {key} to this script first`)
local place = roblox.deserializePlace(fs.readFile("sweet-parcel-shop.rbxlx"))
local model = place:GetService("Workspace"):FindFirstChild(source) :: any
assert(model, `there is no {source} in the saved place`)

-- The part that stands on the shelf shows where the middle and the bottom are.
local foot: any = nil
for _, part in model:GetChildren() do
	if
		not foot
		or part.CFrame.Position.Y - part.Size.Y / 2 < foot.CFrame.Position.Y - foot.Size.Y / 2
	then
		foot = part
	end
end
local origin = foot.CFrame.Position - roblox.Vector3.new(0, foot.Size.Y / 2, 0)

local result = roblox.Instance.new("Model") :: any
result.Name = key
for _, part in model:GetChildren() do
	assert(part.ClassName == "MeshPart", `{part.Name} is not a mesh`)
	local color = assert(colors[part.Name], `{part.Name} has no colour`)
	local copy = part:Clone()
	copy.Size = part.Size / IMPORT_SCALE
	copy.CFrame = part.CFrame
		- part.CFrame.Position
		+ (part.CFrame.Position - origin) / IMPORT_SCALE
	copy.Color = roblox.Color3.fromRGB(color[1], color[2], color[3])
	copy.Material = roblox.Enum.Material.SmoothPlastic
	copy.Anchored = true
	copy.CanCollide = false
	copy.CanQuery = false -- clicks go to the big invisible target instead
	copy.CanTouch = false
	copy.CollisionFidelity = roblox.Enum.CollisionFidelity.Box
	copy.Parent = result
	print(part.Name, copy.Size, copy.CFrame.Position, part.MeshId)
end
fs.writeFile(`assets/models/{key}.rbxm`, roblox.serializeModel({ result }))
