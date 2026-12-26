--!strict
-- The game's coin picture. The original is art/coin.png; this is the number Roblox gave it.

local IMAGE = "rbxassetid://128115521816195"

local CoinIcon = {}

-- position is the top left corner; size is in pixels.
function CoinIcon.new(parent: Instance, position: UDim2, size: number): ImageLabel
	local coin = Instance.new("ImageLabel")
	coin.Name = "Coin"
	coin.Position = position
	coin.Size = UDim2.fromOffset(size, size)
	coin.BackgroundTransparency = 1
	coin.Image = IMAGE
	coin.Parent = parent
	return coin
end

return CoinIcon
