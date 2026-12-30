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
		roof = { 234, 111, 141 },
		wall = { 248, 213, 206 },
		door = { 201, 97, 120 },
	},
	{
		name = "Blueberry Cottage",
		roof = { 112, 129, 194 },
		wall = { 218, 226, 246 },
		door = { 152, 151, 204 },
	},
	{
		name = "Peach Cottage",
		roof = { 251, 160, 126 },
		wall = { 254, 226, 208 },
		door = { 179, 125, 93 },
	},
	{
		name = "Lavender Cottage",
		roof = { 201, 157, 206 },
		wall = { 240, 226, 240 },
		door = { 163, 125, 147 },
	},
	{
		name = "Mint Cottage",
		roof = { 160, 188, 160 },
		wall = { 232, 236, 218 },
		door = { 132, 135, 111 },
	},
	{
		name = "Vanilla Cottage",
		roof = { 224, 181, 149 },
		wall = { 255, 238, 219 },
		door = { 168, 122, 96 },
	},
	{
		name = "Cherry Cottage",
		roof = { 198, 76, 97 },
		wall = { 250, 220, 216 },
		door = { 176, 79, 101 },
	},
}

return LIST
