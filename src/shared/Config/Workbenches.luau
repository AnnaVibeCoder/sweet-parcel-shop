--!strict
-- The players' packing table in each house, by the house's topping. All of them use the model
-- WorkTable; the colours and what stands on it are chosen here. The models are made from
-- art/sculta/bench. Places are in studs from the middle of the table on the floor: x to the right,
-- y up (the top is at 3, the shelf at 5.47), z towards the player.

local Houses = require("./Houses")
local Types = require("../Types")

type Color = Types.Color
export type Colors = { [string]: Color } -- by the name of the part
export type Thing = {
	model: string, -- in ReplicatedStorage.ShopModels
	at: { number },
	turn: number?, -- degrees
	size: number?,
	colors: Colors?,
}
export type Workbench = {
	name: string,
	ink: Color, -- of the name
	table: Colors,
	things: { Thing },
}

local WHITE: Color = { 255, 250, 248 }
local LEAF: Color = { 118, 172, 104 }
local TAN: Color = { 226, 184, 140 }

local TOP, SHELF, WALL = 3, 5.47, -3.24

local Workbenches: { [Houses.Topping]: Workbench } = {}

-- deep: bows and words; mid: the front; soft: the checked cloth; wall: the wall behind.
local function add(
	topping: Houses.Topping,
	name: string,
	ink: Color,
	deep: Color,
	mid: Color,
	soft: Color,
	wall: Color,
	things: { Thing }
)
	local function put(model: string, at: { number }, size: number, colors: Colors?, turn: number?)
		table.insert(things, { model = model, at = at, size = size, colors = colors, turn = turn })
	end
	-- What every packer needs, on the left of the box.
	local tape = { mint = mid, tape = deep, cream = WHITE }
	put("Dispenser", { -4.72, TOP + 0.03, 0.2 }, 0.85, tape, 14)
	put("Scissors", { -6.05, TOP + 0.03, 0.35 }, 0.7, { pink = deep }, -12)
	Workbenches[topping] = {
		name = name,
		ink = ink,
		table = {
			white = WHITE,
			cloth = { 255, 247, 246 },
			panel = mid,
			check = soft,
			check_dark = mid,
			bow = deep,
			wall = wall,
			sticker = { 255, 246, 232 },
			sign = { 255, 247, 246 },
		},
		things = things,
	}
end

local PLANT, HOOK = { -5.55, TOP, -2.2 }, { -5.55, 7.2, -2.75 }
local BUDDY, CUP, FRAME = { 4.45, TOP, 0.35 }, { 5.55, TOP, -1.7 }, { 4.75, 4.95, WALL }
local LEFT, RIGHT = { -1.4, SHELF, -2.7 }, { 1.25, SHELF, -2.7 }
local SPOOLS = { 1.1, SHELF, -2.85 }
local ON_SIGN = { -2.55, 7.42, -2.8 }

add(
	"Strawberry",
	"Strawberry Garden",
	{ 178, 52, 84 },
	{ 222, 76, 112 },
	{ 247, 172, 192 },
	{ 253, 208, 219 },
	{ 250, 196, 211 },
	{
		{ model = "Daisies", at = PLANT },
		{ model = "HangingPlant", at = HOOK, size = 0.6 },
		{ model = "StrawBuddy", at = BUDDY, size = 0.95 },
		{ model = "PenCup", at = CUP, size = 1.1 },
		{ model = "Jar", at = LEFT, colors = { label = { 226, 74, 96 } } },
		{
			model = "Spools",
			at = SPOOLS,
			size = 0.62,
			colors = {
				lilac = { 158, 196, 146 },
				yellow = { 253, 208, 219 },
				pink = { 222, 76, 112 },
			},
		},
		{ model = "Picture", at = FRAME, size = 0.95 },
		{ model = "StrawBuddy", at = ON_SIGN, size = 0.55 },
	}
)
add(
	"Blueberry",
	"Blueberry Dream",
	{ 66, 82, 150 },
	{ 98, 122, 204 },
	{ 176, 194, 238 },
	{ 212, 223, 249 },
	{ 200, 211, 243 },
	{
		{ model = "Hydrangea", at = PLANT },
		{ model = "HangingPlant", at = HOOK, size = 0.6 },
		{ model = "Blueberry", at = BUDDY, size = 0.95 },
		{ model = "CatCup", at = CUP, colors = { pen = { 98, 122, 204 } } },
		{
			model = "Jar",
			at = LEFT,
			colors = { label = { 98, 122, 204 }, lid = { 200, 211, 243 } },
		},
		{
			model = "Spools",
			at = SPOOLS,
			size = 0.62,
			colors = {
				lilac = { 158, 178, 230 },
				yellow = { 212, 223, 249 },
				pink = { 98, 122, 204 },
			},
		},
		{
			model = "Picture",
			at = FRAME,
			size = 0.95,
			colors = { frame = { 166, 186, 236 }, fruit = { 90, 114, 198 }, bow = { 98, 122, 204 } },
		},
		{ model = "Blueberry", at = ON_SIGN, size = 0.6 },
	}
)
add(
	"Peach",
	"Peach Breeze",
	{ 186, 88, 66 },
	{ 244, 132, 98 },
	{ 252, 196, 170 },
	{ 255, 220, 204 },
	{ 252, 208, 190 },
	{
		{ model = "FruitTree", at = PLANT, size = 0.95, colors = { fruit = { 255, 154, 124 } } },
		{ model = "HangingPlant", at = { -3.6, 7.2, -2.75 }, size = 0.55 },
		{ model = "RoundBuddy", at = BUDDY, size = 0.95 },
		{ model = "PenCup", at = CUP, size = 1.1, colors = { pen = { 240, 130, 100 } } },
		{ model = "Jar", at = LEFT, colors = { label = { 214, 150, 96 } } },
		{ model = "ToyHouse", at = RIGHT, size = 1.05 },
		{
			model = "Picture",
			at = FRAME,
			size = 0.95,
			colors = {
				frame = { 196, 148, 112 },
				fruit = { 255, 154, 124 },
				bow = { 244, 132, 98 },
			},
		},
		{ model = "RoundBuddy", at = ON_SIGN, size = 0.58 },
	}
)
add(
	"Lavender",
	"Lavender Magic",
	{ 104, 74, 154 },
	{ 146, 108, 204 },
	{ 200, 176, 238 },
	{ 226, 212, 249 },
	{ 214, 196, 244 },
	{
		{ model = "Lavender", at = PLANT },
		{
			model = "RoundBuddy",
			at = BUDDY,
			size = 0.85,
			colors = { fruit = { 160, 122, 212 }, blush = { 240, 160, 214 } },
		},
		{ model = "BunnyCup", at = CUP, colors = { pen = { 146, 108, 204 } } },
		{ model = "Jar", at = LEFT, colors = { label = { 146, 108, 204 }, lid = TAN } },
		{ model = "ToyStar", at = RIGHT },
		{ model = "HeartMirror", at = FRAME, size = 0.95 },
		{ model = "ToyStar", at = ON_SIGN, size = 0.58, colors = { gold = { 176, 142, 226 } } },
	}
)
add(
	"Mint",
	"Mint Forest",
	{ 62, 112, 88 },
	{ 98, 158, 128 },
	{ 170, 210, 188 },
	{ 208, 232, 218 },
	{ 194, 222, 206 },
	{
		{ model = "Mushroom", at = PLANT, size = 0.95 },
		{ model = "HangingPlant", at = { -5.75, 7.2, -2.75 }, size = 0.55 },
		{
			model = "RoundBuddy",
			at = BUDDY,
			size = 0.85,
			colors = { fruit = { 122, 184, 150 } },
		},
		{ model = "FrogCup", at = CUP },
		{ model = "ToyFrog", at = LEFT, size = 0.95 },
		{
			model = "Books",
			at = RIGHT,
			size = 1.05,
			colors = {
				book = { 232, 176, 120 },
				book_light = { 244, 226, 190 },
				book_dark = { 112, 152, 186 },
			},
		},
		{
			model = "Picture",
			at = FRAME,
			size = 0.95,
			colors = {
				frame = { 214, 190, 150 },
				fruit = { 122, 184, 150 },
				bow = { 98, 158, 128 },
			},
		},
		{ model = "ToyFrog", at = ON_SIGN, size = 0.48 },
	}
)
add(
	"Vanilla",
	"Vanilla Cookie",
	{ 142, 94, 62 },
	{ 226, 168, 108 },
	{ 247, 218, 178 },
	{ 252, 234, 208 },
	{ 247, 222, 196 },
	{
		{ model = "Daisies", at = PLANT, colors = { pot = { 250, 236, 220 } } },
		{ model = "Teddy", at = { 5, TOP, -0.7 }, turn = -14 },
		{
			model = "Jar",
			at = LEFT,
			colors = { label = { 206, 146, 92 }, lid = { 250, 240, 226 } },
		},
		{ model = "ToyStar", at = RIGHT, colors = { gold = { 250, 214, 158 } } },
		{
			model = "Picture",
			at = FRAME,
			size = 0.95,
			colors = {
				frame = { 216, 170, 124 },
				fruit = { 222, 170, 112 },
				bow = { 226, 168, 108 },
			},
		},
		{ model = "Teddy", at = ON_SIGN, size = 0.34 },
	}
)
add(
	"Cherry",
	"Cherry Blossom",
	{ 164, 38, 72 },
	{ 214, 60, 102 },
	{ 243, 150, 180 },
	{ 252, 200, 217 },
	{ 247, 182, 204 },
	{
		{ model = "BlossomVase", at = PLANT, size = 0.95 },
		{ model = "Cherries", at = BUDDY, size = 0.85 },
		{ model = "CatCup", at = CUP },
		{
			model = "Jar",
			at = LEFT,
			colors = { label = { 243, 150, 180 }, lid = { 252, 220, 230 } },
		},
		{ model = "Books", at = RIGHT, size = 1.05 },
		{ model = "Picture", at = FRAME, size = 0.95, colors = { fruit = { 214, 60, 102 } } },
		{ model = "Cherries", at = ON_SIGN, size = 0.45 },
	}
)
add(
	"Lemon",
	"Lemon Sunshine",
	{ 160, 112, 32 },
	{ 246, 194, 62 },
	{ 255, 226, 138 },
	{ 255, 240, 190 },
	{ 255, 235, 176 },
	{
		{ model = "FruitTree", at = PLANT, size = 0.95, colors = { fruit = { 255, 216, 80 } } },
		{
			model = "RoundBuddy",
			at = BUDDY,
			size = 0.9,
			colors = { fruit = { 255, 218, 88 }, leaf = LEAF },
		},
		{ model = "BunnyCup", at = CUP, colors = { pen = { 246, 194, 62 } } },
		{ model = "Jar", at = LEFT, colors = { label = { 250, 206, 72 }, lid = WHITE } },
		{
			model = "ToyHouse",
			at = RIGHT,
			size = 1.05,
			colors = { roof = { 246, 194, 62 }, door = { 214, 150, 80 } },
		},
		{
			model = "Picture",
			at = FRAME,
			size = 0.95,
			colors = { frame = { 255, 226, 138 }, fruit = { 255, 214, 74 }, bow = { 246, 194, 62 } },
		},
		{ model = "RoundBuddy", at = ON_SIGN, size = 0.55, colors = { fruit = { 255, 218, 88 } } },
	}
)

return Workbenches
