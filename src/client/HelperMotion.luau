--!strict
-- Moves every helper on the street: to the shelves, back with her treats, and busy at her table.
-- Just for show, so clients do it; HelperPath decides where she is.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local HelperModels = require(ReplicatedStorage.Shared.HelperModels)
local HelperPath = require(ReplicatedStorage.Shared.HelperPath)
local Tags = require(ReplicatedStorage.Shared.Tags)

local HEARTS = 7 -- when a parcel is done

type Worker = {
	floor: CFrame,
	offset: number, -- seconds; so the helpers of two shops do not move in unison
	round: number, -- the last one she finished
	shown: number, -- treats that can be seen on her tray
}

local HelperMotion = {}

-- The tray and the treats on it are there all the time, but can only be seen while she has them.
-- Returns false while pieces are still on their way from the server.
local function showLoad(model: Model, count: number): boolean
	local load = model:FindFirstChild("Load")
	local items = if load then load:GetChildren() else {}
	for _, item in items do
		local number = item:GetAttribute("Number")
		local isSeen = count > 0 and (type(number) ~= "number" or number <= count)
		for _, part in item:GetDescendants() do
			if part:IsA("BasePart") then
				part.LocalTransparencyModifier = if isSeen then 0 else 1
			end
		end
	end
	return #items > #HelperPath.TREATS -- the tray too
end

local function celebrate(model: Model)
	local place = model.Parent
	local hearts = place and place:FindFirstChild("Hearts", true)
	if hearts and hearts:IsA("ParticleEmitter") then
		hearts:Emit(HEARTS)
	end
end

function HelperMotion.start()
	local workers: { [Model]: Worker } = {}

	local function add(instance: Instance)
		local floor = instance:GetAttribute("Floor") -- the middle of the shop's floor
		if instance:IsA("Model") and typeof(floor) == "CFrame" then
			workers[instance] = {
				floor = floor,
				offset = floor.X + floor.Z * 2,
				round = -1,
				shown = -1,
			}
		end
	end
	CollectionService:GetInstanceAddedSignal(Tags.Helper):Connect(add)
	CollectionService:GetInstanceRemovedSignal(Tags.Helper):Connect(function(instance: Instance)
		workers[instance :: Model] = nil
	end)
	for _, instance in CollectionService:GetTagged(Tags.Helper) do
		add(instance)
	end

	RunService.Heartbeat:Connect(function()
		local now = Workspace:GetServerTimeNow()
		for model, worker in workers do
			local time = now + worker.offset
			local moment = HelperPath.at(time)
			local feet = worker.floor * moment.place * HelperModels.body(moment, time)
			model:PivotTo(feet)
			for name, place in HelperModels.arms(feet, moment, time) do
				local arm = model:FindFirstChild(name)
				if arm and arm:IsA("Model") then
					arm:PivotTo(place)
				end
			end
			if moment.carried ~= worker.shown and showLoad(model, moment.carried) then
				worker.shown = moment.carried
			end
			local round = time // HelperPath.ROUND
			if round ~= worker.round then
				if worker.round >= 0 then
					celebrate(model)
				end
				worker.round = round
			end
		end
	end)
end

return HelperMotion
