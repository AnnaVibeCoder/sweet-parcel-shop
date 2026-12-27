--!strict
-- Writes every part of a cottage to a JSON file, so art/blender/cottage.py can draw it.
-- Run from the project folder: lune run tools/dump-house OUTPUT.json [house number, 1 to 4]

local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")

local FakeRoblox = require("../tests/FakeRoblox")

local load = FakeRoblox.newLoader({})
local house = load("src/shared/Config/Houses")[tonumber(process.args[2]) or 1]

local function color(rgb: { number }): any
	return roblox.Color3.fromRGB(rgb[1], rgb[2], rgb[3])
end

local folder = roblox.Instance.new("Folder")
local colors = { roof = color(house.roof), wall = color(house.wall) }
load("src/server/HouseBuilder").build(folder, roblox.CFrame.new(), house.name, colors)

local parts = {}
for _, part in folder:GetDescendants() do
	if part:IsA("BasePart") then
		local size, tint = part.Size, part.Color
		table.insert(parts, {
			name = part.Name,
			shape = part.Shape.Name,
			size = { size.X, size.Y, size.Z },
			at = { part.CFrame:GetComponents() },
			color = { tint.R, tint.G, tint.B },
			glows = part.Material == roblox.Enum.Material.Neon,
			clear = part.Transparency,
		})
	end
end
local data = { name = house.name, roof = house.roof, wall = house.wall, parts = parts }
fs.writeFile(process.args[1], serde.encode("json", data))
print(`{#parts} parts`)
