--!strict
-- Writes meshes into one .glb file for Studio, and beside it a list of where each mesh belongs and
-- its colour, for tools/take-model.luau. Meshes are named Model_material.

local fs = require("@lune/fs")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")

local Vector3 = roblox.Vector3
local FLOAT, UINT = 5126, 5125

export type Mesh = { points: { any }, normals: { any }, corners: { number }, color: { number } }
export type Model = { name: string, at: { number } }

local Glb = {}

-- path is without .glb. models says where each model stands in the file.
function Glb.write(path: string, meshes: { [string]: Mesh }, models: { Model })
	local centres: { [string]: any } = {}
	local chunks: { string } = {}
	local size = 0
	local json: any = {
		asset = { version = "2.0" },
		scene = 0,
		scenes = { { nodes = {} } },
		nodes = {},
		meshes = {},
		accessors = {},
		bufferViews = {},
	}
	local function addAccessor(format: string, values: { number }, info: any): number
		local data = buffer.create(#values * 4)
		for index, value in values do
			if format == "float" then
				buffer.writef32(data, (index - 1) * 4, value)
			else
				buffer.writeu32(data, (index - 1) * 4, value)
			end
		end
		local text = buffer.tostring(data)
		table.insert(json.bufferViews, { buffer = 0, byteOffset = size, byteLength = #text })
		table.insert(chunks, text)
		size += #text
		info.bufferView = #json.bufferViews - 1
		info.componentType = if format == "float" then FLOAT else UINT
		table.insert(json.accessors, info)
		return #json.accessors - 1
	end

	local names = {}
	for name in meshes do
		table.insert(names, name)
	end
	table.sort(names)
	for _, name in names do
		local mesh = meshes[name]
		local points, normals = {}, {}
		local low, high = mesh.points[1], mesh.points[1]
		for index, point in mesh.points do
			low, high = low:Min(point), high:Max(point)
			local normal = mesh.normals[index]
			for _, value in { point.X, point.Y, point.Z } do
				table.insert(points, value)
			end
			for _, value in { normal.X, normal.Y, normal.Z } do
				table.insert(normals, value)
			end
		end
		local count = #mesh.points
		local position = addAccessor("float", points, {
			type = "VEC3",
			count = count,
			min = { low.X, low.Y, low.Z },
			max = { high.X, high.Y, high.Z },
		})
		local normal = addAccessor("float", normals, { type = "VEC3", count = count })
		local indices = addAccessor("int", mesh.corners, { type = "SCALAR", count = #mesh.corners })
		table.insert(json.meshes, {
			name = name,
			primitives = {
				{ attributes = { POSITION = position, NORMAL = normal }, indices = indices },
			},
		})
		table.insert(json.nodes, { name = name, mesh = #json.meshes - 1 })
		table.insert(json.scenes[1].nodes, #json.nodes - 1)

		local home
		for _, model in models do
			if string.find(name, `^{model.name}_`) then
				home = Vector3.new(model.at[1], model.at[2], model.at[3])
			end
		end
		local middle = (low + high) / 2
		local at, wide = middle - home, high - low
		centres[name] = {
			at = { at.X, at.Y, at.Z },
			inFile = { middle.X, middle.Y, middle.Z },
			size = { wide.X, wide.Y, wide.Z },
			color = mesh.color,
		}
		print(name, #mesh.corners / 3, "triangles", table.concat(mesh.color, " "))
	end

	json.buffers = { { byteLength = size } }
	local text = serde.encode("json", json)
	text ..= string.rep(" ", -#text % 4)
	local binary = table.concat(chunks)
	fs.writeFile(
		`{path}.glb`,
		string.pack("<c4I4I4", "glTF", 2, 28 + #text + #binary)
			.. string.pack("<I4c4", #text, "JSON")
			.. text
			.. string.pack("<I4I4", #binary, 0x004E4942)
			.. binary
	)
	fs.writeFile(`{path}-centres.json`, serde.encode("json", centres, true))
end

return Glb
