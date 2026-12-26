--!strict
-- The house around a shop: floor, walls, gable and sign. The open front faces +Z.

local Parts = require(script.Parent.Parts)

export type Colors = { wall: Color3, roof: Color3 }

local WIDTH, DEPTH, HEIGHT = 36, 28, 14
local SIGN_HEIGHT, GABLE_HEIGHT = 2.5, 8

local CREAM = Color3.fromRGB(255, 246, 232)
local WOOD = Color3.fromRGB(226, 184, 140)
local MINT = Color3.fromRGB(190, 232, 214)
local INK = Color3.fromRGB(95, 65, 80)

local HouseBuilder = {}

-- One per place around the garden.
HouseBuilder.Colors = {
	{ wall = Color3.fromRGB(255, 205, 220), roof = Color3.fromRGB(236, 120, 156) },
	{ wall = Color3.fromRGB(200, 225, 250), roof = Color3.fromRGB(100, 150, 215) },
	{ wall = Color3.fromRGB(255, 232, 180), roof = Color3.fromRGB(235, 155, 75) },
	{ wall = Color3.fromRGB(222, 208, 255), roof = Color3.fromRGB(150, 120, 210) },
} :: { Colors }

-- origin is the middle of the floor, at floor height.
function HouseBuilder.build(parent: Instance, origin: CFrame, title: string, colors: Colors)
	local room = Parts.group("Room", "Folder", parent)
	local halfWidth, halfDepth = WIDTH / 2, DEPTH / 2
	local function block(name: string, size: Vector3, at: CFrame, color: Color3): Part
		return Parts.block(room, name, size, origin * at, color)
	end
	block("Floor", Vector3.new(WIDTH + 2, 0.5, DEPTH + 2), CFrame.new(0, -0.25, 0), WOOD)
	block(
		"BackWall",
		Vector3.new(WIDTH + 2, HEIGHT, 1),
		CFrame.new(0, HEIGHT / 2, -halfDepth - 0.5),
		colors.wall
	)
	for _, side in { -1, 1 } do
		block(
			"SideWall",
			Vector3.new(1, HEIGHT, DEPTH),
			CFrame.new(side * (halfWidth + 0.5), HEIGHT / 2, 0),
			CREAM
		)
		block(
			"Pillar",
			Vector3.new(1.4, HEIGHT, 1.4),
			CFrame.new(side * (halfWidth + 0.3), HEIGHT / 2, halfDepth + 0.3),
			colors.roof
		)
		-- A wedge is tallest at its +Z end, so each half is turned to rise towards the middle.
		local gable = block(
			"Gable",
			Vector3.new(1, GABLE_HEIGHT, halfWidth + 1),
			CFrame.new(
				side * (halfWidth + 1) / 2,
				HEIGHT + SIGN_HEIGHT + GABLE_HEIGHT / 2,
				halfDepth + 0.5
			) * CFrame.Angles(0, math.rad(-90 * side), 0),
			colors.roof
		)
		gable.Shape = Enum.PartType.Wedge
	end
	local beam = block(
		"ShopSign",
		Vector3.new(WIDTH + 2, SIGN_HEIGHT, 1),
		CFrame.new(0, HEIGHT + SIGN_HEIGHT / 2, halfDepth + 0.5),
		CREAM
	)
	Parts.sign(beam, title, INK)
	local rug = block("Rug", Vector3.new(14, 0.1, 9), CFrame.new(0, 0.05, 6), MINT)
	rug.CanCollide = false
end

return HouseBuilder
