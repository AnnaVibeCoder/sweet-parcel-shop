--!strict
-- The tabs in the shop window, from left to right. The shop is empty while there are none.
-- ShopView knows how to fill these: Fresh, Treats, Packing, Room, House, Upgrades, Helpers, Pets.

export type Tab =
	"Fresh"
	| "Treats"
	| "Packing"
	| "Room"
	| "House"
	| "Upgrades"
	| "Helpers"
	| "Pets"

return {} :: { Tab }
