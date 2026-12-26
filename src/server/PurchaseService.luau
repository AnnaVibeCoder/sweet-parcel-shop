--!strict
-- Everything that touches Robux. A paid roll is a paid random item, so Roblox's rules apply:
-- it is only offered where that is allowed, and PetView lists every chance beforehand.

local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local PolicyService = game:GetService("PolicyService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GameConfig = require(ReplicatedStorage.Shared.Config.GameConfig)

type Receipt = { PlayerId: number, ProductId: number, PurchaseId: string }

local ATTRIBUTE = "CanBuyRolls" -- on the Player, for PetView

local PurchaseService = {}

-- giveRoll must save the roll together with the purchase id, and only then return true.
-- It may be called again for the same purchase. Call once.
function PurchaseService.start(giveRoll: (player: Player, purchaseId: string) -> boolean)
	MarketplaceService.ProcessReceipt = function(receipt: Receipt): Enum.ProductPurchaseDecision
		local player = Players:GetPlayerByUserId(receipt.PlayerId)
		if player and receipt.ProductId == GameConfig.PetRollProductId then
			local ok, given = pcall(giveRoll, player, receipt.PurchaseId)
			if ok and given then
				return Enum.ProductPurchaseDecision.PurchaseGranted
			end
			warn(`[SweetParcel] purchase {receipt.PurchaseId} was not given yet: {given}`)
		end
		return Enum.ProductPurchaseDecision.NotProcessedYet -- Roblox asks again later
	end
end

-- Yields. Players whose rules cannot be read are treated as not allowed.
function PurchaseService.addPlayer(player: Player)
	if GameConfig.PetRollProductId == 0 then
		return
	end
	local ok, policy = pcall(function()
		return PolicyService:GetPolicyInfoForPlayerAsync(player)
	end)
	player:SetAttribute(ATTRIBUTE, ok and policy.ArePaidRandomItemsRestricted == false)
end

function PurchaseService.canBuyRolls(player: Player): boolean
	return player:GetAttribute(ATTRIBUTE) == true
end

function PurchaseService.promptRoll(player: Player)
	MarketplaceService:PromptProductPurchase(player, GameConfig.PetRollProductId)
end

return PurchaseService
