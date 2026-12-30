--!strict
-- Makes every helper on the street pack parcels: she sways a little and her hands are busy. Just
-- for show, so clients do it.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local HelperModels = require(ReplicatedStorage.Shared.HelperModels)
local Tags = require(ReplicatedStorage.Shared.Tags)

local SWAY = math.rad(1.6)
local SWAY_SPEED = 1.7

local HelperMotion = {}

function HelperMotion.start()
	local homes: { [Model]: CFrame } = {}

	local function add(instance: Instance)
		if instance:IsA("Model") then
			homes[instance] = instance:GetPivot()
		end
	end
	CollectionService:GetInstanceAddedSignal(Tags.Helper):Connect(add)
	CollectionService:GetInstanceRemovedSignal(Tags.Helper):Connect(function(instance: Instance)
		homes[instance :: Model] = nil
	end)
	for _, instance in CollectionService:GetTagged(Tags.Helper) do
		add(instance)
	end

	RunService.Heartbeat:Connect(function()
		for model, home in homes do
			-- Each is out of step with the next, so they do not move in unison.
			local time = os.clock() + home.X + home.Z
			local lean = math.sin(time * SWAY_SPEED) * SWAY
			local feet = home * CFrame.Angles(0, lean, lean)
			model:PivotTo(feet)
			for name, place in HelperModels.arms(feet, time) do
				local arm = model:FindFirstChild(name)
				if arm and arm:IsA("Model") then
					arm:PivotTo(place)
				end
			end
		end
	end)
end

return HelperMotion
