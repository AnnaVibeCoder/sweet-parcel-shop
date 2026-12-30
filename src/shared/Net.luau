--!strict
-- The only place remotes are named, created, looked up and type-checked.

local Houses = require("./Config/Houses")
local Types = require("./Types")

export type RemoteName =
	"HouseRequest"
	| "SwapRequest"
	| "LabelRequest"
	| "BuyRequest"
	| "EquipRequest"
	| "TakeRequest"
	| "ScoopRequest"
	| "WrapRequest"
	| "ClaimRequest"
	| "RollRequest"
	| "PetRequest"
	| "SettingRequest"
	| "OrderUpdate"
	| "BoardOpen"
	| "ScoopOpen"
	| "PackOpen"
	| "PetOpen"
	| "ProfileUpdate"
	| "Notice"

local REMOTE_NAMES: { RemoteName } = {
	"HouseRequest",
	"SwapRequest",
	"LabelRequest",
	"BuyRequest",
	"EquipRequest",
	"TakeRequest",
	"ScoopRequest", -- carries nothing
	"WrapRequest",
	"ClaimRequest", -- carries nothing
	"RollRequest", -- carries nothing
	"PetRequest",
	"SettingRequest",
	"OrderUpdate",
	"BoardOpen", -- the player used their computer
	"ScoopOpen", -- the player used their cup of beads
	"PackOpen", -- the player used their packing table
	"PetOpen", -- the player pressed E at their pet bed
	"ProfileUpdate",
	"Notice",
}
local FOLDER_NAME = "Remotes"
local MAX_TEXT_LENGTH = 64
local MAX_CANDIES = 20
local HOUSES = #Houses
local MAX_PRICE = 1_000_000

local Net = {}

-- Server only. Call once, before anything else uses remotes.
function Net.createRemotes()
	local folder = Instance.new("Folder")
	folder.Name = FOLDER_NAME
	for _, name in REMOTE_NAMES do
		local remote = Instance.new("RemoteEvent")
		remote.Name = name
		remote.Parent = folder
	end
	folder.Parent = game:GetService("ReplicatedStorage")
end

function Net.getRemote(name: RemoteName): RemoteEvent
	local folder = game:GetService("ReplicatedStorage"):WaitForChild(FOLDER_NAME)
	return folder:WaitForChild(name) :: RemoteEvent
end

local function asText(value: unknown): string?
	if type(value) == "string" and #value > 0 and #value <= MAX_TEXT_LENGTH then
		return value
	end
	return nil
end

local function asIndex(value: unknown, highest: number): number?
	-- NaN fails the % test.
	if type(value) == "number" and value % 1 == 0 and value >= 1 and value <= highest then
		return value
	end
	return nil
end

function Net.parseSwap(payload: unknown): number?
	return asIndex(payload, MAX_CANDIES)
end

-- Which house to move into.
function Net.parseHouse(payload: unknown): number?
	return asIndex(payload, HOUSES)
end

-- The id of an order on the board.
function Net.parseTake(payload: unknown): string?
	return asText(payload)
end

-- The style key to use.
function Net.parseEquip(payload: unknown): string?
	return asText(payload)
end

-- The style key of the paper or tape to put on.
function Net.parseWrap(payload: unknown): string?
	return asText(payload)
end

function Net.parseLabel(payload: unknown): string?
	return asText(payload)
end

-- Written so that NaN fails too.
local function asPrice(value: unknown): number?
	if type(value) == "number" and value >= 0 and value <= MAX_PRICE then
		return value
	end
	return nil
end

-- The pet look to use.
function Net.parsePet(payload: unknown): string?
	return asText(payload)
end

function Net.parseSetting(payload: unknown): Types.SettingRequest?
	if type(payload) ~= "table" then
		return nil
	end
	local request = payload :: { [string]: unknown }
	local isOn = request.isOn
	local key: Types.SettingKey? = if request.key == "Tutorial"
		then "Tutorial"
		elseif request.key == "Hints" then "Hints"
		elseif request.key == "Sound" then "Sound"
		else nil
	if not key or type(isOn) ~= "boolean" then
		return nil
	end
	return { key = key, isOn = isOn }
end

function Net.parseBuy(payload: unknown): Types.BuyRequest?
	if type(payload) ~= "table" then
		return nil
	end
	local request = payload :: { [string]: unknown }
	local key = asText(request.key)
	local kind: Types.BuyKind? = if request.kind == "Upgrade"
		then "Upgrade"
		elseif request.kind == "Sweet" then "Sweet"
		elseif request.kind == "Style" then "Style"
		elseif request.kind == "Helper" then "Helper"
		else nil
	local price = asPrice(request.price)
	if not key or not kind or not price then
		return nil
	end
	return { kind = kind, key = key, price = price }
end

return Net
