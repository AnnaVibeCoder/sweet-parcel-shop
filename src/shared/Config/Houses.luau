--!strict
-- The houses around the garden, in order. Players may paint over these colours. For another
-- number of houses, the garden's LAWN must fit too, and the server size (see the README).

local Types = require("../Types")

export type Topping =
	"Strawberry"
	| "Blueberry"
	| "Peach"
	| "Lavender"
	| "Mint"
	| "Vanilla"
	| "Cherry"
	| "Lemon"
export type House = {
	name: string,
	roof: Types.Color,
	wall: Types.Color,
	door: Types.Color,
	topping: Topping, -- on its mailbox, see MailboxBuilder
}

local LIST: { House } = {
	{
		name = "Strawberry Cottage",
		topping = "Strawberry",
		roof = { 226, 98, 124 },
		wall = { 248, 213, 206 },
		door = { 212, 87, 113 },
	},
	{
		name = "Blueberry Cottage",
		topping = "Blueberry",
		roof = { 110, 136, 200 },
		wall = { 218, 226, 246 },
		door = { 154, 164, 221 },
	},
	{
		name = "Peach Cottage",
		topping = "Peach",
		roof = { 243, 143, 87 },
		wall = { 254, 226, 208 },
		door = { 181, 112, 69 },
	},
	{
		name = "Lavender Cottage",
		topping = "Lavender",
		roof = { 164, 121, 194 },
		wall = { 240, 226, 240 },
		door = { 141, 101, 157 },
	},
	{
		name = "Mint Cottage",
		topping = "Mint",
		roof = { 152, 190, 166 },
		wall = { 226, 238, 220 },
		door = { 119, 143, 103 },
	},
	{
		name = "Vanilla Cottage",
		topping = "Vanilla",
		roof = { 238, 193, 151 },
		wall = { 255, 238, 219 },
		door = { 178, 119, 77 },
	},
	{
		name = "Cherry Cottage",
		topping = "Cherry",
		roof = { 215, 84, 104 },
		wall = { 250, 220, 216 },
		door = { 173, 67, 84 },
	},
	{
		name = "Lemon Cottage",
		topping = "Lemon",
		roof = { 254, 204, 71 },
		wall = { 255, 243, 208 },
		door = { 223, 162, 71 },
	},
}

return LIST
