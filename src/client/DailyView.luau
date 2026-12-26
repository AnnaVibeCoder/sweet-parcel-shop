--!strict
-- The 7-day bonus. Opens by itself once when a bonus becomes ready; the menu opens it any time.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CoinIcon = require(ReplicatedStorage.Shared.CoinIcon)
local Daily = require(ReplicatedStorage.Shared.Daily)
local GameConfig = require(ReplicatedStorage.Shared.Config.GameConfig)
local Types = require(ReplicatedStorage.Shared.Types)
local Widgets = require(script.Parent.Widgets)

export type DailyView = {
	update: (Types.ProfileView) -> (),
	tick: () -> (),
	isReady: () -> boolean,
	setOpen: (boolean) -> (),
	isOpen: () -> boolean,
}

local BOX_WIDTH = 74

local DailyView = {}

function DailyView.new(parent: Instance, now: () -> number, onClaim: () -> ()): DailyView
	local days = #GameConfig.DailyCoins
	local panel = Widgets.panel(
		"DailyPanel",
		Vector2.new(0.5, 0.5),
		UDim2.fromScale(0.5, 0.5),
		UDim2.fromOffset(20 + days * (BOX_WIDTH + 6), 220),
		parent
	)
	panel.Visible = false
	panel.ZIndex = 6
	local title =
		Widgets.label("Title", UDim2.fromOffset(16, 10), UDim2.new(1, -32, 0, 36), panel, 24)
	title.Font = Enum.Font.GothamBold
	title.TextXAlignment = Enum.TextXAlignment.Center
	title.Text = "Daily bonus"

	Widgets.closeButton(panel)

	local boxes: { TextLabel } = {}
	for day, coins in GameConfig.DailyCoins do
		local box = Widgets.label(
			`Day{day}`,
			UDim2.fromOffset(13 + (day - 1) * (BOX_WIDTH + 6), 58),
			UDim2.fromOffset(BOX_WIDTH, 80),
			panel,
			15
		)
		box.BackgroundTransparency = 0
		box.TextXAlignment = Enum.TextXAlignment.Center
		box.Font = Enum.Font.GothamBold
		box.TextYAlignment = Enum.TextYAlignment.Top
		box.Text = `Day {day}\n{coins}`
		local padding = Instance.new("UIPadding")
		padding.PaddingTop = UDim.new(0, 7)
		padding.Parent = box
		CoinIcon.new(box, UDim2.new(0.5, -17, 1, -38), 34)
		Widgets.round(box)
		boxes[day] = box
	end

	local claim =
		Widgets.button("Claim", UDim2.new(0.5, -115, 0, 156), UDim2.fromOffset(230, 48), panel, 20)
	claim.Activated:Connect(function()
		if claim.Active then
			Widgets.setEnabled(claim, false) -- until the server answers
			onClaim()
		end
	end)

	local profile: Types.ProfileView? = nil
	local shown: number? = nil -- the bonus day ready when last drawn

	local function readyDay(): number?
		local own = profile
		return if own then Daily.ready(own.lastClaim, own.lastBonusDay, Daily.today(now())) else nil
	end

	local function render()
		local ready = readyDay()
		if ready ~= shown then
			shown = ready
			panel.Visible = ready ~= nil
		end
		-- With nothing to claim, everything up to the last claimed day is done.
		local done = if ready then ready - 1 elseif profile then profile.lastBonusDay else 0
		for day, box in boxes do
			box.BackgroundColor3 = if day == ready
				then Widgets.Colors.Button
				elseif day <= done then Widgets.Colors.Disabled
				else Widgets.Colors.Row
			box.TextColor3 = if day == ready or day <= done
				then Widgets.Colors.ButtonText
				else Widgets.Colors.Text
		end
		claim.Text = if ready then "Claim" else "Come back tomorrow"
	end

	local function wake()
		Widgets.setEnabled(claim, readyDay() ~= nil, Widgets.Colors.Buy)
	end

	return {
		update = function(own: Types.ProfileView)
			profile = own
			render()
			wake()
		end,
		tick = function() -- midnight may pass while playing
			if readyDay() ~= shown then
				render()
				wake()
			end
		end,
		isReady = function(): boolean
			return readyDay() ~= nil
		end,
		setOpen = function(open: boolean)
			panel.Visible = open
		end,
		isOpen = function(): boolean
			return panel.Visible
		end,
	}
end

return DailyView
