--!strict
-- The game's coin: gold, with a cream star, a heart and a pink bow.

-- The number Roblox gives art/coin.png once it is uploaded, as "rbxassetid://<number>".
-- While this is empty, a simpler coin is drawn from shapes instead.
local IMAGE = ""

local RIM = Color3.fromRGB(255, 226, 135)
local RIM_SHADE = Color3.fromRGB(243, 165, 75)
local EDGE = Color3.fromRGB(205, 115, 60)
local FACE = Color3.fromRGB(250, 188, 105)
local FACE_SHADE = Color3.fromRGB(240, 155, 80)
local CREAM = Color3.fromRGB(255, 243, 205)
local BOW = Color3.fromRGB(255, 182, 212)
local BOW_SHADE = Color3.fromRGB(242, 130, 175)
local BOW_EDGE = Color3.fromRGB(205, 85, 135)

local CoinIcon = {}

-- x, y (the middle), width and height are shares of the coin's size.
type Shape = {
	x: number,
	y: number,
	width: number,
	height: number,
	turn: number,
	round: number, -- 0 for square corners, 0.5 for a circle
	top: Color3,
	bottom: Color3,
	edge: Color3?,
}

local function place(gui: GuiObject, x: number, y: number, width: number, height: number)
	gui.AnchorPoint = Vector2.new(0.5, 0.5)
	gui.Position = UDim2.fromScale(x, y)
	gui.Size = UDim2.fromScale(width, height)
	gui.BorderSizePixel = 0
end

local function outline(parent: GuiObject, color: Color3, thickness: number)
	local stroke = Instance.new("UIStroke")
	stroke.Color = color
	stroke.Thickness = thickness
	stroke.LineJoinMode = Enum.LineJoinMode.Round
	stroke.Parent = parent
end

local function draw(parent: Instance, name: string, shape: Shape)
	local frame = Instance.new("Frame")
	frame.Name = name
	place(frame, shape.x, shape.y, shape.width, shape.height)
	frame.Rotation = shape.turn
	frame.BackgroundColor3 = Color3.new(1, 1, 1) -- the gradient gives the colour
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(shape.round, 0)
	corner.Parent = frame
	local gradient = Instance.new("UIGradient")
	gradient.Color = ColorSequence.new(shape.top, shape.bottom)
	gradient.Rotation = 90
	gradient.Parent = frame
	if shape.edge then
		outline(frame, shape.edge, 1)
	end
	frame.Parent = parent
end

local function drawSymbol(
	parent: Instance,
	symbol: string,
	x: number,
	y: number,
	size: number,
	color: Color3,
	edge: Color3,
	thickness: number
)
	local label = Instance.new("TextLabel")
	label.Name = "Symbol"
	place(label, x, y, size, size)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.GothamBold
	label.TextScaled = true
	label.Text = symbol
	label.TextColor3 = color
	outline(label, edge, thickness)
	label.Parent = parent
end

local function drawBow(parent: Instance)
	local function piece(
		name: string,
		x: number,
		y: number,
		width: number,
		height: number,
		turn: number
	)
		draw(parent, name, {
			x = x,
			y = y,
			width = width,
			height = height,
			turn = turn,
			round = 0.35,
			top = BOW,
			bottom = BOW_SHADE,
			edge = BOW_EDGE,
		})
	end
	piece("Tail", 0.69, 0.29, 0.1, 0.2, 30)
	piece("Tail", 0.84, 0.33, 0.1, 0.2, -8)
	piece("Loop", 0.66, 0.13, 0.24, 0.2, 35)
	piece("Loop", 0.91, 0.21, 0.24, 0.2, 0)
	piece("Knot", 0.785, 0.17, 0.13, 0.15, 18)
end

-- position is the top left corner; size is in pixels.
function CoinIcon.new(parent: Instance, position: UDim2, size: number): Frame
	local coin = Instance.new("Frame")
	coin.Name = "Coin"
	coin.Position = position
	coin.Size = UDim2.fromOffset(size, size)
	coin.BackgroundTransparency = 1
	coin.Parent = parent
	if IMAGE ~= "" then
		local picture = Instance.new("ImageLabel")
		picture.Name = "Picture"
		picture.Size = UDim2.fromScale(1, 1)
		picture.BackgroundTransparency = 1
		picture.Image = IMAGE
		picture.Parent = coin
		return coin
	end

	local function disc(name: string, width: number, top: Color3, bottom: Color3, edge: Color3)
		draw(coin, name, {
			x = 0.5,
			y = 0.52,
			width = width,
			height = width,
			turn = 0,
			round = 0.5,
			top = top,
			bottom = bottom,
			edge = edge,
		})
	end
	disc("Rim", 0.94, RIM, RIM_SHADE, EDGE)
	disc("Face", 0.7, FACE_SHADE, FACE, RIM_SHADE)
	-- Two stars: thick cream edges make the top one puffy, the one below is its outline.
	drawSymbol(coin, "★", 0.48, 0.54, 0.64, EDGE, EDGE, 3)
	drawSymbol(coin, "★", 0.48, 0.54, 0.64, CREAM, CREAM, 2)
	drawSymbol(coin, "♥", 0.73, 0.77, 0.3, BOW, BOW_EDGE, 1)
	drawBow(coin)
	return coin
end

return CoinIcon
