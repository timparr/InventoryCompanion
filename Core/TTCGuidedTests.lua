local this = InventoryCompanion
local guide = {}
this.TTCGuidedTests = guide

local active, finished, confirmed, confirmationRegistered
local choices = { "suggested", "suggestedUpper", "minimum", "maximum", "average", "saleAverage" }
local fields = { suggested = "SuggestedPrice", suggestedUpper = "SuggestedPrice",
    minimum = "Min", maximum = "Max", average = "Avg", saleAverage = "SaleAvg" }

local function Say(message)
    this.Utils.UserMessage("[TTC checks] " .. message, "[TTC checks] " .. message)
end

local function Record(work, result, detail)
    work.lines[#work.lines + 1] = result .. " " .. detail
end

local function Recovery(work)
    local settings = work.settings
    if settings == nil then return "No test changes requested." end
    local text = string.format("Original TTC price=%s, Trash=%d, Valuable=%d, Jackpot=%d; state=%s, mode=%s.",
        settings.priceChoice, settings.trashMaximum, settings.treasureMinimum, settings.jackpotMinimum,
        settings.state, tostring(work.view))
    if work.move then
        text = text .. string.format(" Restore %s to backpack total %d and Craft Bag total %d.",
            work.move.link, work.move.bagCount, work.move.craftCount)
    end
    return text
end

local function Publish(work, message)
    Record(work, "NEXT", message)
    local report, reason = this.DiagnosticLog.RecordTestReport(work.lines)
    assert(report, "Guided TTC report could not be saved: " .. tostring(reason))
    Say(message)
    d("[TTC checks] Report #" .. report.sequence .. ". /icttcguide cancel stops; /ictest runs normal tests."
        .. " Progress is memory-only: finish or cancel before /reloadui. " .. Recovery(work))
end

local function Next(work, phase, message)
    work.phase = phase
    Publish(work, message)
end

local function Equal(actual, expected, message)
    assert(actual == expected, message .. ": expected " .. tostring(expected) .. ", got " .. tostring(actual))
end

local function Same(left, right)
    if type(left) ~= type(right) then return false end
    if type(left) ~= "table" then return left == right end
    for key, value in pairs(left) do if not Same(value, right[key]) then return false end end
    for key in pairs(right) do if left[key] == nil then return false end end
    return true
end

local function Number(value)
    return type(value) == "number" and value == value and value >= 0 and value < math.huge
end

local function UnitPrice(link, cache)
    local cached = cache[link]
    if cached == false then return nil end
    if cached then return cached.value, cached.preferred end
    local price = TamrielTradeCentrePrice:GetPriceInfo(link)
    assert(price == nil or type(price) == "table", "TTC returned a malformed price record")
    if price == nil then cache[link] = false; return nil end
    local choice = this.accountWide.ttcIntegration.priceChoice
    local preferred = price[assert(fields[choice], "Unknown price choice")]
    local result, usedPreferred
    if Number(preferred) then
        result = choice == "suggestedUpper" and preferred * 1.25 or preferred
        usedPreferred = true
    elseif Number(price.Avg) then
        result = price.Avg
    end
    if result == nil then cache[link] = false
    else cache[link] = { value = result, preferred = usedPreferred == true } end
    return result, usedPreferred == true
end

local function ExpectedBand(value)
    if value == nil then return "noData" end
    local settings = this.accountWide.ttcIntegration
    if value >= settings.jackpotMinimum then return "jackpot" end
    if value <= settings.trashMaximum then return "trash" end
    if value >= settings.treasureMinimum then return "treasure" end
    local ratio, count = settings.treasureMinimum / math.max(settings.trashMaximum, 1), 0
    while ratio >= 10 do ratio, count = ratio / 10, count + 1 end
    count = math.max(1, count)
    local band = 1
    for index = 1, count - 1 do
        local boundary = (settings.trashMaximum + 1)
            * ((settings.treasureMinimum + 1) / (settings.trashMaximum + 1)) ^ (index / count) - 1
        if value >= math.floor(boundary + 0.5) then band = band + 1 end
    end
    return "middle:" .. band
end

local function Value(item, prices)
    assert(Number(item.count) and item.count > 0 and item.count % 1 == 0, "Invalid scanned quantity")
    assert(Number(item.maxCount) and item.maxCount > 0 and item.maxCount % 1 == 0, "Invalid scanned maximum")
    local unit, preferred = UnitPrice(item.link, prices)
    return unit and unit * math.min(item.count, item.maxCount) or nil, unit, preferred
end

local function InventoryItems(bank)
    local bags = { BAG_BACKPACK, BAG_VIRTUAL }
    if bank then bags[#bags + 1], bags[#bags + 2] = BAG_BANK, BAG_SUBSCRIBER_BANK end
    return this.InventoryScanner.GetBagContents(bags)
end

local function PlainName(name)
    assert(type(name) == "string", "AutoCategory category name is unavailable")
    return name:gsub("|c%x%x%x%x%x%x", ""):gsub("|r", "")
end

local function Scan(work, bank, categories)
    local items, prices, bySlot, coverage = InventoryItems(bank), {}, {}, {}
    local oversized, nonStandard = 0, 0
    local evidence = { priced = 0, preferred = 0, rows = {} }
    local categoryNames = {}
    if categories then
        assert(type(AutoCategory.MatchCategoryRules) == "function", "AutoCategory matching API is unavailable")
        for _, group in ipairs(this.AutoCategoryIntegration.BuildTTCViewGroups()) do
            categoryNames[group.key] = group.rule.displayName
        end
    end
    for _, item in ipairs(items) do
        local value, unit, preferred = Value(item, prices)
        if value ~= nil then evidence.priced = evidence.priced + 1 end
        if preferred then evidence.preferred = evidence.preferred + 1 end
        local expected = ExpectedBand(value)
        local actual, state = this.TamrielTradeCentre.GetSlotValue(item.link, item.bagId, item.slotIndex)
        Equal(state, value == nil and "noData" or "value", "Slot price state")
        Equal(actual, value, "Independent capped slot valuation for " .. item.link)
        Equal(this.TamrielTradeCentre.ClassifyItem(item.link, item.bagId, item.slotIndex), expected,
            "Independent band for " .. item.link)
        local facts = this.ItemFilters.NewFacts(item.link, item.bagId, item.slotIndex)
        for id, band in pairs({ ttcTrash = "trash", ttcTreasure = "treasure",
            ttcJackpot = "jackpot", ttcUnknown = "noData" }) do
            Equal(this.ItemFilters.Evaluate({ id = id }, facts), expected == band, "Group filter " .. id)
        end
        local rule = { compiledPatterns = {}, compiledExcludedPatterns = {}, itemFilters = {
            include = { { id = "ttcTreasure" }, { id = "ttcJackpot" } }, exclude = {},
        } }
        Equal(this.ItemMatchesCompiledRule(item.link, rule, item.bagId, item.slotIndex, nil, facts),
            expected == "treasure" or expected == "jackpot", "Valuable/Jackpot Include OR")
        rule.itemFilters.exclude = { { id = "ttcJackpot" } }
        Equal(this.ItemMatchesCompiledRule(item.link, rule, item.bagId, item.slotIndex, nil, facts),
            expected == "treasure", "Jackpot Exclude veto")
        local expectedName
        if categories then
            local suffix = expected == "noData" and "no_data" or expected:gsub(":", "_")
            expectedName = assert(categoryNames["__ic_ttc_view_" .. suffix], "Missing temporary category")
            local matched, name = AutoCategory:MatchCategoryRules(item.bagId, item.slotIndex)
            assert(matched, "AutoCategory did not match " .. item.link)
            Equal(PlainName(name), expectedName, "AutoCategory API category for " .. item.link)
        end
        bySlot[item.bagId .. ":" .. item.slotIndex] = { item = item, name = expectedName }
        if coverage[expected] == nil then
            Record(work, "SAMPLE", string.format("%s bag=%d slot=%d quantity=%d maximum=%d unit=%s value=%s band=%s",
                item.link, item.bagId, item.slotIndex, item.count, item.maxCount,
                tostring(unit), tostring(value), expected))
        end
        coverage[expected] = (coverage[expected] or 0) + 1
        if item.count > item.maxCount and value ~= nil then oversized = oversized + 1 end
        if item.maxCount ~= 200 and value ~= nil then nonStandard = nonStandard + 1 end
    end
    assert(#items > 0, "No accessible occupied slots to test")
    Record(work, "PASS", string.format("Checks 3/7: %d occupied slots (%d priced); independent price/no-data states, bands, filters and Include/Exclude%s.",
        #items, evidence.priced, categories and "; AutoCategory API categories" or ""))
    for _, band in ipairs({ "trash", "treasure", "jackpot", "noData" }) do
        Record(work, coverage[band] and "INFO" or "PENDING",
            band .. " real-item examples=" .. tostring(coverage[band] or 0))
    end
    Record(work, oversized > 0 and "INFO" or "PENDING", "Priced oversized holdings checked=" .. oversized)
    Record(work, nonStandard > 0 and "INFO" or "PENDING", "Priced non-200 maximum slots checked=" .. nonStandard)
    if categories then
        local rows, missingIdentity = 0, 0
        local inventoryTypes = bank and { INVENTORY_BACKPACK, INVENTORY_BANK } or { INVENTORY_BACKPACK, INVENTORY_CRAFT_BAG }
        for _, inventoryType in ipairs(inventoryTypes) do
            local inventory = PLAYER_INVENTORY.inventories[inventoryType]
            if inventory and inventory.listView and not inventory.listView:IsHidden() then
                for _, row in ipairs(ZO_ScrollList_GetDataList(inventory.listView)) do
                    local data = row.data
                    local expected = data and bySlot[tostring(data.bagId) .. ":" .. tostring(data.slotIndex)]
                    if expected then
                        local link = data.itemLink or data.lnk
                        if type(link) == "string" and link ~= "" then
                            Equal(link, expected.item.link, "Inventory row item identity")
                            Equal(PlainName(data.AC_categoryName), expected.name, "Displayed inventory row category")
                            rows = rows + 1
                            evidence.rows[tostring(data.bagId) .. ":" .. tostring(data.slotIndex)] = true
                        else missingIdentity = missingIdentity + 1 end
                    end
                end
            end
        end
        Record(work, rows > 0 and "PASS" or "PENDING",
            "Check 5 row DATA: " .. rows .. " populated active-list rows checked; not proof of rendered headings.")
        if missingIdentity > 0 then
            Record(work, "PENDING", "Check 5 row DATA: " .. missingIdentity .. " rows lack verifiable item identity.")
        end
    end
    return items, evidence
end

local function InventoryReady(work)
    if IsBankOpen() or not INVENTORY_FRAGMENT:IsShowing() then
        if IsBankOpen() then EndInteraction(INTERACTION_BANK) end
        SCENE_MANAGER:Show("inventory")
        Publish(work, "Opening inventory automatically. Inspect the TTC headings once it is visible, then press Debug.")
        return false
    end
    return true
end

local function Totals(link)
    local bag, craft = 0, 0
    for _, item in ipairs(InventoryItems(false)) do
        if item.link == link then
            if item.bagId == BAG_BACKPACK then bag = bag + item.count else craft = craft + item.count end
        end
    end
    return bag, craft
end

local function SelectMove(work, items)
    if GetCursorContentType() ~= MOUSE_CONTENT_EMPTY then
        Record(work, "PENDING", "Quantity-change move: another item is on the cursor.")
        return nil
    end
    if not HasCraftBagAccess() then
        Record(work, "PENDING", "Quantity-change move: Craft Bag access is unavailable.")
        return nil
    end
    if GetNumBagFreeSlots(BAG_BACKPACK) < 1 then
        Record(work, "PENDING", "Quantity-change move: no free backpack slot.")
        return nil
    end
    local prices, candidate, backpackTotals, craftTotals = {}, nil, {}, {}
    for _, item in ipairs(items) do
        local totals = item.bagId == BAG_BACKPACK and backpackTotals or craftTotals
        totals[item.link] = (totals[item.link] or 0) + item.count
    end
    for _, item in ipairs(items) do
        local data = item.bagId == BAG_VIRTUAL
            and SHARED_INVENTORY:GenerateSingleSlotData(item.bagId, item.slotIndex)
        if data and not data.isGemmable and item.count > 1
            and IsItemPlayerLocked(item.bagId, item.slotIndex) == false
            and not IsItemStolen(item.bagId, item.slotIndex) then
            local value, unit = Value(item, prices)
            local bagCount, craftCount = backpackTotals[item.link] or 0, craftTotals[item.link]
            if unit and unit > 0 and bagCount == 0 and ExpectedBand(unit) ~= ExpectedBand(value) then
                if candidate == nil or unit < candidate.unit then
                    candidate = { link = item.link, unit = unit, bagCount = bagCount, craftCount = craftCount,
                        sourceSlot = item.slotIndex }
                end
            end
        end
    end
    if candidate == nil then Record(work, "PENDING", "No safe Craft Bag item with a different one-item band and no backpack stack.") end
    return candidate
end

local function SetThresholds(settings)
    local adapter = this.TamrielTradeCentre
    assert(adapter.SetThreshold("trashMaximum", settings.trashMaximum))
    assert(adapter.SetThreshold("treasureMinimum", settings.treasureMinimum))
    assert(adapter.SetThreshold("jackpotMinimum", settings.jackpotMinimum))
end

local function Restore(work)
    if work.settings == nil then return end
    assert(this.GetAutoCategoryProfile() == work.profile, "Profile changed; cannot safely restore test settings")
    this.AutoCategoryIntegration.SetTTCViewEnabled(false)
    SetThresholds(work.settings)
    this.TamrielTradeCentre.SetPriceChoice(work.settings.priceChoice)
    if this.accountWide.ttcIntegration.state == "suspended" then this.TamrielTradeCentre.Resume() end
    Equal(Same(this.accountWide.ttcIntegration, work.settings), true, "Original TTC settings restored")
    Equal(Same(work.order, work.profile.autoCategoryOrder), true, "Normal AutoCategory order restored")
    Equal(Same(work.rules, work.profile.trackedRules), true, "Normal group rules unchanged")
    this.AutoCategoryIntegration.SetTTCViewEnabled(work.view)
    Record(work, "PASS", "Original TTC settings and mode restored automatically.")
end

local function SettingsChecks(work)
    local adapter, settings = this.TamrielTradeCentre, this.accountWide.ttcIntegration
    for _, choice in ipairs(choices) do
        adapter.SetPriceChoice(choice)
        Equal(settings.priceChoice, choice, "Selected price choice")
        local _, evidence = Scan(work, false, false)
        if evidence.preferred > 0 then
            Record(work, "PASS", "Check 7 price choice " .. choice .. " exercised preferred prices against independent TTC records.")
        else
            if evidence.priced > 0 then
                Record(work, "PASS", "Check 7 Average fallback for " .. choice .. " against independent TTC records.")
            end
            Record(work, "PENDING", "Check 7 price choice " .. choice .. ": no usable preferred-price samples.")
        end
    end
    adapter.SetPriceChoice(work.settings.priceChoice)
    assert(adapter.SetThreshold("jackpotMinimum", 2))
    Equal(settings.treasureMinimum, 1, "Lowering Jackpot adjusts Valuable")
    Equal(settings.trashMaximum, 0, "Lowering Jackpot keeps Trash below Valuable")
    assert(adapter.SetThreshold("trashMaximum", 2))
    Equal(settings.treasureMinimum, 3, "Raising Trash adjusts Valuable")
    Equal(settings.jackpotMinimum, 4, "Raising Trash adjusts Jackpot")
    Equal(adapter.SetThreshold("trashMaximum", "not-a-number"), false, "Invalid threshold rejected")
    Equal(settings.trashMaximum, 2, "Invalid edit retains Trash")
    Equal(settings.treasureMinimum, 3, "Invalid edit preserves Valuable")
    Equal(settings.jackpotMinimum, 4, "Invalid edit preserves Jackpot")
    Record(work, "PASS", "Check 2 API: threshold crossings 0/1/2 and 2/3/4; invalid input rejected without mutation.")
    adapter.Suspend()
    assert(adapter.GetConditionsInactiveReason({ include = { { id = "ttcTrash" } }, exclude = {} }),
        "TTC filters did not become inactive")
    adapter.Resume()
    Equal(adapter.GetConditionsInactiveReason({ include = { { id = "ttcTrash" } }, exclude = {} }), nil,
        "TTC conditions active after Resume")
    Record(work, "PASS", "Check 7: Suspend/Resume exercised automatically.")
    Restore(work)
end

local function NormalView(work)
    Restore(work)
    this.AutoCategoryIntegration.SetTTCViewEnabled(false)
    Next(work, "normal", "Original settings restored; TTC mode switched off automatically. Inspect the normal category headings, then press Debug.")
end

local Finish, Move

local function Fail(work, failure)
    active, finished = nil, true
    Record(work, "FAIL", failure)
    local restored, restoreFailure = pcall(function() Restore(work) end)
    if not restored then Record(work, "FAIL", "Automatic restoration: " .. tostring(restoreFailure)) end
    local message = "STOP: guided check failed. " .. Recovery(work)
    Record(work, "RECOVERY", message)
    local report, reason = this.DiagnosticLog.RecordTestReport(work.lines)
    Say(message)
    if not report then
        this.Utils.UserError("Guided TTC failure report could not be saved: " .. tostring(reason),
            "TTC report save failed")
    end
    if not restored then this.Utils.UserError("Automatic TTC restoration failed: " .. tostring(restoreFailure)) end
    this.Utils.UserError(failure, "TTC guided check failed")
    if restored and report and work.phase ~= "moving" and not work.cleanupAttempted then
        work.failed, work.cancelled, work.cleanupAttempted = true, true, true
        local cleaned, cleanupFailure = pcall(function()
            if work.move then
                local bag, craft = Totals(work.move.link)
                if bag == work.move.bagCount + 1 and craft == work.move.craftCount - 1 then
                    active, finished = work, false
                    Move(work, true)
                    return
                end
            end
            Finish(work)
        end)
        if not cleaned then
            active, finished = nil, true
            Record(work, "FAIL", "Automatic cleanup: " .. tostring(cleanupFailure))
            local cleanupReport, cleanupReason = this.DiagnosticLog.RecordTestReport(work.lines)
            if not cleanupReport then
                this.Utils.UserError("TTC cleanup report save failed: " .. tostring(cleanupReason))
            end
            this.Utils.UserError("Automatic TTC cleanup failed: " .. tostring(cleanupFailure))
        end
    end
end

Finish = function(work)
    if work.move then
        local bag, craft = Totals(work.move.link)
        Equal(bag, work.move.bagCount, "Original backpack quantity restored")
        Equal(craft, work.move.craftCount, "Original Craft Bag quantity restored")
    end
    Restore(work)
    Publish(work, work.failed and "Stopped after failure; settings/items restored. Saving the report automatically."
        or work.cancelled and "Cancelled; settings/items restored. Saving the report automatically."
        or "Guided checks finished; settings/items restored. Saving the report automatically.")
    active, finished = nil, true
    zo_callLater(function()
        if active == nil and finished then ReloadUI() end
    end, 2000)
end

Move = function(work, returning)
    assert(not this.IsItemTransferWorkBusy(), "Another inventory transfer is in progress")
    assert(GetCursorContentType() == MOUSE_CONTENT_EMPTY, "Another item is on the cursor")
    assert(not IsBankOpen() and not IsGuildBankOpen() and HasCraftBagAccess(),
        "Craft Bag transfer context is unavailable")
    local bag, craft = Totals(work.move.link)
    local before = returning and 1 or 0
    Equal(bag, work.move.bagCount + before, "Move source backpack total")
    Equal(craft, work.move.craftCount - before, "Move source Craft Bag total")
    local source
    for _, item in ipairs(InventoryItems(false)) do
        if item.link == work.move.link and item.bagId == (returning and BAG_BACKPACK or BAG_VIRTUAL) then
            assert(source == nil, "Ambiguous move source")
            source = item
        end
    end
    assert(source and IsItemPlayerLocked(source.bagId, source.slotIndex) == false,
        "Move source changed or became locked")
    assert(not IsItemStolen(source.bagId, source.slotIndex), "Move source became stolen")
    if returning then
        assert(source.count == 1 and CanItemBeVirtual(source.bagId, source.slotIndex), "Unsafe Craft Bag return")
        local data = SHARED_INVENTORY:GenerateSingleSlotData(source.bagId, source.slotIndex)
        assert(data and not data.isGemmable, "Craft Bag return needs separate item confirmation")
    else
        assert(GetNumBagFreeSlots(BAG_BACKPACK) > 0, "Backpack filled before the move")
    end
    work.phase = "moving"
    Publish(work, (returning and "Automatically returning 1 " or "Automatically withdrawing 1 ") .. work.move.link
        .. "; waiting for the inventory update.")
    if returning then
        this.StowContextItem(source.slotIndex, 1, source.count, source.link)
    else
        this.TransferContextItem(source.bagId, source.slotIndex, 1, source.count, source.link)
    end
    local function Poll(attempt)
        if active ~= work then return end
        local ok, failure = xpcall(function()
            local currentBag, currentCraft = Totals(work.move.link)
            local delta = returning and 0 or 1
            assert(this.GetAutoCategoryProfile() == work.profile, "Profile changed during automatic move")
            local busy = this.IsItemTransferWorkBusy()
            if currentBag == work.move.bagCount + delta and currentCraft == work.move.craftCount - delta and not busy then
                if work.cancelled then
                    if returning then Finish(work) else Move(work, true) end
                else
                    Next(work, returning and "replace" or "withdraw",
                        "One-item move settled. Inspect the affected inventory category, then press Debug if correct; otherwise stop.")
                end
            else
                local idleAttempts = busy and 0 or attempt + 1
                assert(idleAttempts < 20, "Automatic item move did not settle; no retry was sent. " .. Recovery(work))
                zo_callLater(function() Poll(idleAttempts) end, 200)
            end
        end, function(err) return debug.traceback(tostring(err), 2) end)
        if not ok then Fail(work, failure) end
    end
    zo_callLater(function() Poll(1) end, 200)
end

local function Start(work)
    work.profile = this.GetAutoCategoryProfile()
    work.settings = this.CopySavedValue(this.accountWide.ttcIntegration)
    work.view = this.AutoCategoryIntegration.IsTTCViewEnabled()
    work.order = this.CopySavedValue(work.profile.autoCategoryOrder)
    work.rules = this.CopySavedValue(work.profile.trackedRules)
    Record(work, "INFO", "Runtime " .. this.Name .. " " .. this.Version .. "; automatic setup/settings and one-item Craft Bag round trip authorized by confirmation.")
    Record(work, "RECOVERY", Recovery(work))
    Publish(work, "Running automatic price, threshold and lifecycle checks; original settings recorded for recovery.")
    this.AutoCategoryIntegration.SetTTCViewEnabled(false)
    SettingsChecks(work)
    local items, prices, candidates = Scan(work, false, false), {}, {}
    for _, item in ipairs(items) do
        local value = Value(item, prices)
        if value and value <= 3000000 then candidates[#candidates + 1] = { item = item, value = value } end
    end
    table.sort(candidates, function(left, right) return left.value < right.value end)
    local low, middle, high
    for _, candidate in ipairs(candidates) do
        if low == nil and math.ceil(candidate.value) <= 1000000 then low = candidate
        elseif low and middle == nil and math.floor(candidate.value) > math.ceil(low.value)
            and math.floor(candidate.value) <= 2000000 then middle = candidate
        elseif middle and math.floor(candidate.value) > math.floor(middle.value) then high = candidate; break end
    end
    if high then
        work.thresholds = { trashMaximum = math.ceil(low.value), treasureMinimum = math.floor(middle.value),
            jackpotMinimum = math.floor(high.value) }
        work.samples = { low.item, middle.item, high.item }
        Record(work, "SAMPLES", "Trash=" .. low.item.link .. " Valuable=" .. middle.item.link .. " Jackpot=" .. high.item.link)
        SetThresholds(work.thresholds)
        local expected = { "trash", "treasure", "jackpot" }
        for index, sample in ipairs(work.samples) do
            Equal(ExpectedBand(Value(sample, {})), expected[index], "Selected real-item threshold sample")
        end
        Record(work, "PASS", "Check 2 portion: real-item thresholds applied automatically.")
        Say(string.format("Temporary thresholds: Trash=%d, Valuable=%d, Jackpot=%d. Samples: %s / %s / %s.",
            work.thresholds.trashMaximum, work.thresholds.treasureMinimum, work.thresholds.jackpotMinimum,
            low.item.link, middle.item.link, high.item.link))
    else
        Record(work, "PENDING", "Three real bands: no suitable three distinct capped item values; thresholds unchanged.")
    end
    this.AutoCategoryIntegration.SetTTCViewEnabled(true)
    if IsBankOpen() then EndInteraction(INTERACTION_BANK) end
    SCENE_MANAGER:Show("inventory")
    Next(work, "inventory", "TTC mode and inventory opened automatically. Inspect the visible TTC headings, then press Debug if correct; otherwise stop and report.")
end

local function Step(work)
    assert(this.GetAutoCategoryProfile() == work.profile, "Profile changed; stop and restore the original profile")
    local integration = this.AutoCategoryIntegration
    if work.phase == "inventory" then
        if not InventoryReady(work) then return end
        Equal(integration.IsTTCViewEnabled(), true, "Automatically activated TTC mode")
        Scan(work, false, true)
        Record(work, "AUTHOR", "Check 5 inventory headings confirmed by instructed Debug press; keybind text not machine-verified.")
        Next(work, "bank", "Visit and interact with a PERSONAL banker. Inspect the visible TTC headings, then press Debug if correct; otherwise stop.")
    elseif work.phase == "bank" then
        local context = this.GetItemTransferContext()
        if not IsBankOpen() or context == nil or context.key ~= "bank" then
            Publish(work, "Open a PERSONAL bank (not a chest or guild bank), then press Debug."); return
        end
        Equal(integration.IsTTCViewEnabled(), true, "TTC mode continuity into bank")
        Scan(work, true, true)
        Record(work, "AUTHOR", "Check 6 personal-bank headings confirmed by instructed Debug press.")
        EndInteraction(INTERACTION_BANK)
        SCENE_MANAGER:Show("inventory")
        Next(work, "returnInventory", "Bank closed and inventory opened automatically. Inspect the TTC headings, then press Debug if correct.")
    elseif work.phase == "returnInventory" then
        if not InventoryReady(work) then return end
        Equal(integration.IsTTCViewEnabled(), true, "TTC mode continuity back to inventory")
        local items = Scan(work, false, true)
        work.move = SelectMove(work, items)
        if work.move then
            Record(work, "RECOVERY", Recovery(work))
            Move(work, false)
        else
            NormalView(work)
        end
    elseif work.phase == "withdraw" or work.phase == "replace" then
        if not InventoryReady(work) then return end
        Equal(integration.IsTTCViewEnabled(), true, "TTC mode stays active during automatic moves")
        local bag, craft = Totals(work.move.link)
        local delta = work.phase == "withdraw" and 1 or 0
        if bag ~= work.move.bagCount + delta or craft ~= work.move.craftCount - delta then
            error(string.format("Item totals changed after the automatic move: backpack=%d, Craft Bag=%d; expected %d/%d for %s.",
                bag, craft, work.move.bagCount + delta, work.move.craftCount - delta, work.move.link))
        end
        local items, evidence = Scan(work, false, true)
        local affectedRow = false
        local affectedBag = delta == 1 and BAG_BACKPACK or BAG_VIRTUAL
        for _, item in ipairs(items) do
            if item.link == work.move.link and item.bagId == affectedBag
                and evidence.rows[item.bagId .. ":" .. item.slotIndex] then affectedRow = true end
        end
        Record(work, "PASS", work.phase .. " exact source/destination quantities and valuation/filter/API results verified.")
        Record(work, affectedRow and "PASS" or "PENDING", work.phase
            .. " affected inventory row category " .. (affectedRow and "checked." or "not available; separate row verification required."))
        Record(work, "AUTHOR", work.phase .. " category appearance confirmed by instructed Debug press.")
        if delta == 1 then
            Move(work, true)
        else NormalView(work) end
    elseif work.phase == "normal" then
        Record(work, "AUTHOR", "Normal category headings confirmed after automatic mode-off/restoration.")
        Record(work, "PENDING", "End checks: settings-control warning/defaults/keybind text visual inspection; tracker/Summary rendered counts/icons; other keyboard contexts, Quest exclusion, reload/logout/profile/dependency loss; notification delivery/bank transfers; destructive Turn Off; release migration. Unrepresented bands/non-200 items also remain pending.")
        Finish(work)
    elseif work.phase == "moving" then
        Say("Waiting for the automatic item move; no action is needed.")
    else error("Unknown guided TTC phase: " .. tostring(work.phase)) end
end

local function StartupBlock()
    local reasons = {}
    local ac = type(AutoCategory) == "table" and AutoCategory or nil
    local state = this.GetAutoCategoryState()
    local status, statusMessage = this.AutoCategoryIntegration.GetStatus()
    local gamepad = IsInGamepadPreferredMode()
    if gamepad then reasons[#reasons + 1] = "ESO's controller interface is active (gamepad mode)" end
    if this.accountWide.ttcIntegration.state ~= "enabled" then
        reasons[#reasons + 1] = "TTC state is " .. tostring(this.accountWide.ttcIntegration.state)
    end
    if not this.TamrielTradeCentre.IsReady() then
        reasons[#reasons + 1] = this.TamrielTradeCentre.GetReadinessReason()
    end
    if ac == nil then reasons[#reasons + 1] = "AutoCategory is not loaded"
    else
        if ac.Inited ~= true then reasons[#reasons + 1] = "AutoCategory has not finished initialization" end
        if ac.Enabled ~= true then reasons[#reasons + 1] = "AutoCategory's own categorization toggle is off" end
    end
    if not state.enabled then
        reasons[#reasons + 1] = state.configuredEnabled
            and "IC's AutoCategory integration needs recovery" or "IC's AutoCategory integration is disabled"
    end
    if not this.AutoCategoryIntegration.IsAvailable() then
        reasons[#reasons + 1] = "AutoCategory integration status: " .. status .. " (" .. statusMessage .. ")"
    end
    if #reasons == 0 then return false end
    finished = true
    local message = "TTC guided tests BLOCKED: " .. table.concat(reasons, "; ")
        .. ". No test changes made. Next Debug runs normal diagnostics; /icttcguide start retries."
    local report, reason = this.DiagnosticLog.RecordTestReport({
        "[InventoryCompanion guided TTC startup]",
        "PENDING Guided tests did not start: " .. table.concat(reasons, "; "),
        string.format("STATE gamepad=%s TTC=%s AutoCategory.loaded=%s initialized=%s toggle=%s IC.configured=%s IC.enabled=%s status=%s",
            tostring(gamepad), tostring(this.accountWide.ttcIntegration.state), tostring(ac ~= nil),
            tostring(ac and ac.Inited), tostring(ac and ac.Enabled), tostring(state.configuredEnabled),
            tostring(state.enabled), status),
    })
    if not report then
        this.Utils.UserError("TTC startup report could not be saved: " .. tostring(reason))
    end
    this.Utils.UserError(message, "TTC guided tests blocked; see chat for the actual reason")
    return true
end

function guide.Press()
    if finished then return false end
    if active == nil then
        if StartupBlock() then return true end
        if this.IsItemTransferWorkBusy() then
            Say("Waiting for another inventory transfer to finish; no test changes made.")
            return true
        end
        if not confirmed then
            if not confirmationRegistered then
                ZO_Dialogs_RegisterCustomDialog(this.Name .. "_TTCGuideConfirm", {
                    title = { text = "Automatic TTC acceptance tests" },
                    mainText = { text = "Temporarily change TTC settings/mode and withdraw/return one Craft Bag item? "
                        .. "Settings are restored on completion/cancellation/failure. Finish or cancel before reloading. "
                        .. "A successful finish reloads UI to save the report (TTC mode resets on reload). "
                        .. "Verified backups must already exist." },
                    buttons = {
                        { text = SI_DIALOG_CONFIRM, callback = function() confirmed = true; guide.Press() end },
                        { text = SI_DIALOG_CANCEL, callback = function() finished = true end },
                    },
                })
                confirmationRegistered = true
            end
            ZO_Dialogs_ShowDialog(this.Name .. "_TTCGuideConfirm")
            return true
        end
        assert(this.DiagnosticLog.IsAvailable(), "Diagnostic reports are unavailable; guided checks cannot start")
        active = { lines = { "[InventoryCompanion guided TTC acceptance]" } }
    end
    local work = active
    local ok, failure = xpcall(function()
        if work.phase == nil then Start(work) else Step(work) end
    end, function(err) return debug.traceback(tostring(err), 2) end)
    if not ok then
        Fail(work, failure)
    end
    return true
end

SLASH_COMMANDS["/icttcguide"] = function(arguments)
    if arguments == "cancel" then
        local work = active
        if work then
            Record(work, "PENDING", "Cancelled by author; incomplete steps are not passes.")
            work.cancelled = true
            local ok, failure = xpcall(function()
                Restore(work)
                if work.phase == "moving" then
                    Publish(work, "Cancelling automatically after the pending item move settles.")
                elseif work.move then
                    local bag, craft = Totals(work.move.link)
                    if bag == work.move.bagCount + 1 and craft == work.move.craftCount - 1 then Move(work, true)
                    else Finish(work) end
                else Finish(work) end
            end, function(err) return debug.traceback(tostring(err), 2) end)
            if not ok then Fail(work, failure) end
        else
            finished = true
            Say("Guided checks are inactive; Debug runs normal tests.")
        end
    elseif arguments == "start" and active == nil then
        finished, confirmed = false, false
        Say("Press Debug to confirm and start a fresh automatic guided session.")
    else
        Say("Use /icttcguide cancel or /icttcguide start. Normal diagnostics: /ictest.")
    end
end
