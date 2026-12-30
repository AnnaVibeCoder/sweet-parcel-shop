--!strict
-- The houses around the garden, in order. Players may paint over these colours. For another
-- number of houses, the garden's LAWN must fit too, and the server size (see the README).

local Types = require("../Types")

export type House = {
	name: string,
	roof: Types.Color,
	wall: Types.Color,
	door: Types.Color,
}

local LIST: { House } = {
	{
		name = "Strawberry Cottage",
		roof = { 226, 98, 124 },
		wall = { 248, 213, 206 },
		door = { 212, 87, 113 },
	},
	{
		name = "Blueberry Cottage",
		roof = { 110, 136, 200 },
		wall = { 218, 226, 246 },
		door = { 154, 164, 221 },
	},
	{
		name = "Peach Cottage",
		roof = { 243, 143, 87 },
		wall = { 254, 226, 208 },
		door = { 181, 112, 69 },
	},
	{
		name = "Lavender Cottage",
		roof = { 164, 121, 194 },
		wall = { 240, 226, 240 },
		door = { 141, 101, 157 },
	},
	{
		name = "Mint Cottage",
		roof = { 152, 190, 166 },
		wall = { 226, 238, 220 },
		door = { 119, 143, 103 },
	},
	{
		name = "Vanilla Cottage",
		roof = { 238, 193, 151 },
		wall = { 255, 238, 219 },
		door = { 178, 119, 77 },
	},
	{
		name = "Cherry Cottage",
		roof = { 215, 84, 104 },
		wall = { 250, 220, 216 },
		door = { 173, 67, 84 },
	},
	{
		name = "Lemon Cottage",
		roof = { 254, 204, 71 },
		wall = { 255, 243, 208 },
		door = { 223, 162, 71 },
	},
}

return LIST
