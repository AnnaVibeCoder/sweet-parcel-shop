--!strict
-- The gear in the top right corner, and the switches behind it.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Types = require(ReplicatedStorage.Shared.Types)
local Widgets = require(script.Parent.Widgets)

export type SettingsView = {
	update: (Types.ProfileView) -> (),
	setOpen: (boolean) -> (),
	isOpen: () -> boolean,
}

type Setup = { key: Types.SettingKey, icon: string, title: string, detail: string }

local SETUPS: { Setup } = {
	{ key = "Hints", icon = "💡", title = "Hints", detail = "Arrows to your next step" },
	{ key = "Sound", icon = "🔊", title = "Sound", detail = "Clicks and splashes" },
}
local ROW_HEIGHT, GAP = 66, 10
local ROWS_TOP = 64

local SettingsView = {}

-- onChange asks the server; the switches follow what it answers.
function SettingsView.new(
	parent: Instance,
	onChange: (Types.SettingRequest) -> (),
	onToggle: () -> () -- the gear was pressed
): SettingsView
	local gearPanel = Widgets.panel(
		"Gear",
		Vector2.new(1, 0),
		UDim2.new(1, -12, 0, 12),
		UDim2.fromOffset(44, 44),
		parent
	)
	local gear = Widgets.button("Button", UDim2.new(), UDim2.fromScale(1, 1), gearPanel, 28)
	gear.Text = "⚙️"
	gear.BackgroundColor3 = Color3.fromRGB(222, 208, 255)
	gear.Activated:Connect(onToggle)

	local panel = Widgets.panel(
		"SettingsPanel",
		Vector2.new(0.5, 0.5),
		UDim2.fromScale(0.5, 0.5),
		UDim2.fromOffset(420, ROWS_TOP + #SETUPS * (ROW_HEIGHT + GAP) + 8),
		parent
	)
	panel.Visible = false
	panel.ZIndex = 9
	local title =
		Widgets.label("Title", UDim2.fromOffset(20, 10), UDim2.new(1, -80, 0, 44), panel, 26)
	title.Font = Enum.Font.FredokaOne
	title.Text = "Settings"
	Widgets.closeButton(panel)

	local isOn: { [string]: boolean } = {}
	local switches: { [string]: TextButton } = {}
	for index, setup in SETUPS do
		local row = Instance.new("Frame")
		row.Name = `{setup.key}Row`
		row.Position = UDim2.fromOffset(16, ROWS_TOP + (index - 1) * (ROW_HEIGHT + GAP))
		row.Size = UDim2.new(1, -32, 0, ROW_HEIGHT)
		row.BackgroundColor3 = Widgets.Colors.Row
		row.BorderSizePixel = 0
		row.Parent = panel
		Widgets.round(row)
		local icon = Widgets.label("Icon", UDim2.fromOffset(12, 0), UDim2.new(0, 44, 1, 0), row, 32)
		icon.TextColor3 = Widgets.Colors.ButtonText
		icon.Text = setup.icon
		local name =
			Widgets.label("Name", UDim2.fromOffset(66, 9), UDim2.fromOffset(200, 26), row, 20)
		name.Font = Enum.Font.GothamBold
		name.Text = setup.title
		local detail =
			Widgets.label("Detail", UDim2.fromOffset(66, 35), UDim2.fromOffset(210, 20), row, 14)
		detail.Text = setup.detail
		local switch =
			Widgets.button("Switch", UDim2.new(1, -100, 0, 12), UDim2.fromOffset(88, 42), row, 18)
		switch.Activated:Connect(function()
			onChange({ key = setup.key, isOn = not isOn[setup.key] })
		end)
		switches[setup.key] = switch
	end

	return {
		update = function(own: Types.ProfileView)
			isOn.Hints = own.hints ~= "Off"
			isOn.Sound = not own.soundOff
			for key, switch in switches do
				switch.Text = if isOn[key] then "On" else "Off"
				switch.BackgroundColor3 = if isOn[key]
					then Widgets.Colors.Buy
					else Widgets.Colors.Disabled
			end
		end,
		setOpen = function(open: boolean)
			panel.Visible = open
		end,
		isOpen = function(): boolean
			return panel.Visible
		end,
	}
end

return SettingsView
