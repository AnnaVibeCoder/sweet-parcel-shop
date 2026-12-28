--!strict
-- Joins the models made by Sculta into one file for Studio, with one mesh for every model and
-- colour. Run it after changing a model in art/sculta (the garden) or art/sculta/shop:
--   lune run tools/pack-models garden PATH_TO_SCULTA
--   lune run tools/pack-models shop PATH_TO_SCULTA
--   lune run tools/pack-models extra PATH_TO_SCULTA
-- extra is for new models for the shop, so that the others need no new import.
-- It writes art/sculta/garden.glb, shop.glb or extra.glb, and a list of where each mesh belongs and its
-- colour for tools/take-model.luau.

local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")

local CFrame, Vector3 = roblox.CFrame, roblox.Vector3
local FOLDER = "art/sculta/"
local set = process.args[1]
-- Where each model stands in the file, so that they do not lie inside each other.
local GARDEN = {
	{ file = "fountain", name = "Fountain", at = { 0, 0, 0 } },
	{ file = "tree", name = "Tree", at = { 20, 0, 0 } },
	{ file = "bench", name = "Bench", at = { 0, 0, 15 } },
	{ file = "flowerbed", name = "FlowerBed", at = { 20, 0, 15 } },
}
-- By the name of the file in art/sculta/shop.
local SHOP: { [string]: string } = {
	macaron = "Macaron",
	tart = "Tart",
	donut = "Donut",
	pudding = "Pudding",
	lollipop = "Lollipop",
	truffle = "Truffle",
	cake = "Cake",
	box = "Box",
	flaps = "Flaps",
	lid = "Lid",
	ruffle = "Ruffle",
	tag = "Tag",
	cuttingmat = "CuttingMat",
	dispenser = "Dispenser",
	scissors = "Scissors",
	spools = "Spools",
	pencils = "Pencils",
	cafetable = "CafeTable",
	stool = "Stool",
	tallplant = "TallPlant",
	sillpot = "SillPot",
	hangingplant = "HangingPlant",
	gift = "Gift",
	lamp = "Lamp",
	bouquet = "Bouquet",
	helper = "Helper",
}
local EXTRA: { [string]: string } = { mailbox = "Mailbox", coins = "Coins", minishop = "MiniShop" }
type Model = { file: string, name: string, at: { number } }
local MODELS: { Model } = GARDEN
local names = if set == "shop" then SHOP elseif set == "extra" then EXTRA else nil
assert(names or set == "garden", "say which set: garden, shop or extra")
if names then
	MODELS = {}
	local files = {}
	for file in names do
		table.insert(files, file)
	end
	table.sort(files)
	for index, file in files do
		local column, row = (index - 1) % 6, (index - 1) // 6
		local at = { column * 14, 0, row * 10 }
		table.insert(MODELS, { file = `{set}/{file}`, name = names[file], at = at })
	end
end
local FLOAT, UINT = 5126, 5125

type Mesh = { points: { any }, normals: { any }, corners: { number }, color: { number } }

local sculta = assert(process.args[2], "say where sculta.exe is")
local meshes: { [string]: Mesh } = {}
local centres: { [string]: any } = {}

-- Files store how much light there is; Roblox wants what a screen shows, from 0 to 255.
local function toScreen(light: number): number
	local shown = if light <= 0.0031308 then light * 12.92 else 1.055 * light ^ (1 / 2.4) - 0.055
	return math.round(shown * 255)
end

local function readModel(model: any)
	local path = `{FOLDER}one-model.glb`
	local result = process.exec(sculta, {
		"eval",
		"--strict",
		"--scene",
		"--out",
		path,
		`{FOLDER}{model.file}.sculta`,
	})
	assert(result.ok, result.stdout .. result.stderr)
	local file = buffer.fromstring(fs.readFile(path))
	fs.removeFile(path)
	local jsonSize = buffer.readu32(file, 12)
	local json = serde.decode("json", buffer.readstring(file, 20, jsonSize))
	local binary = 20 + jsonSize + 8

	local function start(accessor: any): (number, number?)
		local view = json.bufferViews[accessor.bufferView + 1]
		return binary + (view.byteOffset or 0) + (accessor.byteOffset or 0), view.byteStride
	end
	local function readVectors(index: number): { any }
		local accessor = json.accessors[index + 1]
		assert(accessor.componentType == FLOAT and accessor.type == "VEC3")
		local offset, stride = start(accessor)
		local list = {}
		for i = 0, accessor.count - 1 do
			local at = offset + i * (stride or 12)
			local x, y = buffer.readf32(file, at), buffer.readf32(file, at + 4)
			table.insert(list, Vector3.new(x, y, buffer.readf32(file, at + 8)))
		end
		return list
	end
	local function readIndices(index: number): { number }
		local accessor = json.accessors[index + 1]
		local offset = start(accessor)
		local isLong = accessor.componentType == UINT
		assert(isLong or accessor.componentType == 5123, "unexpected kind of index")
		local list = {}
		for i = 0, accessor.count - 1 do
			local value = if isLong
				then buffer.readu32(file, offset + i * 4)
				else buffer.readu16(file, offset + i * 2)
			table.insert(list, value)
		end
		return list
	end

	local function visit(index: number, parent: any, parentScale: any)
		local node = json.nodes[index + 1]
		assert(not node.matrix, "matrices are not supported")
		local t, r = node.translation or { 0, 0, 0 }, node.rotation or { 0, 0, 0, 1 }
		local s = node.scale or { 1, 1, 1 }
		local at = parent
			* CFrame.new(
				t[1] * parentScale.X,
				t[2] * parentScale.Y,
				t[3] * parentScale.Z,
				r[1],
				r[2],
				r[3],
				r[4]
			)
		local scale = parentScale * Vector3.new(s[1], s[2], s[3])
		for _, primitive in if node.mesh then json.meshes[node.mesh + 1].primitives else {} do
			local material = json.materials[primitive.material + 1]
			local name = `{model.name}_{material.name}`
			local color = {}
			for index = 1, 3 do
				color[index] = toScreen(material.pbrMetallicRoughness.baseColorFactor[index])
			end
			local mesh = meshes[name] or { points = {}, normals = {}, corners = {}, color = color }
			meshes[name] = mesh
			local first = #mesh.points
			for _, point in readVectors(primitive.attributes.POSITION) do
				table.insert(mesh.points, at * (point * scale))
			end
			for _, normal in readVectors(primitive.attributes.NORMAL) do
				table.insert(mesh.normals, (at - at.Position) * (normal / scale).Unit)
			end
			for _, corner in readIndices(primitive.indices) do
				table.insert(mesh.corners, first + corner)
			end
		end
		for _, child in node.children or {} do
			visit(child, at, scale)
		end
	end
	for _, root in json.scenes[(json.scene or 0) + 1].nodes do
		visit(root, CFrame.new(model.at[1], model.at[2], model.at[3]), Vector3.one)
	end
end

local function writeFile()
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
		for _, model in MODELS do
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
		`{FOLDER}{set}.glb`,
		string.pack("<c4I4I4", "glTF", 2, 28 + #text + #binary)
			.. string.pack("<I4c4", #text, "JSON")
			.. text
			.. string.pack("<I4I4", #binary, 0x004E4942)
			.. binary
	)
	fs.writeFile(`{FOLDER}{set}-centres.json`, serde.encode("json", centres, true))
end

for _, model in MODELS do
	readModel(model)
end
writeFile()
