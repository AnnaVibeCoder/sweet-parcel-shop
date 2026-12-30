--!strict
-- Grows the blossom tree and the grass of the garden: a trunk that divides into branches with
-- clouds of single blossoms at their ends, tufts of bent blades, and fallen petals. Run it with
--   lune run tools/grow-garden
-- It writes art/nature/nature.glb. tools/take-model.luau says how to get that into the game.
-- One unit is one stud, Y is up, and everything stands on 0, 0, 0.

local roblox = require("@lune/roblox")

local Glb = require("./glb")

local Vector3 = roblox.Vector3
local UP = Vector3.new(0, 1, 0)
local FULL = 2 * math.pi

local COLORS: { [string]: { number } } = {
	bark = { 178, 132, 108 },
	blossom_core = { 243, 164, 196 },
	blossom = { 250, 178, 209 },
	blossom_light = { 255, 209, 227 },
	blossom_white = { 255, 240, 246 },
	leaf = { 140, 178, 104 },
	grass = { 122, 188, 106 },
	grass_light = { 160, 214, 128 },
	petals = { 255, 205, 224 },
}

local meshes: { [string]: Glb.Mesh } = {}
math.randomseed(11) -- always the same garden
local function random(low: number, high: number): number
	return low + (high - low) * math.random()
end
local function randomWay(): any
	local y, angle = random(-1, 1), random(0, FULL)
	local flat = math.sqrt(1 - y * y)
	return Vector3.new(flat * math.cos(angle), y, flat * math.sin(angle))
end
-- Two directions at right angles to this one and to each other.
local function across(way: any): (any, any)
	local other = if math.abs(way.Y) > 0.9 then Vector3.new(1, 0, 0) else UP
	local side = way:Cross(other).Unit
	return side, side:Cross(way).Unit
end

local function open(name: string): Glb.Mesh
	local color = assert(COLORS[string.match(name, "^%a+_(.+)$") :: string], name)
	meshes[name] = meshes[name] or { points = {}, normals = {}, corners = {}, color = color }
	return meshes[name]
end
-- Returns the number of the new corner point.
local function add(mesh: Glb.Mesh, point: any, normal: any): number
	table.insert(mesh.points, point)
	table.insert(mesh.normals, normal.Unit)
	return #mesh.points - 1
end
-- The front is the side that normal points to.
local function triangle(mesh: Glb.Mesh, a: number, b: number, c: number, normal: any)
	local p, q, r = mesh.points[a + 1], mesh.points[b + 1], mesh.points[c + 1]
	if (q - p):Cross(r - p):Dot(normal) < 0 then
		b, c = c, b
	end
	table.insert(mesh.corners, a)
	table.insert(mesh.corners, b)
	table.insert(mesh.corners, c)
end

-- A branch along points, with ridges like bark. It ends in a tip.
local function tube(mesh: Glb.Mesh, path: { any }, radii: { number }, sides: number, ridge: number)
	local before: { number }? = nil
	for index, point in path do
		local way = ((path[index + 1] or point) - (path[index - 1] or point)).Unit
		local side = (Vector3.new(1, 0, 0) - way * way.X)
		side = if side.Magnitude > 0.2 then side.Unit else across(way)
		local other = way:Cross(side).Unit
		local ring = {}
		for turn = 1, sides do
			local angle = turn / sides * FULL + index * 0.12
			local out = side * math.cos(angle) + other * math.sin(angle)
			local radius = radii[index] * (1 + (if turn % 2 == 0 then ridge else -ridge))
			table.insert(ring, add(mesh, point + out * radius, out))
		end
		if before then
			for turn = 1, sides do
				local after = turn % sides + 1
				local out = mesh.normals[ring[turn] + 1] + mesh.normals[ring[after] + 1]
				triangle(mesh, before[turn], before[after], ring[after], out)
				triangle(mesh, before[turn], ring[after], ring[turn], out)
			end
		end
		before = ring
	end
end

-- A thin petal or leaf from root along way, folded a little in the middle. shade is the
-- direction the light sees; one for a whole cloud makes it look soft.
local function petal(mesh: Glb.Mesh, root: any, way: any, face: any, size: any, shade: any)
	local side = way:Cross(face).Unit
	local tip = add(mesh, root + way * size.Y + face * size.Y * 0.12, shade)
	local foot = add(mesh, root, shade)
	local middle = root + way * size.Y * 0.58 + face * size.Y * 0.16
	local left = add(mesh, middle - side * size.X / 2, shade)
	local right = add(mesh, middle + side * size.X / 2, shade)
	triangle(mesh, foot, left, tip, face)
	triangle(mesh, foot, right, tip, face)
end

local function flower(mesh: Glb.Mesh, at: any, face: any, size: number, shade: any)
	local side, other = across(face)
	local start = random(0, FULL)
	for index = 1, 5 do
		local angle = start + index / 5 * FULL
		local way = side * math.cos(angle) + other * math.sin(angle)
		petal(mesh, at, way, face, Vector3.new(size * 0.85, size, 0), shade)
	end
end

-- An uneven ball under the blossoms, so nobody looks through the cloud.
local function core(mesh: Glb.Mesh, middle: any, radius: number)
	local rows, count = 6, 9
	local rings = {}
	for row = 0, rows do
		local up = row / rows * math.pi
		local ring = {}
		for index = 1, count do
			local angle = (index + row * 0.5) / count * FULL
			local way = Vector3.new(
				math.sin(up) * math.cos(angle),
				math.cos(up),
				math.sin(up) * math.sin(angle)
			)
			local isEnd = row == 0 or row == rows
			local reach = radius * (if isEnd then 0.9 else random(0.82, 1.08))
			table.insert(ring, add(mesh, middle + way * reach * Vector3.new(1, 0.8, 1), way))
		end
		rings[row] = ring
	end
	for row = 1, rows do
		for index = 1, count do
			local after = index % count + 1
			local a, b, c, d =
				rings[row - 1][index], rings[row - 1][after], rings[row][after], rings[row][index]
			local out = mesh.points[d + 1] - middle
			if row > 1 then
				triangle(mesh, a, b, d, out)
			end
			if row < rows then
				triangle(mesh, b, c, d, out)
			end
		end
	end
end

local function cloud(name: string, middle: any, radius: number)
	core(open(`{name}_blossom_core`), middle, radius * 0.74)
	local count = math.round(radius * radius * 36)
	for index = 1, count do
		-- Spread evenly like the seeds of a sunflower, with a wobble; pure chance leaves gaps.
		local y, angle = 1 - 2 * (index - 0.5) / count, index * 2.39996
		local flat = math.sqrt(1 - y * y)
		local even = Vector3.new(flat * math.cos(angle), y, flat * math.sin(angle))
		local way = (even + randomWay() * 0.16).Unit
		local at = middle + way * radius * random(0.72, 1.04) * Vector3.new(1, 0.82, 1)
		local face = (way + randomWay() * 0.55).Unit
		local shade = way + UP * 0.25 + face * 0.35
		local luck = random(0, 1) + way.Y * 0.18
		local color = if luck > 0.85
			then "blossom_white"
			elseif luck > 0.45 then "blossom_light"
			else "blossom"
		local mesh = open(`{name}_{color}`)
		if index % 5 < 2 then
			flower(mesh, at, face, random(0.3, 0.44), shade)
		else
			local side = across(face)
			local size = random(0.36, 0.56)
			petal(
				mesh,
				at,
				(side + randomWay() * 0.6).Unit,
				face,
				Vector3.new(size * 0.8, size, 0),
				shade
			)
		end
	end
	for _ = 1, 5 do
		local way = (randomWay() - UP * 0.4).Unit
		local at = middle + way * radius * 0.85
		local face = across(way)
		petal(
			open(`{name}_leaf`),
			at,
			(way + randomWay() * 0.5).Unit,
			face,
			Vector3.new(0.28, 0.7, 0),
			way + UP
		)
	end
end

local function growTree(name: string)
	local bark = open(`{name}_bark`)
	local ends: { { at: any, radius: number } } = {}
	local function grow(from: any, way: any, length: number, radius: number, level: number)
		local path, radii = { from }, { radius }
		local bend = randomWay() * 0.16
		local steps = if level == 0 then 7 else 4
		local at, going = from, way
		for step = 1, steps do
			local lift = if level == 0 then 0 else 0.07
			going = (going + bend * (if step % 3 == 0 then -1.4 else 1) + UP * lift).Unit
			at += going * length / steps
			table.insert(path, at)
			table.insert(radii, radius * (1 - 0.42 * step / steps))
		end
		if level == 0 then -- wider at the foot
			radii[1] *= 1.55
			radii[2] *= 1.12
		end
		local last = radii[#radii]
		if level == 2 then
			radii[#radii] = 0.03
		end
		tube(
			bark,
			path,
			radii,
			if level == 0 then 14 elseif level == 1 then 8 else 5,
			if level == 0 then 0.055 else 0.03
		)
		if level == 2 then
			table.insert(ends, { at = at, radius = random(1.35, 1.75) })
			return
		end
		local count = if level == 0 then 4 else 3
		local side, other = across(going)
		local start = random(0, FULL)
		for index = 1, count do
			local angle = start + (index + random(-0.12, 0.12)) / count * FULL
			local lean = if level == 0 then random(0.62, 0.85) else random(0.5, 0.8)
			local out = side * math.cos(angle) + other * math.sin(angle)
			local next = (going * math.cos(lean) + out * math.sin(lean)).Unit
			-- A little inside the parent, so no gap shows.
			grow(
				at - going * last * 0.8,
				next,
				length * (if level == 0 then 0.68 else 0.62),
				last * 0.72,
				level + 1
			)
		end
	end
	grow(Vector3.new(0, -0.15, 0), UP, 4.7, 0.78, 0)
	for index = 1, 6 do -- roots
		local angle = (index + random(-0.2, 0.2)) / 6 * FULL
		local out = Vector3.new(math.cos(angle), 0, math.sin(angle))
		local reach = random(1.5, 2)
		tube(bark, {
			out * 0.45 + UP * 1,
			out * 0.95 + UP * 0.32,
			out * (reach * 0.8) + UP * 0.1,
			out * reach - UP * 0.1,
		}, { 0.36, 0.3, 0.17, 0.05 }, 6, 0.04)
	end
	local crown = Vector3.zero
	for _, tip in ends do
		crown += tip.at / #ends
	end
	for _, tip in ends do
		cloud(name, tip.at, tip.radius)
	end
	cloud(name, crown + UP * 0.9, 2.1)
end

-- Bent blades in tufts, all over a round patch.
local function growGrass(name: string, tufts: number, radius: number)
	for tuft = 1, tufts do
		local angle, out = tuft * 2.39996, math.sqrt((tuft - 0.5) / tufts) * radius
		local middle = Vector3.new(
			math.cos(angle) * out + random(-0.3, 0.3),
			0,
			math.sin(angle) * out + random(-0.3, 0.3)
		)
		local tall = random(0.4, 0.85)
		for blade = 1, 6 do
			local mesh = open(`{name}_{if (blade + tuft) % 3 == 0 then "grass_light" else "grass"}`)
			local around = (blade + random(-0.3, 0.3)) / 6 * FULL
			local lean = Vector3.new(math.cos(around), 0, math.sin(around))
			local side = Vector3.new(-lean.Z, 0, lean.X)
			local height, wide = tall * random(0.7, 1.15), random(0.05, 0.075)
			local foot = middle + lean * random(0.03, 0.14) - UP * 0.05
			local bend = foot + lean * height * 0.14 + UP * height * 0.6
			local shade = UP + lean * 0.3
			local a = add(mesh, foot - side * wide, shade)
			local b = add(mesh, foot + side * wide, shade)
			local c = add(mesh, bend - side * wide * 0.75, shade)
			local d = add(mesh, bend + side * wide * 0.75, shade)
			local e = add(mesh, foot + lean * height * 0.5 + UP * height, shade)
			triangle(mesh, a, b, d, lean)
			triangle(mesh, a, d, c, lean)
			triangle(mesh, c, d, e, lean)
		end
	end
end

-- Petals that lie on the grass around a tree.
local function dropPetals(name: string, count: number, near: number, far: number)
	for _ = 1, count do
		local angle = random(0, FULL)
		local out = near + (far - near) * random(0, 1) ^ 1.4
		local at = Vector3.new(math.cos(angle) * out, random(0.04, 0.16), math.sin(angle) * out)
		local face = (UP + randomWay() * 0.3).Unit
		local size = random(0.26, 0.4)
		petal(open(`{name}_petals`), at, across(face), face, Vector3.new(size * 0.85, size, 0), UP)
	end
end

growTree("Tree")
growGrass("Grass", 14, 2.4)
dropPetals("FallenPetals", 90, 5.6, 9.5)
local MODELS = {
	{ name = "Tree", at = { 0, 0, 0 } },
	{ name = "Grass", at = { 16, 0, 0 } },
	{ name = "FallenPetals", at = { 0, 0, 24 } },
}
for name, mesh in meshes do
	for _, model in MODELS do
		if string.find(name, `^{model.name}_`) then
			for index, point in mesh.points do
				mesh.points[index] = point + Vector3.new(model.at[1], model.at[2], model.at[3])
			end
		end
	end
end
Glb.write("art/nature/nature", meshes, MODELS)
