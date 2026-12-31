--!strict

export type Color = { number } -- red, green, blue, each 0 to 255

export type Stage = "Scoop" | "Gather" | "Tissue" | "Tape" | "Label" | "Post" | "Done"

-- held: taken from the shelf, but not in the box yet.
export type Candy = { key: string, golden: boolean, packed: boolean, held: boolean? }

-- Somebody real who orders a parcel: a friend on Roblox, or a player on the same server.
export type GuestKind = "Friend" | "Player"
export type Guest = { userId: number, name: string, kind: GuestKind }

export type Order = {
	id: string,
	customer: string,
	guest: Guest?, -- nil for a customer who is made up
	addresses: { string }, -- label choices; one of them is the customer
	wish: string, -- sweet key that pays extra
	size: number,
	stage: Stage,
	candies: { Candy },
	swapsLeft: number,
	mistakes: number,
	rarity: Rarity, -- rarer orders pay more
	tissue: string?, -- style keys, once the player has picked them
	tape: string?,
}

-- Either an order being packed, or a board to pick the next one from.
export type OrderUpdate = { order: Order?, board: { Order }?, streak: number }

export type ProfileView = {
	coins: number,
	shipped: number,
	levels: { [string]: number },
	sweets: { [string]: boolean },
	styles: { [string]: boolean },
	equipped: { [string]: string }, -- StyleKind to style key
	helpers: { [string]: boolean },
	petLook: string, -- the pet in the shop (see Pets.read), "" before the first roll
	petName: string,
	petRecent: { string }, -- other looks rolled lately, newest first
	petRolls: number,
	petFreeAt: number, -- server time of the last free roll, see Pets.freeRollIn
	petOrders: number, -- shipped since the player has a pet, which makes it grow
	petFinds: { [string]: boolean }, -- every coat and eyes ever rolled, by trait key
	lastClaim: number, -- see Daily
	lastBonusDay: number,
	tutorialDone: boolean,
	hints: HintChoice,
	soundOff: boolean,
}

-- "" until the player has been asked.
export type HintChoice = "" | "On" | "Off"
-- Tutorial can only be switched off, which skips it.
export type SettingKey = "Tutorial" | "Hints" | "Sound"
export type SettingRequest = { key: SettingKey, isOn: boolean }

export type NoticeKind = "Scoop" | "Pack" | "Wrap" | "Mistake" | "Shipped" | "Info"
-- coins, if any, are shown after the text with the coin picture.
export type Notice = { kind: NoticeKind, text: string, coins: number? }

export type Rarity = "Common" | "Rare" | "Legendary"
export type StyleKind = "Box" | "Tissue" | "Tape" | "Room" | "Roof" | "Wall"

export type BuyKind = "Upgrade" | "Sweet" | "Style" | "Helper"
-- price is what the player was shown; the server never charges more than that.
export type BuyRequest = { kind: BuyKind, key: string, price: number }

return {}
