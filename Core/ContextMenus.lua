InventoryCompanion = InventoryCompanion or {}
local this = InventoryCompanion

local ITEM_MENU_REGISTRATION_DELAY_MS = 1000
local PARTIAL_STOW_GEMMIFIABLE_DIALOG = "INVENTORYCOMPANION_PARTIAL_STOW_GEMMIFIABLE"

ZO_Dialogs_RegisterCustomDialog(PARTIAL_STOW_GEMMIFIABLE_DIALOG, {
    canQueue = true,
    gamepadInfo = {
        dialogType = GAMEPAD_DIALOGS.BASIC,
    },
    title = {
        text = SI_CONFIRM_STOW_GEMIFIABLE_TITLE,
    },
    mainText = {
        text = SI_CONFIRM_STOW_GEMIFIABLE_TEXT,
    },
    buttons = {
        [1] = {
            text = SI_YES,
            callback = function(dialog)
                local data = dialog.data
                this.StowContextItem(
                    data.sourceSlotIndex, data.amount, data.sourceCount, data.sourceItemLink, true)
            end,
        },
        [2] = {
            text = SI_NO,
        },
    },
})

local function AddCraftBagStowOptions(slotIndex, currentCount, itemLink)
    if IsGuildBankOpen() or not HasCraftBagAccess()
        or not CanItemBeVirtual(BAG_BACKPACK, slotIndex)
        or IsItemStolen(BAG_BACKPACK, slotIndex)
        or not itemLink or itemLink == "" then
        return
    end

    local slotData = SHARED_INVENTORY:GenerateSingleSlotData(BAG_BACKPACK, slotIndex)
    if not slotData then return end

    local function AddStowOption(label, amount)
        AddCustomMenuItem(label, function()
            if slotData.isGemmable then
                ZO_Dialogs_ShowPlatformDialog(PARTIAL_STOW_GEMMIFIABLE_DIALOG, {
                    sourceSlotIndex = slotIndex,
                    amount = amount,
                    sourceCount = currentCount,
                    sourceItemLink = itemLink,
                })
            else
                this.StowContextItem(slotIndex, amount, currentCount, itemLink)
            end
        end, MENU_ADD_OPTION_LABEL)
    end

    AddStowOption(string.format("Stow 1 (of %d)", currentCount), 1)
    AddStowOption(string.format("Stow %d (of %d)", currentCount - 1, currentCount), currentCount - 1)
    AddStowOption(string.format("Stow %d (of %d)", currentCount, currentCount), currentCount)
end

local function AddContextMenuItems(rowControl)
    local bagId, slotIndex = ZO_Inventory_GetBagAndIndex(rowControl)
    if not bagId or not slotIndex then return end

    local itemId = GetItemId(bagId, slotIndex)
    local itemLink
    if itemId and itemId > 0 then
        itemLink = GetItemLink(bagId, slotIndex)
        local icon = GetItemLinkIcon(itemLink)
        
        local trackedList = this.GetActiveTrackedItems()
        local isTracked = (trackedList and trackedList[itemId] ~= nil)
        local trackLabel = isTracked and "Remove from Tracked Items" or "Add to Tracked Items"

        AddCustomMenuItem(trackLabel, function()
            local currentList = this.GetActiveTrackedItems()
            currentList = currentList or {}
          
  			if isTracked then
                currentList[itemId] = nil
            else
                currentList[itemId] = {
                    link = itemLink,
                    icon = icon,
                    display = {
                        show = true,
                        notify = false,
                        bank = false,
                        group = false,
                    },
                }
            end

            this.Changes.Announce("TrackedList")
            this.UpdateEventRegistry()
        end, MENU_ADD_OPTION_LABEL)
    end

    local isVirtualStorage = bagId == BAG_VIRTUAL or bagId == BAG_FURNITURE_VAULT
    if IsBankOpen() or IsGuildBankOpen() or isVirtualStorage then
        local currentCount = select(2, GetItemInfo(bagId, slotIndex))
        if currentCount and currentCount > 1 then 
            local mode = nil
            local useGuildBankTransfer = false

            if isVirtualStorage then
                if not IsGuildBankOpen() then mode = "Withdraw" end
            elseif bagId == BAG_BACKPACK then
                if IsGuildBankOpen() and this.CanUseGuildBankPartialDeposits() then
                    mode = "Deposit"
                    useGuildBankTransfer = true
                elseif IsBankOpen() then
                    mode = "Deposit"
                end
            elseif bagId == BAG_BANK or bagId == BAG_SUBSCRIBER_BANK or IsHouseBankBag(bagId) then
                if IsBankOpen() then mode = "Withdraw" end
            elseif bagId == BAG_GUILDBANK and this.CanUseGuildBankPartialWithdrawals() then
                mode = "Withdraw"
                useGuildBankTransfer = true
            end

            if mode then
                local function AddTransferOption(label, amount)
                    AddCustomMenuItem(label, function()
                        if useGuildBankTransfer then
                            if bagId == BAG_GUILDBANK then
                                this.WithdrawGuildBankPartial(slotIndex, amount, currentCount)
                            else
                                this.DepositGuildBankPartial(slotIndex, amount, currentCount)
                            end
                        else
                            this.TransferContextItem(bagId, slotIndex, amount, currentCount, itemLink)
                        end
                    end, MENU_ADD_OPTION_LABEL)
                end

                AddTransferOption(string.format("%s 1 (of %d)", mode, currentCount), 1)
                if mode == "Withdraw" and isVirtualStorage and currentCount > 201 then
                    AddTransferOption("Withdraw 200 (one stack)", 200)
                    local remainingCount = currentCount - 1
                    local stackCount = math.ceil(remainingCount / 200)
                    AddTransferOption(
                        string.format("Withdraw %d (of %d, %d stacks)", remainingCount, currentCount, stackCount),
                        remainingCount)
                else
                    AddTransferOption(string.format("%s %d (of %d)", mode, currentCount - 1, currentCount),
                        currentCount - 1)
                end
            end
        end
    end

    if bagId == BAG_BACKPACK then
        local currentCount = select(2, GetItemInfo(bagId, slotIndex))
        if currentCount and currentCount > 1 then
            AddCraftBagStowOptions(slotIndex, currentCount, itemLink)
        end
    end
end

-- IC's lines in the item menu that is open: the game's list they are in, and the numbers of the first and the last.
-- The game makes a new list whenever it clears the menu, so a list that is no longer the game's is a menu that has gone.
local ownLines = nil

local function AddAndNoteItemMenuLines(rowControl)
    local first = #ZO_Menu.items + 1
    AddContextMenuItems(rowControl)
    local last = #ZO_Menu.items
    ownLines = last >= first and { items = ZO_Menu.items, first = first, last = last } or nil
end

-- Some addons, such as Master Merchant, add their lines a moment after the menu has opened, and then show it again.
-- This runs before each showing and moves IC's lines below theirs. The lines above IC's, the game's own among them, are
-- never touched: some of those lead to functions that the game doesn't let addons call.
local function MoveOwnLinesToBottom()
    local own = ownLines
    if not own then return end
    local items = ZO_Menu.items
    if own.items ~= items then
        ownLines = nil
        return
    end
    local lateCount = #items - own.last
    if lateCount == 0 then return end

    local moved = {}
    for index = own.last + 1, #items do moved[#moved + 1] = items[index] end
    for index = own.first, own.last do moved[#moved + 1] = items[index] end
    -- The game remembers the line under the mouse by its number, so let go of it before the numbers change.
    for _, line in ipairs(moved) do ZO_Menu_ExitItem(line.item) end

    local above = items[own.first - 1]
    local previous = above and (above.checkbox or above.item)
    for offset, line in ipairs(moved) do
        local index = own.first + offset - 1
        items[index] = line
        line.item.menuIndex = index
        if line.checkbox then line.checkbox.menuIndex = index end
        -- A line with a checkbox hangs from the checkbox, as in the game's AddMenuItem.
        local control = line.checkbox or line.item
        control:ClearAnchors()
        if previous then
            control:SetAnchor(TOPLEFT, previous, BOTTOMLEFT, 0, ZO_Menu.spacing + line.itemYPad)
        else
            control:SetAnchor(TOPLEFT, ZO_Menu, TOPLEFT, ZO_Menu.menuPad, ZO_Menu.menuPad + line.itemYPad)
        end
        previous = control
    end
    ZO_Menu.nextAnchor = previous
    own.first, own.last = own.first + lateCount, own.last + lateCount
end

-- Lines of one category come in the order in which the addons registered, and IC's belong at the bottom. So register
-- after the others: most do it while they load, and PersonalAssistant up to 100 ms after that.
function this.InitContextMenus()
    ZO_PreHook("ShowMenu", MoveOwnLinesToBottom)
    local eventName = this.Name .. "_ItemMenu"
    EVENT_MANAGER:RegisterForEvent(eventName, EVENT_PLAYER_ACTIVATED, function()
        EVENT_MANAGER:UnregisterForEvent(eventName, EVENT_PLAYER_ACTIVATED)
        zo_callLater(function()
            LibCustomMenu:RegisterContextMenu(AddAndNoteItemMenuLines, LibCustomMenu.CATEGORY_LATE)
        end, ITEM_MENU_REGISTRATION_DELAY_MS)
    end)
end