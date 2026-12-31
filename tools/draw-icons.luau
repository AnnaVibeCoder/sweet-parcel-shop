--!strict
-- Draws smooth pictures of the main menu's models (art/sculta/menu) into art/icons. Roblox shows
-- small 3D pictures with jagged edges, so the menu uses these instead. Run
--   lune run tools/draw-icons
-- open http://localhost:8123 in a browser until it says "done", and stop this with Ctrl+C. It then
-- has also written art/icons/icons.glb: one flat card for each picture, to import in Studio.

local fs = require("@lune/fs")
local net = require("@lune/net")
local serde = require("@lune/serde")

local NAMES = { "CakeSlice", "Palette", "Star", "Book", "Present", "BowCoin" }

local function pad(text: string, with: string): string
	return text .. string.rep(with, -#text % 4)
end

-- Studio uploads the picture on a card together with the card.
local function writeCards()
	local json: any = {
		asset = { version = "2.0" },
		scene = 0,
		scenes = { { nodes = {} } },
		nodes = {},
		meshes = {},
		materials = {},
		textures = {},
		images = {},
		accessors = {},
		bufferViews = {},
	}
	local chunks, size = {}, 0
	local function addView(bytes: string): number
		local padded = pad(bytes, "\0")
		table.insert(json.bufferViews, { buffer = 0, byteOffset = size, byteLength = #bytes })
		table.insert(chunks, padded)
		size += #padded
		return #json.bufferViews - 1
	end
	local function addAccessor(
		bytes: string,
		kind: string,
		componentType: number,
		count: number
	): any
		local accessor: any = {
			bufferView = addView(bytes),
			type = kind,
			componentType = componentType,
			count = count,
		}
		table.insert(json.accessors, accessor)
		return accessor
	end
	for index, name in NAMES do
		local x = (index - 1) * 3
		local points = string.pack("<ffffffffffff", x, 0, 0, x + 2, 0, 0, x + 2, 2, 0, x, 2, 0)
		local first = #json.accessors
		local position = addAccessor(points, "VEC3", 5126, 4)
		position.min, position.max = { x, 0, 0 }, { x + 2, 2, 0 }
		addAccessor(string.rep(string.pack("<fff", 0, 0, 1), 4), "VEC3", 5126, 4)
		addAccessor(string.pack("<ffffffff", 0, 1, 1, 1, 1, 0, 0, 0), "VEC2", 5126, 4)
		addAccessor(string.pack("<I2I2I2I2I2I2", 0, 1, 2, 0, 2, 3), "SCALAR", 5123, 6)
		local image = addView(fs.readFile(`art/icons/{name}.png`))
		table.insert(json.images, { name = name, mimeType = "image/png", bufferView = image })
		table.insert(json.textures, { source = index - 1 })
		table.insert(json.materials, {
			name = name,
			alphaMode = "BLEND",
			pbrMetallicRoughness = { baseColorTexture = { index = index - 1 }, metallicFactor = 0 },
		})
		table.insert(json.meshes, {
			name = name,
			primitives = {
				{
					attributes = { POSITION = first, NORMAL = first + 1, TEXCOORD_0 = first + 2 },
					indices = first + 3,
					material = index - 1,
				},
			},
		})
		table.insert(json.nodes, { name = name, mesh = index - 1 })
		table.insert(json.scenes[1].nodes, index - 1)
	end
	json.buffers = { { byteLength = size } }
	local text, binary = pad(serde.encode("json", json), " "), table.concat(chunks)
	fs.writeFile(
		"art/icons/icons.glb",
		string.pack("<c4I4I4", "glTF", 2, 28 + #text + #binary)
			.. string.pack("<I4c4", #text, "JSON")
			.. text
			.. string.pack("<I4I4", #binary, 0x004E4942)
			.. binary
	)
end

local saved = 0
net.serve(8123, function(request): any
	local name = string.match(request.path, "^/save/(%a+)$")
	if name and request.method == "POST" and table.find(NAMES, name) then
		fs.writeFile(`art/icons/{name}.png`, request.body)
		saved += 1
		if saved % #NAMES == 0 then
			writeCards()
			print("done")
		end
		return "ok"
	elseif request.path == "/models" then
		return fs.readFile("art/sculta/menu.glb")
	elseif request.path == "/centres" then
		return fs.readFile("art/sculta/menu-centres.json")
	end
	return {
		status = 200,
		headers = { ["content-type"] = "text/html" },
		body = fs.readFile("tools/draw-icons.html"),
	}
end)
