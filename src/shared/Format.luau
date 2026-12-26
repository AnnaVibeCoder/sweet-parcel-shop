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

return Format
