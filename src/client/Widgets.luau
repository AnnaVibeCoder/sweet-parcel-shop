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

function Widgets.setEnabled(button: TextButton, enabled: boolean, color: Color3?)
	button.Active = enabled
	button.AutoButtonColor = enabled
	button.BackgroundColor3 = if enabled
		then color or Widgets.Colors.Button
		else Widgets.Colors.Disabled
end

return Widgets
