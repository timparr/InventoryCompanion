-- Which place is open: bank, store, fence or inventory.
InventoryCompanion.Utils = {}
local this = InventoryCompanion.Utils

this.Enums = {
    Interaction = {
        Bank      = "bank",
        Store     = "store",
        Fence     = "fence",
        Inventory = "inventory",
    }
}

function this.GetActiveInteraction()
	local interactionType = GetInteractionType()
	if GetInteractionType() == INTERACTION_VENDOR then 
		if SCENE_MANAGER:IsShowing("store") or SCENE_MANAGER:IsShowing("gamepad_store") then
			return this.Enums.Interaction.Store
		else
			return this.Enums.Interaction.Fence
		end
	elseif IsBankOpen() or SCENE_MANAGER:IsShowing("bank") or SCENE_MANAGER:IsShowing("gamepad_bank") then
        return this.Enums.Interaction.Bank
    elseif SCENE_MANAGER:IsShowing("store") or SCENE_MANAGER:IsShowing("gamepad_store") or (ZO_StoreDefaultDialog and not ZO_StoreDefaultDialog:IsHidden()) then
        return this.Enums.Interaction.Store   
    elseif SCENE_MANAGER:IsShowing("inventory") or SCENE_MANAGER:IsShowing("gamepad_inventory") then
        return this.Enums.Interaction.Inventory   
    end
	
    return nil	
end

-- High-level boolean query: Returns true for any item-fiddling interaction (Bank, Store, Fence, Inventory)
function this.IsItemInteractionActive()
    local interactionType = this.GetActiveInteraction()
    return interactionType == this.Enums.Interaction.Bank or
           interactionType == this.Enums.Interaction.Store or
           interactionType == this.Enums.Interaction.Fence or
           interactionType == this.Enums.Interaction.Inventory
end
