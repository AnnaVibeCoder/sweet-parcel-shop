--!strict
-- Looks that players collect and equip. They never change pay. The key is saved: never rename
-- one. A price of 0 means every player starts with it. Each kind needs one of those; the first
-- is what players use until they choose.

local Types = require("../Types")

export type Light = { clock: number, brightness: number, ambient: Types.Color, tint: Types.Color }

export type Style = {
	key: string,
	kind: Types.StyleKind,
	name: string,
	color: Types.Color, -- the box, tissue or tape itself; for a Room light, just its shop icon
	price: number,
	rarity: Types.Rarity,
	light: Light?, -- Room only
	pattern: string?, -- Tissue and Tape only: a sign printed all over it
}

local LIST: { Style } = {
	{
		key = "KraftBox",
		kind = "Box",
		name = "Kraft Box",
		color = { 205, 165, 120 },
		price = 0,
		rarity = "Common",
	},
	{
		key = "BlushBox",
		kind = "Box",
		name = "Blush Box",
		color = { 255, 170, 195 },
		price = 120,
		rarity = "Common",
	},
	{
		key = "SkyBox",
		kind = "Box",
		name = "Blue Sky Box",
		color = { 140, 195, 245 },
		price = 350,
		rarity = "Rare",
	},
	{
		key = "GoldBox",
		kind = "Box",
		name = "Golden Box",
		color = { 255, 205, 80 },
		price = 1500,
		rarity = "Legendary",
	},

	{
		key = "RoseTissue",
		kind = "Tissue",
		name = "Rose Tissue",
		color = { 255, 170, 200 },
		price = 0,
		rarity = "Common",
		pattern = "●",
	},
	{
		key = "PeachTissue",
		kind = "Tissue",
		name = "Peach Hearts",
		color = { 255, 190, 150 },
		price = 0,
		rarity = "Common",
		pattern = "♥",
	},
	{
		key = "SkyTissue",
		kind = "Tissue",
		name = "Sky Dots",
		color = { 150, 200, 245 },
		price = 0,
		rarity = "Common",
		pattern = "●",
	},
	{
		key = "MintTissue",
		kind = "Tissue",
		name = "Mint Tissue",
		color = { 145, 220, 185 },
		price = 80,
		rarity = "Common",
		pattern = "●",
	},
	{
		key = "LilacTissue",
		kind = "Tissue",
		name = "Lilac Tissue",
		color = { 200, 165, 240 },
		price = 250,
		rarity = "Rare",
		pattern = "♥",
	},
	{
		key = "StarryTissue",
		kind = "Tissue",
		name = "Starry Night",
		color = { 85, 85, 165 },
		price = 600,
		rarity = "Legendary",
		pattern = "★",
	},

	{
		key = "PinkTape",
		kind = "Tape",
		name = "Pink Tape",
		color = { 255, 150, 185 },
		price = 0,
		rarity = "Common",
	},
	{
		key = "MintTape",
		kind = "Tape",
		name = "Mint Dots",
		color = { 130, 210, 180 },
		price = 0,
		rarity = "Common",
		pattern = "●",
	},
	{
		key = "LemonTape",
		kind = "Tape",
		name = "Lemon Hearts",
		color = { 250, 205, 95 },
		price = 0,
		rarity = "Common",
		pattern = "♥",
	},
	{
		key = "BerryTape",
		kind = "Tape",
		name = "Berry Tape",
		color = { 200, 60, 110 },
		price = 80,
		rarity = "Common",
		pattern = "♥",
	},
	{
		key = "OceanTape",
		kind = "Tape",
		name = "Ocean Tape",
		color = { 45, 125, 190 },
		price = 250,
		rarity = "Rare",
		pattern = "●",
	},
	{
		key = "StarryTape",
		kind = "Tape",
		name = "Starry Tape",
		color = { 125, 90, 190 },
		price = 600,
		rarity = "Legendary",
		pattern = "★",
	},

	{
		key = "MorningSun",
		kind = "Room",
		name = "Morning Sun",
		color = { 255, 240, 200 },
		price = 0,
		rarity = "Common",
		light = {
			clock = 12.5,
			brightness = 1.2,
			ambient = { 176, 163, 169 },
			tint = { 255, 247, 242 },
		},
	},
	{
		key = "HoneyGlow",
		kind = "Room",
		name = "Honey Glow",
		color = { 255, 180, 90 },
		price = 300,
		rarity = "Common",
		light = {
			clock = 15.8,
			brightness = 1,
			ambient = { 165, 150, 138 },
			tint = { 255, 238, 215 },
		},
	},
	{
		key = "CottonCandy",
		kind = "Room",
		name = "Cotton Candy Sky",
		color = { 255, 165, 215 },
		price = 700,
		rarity = "Rare",
		light = {
			clock = 8.5,
			brightness = 1,
			ambient = { 165, 148, 162 },
			tint = { 255, 230, 244 },
		},
	},
	{
		key = "MidnightBakery",
		kind = "Room",
		name = "Midnight Bakery",
		color = { 85, 85, 160 },
		price = 1800,
		rarity = "Legendary",
		light = {
			clock = 0,
			brightness = 0.8,
			ambient = { 145, 142, 168 },
			tint = { 228, 230, 255 },
		},
	},

	-- The two original colours are only icons: each house has its own (see Houses).
	{
		key = "OriginalRoof",
		kind = "Roof",
		name = "Original Roof",
		color = { 235, 130, 180 },
		price = 0,
		rarity = "Common",
	},
	{
		key = "BerryRoof",
		kind = "Roof",
		name = "Berry Roof",
		color = { 205, 75, 125 },
		price = 200,
		rarity = "Common",
	},
	{
		key = "MintRoof",
		kind = "Roof",
		name = "Mint Roof",
		color = { 105, 200, 170 },
		price = 200,
		rarity = "Common",
	},
	{
		key = "SkyRoof",
		kind = "Roof",
		name = "Blue Sky Roof",
		color = { 110, 165, 235 },
		price = 450,
		rarity = "Rare",
	},
	{
		key = "PlumRoof",
		kind = "Roof",
		name = "Plum Roof",
		color = { 140, 95, 185 },
		price = 450,
		rarity = "Rare",
	},
	{
		key = "GoldRoof",
		kind = "Roof",
		name = "Golden Roof",
		color = { 250, 195, 70 },
		price = 2000,
		rarity = "Legendary",
	},
	{
		key = "OriginalWall",
		kind = "Wall",
		name = "Original Walls",
		color = { 255, 216, 228 },
		price = 0,
		rarity = "Common",
	},
	{
		key = "CreamWall",
		kind = "Wall",
		name = "Cream Walls",
		color = { 255, 242, 218 },
		price = 200,
		rarity = "Common",
	},
	{
		key = "MintWall",
		kind = "Wall",
		name = "Mint Walls",
		color = { 208, 242, 228 },
		price = 200,
		rarity = "Common",
	},
	{
		key = "SkyWall",
		kind = "Wall",
		name = "Blue Sky Walls",
		color = { 205, 228, 252 },
		price = 450,
		rarity = "Rare",
	},
	{
		key = "LilacWall",
		kind = "Wall",
		name = "Lilac Walls",
		color = { 226, 208, 250 },
		price = 450,
		rarity = "Rare",
	},
	{
		key = "SunnyWall",
		kind = "Wall",
		name = "Sunny Walls",
		color = { 255, 226, 130 },
		price = 1200,
		rarity = "Legendary",
	},
}

local Styles = { List = LIST }

function Styles.find(key: string): Style?
	for _, style in LIST do
		if style.key == key then
			return style
		end
	end
	return nil
end

function Styles.isOwned(style: Style, owned: { [string]: boolean }): boolean
	return style.price == 0 or owned[style.key] == true
end

-- What the player uses for this kind: their choice, or the free one.
function Styles.equipped(kind: Types.StyleKind, equipped: { [string]: string }): Style
	local chosen = Styles.find(equipped[kind] or "")
	if chosen and chosen.kind == kind then
		return chosen
	end
	for _, style in LIST do
		if style.kind == kind and style.price == 0 then
			return style
		end
	end
	error(`no free style for {kind}`)
end

return Styles
