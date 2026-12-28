--!strict
-- The tabs in the shop window, from left to right. The shop is empty while there are none.
-- ShopView knows how to fill these: Fresh, Treats, Packing, Room, House, Pets. Upgrades and
-- helpers have a window of their own, see UpgradeView.

export type Tab = "Fresh" | "Treats" | "Packing" | "Room" | "House" | "Pets"

return {} :: { Tab }
