--!strict
-- The 7-day bonus. Days follow the UTC calendar. Missing a day starts again at day 1.

local GameConfig = require("./Config/GameConfig")

local SECONDS_PER_DAY = 86400

local Daily = {}

function Daily.today(now: number): number
	return now // SECONDS_PER_DAY
end

-- Which bonus day (1 to 7) is ready to claim, or nil if today's is already taken.
-- lastClaim is the calendar day of the last claim; lastDay is the bonus day it paid.
function Daily.ready(lastClaim: number, lastDay: number, today: number): number?
	if today <= lastClaim then
		return nil
	end
	if today == lastClaim + 1 and lastDay < #GameConfig.DailyCoins then
		return lastDay + 1
	end
	return 1
end

return Daily
