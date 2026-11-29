InventoryCompanion = InventoryCompanion or {}
local this = InventoryCompanion

local panel, rows, status, instruction
local cards = {}
local activeScene, displayedContext, visitContext
local displayedProfile, displayedRules
local generation, pendingRefresh = 0, nil
local stripAdded, initialized, wasRunning = false, false, false
local eventName = "InventoryCompanion_ItemTransfersPanel"
local lastIconWarning
local ROW_HEIGHT = 38
local SECTION_GAP = 12
local DIRECTIONS = { "Withdraw", "Deposit" }
local BAG_COLOUR = { r = 0.4, g = 0.75, b = 1 }
local BANK_COLOUR = { r = 1, g = 0.82, b = 0.4 }
local hoveredTile

local function ClearHoveredTooltip()
    if hoveredTile then
        ClearTooltip(InformationTooltip)
        hoveredTile = nil
    end
end

local function SetActionColour(tile, colour, targetColour)
    GetControl(tile, "Icon"):SetColor(colour.r, colour.g, colour.b, 1)
    GetControl(tile, "Text"):SetColor(colour.r, colour.g, colour.b, 1)
    GetControl(tile, "TargetIcon"):SetColor(targetColour.r, targetColour.g, targetColour.b, 1)
end

local function UpdateActionColours()
    for _, card in ipairs(cards) do
        if not card:IsHidden() then
            SetActionColour(GetControl(card, "Withdraw"), BANK_COLOUR, BAG_COLOUR)
            SetActionColour(GetControl(card, "Deposit"), BAG_COLOUR, BANK_COLOUR)
        end
    end
    local bag = "|cBBBBBB" .. zo_iconFormatInheritColor("EsoUI/Art/Tooltips/icon_bag.dds", 16, 16) .. "|r"
    local bank = "|cBBBBBB" .. zo_iconFormatInheritColor("EsoUI/Art/Tooltips/icon_bank.dds", 16, 16) .. "|r"
    instruction:SetText(string.format("Click %s <- %s to withdraw and %s -> %s to deposit items.",
        bag, bank, bag, bank))
end

local function SizeActionColumns(entryCount)
    local maximum = 0
    for index = 1, entryCount do
        for _, direction in ipairs(DIRECTIONS) do
            local tile = GetControl(cards[index], direction)
            if not tile:IsHidden() then
                local text = GetControl(tile, "Text")
                text:SetWidth(0)
                maximum = math.max(maximum, text:GetTextWidth())
            end
        end
    end
    local width = math.max(85, math.ceil(maximum) + 73)
    local actionX = 400 - 2 * width - 6
    for index = 1, entryCount do
        local card = cards[index]
        GetControl(card, "Name"):SetWidth(actionX - 40)
        local reason = GetControl(card, "Reason")
        reason:ClearAnchors()
        reason:SetAnchor(TOPLEFT, card, TOPLEFT, actionX, 3)
        reason:SetWidth(2 * width + 6)
        for _, direction in ipairs(DIRECTIONS) do
            local tile = GetControl(card, direction)
            tile:ClearAnchors()
            tile:SetAnchor(TOPLEFT, card, TOPLEFT,
                direction == "Deposit" and actionX or 400 - width, 3)
            tile:SetWidth(width)
            GetControl(tile, "Text"):SetWidth(width - 73)
        end
    end
end

local function GetRepresentativeIcon(deposits, withdrawals)
    local bestIcon, bestLink, bestQuality
    for _, candidates in ipairs({ deposits, withdrawals }) do
        for _, candidate in ipairs(candidates) do
            local link = GetItemLink(candidate.sourceBag, candidate.sourceSlot)
            if link and link ~= "" then
                local icon = GetItemLinkIcon(link)
                if icon and icon ~= "" then
                    local quality = GetItemLinkQuality(link) or 0
                    if bestQuality == nil or quality > bestQuality
                        or quality == bestQuality and link < bestLink then
                        bestIcon, bestLink, bestQuality = icon, link, quality
                    end
                end
            end
        end
    end
    return zo_iconFormat(bestIcon or "EsoUI/Art/Tooltips/icon_bag.dds", 20, 20)
end

local function GetGroupIcon(rule, deposits, withdrawals)
    local markerId = rule.markerConditions and rule.markerConditions.include[1]
    if not rule.markerConditions and rule.isFCOGroup then markerId = rule.markerId end
    if markerId then
        local icon, reason = this.FCOItemSaver.GetMarkerIcon(markerId)
        if icon then return icon end
        return GetRepresentativeIcon(deposits, withdrawals), not rule.inactiveReason and reason or nil
    end
    return GetRepresentativeIcon(deposits, withdrawals)
end

local function SameContext(a, b)
    return a ~= nil and b ~= nil and a.key == b.key and a.bagId == b.bagId
end

local function InvalidateRefresh()
    generation = generation + 1
    pendingRefresh = nil
end

local function HidePanel()
    ClearHoveredTooltip()
    InvalidateRefresh()
    displayedContext = nil
    displayedProfile, displayedRules = nil, nil
    panel:SetHidden(true)
    this.PanelLayout.UpdateContext()
end

local function CancelStorageWork(reason)
    this.CancelGroupItemTransfers(reason)
    this.CancelSharedTransferWork()
end

local function RemoveStrip()
    if stripAdded then
        KEYBIND_STRIP:RemoveKeybindButtonGroup(this.itemTransfersKeybindGroup)
        stripAdded = false
    end
end

local function BuildRows(context)
    local profile, result = this.GetSettingsProfile(), {}
    local rules = this.GetRuntimeRules()
    local iconWarning
    for key, rule in pairs(rules) do
        if rule.transferEnabled and not rule.isVirtual and key ~= "miscellaneous" then
            local entry = { key = key, name = rule.displayName, reason = rule.inactiveReason }
            local deposits, withdrawals = {}, {}
            if not entry.reason then
                local deposit, withdraw
                deposits, deposit = this.CollectGroupTransferCandidates(profile, key, "deposit", context)
                withdrawals, withdraw = this.CollectGroupTransferCandidates(profile, key, "withdraw", context)
                entry.deposit, entry.withdraw = deposit, withdraw
            else
                entry.deposit, entry.withdraw = 0, 0
            end
            local reason
            entry.icon, reason = GetGroupIcon(rule, deposits, withdrawals)
            iconWarning = iconWarning or reason
            result[#result + 1] = entry
        end
    end
    if context.key == "bank" then
        local deposits, deposit = this.CollectCraftedItemTransfers({ BAG_BACKPACK }, BAG_BANK)
        local withdrawals, withdraw = this.CollectCraftedItemTransfers({ BAG_BANK, BAG_SUBSCRIBER_BANK }, BAG_BACKPACK)
        result[#result + 1] = { crafted = true, name = "My Crafted Writ Items",
            deposit = deposit, withdraw = withdraw, icon = GetRepresentativeIcon(deposits, withdrawals) }
    end
    if iconWarning and iconWarning ~= lastIconWarning then
        this.Utils.UserWarning("Item Transfers: " .. iconWarning)
    end
    lastIconWarning = iconWarning
    table.sort(result, function(a, b)
        local emptyA = a.deposit == 0 and a.withdraw == 0
        local emptyB = b.deposit == 0 and b.withdraw == 0
        if emptyA ~= emptyB then return not emptyA end
        local nameA, nameB = string.lower(a.name), string.lower(b.name)
        if nameA ~= nameB then return nameA < nameB end
        return (a.key or "") < (b.key or "")
    end)
    return result, profile, rules
end

local function UpdateStatus(progress, shared)
    status:SetHidden(not progress and not shared)
    instruction:SetHidden(progress ~= nil or shared)
    if progress then
        local percent = progress.totalCount > 0
            and math.floor(progress.confirmedCount * 100 / progress.totalCount) or 0
        status:SetText(string.format("Transferred %d / %d items (%d%%); failed %d",
            progress.confirmedCount, progress.totalCount, percent, progress.failedCount))
    elseif shared then
        status:SetText("Transfer in progress")
    else
        status:SetText("")
    end
end

local function ConfigureTile(tile, count, entry, direction, profile, context, dimmed)
    if count == 0 and hoveredTile == tile then ClearHoveredTooltip() end
    tile:SetHidden(count == 0)
    tile:SetAlpha(dimmed and 0.45 or 1)
    GetControl(tile, "BG"):SetAlpha(0.65)
    for _, suffix in ipairs({ "Icon", "TargetIcon", "Arrow" }) do
        GetControl(tile, suffix):SetAlpha(1)
    end
    local text = GetControl(tile, "Text")
    text:SetAlpha(1)
    text:SetText(string.format("%d", count))
    local fill = GetControl(tile, "Fill")
    fill:SetAlpha(0.08)
    local function ShowTooltip()
        hoveredTile = tile
        InitializeTooltip(InformationTooltip, tile, TOP, 0, -5)
        local action = direction == "deposit" and "Deposit" or "Withdraw"
        InformationTooltip:AddLine(string.format("%s %d", action, count), "ZoFontGame", 1, 1, 1, 1)
    end
    tile:SetHandler("OnMouseEnter", function()
        fill:SetAlpha(0.22)
        ShowTooltip()
    end)
    tile:SetHandler("OnMouseExit", function()
        fill:SetAlpha(0.08)
        if hoveredTile == tile then ClearHoveredTooltip() end
    end)
    tile:SetHandler("OnEffectivelyHidden", function()
        if hoveredTile == tile then ClearHoveredTooltip() end
    end)
    if hoveredTile == tile then ShowTooltip() end
    tile:SetHandler("OnMouseDown", function(_, button)
        if button == MOUSE_BUTTON_INDEX_LEFT then fill:SetAlpha(0.35) end
    end)
    tile:SetHandler("OnMouseUp", function(_, button, upInside)
        fill:SetAlpha(upInside and 0.22 or 0.08)
        if button ~= MOUSE_BUTTON_INDEX_LEFT or not upInside then return end
        if panel:IsHidden() or not SameContext(context, this.GetItemTransferContext())
            or profile ~= this.GetSettingsProfile() then
            this.Utils.UserWarning("Storage or profile changed; reopen Item Transfers.")
            return
        end
        if this.IsGroupItemTransferRunning() or this.IsSharedTransferWorkRunning() then
            this.Utils.UserWarning("Another transfer is already in progress.")
            return
        end
        if entry.crafted then
            if direction == "deposit" then this.Deposit() else this.Withdraw() end
        else
            this.QueueGroupItemTransfers(profile, entry.key, direction, context)
        end
        this.RefreshItemTransfersPanel()
    end)
end

function this.RefreshItemTransfersPanel()
    if panel:IsHidden() then return end
    local context = this.GetItemTransferContext()
    if not SameContext(displayedContext, context) then
        HidePanel()
        CancelStorageWork("Storage changed")
        visitContext = context and { key = context.key, bagId = context.bagId } or nil
        return
    end
    local entries, profile, rules = BuildRows(context)
    local shared = this.IsSharedTransferWorkRunning()
    local busy = this.IsGroupItemTransferRunning() or shared
    local progress = this.GetGroupItemTransferProgress()
    local crafted = this.IsCraftedItemTransferRunning()
    local offset, previousEmpty = 0, true
    for index, entry in ipairs(entries) do
        local card = cards[index]
        if not card then
            card = CreateControlFromVirtual("InventoryCompanion_ItemTransferCard", rows,
                "InventoryCompanion_ItemTransferCard", index)
            cards[index] = card
        end
        local empty = entry.deposit == 0 and entry.withdraw == 0
        if empty and not previousEmpty then offset = offset + SECTION_GAP end
        card:SetHidden(false)
        card:ClearAnchors()
        card:SetAnchor(TOPLEFT, rows, TOPLEFT, 0, offset)
        offset, previousEmpty = offset + ROW_HEIGHT, empty
        local name, reason = GetControl(card, "Name"), GetControl(card, "Reason")
        name:SetText(entry.name)
        name:SetAlpha(empty and 0.55 or 1)
        local icon = GetControl(card, "Icon")
        icon:SetText(entry.icon)
        icon:SetAlpha(empty and 0.55 or 1)
        reason:SetHidden(not empty)
        reason:SetText(entry.reason and ("Inactive: " .. entry.reason) or "No items to transfer")
        local active = (progress and progress.profile == profile and progress.ruleKey == entry.key)
            or (entry.crafted and crafted)
        local dimmed = busy and not active
        ConfigureTile(GetControl(card, "Deposit"), entry.deposit, entry, "deposit", profile, context, dimmed)
        ConfigureTile(GetControl(card, "Withdraw"), entry.withdraw, entry, "withdraw", profile, context, dimmed)
    end
    for index = #entries + 1, #cards do cards[index]:SetHidden(true) end
    rows:SetHeight(math.max(1, offset))
    SizeActionColumns(#entries)
    UpdateActionColours()
    UpdateStatus(progress, shared)
    ZO_Scroll_UpdateScrollBar(GetControl(panel, "Rows"))
    displayedProfile, displayedRules = profile, rules
end

function this.OpenItemTransfers()
    local context = this.GetItemTransferContext()
    if not context then
        this.Utils.UserWarning("Item Transfers is available only at a bank or house chest.")
        return
    end
    if visitContext and not SameContext(visitContext, context) then
        HidePanel()
        CancelStorageWork("Storage changed")
    end
    visitContext = { key = context.key, bagId = context.bagId }
    displayedContext = { key = context.key, bagId = context.bagId }
    this.character.itemTransfersPanelOpen[context.key] = true
    panel:SetHidden(false)
    panel:SetDrawLevel(100)
    this.RefreshItemTransfersPanel()
    this.PanelLayout.UpdateContext()
end

local function ScheduleRefresh()
    local context = this.GetItemTransferContext()
    if visitContext and not SameContext(visitContext, context) then
        HidePanel()
        CancelStorageWork("Storage changed")
        visitContext = context and { key = context.key, bagId = context.bagId } or nil
        return
    end
    if panel:IsHidden() or pendingRefresh then return end
    if not SameContext(displayedContext, context) then
        HidePanel()
        CancelStorageWork("Storage changed")
        return
    end
    local token = generation
    pendingRefresh = token
    zo_callLater(function()
        if pendingRefresh ~= token or generation ~= token then return end
        pendingRefresh = nil
        if not panel:IsHidden() and SameContext(context, displayedContext) then
            local current = this.GetItemTransferContext()
            if not SameContext(context, current) then
                HidePanel()
                CancelStorageWork("Storage changed")
                visitContext = current and { key = current.key, bagId = current.bagId } or nil
            else
                this.RefreshItemTransfersPanel()
            end
        end
    end, 100)
end

local function StorageClosed()
    HidePanel()
    CancelStorageWork("Storage closed")
    visitContext = nil
    activeScene = nil
    RemoveStrip()
end

local function SceneState(key, _, newState)
    if newState == SCENE_SHOWN then
        local context = this.GetItemTransferContext()
        if not context or context.key ~= key then return end
        if visitContext and not SameContext(visitContext, context) then
            HidePanel()
            CancelStorageWork("Storage changed")
        end
        visitContext = { key = context.key, bagId = context.bagId }
        activeScene = key
        if not stripAdded then
            KEYBIND_STRIP:AddKeybindButtonGroup(this.itemTransfersKeybindGroup)
            stripAdded = true
        end
        if this.character.itemTransfersPanelOpen[key] then this.OpenItemTransfers() end
    elseif newState == SCENE_HIDING and activeScene == key then
        StorageClosed()
    end
end

function this.ReportItemTransferDiagnostics()
    local context = this.GetItemTransferContext()
    d("[InventoryCompanion] Item Transfers: context=" .. (context and (context.key .. ":" .. tostring(context.bagId)) or "none")
        .. ", scene=" .. tostring(activeScene) .. ", panel=" .. (panel:IsHidden() and "hidden" or "open")
        .. ", remembered bank=" .. tostring(this.character.itemTransfersPanelOpen.bank)
        .. ", houseBank=" .. tostring(this.character.itemTransfersPanelOpen.houseBank))
    if context then
        local entries = BuildRows(context)
        for _, entry in ipairs(entries) do
            d(string.format("[InventoryCompanion] %s: deposit=%d withdraw=%d%s", entry.name,
                entry.deposit, entry.withdraw, entry.reason and (" inactive=" .. entry.reason) or ""))
        end
    end
    local progress = this.GetGroupItemTransferProgress()
    d("[InventoryCompanion] Item Transfers operation: running=" .. tostring(this.IsGroupItemTransferRunning())
        .. ", shared=" .. tostring(this.IsSharedTransferWorkRunning())
        .. (progress and string.format(", confirmed=%d total=%d failed=%d",
            progress.confirmedCount, progress.totalCount, progress.failedCount) or ""))
end

function this.InitializeItemTransfersPanel()
    if initialized then return end
    initialized = true
    panel = InventoryCompanion_ItemTransfersPanel
    rows = GetControl(GetControl(GetControl(panel, "Rows"), "Scroll"), "Child")
    status = GetControl(panel, "Status")
    instruction = GetControl(panel, "Instruction")
    instruction:SetMaxLineCount(1)
    this.PanelLayout.RegisterItemTransfersPanel(panel)
    GetControl(panel, "Manage"):SetHandler("OnClicked", function() this.OpenEditGroupsPanel() end)
    GetControl(panel, "Close"):SetHandler("OnClicked", function()
        if displayedContext then this.character.itemTransfersPanelOpen[displayedContext.key] = false end
        HidePanel()
    end)
    this.itemTransfersKeybindGroup = {
        alignment = KEYBIND_STRIP_ALIGN_LEFT,
        { name = "Item Transfers...", keybind = "InventoryCompanion_Deposit_Crafted_Items",
            callback = this.OpenItemTransfers },
    }
    for _, key in ipairs({ "bank", "houseBank" }) do
        local sceneKey = key
        local scene = SCENE_MANAGER:GetScene(sceneKey)
        if scene then
            scene:RegisterCallback("StateChange", function(oldState, newState) SceneState(sceneKey, oldState, newState) end)
        else
            d("[InventoryCompanion] Item Transfers: storage scene unavailable: " .. key)
        end
    end
    EVENT_MANAGER:RegisterForEvent(eventName, EVENT_CLOSE_BANK, StorageClosed)
    EVENT_MANAGER:RegisterForEvent(eventName, EVENT_INVENTORY_SINGLE_SLOT_UPDATE, ScheduleRefresh)
    EVENT_MANAGER:RegisterForEvent(eventName, EVENT_INVENTORY_FULL_UPDATE, ScheduleRefresh)
    EVENT_MANAGER:RegisterForUpdate(eventName, 250, function()
        local running = this.IsGroupItemTransferRunning() or this.IsSharedTransferWorkRunning()
        local changed = false
        if not panel:IsHidden() then
            this.PanelLayout.UpdateContext()
            local profile, rules = this.GetSettingsProfile(), this.GetRuntimeRules()
            changed = profile ~= displayedProfile or rules ~= displayedRules
        end
        if running or wasRunning or changed then ScheduleRefresh() end
        wasRunning = running
    end)
    SLASH_COMMANDS["/ictransferstatus"] = this.ReportItemTransferDiagnostics
end
