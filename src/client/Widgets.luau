--!strict
-- Small building blocks shared by every screen.

local Widgets = {}

Widgets.Colors = {
	Panel = Color3.fromRGB(255, 246, 238),
	Row = Color3.fromRGB(255, 228, 232),
	Text = Color3.fromRGB(95, 65, 80),
	Button = Color3.fromRGB(236, 120, 156),
	ButtonText = Color3.fromRGB(255, 255, 255),
	Buy = Color3.fromRGB(70, 160, 125),
	Bad = Color3.fromRGB(205, 80, 90),
	Disabled = Color3.fromRGB(170, 155, 163),
}

Widgets.RarityColors = {
	Common = Color3.fromRGB(110, 125, 135),
	Uncommon = Color3.fromRGB(60, 150, 85),
	Rare = Color3.fromRGB(70, 115, 205),
	Legendary = Color3.fromRGB(195, 120, 20),
}

local scales: { UIScale } = {}

-- Panels are laid out in pixels for a large screen, then shrunk together to fit small ones.
function Widgets.setScale(scale: number)
	for _, uiScale in scales do
		uiScale.Scale = scale
	end
end

function Widgets.round(target: GuiObject)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 12)
	corner.Parent = target
end

function Widgets.panel(
	name: string,
	anchor: Vector2,
	position: UDim2,
	size: UDim2,
	parent: Instance
): Frame
	local frame = Instance.new("Frame")
	frame.Name = name
	frame.AnchorPoint = anchor
	frame.Position = position
	frame.Size = size
	frame.BackgroundColor3 = Widgets.Colors.Panel
	frame.BorderSizePixel = 0
	frame.Parent = parent
	Widgets.round(frame)
	local scale = Instance.new("UIScale")
	scale.Parent = frame
	table.insert(scales, scale)
	return frame
end

function Widgets.label(
	name: string,
	position: UDim2,
	size: UDim2,
	parent: Instance,
	textSize: number?
): TextLabel
	local label = Instance.new("TextLabel")
	label.Name = name
	label.Position = position
	label.Size = size
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.GothamMedium
	label.TextColor3 = Widgets.Colors.Text
	label.TextSize = textSize or 18
	label.TextWrapped = true
	label.TextXAlignment = Enum.TextXAlignment.Left
	label.Text = ""
	label.Parent = parent
	return label
end

function Widgets.button(
	name: string,
	position: UDim2,
	size: UDim2,
	parent: Instance,
	textSize: number?
): TextButton
	local button = Instance.new("TextButton")
	button.Name = name
	button.Position = position
	button.Size = size
	button.BackgroundColor3 = Widgets.Colors.Button
	button.BorderSizePixel = 0
	button.Font = Enum.Font.GothamBold
	button.TextColor3 = Widgets.Colors.ButtonText
	button.TextSize = textSize or 18
	button.TextWrapped = true
	button.Text = name
	button.Parent = parent
	Widgets.round(button)
	return button
end

-- An X in the top right corner that hides the panel.
function Widgets.closeButton(panel: Frame)
	local close = Widgets.button("X", UDim2.new(1, -50, 0, 10), UDim2.fromOffset(38, 38), panel, 18)
	close.Activated:Connect(function()
		panel.Visible = false
	end)
end

-- Darkens the whole screen, whatever the size of its parent. It only darkens: what lies below can
-- still be used. Lift things above it with their ZIndex.
function Widgets.dim(parent: Instance): Frame
	local frame = Instance.new("Frame")
	frame.Name = "Dim"
	frame.AnchorPoint = Vector2.new(0.5, 0.5)
	frame.Position = UDim2.fromScale(0.5, 0.5)
	frame.Size = UDim2.fromOffset(9000, 9000)
	frame.BackgroundColor3 = Color3.fromRGB(60, 30, 75)
	frame.BackgroundTransparency = 0.35
	frame.BorderSizePixel = 0
	frame.Active = false
	frame.Visible = false
	frame.Parent = parent
	return frame
end

-- A white card with big words, and an arrow beside or above it.
function Widgets.pointer(
	size: UDim2,
	arrow: string,
	arrowAt: UDim2,
	parent: Instance
): (Frame, TextLabel)
	local card = Instance.new("Frame")
	card.Name = "Pointer"
	card.Size = size
	card.BackgroundColor3 = Widgets.Colors.ButtonText
	card.BorderSizePixel = 0
	card.Visible = false
	card.Parent = parent
	Widgets.round(card)
	local words = Widgets.label("Words", UDim2.new(), UDim2.fromScale(1, 1), card, 24)
	words.Font = Enum.Font.FredokaOne
	words.TextColor3 = Color3.fromRGB(60, 30, 75)
	words.TextXAlignment = Enum.TextXAlignment.Center
	local tip = Widgets.label("Tip", arrowAt, UDim2.fromOffset(90, 90), card, 84)
	tip.TextColor3 = Widgets.Colors.Button
	tip.TextXAlignment = Enum.TextXAlignment.Center
	tip.Text = arrow
	local edge = Instance.new("UIStroke")
	edge.Color = Widgets.Colors.ButtonText
	edge.Thickness = 3
	edge.Parent = tip
	return card, words
end

-- The head of a player, in a circle; hidden until show is called with somebody real.
function Widgets.avatar(position: UDim2, size: number, parent: Instance): ImageLabel
	local image = Instance.new("ImageLabel")
	image.Name = "Avatar"
	image.Position = position
	image.Size = UDim2.fromOffset(size, size)
	image.BackgroundColor3 = Color3.fromRGB(255, 226, 236)
	image.BorderSizePixel = 0
	image.Visible = false
	image.Parent = parent
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.5, 0)
	corner.Parent = image
	return image
end

-- Players in Studio's test servers have ids below 0, and no picture.
function Widgets.showAvatar(image: ImageLabel, userId: number?)
	image.Visible = userId ~= nil and userId > 0
	if userId and userId > 0 then
		image.Image = `rbxthumb://type=AvatarHeadShot&id={userId}&w=150&h=150`
	end
end

function Widgets.setEnabled(button: TextButton, enabled: boolean, color: Color3?)
	button.Active = enabled
	button.AutoButtonColor = enabled
	button.BackgroundColor3 = if enabled
		then color or Widgets.Colors.Button
		else Widgets.Colors.Disabled
end

return Widgets
