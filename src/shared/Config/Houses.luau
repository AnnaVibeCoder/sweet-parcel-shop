--!strict
-- The four houses around the garden, in order. Players may paint over these colours.

local Types = require("../Types")

export type House = { name: string, roof: Types.Color, wall: Types.Color }

local LIST: { House } = {
	{ name = "Strawberry Cottage", roof = { 235, 130, 180 }, wall = { 255, 216, 228 } },
	{ name = "Blueberry Cottage", roof = { 125, 165, 230 }, wall = { 218, 232, 252 } },
	{ name = "Peach Cottage", roof = { 245, 160, 110 }, wall = { 255, 234, 212 } },
	{ name = "Lavender Cottage", roof = { 165, 135, 225 }, wall = { 234, 224, 252 } },
}

return LIST
