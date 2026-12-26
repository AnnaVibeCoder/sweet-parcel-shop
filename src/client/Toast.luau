--!strict
-- A short message near the top of the screen. A new one replaces the old one.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CoinIcon = require(ReplicatedStorage.Shared.CoinIcon)
local Types = require(ReplicatedStorage.Shared.Types)
local Widgets = require(script.Parent.Widgets)

export type Toast = { show: (Types.Notice) -> () }

local SECONDS = 2.5

local Toast = {}

function Toast.new(parent: Instance): Toast
	local panel = Widgets.panel(
		"Toast",
		Vector2.new(0.5, 0),
		UDim2.new(0.5, 0, 0, 12),
		UDim2.fromOffset(380, 52),
		parent
	)
	panel.Visible = false
	local label = Widgets.label("Text", UDim2.new(), UDim2.fromScale(1, 1), panel, 17)
	label.Font = Enum.Font.GothamBold
	label.TextXAlignment = Enum.TextXAlignment.Center
	local coin = CoinIcon.new(panel, UDim2.fromOffset(10, 6), 40)

	local shown = 0
	local function show(notice: Types.Notice)
		shown += 1
		local mine = shown
		label.Text = if notice.coins then `{notice.text} +{notice.coins}` else notice.text
		coin.Visible = notice.coins ~= nil
		label.TextColor3 = if notice.kind == "Mistake"
			then Widgets.Colors.Bad
			elseif notice.kind == "Shipped" then Widgets.Colors.Buy
			else Widgets.Colors.Text
		panel.Visible = true
		task.delay(SECONDS, function()
			if shown == mine then
				panel.Visible = false
			end
		end)
	end

	return { show = show }
end

return Toast
