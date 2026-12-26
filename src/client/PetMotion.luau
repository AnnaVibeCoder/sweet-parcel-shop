--!strict
-- Makes pets breathe, and smile now and then. Just for show, so clients do it.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local PetModels = require(ReplicatedStorage.Shared.PetModels)
local Tags = require(ReplicatedStorage.Shared.Tags)

local SMILE_EVERY = 5 -- seconds
local SMILE_SECONDS = 1.1
local SWAY = math.rad(2.5)
local SWAY_SPEED = 1.6

local PetMotion = {}

function PetMotion.start()
	local homes: { [Model]: CFrame } = {}
	local smiling: { [Model]: boolean } = {}

	local function add(instance: Instance)
		if instance:IsA("Model") then
			homes[instance] = instance:GetPivot()
		end
	end
	CollectionService:GetInstanceAddedSignal(Tags.Pet):Connect(add)
	CollectionService:GetInstanceRemovedSignal(Tags.Pet):Connect(function(instance: Instance)
		homes[instance :: Model] = nil
		smiling[instance :: Model] = nil
	end)
	for _, instance in CollectionService:GetTagged(Tags.Pet) do
		add(instance)
	end

	RunService.Heartbeat:Connect(function()
		local now = os.clock()
		for model, home in homes do
			-- Each spot is out of step with the next, so they do not move in unison.
			local time = now + home.X
			model:PivotTo(home * CFrame.Angles(0, 0, math.sin(time * SWAY_SPEED) * SWAY))
			local isSmiling = time % SMILE_EVERY < SMILE_SECONDS
			if isSmiling ~= (smiling[model] == true) then
				smiling[model] = isSmiling
				PetModels.setHappy(model, isSmiling)
			end
		end
	end)
end

return PetMotion
