--!strict
-- Makes pets breathe, smile now and then, and wander around their shop. Just for show, so
-- clients do it. The player's own pet gets an E button that goes where the pet goes.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local PetPath = require(ReplicatedStorage.Shared.PetPath)
local PetModels = require(ReplicatedStorage.Shared.PetModels)
local Tags = require(ReplicatedStorage.Shared.Tags)

local SMILE_EVERY = 5 -- seconds
local SMILE_SECONDS = 1.1
local SWAY = math.rad(2.5)
local SWAY_SPEED = 1.6

type Walker = {
	floor: CFrame,
	path: PetPath.Path,
	offset: number, -- seconds; so the pets do not move in unison
	anchor: BasePart?, -- holds the name tag, beside the pet in its folder
	button: ProximityPrompt?,
	isSmiling: boolean,
}

local PetMotion = {}

local function addButton(anchor: BasePart, model: Model): ProximityPrompt
	local prompt = Instance.new("ProximityPrompt")
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt.MaxActivationDistance = 10
	prompt.RequiresLineOfSight = false
	local look = model:GetAttribute("Look")
	local isDog = type(look) == "string" and string.sub(look, 1, 4) == "Dog:"
	prompt.ActionText = if isDog then "See your dog" else "See your cat"
	prompt.Parent = anchor
	return prompt
end

function PetMotion.start(userId: number, onOpen: () -> ())
	local walkers: { [Model]: Walker } = {}

	local function add(instance: Instance)
		if not instance:IsA("Model") then
			return
		end
		local home = instance:GetPivot()
		local floor = instance:GetAttribute("Floor") -- the middle of the shop's floor
		if typeof(floor) == "CFrame" then
			walkers[instance] = {
				floor = floor,
				path = PetPath.new(floor:ToObjectSpace(home)),
				offset = home.X + home.Z * 2,
				isSmiling = false,
			}
		end
	end
	CollectionService:GetInstanceAddedSignal(Tags.Pet):Connect(add)
	CollectionService:GetInstanceRemovedSignal(Tags.Pet):Connect(function(instance: Instance)
		walkers[instance :: Model] = nil
	end)
	for _, instance in CollectionService:GetTagged(Tags.Pet) do
		add(instance)
	end

	-- The anchor can arrive a little after the pet.
	local function findAnchor(model: Model, walker: Walker)
		local folder = model.Parent
		local anchor = folder and folder:FindFirstChild("TagAnchor")
		if not folder or not anchor or not anchor:IsA("BasePart") then
			return
		end
		walker.anchor = anchor
		local house = folder.Parent
		if house and house:GetAttribute("OwnerId") == userId then
			local button = addButton(anchor, model)
			button.Triggered:Connect(onOpen)
			walker.button = button
		end
	end

	RunService.Heartbeat:Connect(function()
		local now = Workspace:GetServerTimeNow()
		for model, walker in walkers do
			local time = now + walker.offset
			local place = walker.floor * walker.path.at(time)
			model:PivotTo(place * CFrame.Angles(0, 0, math.sin(time * SWAY_SPEED) * SWAY))
			local anchor = walker.anchor
			if anchor then
				anchor.CFrame = place
			else
				findAnchor(model, walker)
			end
			local button = walker.button
			if button then
				button.Enabled = not walker.path.isAtHome(time) -- the perch has its own
			end
			local isSmiling = time % SMILE_EVERY < SMILE_SECONDS
			if isSmiling ~= walker.isSmiling then
				walker.isSmiling = isSmiling
				PetModels.setHappy(model, isSmiling)
			end
		end
	end)
end

return PetMotion
