-- Tracking/Notifications.lua
-- Announces the items that the player gains.
local this = InventoryCompanion

local itemCountsCache = {}

function this.HandleTrackedItemInventoryUpdate(bagId, slotIndex, stackCountChange)
    if bagId ~= BAG_BACKPACK and bagId ~= BAG_VIRTUAL then return end

    local itemId = GetItemId(bagId, slotIndex)
    if not itemId or itemId <= 0 then return end

    local itemLink = GetItemLink(bagId, slotIndex)
    if not itemLink or itemLink == "" then return end

    local trackedList = this.GetActiveTrackedItems()
    local trackedRules = this.GetRuntimeRules()
    
    local targetData = trackedList[itemId]
    local notifyChat, notifyHud = false, false
    if targetData then
        local display = this.ResolveItemDisplay(targetData.display)
        notifyChat, notifyHud = display.notifyChat, display.notifyHud
    end
    for ruleName, ruleData in pairs(trackedRules) do
        local display = ruleData.display
        if (ruleName == "miscellaneous" or not display.isHidden)
            and display.notify and this.ItemMatchesRuntimeRule(itemLink, ruleData, bagId, slotIndex) then
            notifyChat = notifyChat or display.notifyChat
            notifyHud = notifyHud or display.notifyHud
        end
    end

    if notifyChat or notifyHud then
        local currentCount = this.GetTrackedItemCount(itemId)
        local gained = (stackCountChange and stackCountChange > 0) and stackCountChange or 0

        if gained <= 0 then
            local previousCount = itemCountsCache[itemId] or currentCount
            gained = currentCount - previousCount
        end

        if gained > 0 and not this.IsItemTransferNotificationSuppressed() then
		
			local formattedCount = LibTimsUtilities.Text.FormatBigNumber(currentCount)
			local currentString = tostring(currentCount)

			local messageText = (formattedCount == currentString) and "You now have" or "You have about "

			local hud = string.format("Gained %d x %s. %s %s.", gained, itemLink, messageText, formattedCount)
			local chat = string.format("%d x %s (%s total)", gained, itemLink, currentString)

            LibTimsUtilities.Messages.UserWarning(this.LibraryRegistration, notifyChat and chat or nil, notifyHud and hud or nil, true)
        end

        itemCountsCache[itemId] = currentCount
    end
end

function this.HasTrackedItemNotifications()
    for _, item in pairs(this.GetActiveTrackedItems()) do
        if this.ResolveItemDisplay(item.display).notify then return true end
    end
    for key, rule in pairs(this.GetRuntimeRules()) do
        if (key == "miscellaneous" or not rule.display.isHidden) and rule.display.notify then return true end
    end
    return false
end

-- Remembers other counts from now on, and returns those from before.
local function SwapItemCounts(counts)
    local previous = itemCountsCache
    itemCountsCache = counts
    return previous
end

local notifications = {}
this.Notifications = notifications
notifications.SwapItemCounts = SwapItemCounts
