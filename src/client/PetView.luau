--!strict
-- The pet bed's screen: a 4-sided die, and one section per trait with its cat and dog.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CoinIcon = require(ReplicatedStorage.Shared.CoinIcon)
local GameConfig = require(ReplicatedStorage.Shared.Config.GameConfig)
local Pets = require(ReplicatedStorage.Shared.Config.Pets)
local Types = require(ReplicatedStorage.Shared.Types)
local Widgets = require(script.Parent.Widgets)

export type PetView = {
	update: (Types.ProfileView) -> (),
	setOpen: (boolean) -> (),
}

local SECTION_WIDTH, SECTION_HEIGHT = 134, 204
local SECTION_TOP = 196
local DIE_SIZE = 96
local DOT_SIZE = 20
local SPIN_STEP = 0.1 -- seconds between faces

-- Which dots show for each number, by place on the die.
local DOTS: { { at: Vector2, on: { number } } } = {
	{ at = Vector2.new(0.5, 0.5), on = { 1, 3 } },
	{ at = Vector2.new(0.25, 0.25), on = { 2, 3, 4 } },
	{ at = Vector2.new(0.75, 0.75), on = { 2, 3, 4 } },
	{ at = Vector2.new(0.75, 0.25), on = { 4 } },
	{ at = Vector2.new(0.25, 0.75), on = { 4 } },
}

local PetView = {}

-- Returns a function that shows a number from 1 to 4 at a tilt.
local function buildDie(parent: Instance): (number, number) -> ()
	local die = Instance.new("Frame")
	die.Name = "Die"
	die.Position = UDim2.fromOffset(34, 72)
	die.Size = UDim2.fromOffset(DIE_SIZE, DIE_SIZE)
	die.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
	die.BorderSizePixel = 0
	die.Parent = parent
	Widgets.round(die)
	local dots: { Frame } = {}
	for index, setup in DOTS do
		local dot = Instance.new("Frame")
		dot.Name = `Dot{index}`
		dot.AnchorPoint = Vector2.new(0.5, 0.5)
		dot.Position = UDim2.fromScale(setup.at.X, setup.at.Y)
		dot.Size = UDim2.fromOffset(DOT_SIZE, DOT_SIZE)
		dot.BackgroundColor3 = Widgets.Colors.Button
		dot.BorderSizePixel = 0
		dot.Parent = die
		Widgets.round(dot)
		dots[index] = dot
	end
	return function(number: number, tilt: number)
		die.Rotation = tilt
		for index, setup in DOTS do
			dots[index].Visible = table.find(setup.on, number) ~= nil
		end
	end
end

local function buildSection(side: number, trait: Pets.Trait, parent: Instance): Frame
	local section = Instance.new("Frame")
	section.Name = `Section{side}`
	section.Position = UDim2.fromOffset(14 + (side - 1) * (SECTION_WIDTH + 8), SECTION_TOP)
	section.Size = UDim2.fromOffset(SECTION_WIDTH, SECTION_HEIGHT)
	section.BackgroundColor3 = Widgets.Colors.Row
	section.BorderSizePixel = 0
	section.Parent = parent
	Widgets.round(section)
	local name =
		Widgets.label("Trait", UDim2.fromOffset(4, 8), UDim2.new(1, -8, 0, 22), section, 15)
	name.Font = Enum.Font.GothamBold
	name.TextXAlignment = Enum.TextXAlignment.Center
	name.TextColor3 = Widgets.RarityColors[trait.rarity]
	name.Text = `{side}. {trait.name}`
	local chance =
		Widgets.label("Chance", UDim2.fromOffset(4, 30), UDim2.new(1, -8, 0, 20), section, 14)
	chance.TextXAlignment = Enum.TextXAlignment.Center
	chance.Text = `{trait.chance}% chance`
	return section
end

function PetView.new(
	parent: Instance,
	onRoll: (price: number) -> (),
	onChoose: (petKey: string) -> ()
): PetView
	local panel = Widgets.panel(
		"PetPanel",
		Vector2.new(0.5, 0.5),
		UDim2.fromScale(0.5, 0.5),
		UDim2.fromOffset(20 + #Pets.Traits * (SECTION_WIDTH + 8), SECTION_TOP + SECTION_HEIGHT + 14),
		parent
	)
	panel.Visible = false
	panel.ZIndex = 5
	local title =
		Widgets.label("Title", UDim2.fromOffset(16, 10), UDim2.new(1, -80, 0, 40), panel, 24)
	title.Font = Enum.Font.GothamBold
	title.Text = "Pet bed"
	Widgets.closeButton(panel)

	local showDie = buildDie(panel)
	showDie(1, 0)
	local message =
		Widgets.label("Message", UDim2.fromOffset(160, 64), UDim2.new(1, -176, 0, 48), panel, 18)
	message.Font = Enum.Font.GothamBold
	local roll =
		Widgets.button("Roll", UDim2.fromOffset(160, 120), UDim2.fromOffset(230, 50), panel, 20)

	local rollCoin = CoinIcon.new(roll, UDim2.fromOffset(18, 7), 36)

	local sections: { Frame } = {}
	for side, trait in Pets.Traits do
		sections[side] = buildSection(side, trait, panel)
	end
	local buttons: { TextButton } = {}
	for index, pet in Pets.List do
		local button = Widgets.button(
			pet.key,
			UDim2.fromOffset(8, if pet.species == "Cat" then 56 else 128),
			UDim2.new(1, -16, 0, 66),
			sections[pet.trait],
			15
		)
		button.Activated:Connect(function()
			if button.Active then
				onChoose(pet.key)
			end
		end)
		buttons[index] = button
	end

	local profile: Types.ProfileView? = nil
	local isRolling = false
	local shownRolls: number? = nil -- rolls already revealed

	local function renderPets(own: Types.ProfileView)
		for index, pet in Pets.List do
			local button = buttons[index]
			local isOut = own.activePet == pet.key
			local isOwned = own.pets[pet.key] == true
			Widgets.setEnabled(button, isOwned and not isOut and not isRolling)
			button.Text = if isOut
				then `{pet.species}\nOut now`
				elseif isOwned then `{pet.species}\nBring out`
				else `{pet.species}\n?`
			if isOut then
				button.BackgroundColor3 = Widgets.Colors.Buy
			end
		end
	end

	local function render()
		local own = profile
		if not own then
			return
		end
		local price = Pets.rollPrice(own.petRolls)
		local pet = Pets.find(own.activePet)
		if shownRolls and own.petRolls > shownRolls and pet then
			showDie(pet.trait, 0)
			message.Text = `You rolled {pet.trait}: {pet.name}!`
		elseif own.petRolls == 0 then
			message.Text = "Roll the die to meet your first pet!"
		elseif not pet or shownRolls == nil then
			message.Text = "Roll again for a new pet, or pick one to bring out."
		end
		shownRolls = own.petRolls
		roll.Text = if price == 0 then "Roll for free" else `Roll: {price}`
		rollCoin.Visible = price > 0
		Widgets.setEnabled(roll, own.coins >= price, Widgets.Colors.Buy)
		renderPets(own)
	end

	-- A save that takes longer than the die is shown as soon as it arrives.
	local function spin(stepsLeft: number)
		if stepsLeft == 0 then
			isRolling = false
			showDie(1, 0)
			message.Text = ""
			render()
			return
		end
		showDie(stepsLeft % #Pets.Traits + 1, stepsLeft * 40)
		task.delay(SPIN_STEP, spin, stepsLeft - 1)
	end

	roll.Activated:Connect(function()
		local own = profile
		if not roll.Active or not own then
			return
		end
		isRolling = true
		Widgets.setEnabled(roll, false)
		renderPets(own)
		message.Text = "Rolling..."
		onRoll(Pets.rollPrice(own.petRolls))
		spin(math.round(GameConfig.PetRollSeconds / SPIN_STEP))
	end)

	return {
		update = function(own: Types.ProfileView)
			profile = own
			if not isRolling then
				render()
			end
		end,
		setOpen = function(open: boolean)
			panel.Visible = open
		end,
	}
end

return PetView
