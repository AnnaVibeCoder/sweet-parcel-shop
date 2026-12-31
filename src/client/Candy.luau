--!strict
-- The look of the main menu and the daily bonus: soft shapes like candy, with thin edges, light
-- from above and little sparkles.

local Widgets = require(script.Parent.Widgets)

local WHITE = Color3.fromRGB(255, 255, 255)
local BROWN = Color3.fromRGB(104, 58, 56)
local RAY = Color3.fromRGB(255, 236, 160)

local Candy = {}

Candy.Colors = {
	Cream = Color3.fromRGB(255, 249, 244),
	Words = BROWN,
	Gold = Color3.fromRGB(255, 190, 80),
}

-- The numbers Roblox gave the pictures in art/icons.
Candy.Images = {
	Coin = "rbxassetid://118407535268252",
	Present = "rbxassetid://99245555356696",
}

function Candy.corner(target: GuiObject, radius: number)
	local round = Instance.new("UICorner")
	round.CornerRadius = UDim.new(0, radius)
	round.Parent = target
end

function Candy.outline(target: GuiObject, color: Color3, thickness: number): UIStroke
	local stroke = Instance.new("UIStroke")
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Color = color
	stroke.Thickness = thickness
	stroke.Parent = target
	return stroke
end

-- Light from above, and a darker lip at the bottom, as if it were soft and thick.
function Candy.shade(target: GuiObject, color: Color3)
	target.BackgroundColor3 = WHITE
	local shades = Instance.new("UIGradient")
	shades.Rotation = 90
	shades.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, color:Lerp(WHITE, 0.4)),
		ColorSequenceKeypoint.new(0.45, color),
		ColorSequenceKeypoint.new(0.88, color),
		ColorSequenceKeypoint.new(1, color:Lerp(Color3.fromRGB(190, 90, 100), 0.22)),
	})
	shades.Parent = target
end

function Candy.pill(
	name: string,
	text: string,
	position: UDim2,
	size: UDim2,
	color: Color3,
	parent: Instance
): TextLabel
	local label = Widgets.label(name, position, size, parent, 15)
	label.BackgroundTransparency = 0
	label.BackgroundColor3 = color
	label.TextColor3 = WHITE
	label.Font = Enum.Font.FredokaOne
	label.TextXAlignment = Enum.TextXAlignment.Center
	label.Text = text
	label.ZIndex = 3
	Candy.corner(label, 13)
	Candy.outline(label, color:Lerp(BROWN, 0.45), 1.5)
	return label
end

-- Three short lines that fan out from something new. turn: degrees, 0 points up.
function Candy.rays(middle: UDim2, turn: number, parent: Instance)
	for index = -1, 1 do
		local angle = turn + index * 32
		local ray = Instance.new("Frame")
		ray.Name = "Ray"
		ray.AnchorPoint = Vector2.new(0.5, 0.5)
		ray.Position = middle
			+ UDim2.fromOffset(math.sin(math.rad(angle)) * 11, -math.cos(math.rad(angle)) * 11)
		ray.Size = UDim2.fromOffset(4, if index == 0 then 11 else 9)
		ray.Rotation = angle
		ray.BackgroundColor3 = RAY
		ray.BorderSizePixel = 0
		ray.Parent = parent
		Candy.corner(ray, 2)
	end
end

function Candy.heart(at: UDim2, size: number, parent: Instance)
	local label = Widgets.label("Heart", at, UDim2.fromOffset(size, size), parent, size)
	label.AnchorPoint = Vector2.new(0.5, 0.5)
	label.TextXAlignment = Enum.TextXAlignment.Center
	label.TextWrapped = false
	label.TextColor3 = Color3.fromRGB(250, 125, 165)
	label.Text = "♥"
end

-- A star with four points, put together from frames: Roblox's fonts have none.
function Candy.sparkle(at: UDim2, size: number, color: Color3, parent: Instance)
	local function piece(width: number, height: number, turn: number)
		local frame = Instance.new("Frame")
		frame.Name = "Sparkle"
		frame.AnchorPoint = Vector2.new(0.5, 0.5)
		frame.Position = at
		frame.Size = UDim2.fromOffset(width, height)
		frame.Rotation = turn
		frame.BackgroundColor3 = color
		frame.BorderSizePixel = 0
		frame.Parent = parent
		Candy.corner(frame, 1)
	end
	piece(2, size, 0)
	piece(size, 2, 0)
	piece(size * 0.4, size * 0.4, 45)
end

function Candy.picture(image: string, middle: UDim2, size: number, parent: Instance): ImageLabel
	local label = Instance.new("ImageLabel")
	label.Name = "Picture"
	label.AnchorPoint = Vector2.new(0.5, 0.5)
	label.Position = middle
	label.Size = UDim2.fromOffset(size, size)
	label.BackgroundTransparency = 1
	label.Image = image
	label.ZIndex = 2
	label.Parent = parent
	return label
end

-- A thin line of light just inside the edge.
function Candy.shine(target: GuiObject, radius: number)
	local shine = Instance.new("Frame")
	shine.Name = "Shine"
	shine.Position = UDim2.fromOffset(4, 4)
	shine.Size = UDim2.new(1, -8, 1, -8)
	shine.BackgroundTransparency = 1
	shine.Parent = target
	Candy.corner(shine, radius - 4)
	Candy.outline(shine, WHITE, 1.5).Transparency = 0.45
end

return Candy
