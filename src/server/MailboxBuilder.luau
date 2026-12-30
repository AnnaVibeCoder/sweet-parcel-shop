--!strict
-- The mailbox outside a shop, in the colours of its house and with its own topping on the icing.
-- The mailbox itself is one of ShopModels; the toppings are simple parts.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Houses = require(ReplicatedStorage.Shared.Config.Houses)
local ShopModels = require(ReplicatedStorage.Shared.ShopModels)
local Shapes = require(script.Parent.Shapes)
local Types = require(ReplicatedStorage.Shared.Types)

local TOP = CFrame.new(0, 5.08, 0) -- just inside the top of the icing
local GROWTH = 1.22 -- of the toppings, whose numbers are for a smaller size
local ENVELOPE_HEART = CFrame.new(0, 2.17, 1.19)
local BEADS = 10 -- around the icing
local BEAD_RADIUS, BEAD_HEIGHT = 0.97, 4.78

local LEAF = Color3.fromRGB(105, 165, 105)
local DARK_LEAF = Color3.fromRGB(82, 138, 88)
local STEM = Color3.fromRGB(130, 150, 85)
local SEED = Color3.fromRGB(255, 225, 140)
local GOLD = Color3.fromRGB(255, 209, 107)
local CREAM = Color3.fromRGB(255, 244, 205)
local POD = Color3.fromRGB(110, 72, 52)

type Kit = Shapes.Kit
type Paint = { main: Color3, dark: Color3, light: Color3 } -- light is for the beads

local MailboxBuilder = {}

local turn = Shapes.turn

local function toColor(rgb: Types.Color): Color3
	return Color3.fromRGB(rgb[1], rgb[2], rgb[3])
end

-- Makes everything a kit builds bigger, away from the top of the icing.
local function grown(kit: Kit): Kit
	local function away(at: CFrame): CFrame
		local place = TOP:Inverse() * at
		return TOP * (place + place.Position * (GROWTH - 1))
	end
	local bigger = table.clone(kit)
	bigger.egg = function(name, size, at, color)
		return kit.egg(name, size * GROWTH, away(at), color)
	end
	bigger.ball = function(name, width, at, color)
		return kit.ball(name, width * GROWTH, away(at), color)
	end
	bigger.disc = function(name, width, height, at, color)
		return kit.disc(name, width * GROWTH, height * GROWTH, away(at), color)
	end
	return bigger
end

-- A leaf or petal that starts at a place and points along its +Z.
local function leaf(kit: Kit, at: CFrame, width: number, length: number, color: Color3)
	kit.egg("Leaf", Vector3.new(width, 0.12, length), at * CFrame.new(0, 0, length / 2), color)
end

-- Leaves or petals all around a place. tilt is how many degrees they point up.
local function ring(kit: Kit, at: CFrame, count: number, tilt: number, size: Vector2, color: Color3)
	for index = 1, count do
		leaf(kit, at * turn(0, index * 360 / count, 0) * turn(-tilt, 0, 0), size.X, size.Y, color)
	end
end

-- A stem that starts at a place and goes along its +Y.
local function stem(kit: Kit, at: CFrame, length: number, color: Color3)
	kit.disc("Stem", 0.09, length, at * CFrame.new(0, length / 2, 0), color)
end

local TOPPINGS: { [Houses.Topping]: (Kit, Paint) -> () } = {
	Strawberry = function(kit, paint)
		local berry = TOP * turn(12, 0, -10)
		kit.egg("Fruit", Vector3.new(1.1, 0.9, 1.1), berry * CFrame.new(0, 0.85, 0), paint.main)
		kit.egg("Fruit", Vector3.new(0.88, 1.2, 0.88), berry * CFrame.new(0, 0.55, 0), paint.main)
		for index = 1, 10 do
			local isLow = index % 2 == 0
			local out = if isLow then 0.44 else 0.53
			local at = berry
				* turn(0, index * 36, 0)
				* CFrame.new(0, if isLow then 0.55 else 0.86, out)
			kit.egg("Seed", Vector3.new(0.07, 0.12, 0.06), at, SEED)
		end
		ring(kit, berry * CFrame.new(0, 1.26, 0), 6, -14, Vector2.new(0.26, 0.52), LEAF)
		stem(kit, berry * CFrame.new(0, 1.22, 0), 0.3, LEAF)
	end,
	Blueberry = function(kit, paint)
		for index, spot in
			{ Vector3.new(-0.38, 0.3, 0.2), Vector3.new(0.4, 0.3, 0.12), Vector3.new(0, 0.86, 0) }
		do
			local berry = TOP * CFrame.new(spot) * turn(28, index * 25 - 50, 0)
			kit.ball("Fruit", 0.8, berry, paint.main)
			ring(kit, berry * CFrame.new(0, 0.37, 0), 5, 25, Vector2.new(0.13, 0.2), paint.dark)
		end
		leaf(kit, TOP * CFrame.new(-0.1, 0.95, -0.25) * turn(48, -72, 0), 0.46, 0.9, LEAF)
		leaf(kit, TOP * CFrame.new(0.1, 0.95, -0.25) * turn(48, 72, 0), 0.46, 0.85, DARK_LEAF)
	end,
	Peach = function(kit, paint)
		-- Two halves, so there is a crease between them.
		for _, side in { -1, 1 } do
			local half = TOP * CFrame.new(side * 0.13, 0.5, 0) * turn(0, 0, side * -6)
			kit.egg("Fruit", Vector3.new(0.98, 1.06, 1.14), half, paint.light)
		end
		stem(kit, TOP * CFrame.new(0, 0.95, 0), 0.32, POD)
		leaf(kit, TOP * CFrame.new(0, 1.08, 0) * turn(48, 72, 0), 0.5, 0.95, LEAF)
		leaf(kit, TOP * CFrame.new(0, 1.08, 0) * turn(48, -72, 0), 0.4, 0.7, DARK_LEAF)
	end,
	Lavender = function(kit, paint)
		for _, sprig in
			{ { lean = -24, tall = 0.42 }, { lean = 0, tall = 0.72 }, { lean = 24, tall = 0.42 } }
		do
			local at = TOP * turn(6, 0, -sprig.lean)
			stem(kit, at, sprig.tall + 0.7, STEM)
			for row = 0, 4 do
				local width = 0.56 - row * 0.085
				local color = if row % 2 == 0 then paint.main else paint.light
				local place = at * CFrame.new(0, sprig.tall + row * 0.2, 0) * turn(0, row * 45, 0)
				kit.egg("Flower", Vector3.new(width, 0.3, width), place, color)
			end
		end
		ring(kit, TOP * CFrame.new(0, 0.05, 0), 6, 42, Vector2.new(0.16, 0.62), LEAF)
	end,
	Mint = function(kit, paint)
		local green = paint.main:Lerp(Color3.fromRGB(85, 185, 120), 0.7)
		ring(kit, TOP * CFrame.new(0, 0.04, 0), 5, 14, Vector2.new(0.7, 0.92), green)
		local upper = TOP * CFrame.new(0, 0.12, 0) * turn(0, 36, 0)
		ring(kit, upper, 4, 40, Vector2.new(0.62, 0.78), green:Lerp(paint.light, 0.4))
		leaf(kit, TOP * CFrame.new(0, 0.15, 0) * turn(-72, 0, 0), 0.46, 0.66, green)
	end,
	Vanilla = function(kit, paint)
		-- Two pods behind a flower that looks at the player.
		for _, lean in { -28, 24 } do
			local pod = TOP * CFrame.new(0, 0.55, -0.22) * turn(0, 0, lean)
			kit.egg("Pod", Vector3.new(0.15, 1.7, 0.15), pod, POD)
		end
		local flower = TOP * CFrame.new(0, 0.55, 0.05) * turn(68, 0, 0)
		ring(kit, flower, 5, 14, Vector2.new(0.46, 0.68), CREAM)
		local inner = flower * CFrame.new(0, 0.07, 0) * turn(0, 36, 0)
		ring(kit, inner, 5, 26, Vector2.new(0.22, 0.4), paint.light)
		kit.ball("Middle", 0.28, flower * CFrame.new(0, 0.12, 0), GOLD)
	end,
	Cherry = function(kit, paint)
		local knot = Vector3.new(0.08, 1.45, -0.05)
		for _, spot in { Vector3.new(-0.38, 0.34, 0.1), Vector3.new(0.4, 0.3, 0.05) } do
			kit.ball("Fruit", 0.76, TOP * CFrame.new(spot), paint.main)
			kit.ball("Shine", 0.13, TOP * CFrame.new(spot + Vector3.new(-0.15, 0.2, 0.26)), CREAM)
			local way = knot - spot
			local at = CFrame.lookAt(spot, knot) * turn(-90, 0, 0)
			stem(kit, TOP * at, way.Magnitude, STEM)
		end
		leaf(kit, TOP * CFrame.new(knot) * turn(48, 74, 0), 0.46, 0.85, LEAF)
	end,
	Lemon = function(kit, paint)
		local lemon = TOP * CFrame.new(0, 0.46, 0) * turn(0, -18, 14)
		kit.egg("Fruit", Vector3.new(1.3, 0.94, 0.94), lemon, paint.main)
		kit.egg("Fruit", Vector3.new(0.4, 0.34, 0.34), lemon * CFrame.new(0.64, 0, 0), paint.main)
		kit.egg("Fruit", Vector3.new(0.3, 0.26, 0.26), lemon * CFrame.new(-0.64, 0, 0), paint.main)
		-- A blossom and two leaves on top.
		local top = TOP * CFrame.new(-0.1, 0.92, 0.05)
		leaf(kit, top * turn(48, 74, 0), 0.44, 0.8, LEAF)
		leaf(kit, top * turn(48, -74, 0), 0.4, 0.7, DARK_LEAF)
		ring(
			kit,
			top * CFrame.new(0, 0.06, 0.08) * turn(35, 0, 0),
			5,
			15,
			Vector2.new(0.2, 0.3),
			CREAM
		)
		kit.ball("Middle", 0.15, top * CFrame.new(0, 0.12, 0.1), GOLD)
	end,
}

-- Puts the mailbox of this house at a place, with its slot facing +Z.
function MailboxBuilder.build(parent: Instance, at: CFrame, slot: number)
	local house = Houses[slot]
	local main, dark = toColor(house.roof), toColor(house.door)
	local paint: Paint = { main = main, dark = dark, light = main:Lerp(Color3.new(1, 1, 1), 0.45) }
	local white = Color3.new(1, 1, 1)
	local model = ShopModels.copy("Mailbox", at, parent, nil, {
		pink = main:Lerp(white, 0.12),
		white = white:Lerp(main, if house.topping == "Strawberry" then 0.3 else 0.12),
	})
	-- The cherry on top and the heart on the envelope are one mesh; both are made anew here.
	for _, name in { "cherry", "leaf" } do
		local old = model:FindFirstChild(name)
		if old then
			old:Destroy()
		end
	end
	local kit = Shapes.new(model, at)
	kit.heart(0.2, ENVELOPE_HEART, dark)
	for index = 1, BEADS do
		local spot = turn(0, (index + 0.5) * 360 / BEADS, 0)
			* CFrame.new(0, BEAD_HEIGHT, BEAD_RADIUS)
		kit.ball("Bead", 0.17, spot, if index % 2 == 0 then paint.main else paint.light)
	end
	TOPPINGS[house.topping](grown(kit), paint)
	for _, item in model:GetChildren() do
		if item:IsA("BasePart") then
			item.CastShadow = false -- as all of ShopModels
		end
	end
end

return MailboxBuilder
