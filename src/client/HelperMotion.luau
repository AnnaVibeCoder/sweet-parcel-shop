--!strict
-- Makes every helper on the street hop while they work. Just for show, so clients do it.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Tags = require(ReplicatedStorage.Shared.Tags)

local HOP_HEIGHT = 0.35
local HOPS_PER_SECOND = 1.2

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
		local beat = os.clock() * HOPS_PER_SECOND * math.pi
		for model, home in homes do
			-- Each spot is out of step with the next, so they do not hop in unison.
			local height = math.abs(math.sin(beat + home.X)) * HOP_HEIGHT
			model:PivotTo(home + Vector3.new(0, height, 0))
		end
	end)
end

return HelperMotion
