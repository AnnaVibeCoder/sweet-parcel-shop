--!strict
-- Things that open after a number of shipped orders, set in GameConfig.UnlockOrders.

local GameConfig = require("./Config/GameConfig")

export type Feature = "Helpers" | "Pets"
-- The parts of a save or a ProfileView that matter here.
type Progress = { shipped: number, helpers: { [string]: boolean }, petLook: string }

local Unlocks = {}

-- How many more orders until it opens, 0 when it is open. Players who already have a helper or
-- a pet never lose it.
function Unlocks.ordersLeft(feature: Feature, progress: Progress): number
	local hasOne = if feature == "Helpers"
		then next(progress.helpers) ~= nil
		else progress.petLook ~= ""
	return if hasOne then 0 else math.max(0, GameConfig.UnlockOrders[feature] - progress.shipped)
end

-- "1 more order" or "4 more orders".
function Unlocks.more(left: number): string
	return if left == 1 then "1 more order" else `{left} more orders`
end

return Unlocks
