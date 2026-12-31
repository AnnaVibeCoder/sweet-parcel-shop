--!strict
-- Loads modules that need Roblox, inside Lune. Instances, properties and enums are checked
-- against Roblox's real class list; events, players and services are simple stand-ins.

local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")

local FakeRoblox = {}

export type Signal = { Connect: (any, (...any) -> ()) -> (), Fire: (any, ...any) -> () }

function FakeRoblox.signal(): Signal
	local listeners: { (...any) -> () } = {}
	return {
		Connect = function(_, listener)
			table.insert(listeners, listener)
		end,
		Fire = function(_, ...)
			for _, listener in listeners do
				listener(...)
			end
		end,
	}
end

local signals: { [any]: { [string]: Signal } } = {}

local function giveSignal(class: string, name: string)
	roblox.implementProperty(class, name, function(instance: any)
		local own = signals[instance] or {}
		signals[instance] = own
		own[name] = own[name] or FakeRoblox.signal()
		return own[name]
	end, function() end)
end
giveSignal("GuiButton", "Activated")
giveSignal("GuiObject", "MouseEnter")
giveSignal("GuiObject", "MouseLeave")
giveSignal("ClickDetector", "MouseClick")
giveSignal("ProximityPrompt", "Triggered")

-- Lune does not know this property, which only changes what one player sees.
roblox.implementProperty("BasePart", "LocalTransparencyModifier", function(part: any)
	return part:GetAttribute("HiddenHere") or 0
end, function(part: any, value: any)
	part:SetAttribute("HiddenHere", value)
end)

-- A stand-in for a ModuleScript: indexing it walks down the folders.
local paths: { [any]: string } = {}
local function modulePath(path: string): any
	local node = {}
	paths[node] = path
	return setmetatable(
		node,
		{
			__index = function(_, name: string)
				if name == "Parent" then
					return modulePath((string.match(path, "^(.*)/[^/]+$")) :: string)
				end
				return modulePath(`{path}/{name}`)
			end,
		} :: any
	)
end

function FakeRoblox.newLoader(services: { [string]: any }): (path: string) -> any
	local cache: { [string]: any } = {}
	local load: (string) -> any

	local storage = roblox.Instance.new("Folder")
	local models = roblox.Instance.new("Folder")
	models.Name = "Models"
	models.Parent = storage
	for _, file in fs.readDir("assets/models") do
		roblox.deserializeModel(fs.readFile(`assets/models/{file}`))[1].Parent = models
	end

	for _, name in { "Cottage", "Garden" } do
		roblox.deserializeModel(fs.readFile(`assets/{name}.rbxm`))[1].Parent = storage
	end

	local all = table.clone(services)
	all.ServerStorage = storage
	all.ReplicatedStorage = {
		Shared = modulePath("src/shared"),
		ShopModels = roblox.deserializeModel(fs.readFile("assets/Shop.rbxm"))[1],
		FindFirstChild = function(): any
			return nil
		end,
	}
	local environment: { [string]: any } = {
		game = {
			GetService = function(_, name: string)
				return all[name] or error(`the test has no stand-in for {name}`)
			end,
			BindToClose = function() end,
		},
		task = services.task,
		TweenInfo = { new = function() end },
		Random = {
			new = function()
				return {
					NextInteger = function(_, low: number, high: number)
						return math.random(low, high)
					end,
				}
			end,
		},
	}
	for _, name in
		{
			"ColorSequence",
			"ColorSequenceKeypoint",
			"NumberRange",
			"NumberSequence",
			"Instance",
			"CFrame",
			"Vector3",
			"Vector2",
			"Color3",
			"UDim",
			"UDim2",
			"Enum",
		}
	do
		environment[name] = (roblox :: any)[name]
	end

	function load(path: string): any
		if cache[path] == nil then
			local own = table.clone(environment)
			own.script = modulePath(path)
			own.require = function(target: any)
				if type(target) == "string" then
					local folder = string.match(path, "^(.*)/[^/]+$") :: string
					local up = string.match(target, "^%.%./(.*)$")
					if up then
						return load(`{string.match(folder, "^(.*)/[^/]+$")}/{up}`)
					end
					return load(`{folder}/{string.gsub(target, "^%./", "")}`)
				end
				return load(paths[target])
			end
			local source = fs.readFile(`{path}.luau`)
			cache[path] =
				luau.load(source, { debugName = path, environment = own, injectGlobals = true })()
		end
		return cache[path]
	end
	return load
end

return FakeRoblox
