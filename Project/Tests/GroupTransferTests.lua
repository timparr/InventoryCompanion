local function CreateGroupTransferEnvironment()
    BAG_BACKPACK, BAG_BANK, BAG_SUBSCRIBER_BANK = 1, 2, 3
    BAG_HOUSE_BANK_ONE, BAG_HOUSE_BANK_TWO, BAG_HOUSE_BANK_THREE = 4, 5, 6
    BAG_HOUSE_BANK_FOUR, BAG_HOUSE_BANK_FIVE, BAG_HOUSE_BANK_SIX = 7, 8, 9
    BAG_HOUSE_BANK_SEVEN, BAG_HOUSE_BANK_EIGHT, BAG_HOUSE_BANK_NINE, BAG_HOUSE_BANK_TEN = 10, 11, 12, 13
    BAG_GUILDBANK, BAG_VIRTUAL, BAG_FURNITURE_VAULT = 14, 15, 16
    MOUSE_CONTENT_EMPTY, MOUSE_CONTENT_INVENTORY_ITEM = 0, 1
    local env = {
        bags = {}, callbacks = {}, messages = {}, warnings = {}, calls = {},
        bankOpen = true, guildOpen = false, bank = BAG_BANK,
        cursor = MOUSE_CONTENT_EMPTY, placement = "full", refreshes = 0, capacityClears = 0,
    }
    for bag = 1, 16 do env.bags[bag] = {} end
    env.profile = { trackedRules = { group = {} } }
    env.rule = { transferEnabled = true, patterns = { "test" }, display = { isHidden = true } }
    env.profileNow = env.profile
    function env.put(bag, slot, count, link, unique)
        env.bags[bag][slot] = {
            bagId = bag, slotIndex = slot, itemId = 100, link = link or "variant-a",
            count = count, unique = unique or tostring(bag) .. ":" .. tostring(slot),
        }
    end
    function env.step()
        local callback = table.remove(env.callbacks, 1)
        assert(callback, "Expected scheduled callback")
        callback()
    end
    function env.drain()
        local iterations = 0
        while #env.callbacks > 0 do
            iterations = iterations + 1
            assert(iterations < 300, "Unexpected callback loop")
            env.step()
        end
    end
    local function item(bag, slot) return env.bags[bag][slot] end
    InventoryCompanion = {
        accountWide = { bankItemDelay = 20, houseBankNames = {}, autoMergeChests = false },
        preLoadedRulesets = {},
        Utils = {
            UserMessage = function(message) env.messages[#env.messages + 1] = message end,
            UserWarning = function(message) env.warnings[#env.warnings + 1] = message end,
            UserError = function(message) error(message) end,
            DebugMessage = function() end,
        },
        GetSettingsProfile = function() return env.profileNow end,
        GetRuntimeRules = function() return env.rules or { group = env.rule } end,
        ItemMatchesRuntimeRule = function(link, rule, bag, slot)
            assert(rule == env.rule and bag and slot ~= nil, "Matcher needs runtime rule and slot")
            return link ~= "nonmatch"
        end,
        Scanning = {
            GetBagContents = function(bags)
                local result = {}
                for _, bag in ipairs(bags) do
                    for slot = 0, 9 do
                        local entry = item(bag, slot)
                        if entry then result[#result + 1] = entry end
                    end
                end
                return result
            end,
        },
        RefreshItemTransfersPanel = function() env.refreshes = env.refreshes + 1 end,
        ClearPendingCapacityNotifications = function()
            assert(env.addon.IsItemTransferNotificationSuppressed(), "Quiet before clearing pending notices")
            env.capacityClears = env.capacityClears + 1
        end,
    }
    IsBankOpen = function() return env.bankOpen end
    IsGuildBankOpen = function() return env.guildOpen end
    GetBankingBag = function() return env.bank end
    IsHouseBankBag = function(bag) return bag >= 4 and bag <= 13 end
    IsItemStolen = function(bag, slot) return item(bag, slot).stolen == true end
    GetItemId = function(bag, slot) local entry = item(bag, slot); return entry and entry.itemId end
    GetItemLink = function(bag, slot) local entry = item(bag, slot); return entry and entry.link or "" end
    GetItemInfo = function(bag, slot) local entry = item(bag, slot); return nil, entry and entry.count or 0 end
    GetItemUniqueId = function(bag, slot) return item(bag, slot).unique end
    Id64ToString = function(id) return id end
    GetCursorContentType = function() return env.cursor end
    GetCursorBagId = function() return env.cursorBag end
    GetCursorSlotIndex = function() return env.cursorSlot end
    ClearCursor = function()
        env.cleared = (env.cleared or 0) + 1
        if env.clearFails then return false end
        env.cursor = MOUSE_CONTENT_EMPTY
        return true
    end
    zo_callLater = function(callback, delay)
        env.callbacks[#env.callbacks + 1] = callback
        assert(delay >= 0)
    end
    CallSecureProtected = function(name, ...)
        local args = { ... }
        env.calls[#env.calls + 1] = { name, ... }
        if name == "PickupInventoryItem" then
            if env.pickup == "reject" then return false end
            env.cursor = MOUSE_CONTENT_INVENTORY_ITEM
            env.cursorBag, env.cursorSlot = args[1], args[2]
            if env.pickup == "other" then env.cursorSlot = 9 end
            return true
        end
        if name == "PlaceInTransfer" then
            if env.placement == "reject" then return false end
            if env.placement == "other" then env.cursorSlot = 9; return true end
            local source = item(env.cursorBag, env.cursorSlot)
            local quantity = env.placement == "partial" and 2 or source.count
            if env.placement ~= "unknown" then
                local target = args[1]
                local targetSlot = 0
                while item(target, targetSlot) do targetSlot = targetSlot + 1 end
                env.put(target, targetSlot, quantity,
                    env.placement == "wrongVariant" and "variant-b" or source.link, "destination")
                source.count = source.count - quantity
                if source.count == 0 then env.bags[env.cursorBag][env.cursorSlot] = nil end
            end
            env.cursor = MOUSE_CONTENT_EMPTY
            return true
        end
        error("Unexpected protected call " .. name)
    end
    assert(loadstring(BankTransfersSource, "Banking\\BankTransfers.lua"))()
    env.addon = InventoryCompanion
    env.context = function() return env.addon.GetItemTransferContext() end
    env.queue = function(direction)
        return env.addon.QueueGroupItemTransfers(env.profile, "group", direction or "deposit", env.context())
    end
    return env
end

function GetGroupTransferTests()
    return {
        {
            name = "Group candidates count quantities and ignore visibility",
            run = function()
                local e = CreateGroupTransferEnvironment()
                e.put(BAG_BACKPACK, 0, 10)
                e.put(BAG_BACKPACK, 1, 5)
                e.put(BAG_BACKPACK, 2, 7, "nonmatch")
                e.put(BAG_BACKPACK, 3, 9); e.bags[BAG_BACKPACK][3].stolen = true
                local list, count = e.addon.CollectGroupTransferCandidates(e.profile, "group", "deposit", e.context())
                assert(#list == 2 and count == 15 and list[1].uniqueId == "1:0")
                e.rule.transferEnabled = false
                list, count = e.addon.CollectGroupTransferCandidates(e.profile, "group", "deposit", e.context())
                assert(#list == 0 and count == 0)
                assert(not e.queue() and e.capacityClears == 0)
                assert(not e.addon.IsItemTransferNotificationSuppressed())
            end,
        },
        {
            name = "Group transfers confirm whole stacks and success without visible panel",
            run = function()
                local e = CreateGroupTransferEnvironment()
                e.put(BAG_BACKPACK, 0, 10); e.put(BAG_BACKPACK, 1, 5)
                assert(e.queue())
                assert(e.addon.IsItemTransferNotificationSuppressed() and e.capacityClears == 1)
                local progress = e.addon.GetGroupItemTransferProgress()
                assert(progress.totalCount == 15 and progress.profile == e.profile)
                assert(not e.addon.IsCraftedItemTransferRunning())
                e.drain()
                assert(not e.addon.IsGroupItemTransferRunning())
                assert(e.addon.GetGroupItemTransferProgress() == nil)
                assert(#e.messages == 0 and not e.addon.IsItemTransferNotificationSuppressed())
                assert(e.bags[BAG_BANK][0].count == 10 and e.bags[BAG_BANK][1].count == 5)
                assert(next(e.bags[BAG_BACKPACK]) == nil)
                assert(#e.warnings == 0 and e.refreshes > 0)
            end,
        },
        {
            name = "Group rejects clear owned cursor and issue one summary",
            run = function()
                local e = CreateGroupTransferEnvironment()
                e.put(BAG_BACKPACK, 0, 5); e.put(BAG_BACKPACK, 1, 4)
                e.placement = "reject"
                e.queue(); e.drain()
                assert(e.cleared == 2 and #e.messages == 0 and #e.warnings == 1)
                assert(e.warnings[1]:find("0 of 9", 1, true))
                assert(not e.addon.IsItemTransferNotificationSuppressed())
            end,
        },
        {
            name = "Group partial and uncertain results stop pending work",
            run = function()
                for _, mode in ipairs({ "partial", "unknown" }) do
                    local e = CreateGroupTransferEnvironment()
                    e.put(BAG_BACKPACK, 0, 5); e.put(BAG_BACKPACK, 1, 4)
                    e.placement = mode
                    e.queue(); e.drain()
                    assert(#e.calls == 2 and #e.warnings == 1)
                    assert(#e.messages == 0 and not e.addon.IsItemTransferNotificationSuppressed())
                    if mode == "partial" then
                        assert(e.warnings[1]:find("2 of 9", 1, true))
                    else
                        assert(#e.messages == 0 and e.warnings[1]:find("unconfirmed", 1, true))
                    end
                end
            end,
        },
        {
            name = "Group requires destination increase of the exact variant",
            run = function()
                local e = CreateGroupTransferEnvironment()
                e.put(BAG_BACKPACK, 0, 5)
                e.placement = "wrongVariant"
                e.queue(); e.drain()
                assert(#e.messages == 0 and #e.warnings == 1)
                assert(e.warnings[1]:find("unconfirmed", 1, true))
            end,
        },
        {
            name = "Group never clears or places unrelated cursor contents",
            run = function()
                for _, mode in ipairs({ "busy", "pickup", "placement" }) do
                    local e = CreateGroupTransferEnvironment()
                    e.put(BAG_BACKPACK, 0, 5)
                    if mode == "busy" then e.cursor = 8 end
                    if mode == "pickup" then e.pickup = "other" end
                    if mode == "placement" then e.placement = "other" end
                    e.queue(); e.drain()
                    assert(not e.cleared and #e.warnings == 1)
                    assert(#e.calls == (mode == "busy" and 0 or mode == "pickup" and 1 or 2))
                end
            end,
        },
        {
            name = "Group stops when a rejected cursor cannot be returned",
            run = function()
                local e = CreateGroupTransferEnvironment()
                e.put(BAG_BACKPACK, 0, 5); e.put(BAG_BACKPACK, 1, 4)
                e.placement = "reject"; e.clearFails = true
                e.queue(); e.drain()
                assert(#e.calls == 2 and e.cleared == 1 and #e.warnings == 1)
                assert(e.warnings[1]:find("could not return", 1, true))
            end,
        },
        {
            name = "Group validates slot identity and membership before each move",
            run = function()
                for _, change in ipairs({ "identity", "link", "count", "profile", "disabled", "deleted",
                    "membership", "filter", "filterParameter" }) do
                    local e = CreateGroupTransferEnvironment()
                    if change == "filter" or change == "filterParameter" then
                        e.rule.itemFilters = { include = { { id = "craftedByCharacter", characterName = "Crafter" } },
                            exclude = {} }
                    end
                    e.put(BAG_BACKPACK, 0, 5); e.put(BAG_BACKPACK, 1, 4)
                    e.queue(); e.step()
                    if change == "identity" then e.bags[BAG_BACKPACK][1].unique = "replacement"
                    elseif change == "link" then e.bags[BAG_BACKPACK][1].link = "other"
                    elseif change == "count" then e.bags[BAG_BACKPACK][1].count = 3
                    elseif change == "profile" then e.profileNow = { trackedRules = {} }
                    elseif change == "disabled" then e.rule.transferEnabled = false
                    elseif change == "deleted" then e.rules = {}
                    elseif change == "filter" then e.rule.itemFilters.include[1].id = "stolen"
                    elseif change == "filterParameter" then e.rule.itemFilters.include[1].characterName = "Other"
                    else e.rule.patterns[1] = "changed" end
                    e.drain()
                    assert(#e.calls == 2 and #e.warnings == 1, change)
                    assert(#e.messages == 0 and e.warnings[1]:find("5 of 9", 1, true), change)
                end
            end,
        },
        {
            name = "Group uses exact chest context and excludes guild and virtual bags",
            run = function()
                local e = CreateGroupTransferEnvironment()
                e.bank = BAG_HOUSE_BANK_TWO
                e.put(BAG_HOUSE_BANK_ONE, 0, 7)
                e.put(BAG_HOUSE_BANK_TWO, 0, 3)
                local context = e.context()
                assert(context.key == "houseBank" and context.bagId == BAG_HOUSE_BANK_TWO)
                local list, total = e.addon.CollectGroupTransferCandidates(e.profile, "group", "withdraw", context)
                assert(#list == 1 and total == 3 and list[1].sourceBag == BAG_HOUSE_BANK_TWO)
                assert(e.queue("withdraw")); e.bank = BAG_HOUSE_BANK_ONE; e.drain()
                assert(#e.calls == 2 and #e.warnings == 1 and #e.messages == 0)
                e.guildOpen = true; assert(e.context() == nil)
                e.guildOpen = false; e.bank = BAG_FURNITURE_VAULT; assert(e.context() == nil)
            end,
        },
        {
            name = "Group withdrawal includes both normal-bank bags",
            run = function()
                local e = CreateGroupTransferEnvironment()
                e.put(BAG_BANK, 0, 2)
                e.put(BAG_SUBSCRIBER_BANK, 1, 3)
                local list, total = e.addon.CollectGroupTransferCandidates(e.profile, "group", "withdraw", e.context())
                assert(#list == 2 and total == 5)
                e.queue("withdraw"); e.drain()
                assert(#e.messages == 0 and #e.warnings == 0)
                assert(e.bags[BAG_BACKPACK][0].count == 2 and e.bags[BAG_BACKPACK][1].count == 3)
            end,
        },
        {
            name = "Chest merge shared work retains existing notifications",
            run = function()
                local e = CreateGroupTransferEnvironment()
                e.bank = BAG_HOUSE_BANK_ONE
                e.addon.accountWide.autoMergeChests = true
                e.put(BAG_BACKPACK, 0, 3)
                e.put(BAG_HOUSE_BANK_ONE, 0, 4)
                e.bags[BAG_BACKPACK][0].maxCount = 10
                e.bags[BAG_HOUSE_BANK_ONE][0].maxCount = 10
                GetCollectibleForHouseBankBag = function() return 0 end
                GetItemLinkName = function() return "Test" end
                d = function() end
                e.addon.OnBankOpened(0, BAG_HOUSE_BANK_ONE)
                assert(e.addon.IsSharedTransferWorkRunning())
                assert(not e.addon.IsCraftedItemTransferRunning())
                assert(not e.addon.IsItemTransferNotificationSuppressed() and e.capacityClears == 0)
                assert(#e.messages == 1, "Chest merging keeps its existing instruction message")
                e.drain()
                assert(not e.addon.IsSharedTransferWorkRunning())
                assert(next(e.bags[BAG_BACKPACK]) == nil and e.bags[BAG_HOUSE_BANK_ONE][1].count == 3)
            end,
        },
        {
            name = "Group cancellation and shared crafted exclusion",
            run = function()
                local e = CreateGroupTransferEnvironment()
                e.put(BAG_BACKPACK, 0, 5); e.put(BAG_BACKPACK, 1, 4)
                e.queue()
                assert(not e.queue())
                assert(e.capacityClears == 1)
                e.addon.CancelGroupItemTransfers("cancelled")
                e.addon.CancelGroupItemTransfers("cancelled")
                assert(e.addon.IsItemTransferNotificationSuppressed(), "Pending confirmation remains quiet")
                e.drain()
                assert(#e.calls == 2 and #e.messages == 0 and #e.warnings == 2)
                assert(not e.addon.IsGroupItemTransferRunning())
                assert(not e.addon.IsItemTransferNotificationSuppressed())
                e.addon.TargetItems = { Test = true }
                GetUnitName = function() return "player" end
                GetBagSize = function() return 1 end
                GetItemName = function() return "Test" end
                GetItemCreatorName = function() return "player" end
                zo_strformat = function(_, name) return name end
                SI_TOOLTIP_ITEM_NAME = 1
                e.put(BAG_BACKPACK, 0, 5)
                e.addon.QueueCraftedItemTransfers({ BAG_BACKPACK }, BAG_BANK)
                assert(e.addon.IsSharedTransferWorkRunning())
                assert(e.addon.IsCraftedItemTransferRunning())
                assert(e.addon.IsItemTransferNotificationSuppressed() and e.capacityClears == 2)
                assert(not e.queue())
                e.addon.CancelSharedTransferWork()
                assert(not e.addon.IsCraftedItemTransferRunning())
                assert(not e.addon.IsItemTransferNotificationSuppressed())
                e.drain()
                e.put(BAG_BACKPACK, 0, 5)
                e.addon.QueueCraftedItemTransfers({ BAG_BACKPACK }, BAG_BANK)
                assert(e.addon.IsCraftedItemTransferRunning())
                assert(e.addon.IsItemTransferNotificationSuppressed() and e.capacityClears == 3)
                e.drain()
                assert(not e.addon.IsCraftedItemTransferRunning())
                assert(not e.addon.IsItemTransferNotificationSuppressed())
                e.put(BAG_BACKPACK, 0, 5)
                e.addon.QueueCraftedItemTransfers({ BAG_BACKPACK }, BAG_BANK)
                e.bankOpen = false
                assert(not e.addon.IsCraftedItemTransferRunning())
                assert(not e.addon.IsItemTransferNotificationSuppressed())
                assert(not e.addon.IsSharedTransferWorkRunning())
                e.drain()
            end,
        },
    }
end
