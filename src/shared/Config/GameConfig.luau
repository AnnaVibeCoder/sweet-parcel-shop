--!strict
-- Every balance number that is not a price list.

local Types = require("../Types")

-- Order rarities: chance in percent, and how many times the normal coins they pay.
local OrderChance: { [Types.Rarity]: number } = { Common = 84, Rare = 13, Legendary = 3 }
local OrderPay: { [Types.Rarity]: number } = { Common = 1, Rare = 2, Legendary = 5 }

return {
	OrderChance = OrderChance,
	OrderPay = OrderPay,
	UnlockOrders = { Helpers = 15, Pets = 10 }, -- shipped orders before each one opens
	DailyCoins = { 50, 75, 100, 150, 200, 300, 500 }, -- one per bonus day
	BasePay = 10,
	GoldenMultiplier = 3,
	WishBonus = 0.5,
	StreakBonus = 0.05, -- per perfect parcel in a row
	MaxStreakBonus = 0.25,
	NextOrderDelay = 1.5,
	AwayMinutes = 180, -- helpers stop earning after this long without the player
	AwayRate = 0.5, -- share of their normal pay while the player is away
	CatchUpMinutes = 10, -- most that is paid at once while playing, after failed saves
	FreshSeconds = 300, -- how often the Fresh shelf changes
	FreshOffers = 3,
	FreshDiscount = 0.25,
	PetFreeRollSeconds = 6 * 86400, -- from one free roll to the next
	PetRollRobux = 25, -- only shown; the real price is set on the product
	-- The developer product's id. While it is 0, rolls cannot be bought, only waited for.
	PetRollProductId = 0,
	PetRollSeconds = 2.6, -- how long a roll takes to show its four traits
	PetRecent = 3, -- how many earlier looks can still be chosen
	MailboxDistance = 16, -- studs from the player to their mailbox when they post a parcel
	MaxActionDistance = 40, -- studs from the middle of the player's own shop: just its inside
	StudioTestCoins = 500, -- Studio play tests never touch real saves
	Customers = {
		"Rosie Pepper",
		"Milo Finch",
		"Juniper Vale",
		"Otis Bramble",
		"Wren Holloway",
		"Clementine Fox",
		"Basil Thorne",
		"Pippa Marsh",
		"Hugo Larkspur",
		"Maple Quinn",
	},
}
