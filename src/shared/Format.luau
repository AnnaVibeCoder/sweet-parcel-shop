--!strict

local Format = {}

-- 950 -> "950", 12_300 -> "12.3K", 2_230_000 -> "2.23M". Rounds down, so it never shows
-- coins the player does not have.
function Format.short(value: number): string
	for _, unit in { { 1e9, "B" }, { 1e6, "M" }, { 1e4, "K" } } :: { { any } } do
		if value >= unit[1] then
			local size = if unit[2] == "K" then 1e3 else unit[1]
			local text = string.format("%.2f", math.floor(value / size * 100) / 100)
			text = string.gsub(string.gsub(text, "0+$", ""), "%.$", "")
			return text .. unit[2]
		end
	end
	return tostring(value)
end

-- 510_000 -> "5d 21h", 11_520 -> "3h 12m", 40 -> "1m". Rounds up, so it never says 0.
function Format.wait(seconds: number): string
	local minutes = math.max(1, math.ceil(seconds / 60))
	local hours = minutes // 60
	if hours >= 24 then
		return `{hours // 24}d {hours % 24}h`
	end
	return if hours > 0 then `{hours}h {minutes % 60}m` else `{minutes}m`
end

return Format
