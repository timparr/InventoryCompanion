-- Tracking/ItemDatabase.lua
local this = InventoryCompanion
local checks = this.SettingsChecks
local customDisplayDefaults = checks.customDisplayDefaults
local displayModes = checks.displayModes
local extendedDisplayFlags = checks.extendedDisplayFlags
local CheckTrackedItems = checks.CheckTrackedItems
local GetExtendedDefault = checks.GetExtendedDefault
local CheckMarkerConditions = checks.CheckMarkerConditions
local CheckAutoCategoryOrder = checks.CheckAutoCategoryOrder
local NormalizeAutoCategoryOrder = checks.NormalizeAutoCategoryOrder
local ValidateGroupPresentation = checks.ValidateGroupPresentation
local ValidateSavedRules = checks.ValidateSavedRules
local ValidateAutoCategoryProfile = checks.ValidateAutoCategoryProfile
local ValidateAutoCategoryBoundary = checks.ValidateAutoCategoryBoundary
local GetBaseline = checks.GetBaseline
local GetDisplayDefaults = checks.GetDisplayDefaults
local GetDefaultName = checks.GetDefaultName
local PatternSet = checks.PatternSet
local ReconcilePatterns = checks.ReconcilePatterns
local PruneRule = checks.PruneRule
local NormalizeRule = checks.NormalizeRule
local CopyValues = checks.CopyValues
local CopySavedValue = checks.CopySavedValue
local preferenceFields = checks.preferenceFields
local ValidateSummaryProfile = checks.ValidateSummaryProfile
local ValidatePanelSettings = checks.ValidatePanelSettings
local PrepareProfilePreferences = checks.PrepareProfilePreferences
local groups = this.Groups
local GetRawSavedRules = groups.GetRawSavedRules
local AdvanceTrackerContext = groups.AdvanceTrackerContext

function this.RefreshProfileSettings()
    this.ValidateTrackerSettings()
    this.InitializeProgressBarResources()
    this.RefreshResourceProgressBars()
    this.RefreshCurrencyPanel()
    this.SeedCurrencyNotificationBaselines()
    this.RefreshItemTrackerPanel()
    this.PanelLayout.OnProfileChanged()
    this.UpdateEventRegistry()
    this.RefreshAutoCategoryUI()
end

function this.GetAutoCategoryState()
    local profile = this.GetAutoCategoryProfile()
    local configuredEnabled = this.accountWide.autoCategoryIntegrationEnabled == true
    local failed = this.AutoCategoryIntegration.NeedsRecovery()
    return {
        enabled = configuredEnabled and not failed,
        configuredEnabled = configuredEnabled,
        failed = failed,
        order = profile.autoCategoryOrder,
    }
end

function this.SetAutoCategoryIntegrationEnabled(enabled)
    assert(type(enabled) == "boolean", "AutoCategory enablement must be boolean")
    local profile = this.GetAutoCategoryProfile()
    if enabled and profile.autoCategorySetupComplete ~= true then
        return this.AutoCategoryIntegration.ShowInitialSetup()
    end
    if not enabled then this.AutoCategoryIntegration.SetTTCViewEnabled(false) end
    this.accountWide.autoCategoryIntegrationEnabled = enabled and true or nil
    this.AutoCategoryIntegration.OnEnablementChanged(enabled)
    return true
end

local function CopyItemListProfile(source, destination)
    if source.trackedRules ~= nil then
        ValidateSavedRules(source.trackedRules, "Source profile.trackedRules", true)
    end
    if source.trackedItems ~= nil then CheckTrackedItems(source.trackedItems, "Source profile.trackedItems") end
    ValidateAutoCategoryProfile(source, "Source profile")
    local rules = source.trackedRules == nil and {} or CopySavedValue(source.trackedRules)
    local items = source.trackedItems == nil and {} or CopySavedValue(source.trackedItems)
    for _, item in pairs(items) do
        if item.display == nil then item.display = {} end
        if item.mode ~= nil then
            item.display.show = item.display.show ~= false or item.mode ~= 3
            item.display.notify = item.display.notify == true or item.mode == 2
            item.mode = nil
        end
    end
    for ruleKey in pairs(rules) do NormalizeRule(rules, ruleKey) end
    local order = NormalizeAutoCategoryOrder(source.autoCategoryOrder)
    CheckAutoCategoryOrder(order, "Copied profile.autoCategoryOrder", rules)
    local preferences = {}
    for _, key in ipairs(preferenceFields) do preferences[key] = CopySavedValue(source[key]) end
    PrepareProfilePreferences(preferences)
    if preferences.PanelSettings.Currency.summaryOrder == nil then
        preferences.PanelSettings.Currency.summaryOrder = {}
    end
    ValidateSummaryProfile({ trackedRules = rules, PanelSettings = preferences.PanelSettings }, "Copied profile")
    destination.trackedRules = rules
    destination.trackedItems = items
    destination.fcoTestGroupsCreated = source.fcoTestGroupsCreated == true
    destination.autoCategorySetupComplete = source.autoCategorySetupComplete
    destination.autoCategoryOrder = order
    for _, key in ipairs(preferenceFields) do destination[key] = CopySavedValue(preferences[key]) end
    destination.itemListInitialized = true
end

function this.SetUseCharacterItemList(value)
    assert(type(value) == "boolean", "Character list preference must be boolean")
    local source = this.GetAutoCategoryProfile()
    local destination = value and this.character or this.accountWide
    if destination ~= source then this.AutoCategoryIntegration.SetTTCViewEnabled(false) end
    if value and destination ~= source and destination.itemListInitialized ~= true then
        CopyItemListProfile(this.accountWide, destination)
    end
    this.character.useCharacterItemList = value
    AdvanceTrackerContext()
    this.InvalidateRuleCache()
    this.AutoCategoryIntegration.OnProfileChanged()
    this.StartTrackerMarkerPolling()
end

function this.SetRuleDisplayMode(ruleName, mode)
    assert(displayModes[mode], "Unknown rule display mode: " .. tostring(mode))
    local base = GetBaseline(ruleName)
    local savedRules = GetRawSavedRules()
    local rule = this.GetRuntimeRules()[ruleName]
    assert(rule ~= nil, "Unknown group: " .. ruleName)
    if rule.display.displayMode == mode then return end
    if savedRules[ruleName] == nil then savedRules[ruleName] = {} end
    local saved = savedRules[ruleName]
    if saved.display == nil then saved.display = {} end
    local defaultMode = GetDisplayDefaults(base).group and "grouped" or "ungrouped"
    saved.display.displayMode = mode ~= defaultMode and mode or nil
    PruneRule(savedRules, ruleName)
    this.InvalidateRuleCache()
    this.AutoCategoryIntegration.OnRuleMutation("rename", ruleName)
end

function this.SetRuleSummaryShow(ruleName, show)
    assert(show == nil or show == "bag" or show == "bank" or show == "both",
        "Group summary Show must be bag, bank, both, or nil")
    local rule = this.GetRuntimeRules()[ruleName]
    assert(rule ~= nil, "Unknown group: " .. tostring(ruleName))
    if (rule.summary and rule.summary.show or nil) == show then return end
    local savedRules = GetRawSavedRules()
    if savedRules[ruleName] == nil then savedRules[ruleName] = {} end
    savedRules[ruleName].summary = show and { show = show } or nil
    PruneRule(savedRules, ruleName)
    this.InvalidateRuleCache()
end

function this.SetRuleIcon(ruleName, icon, color)
    ValidateGroupPresentation({ icon = icon, iconColor = color }, "Group icon")
    local rule = this.GetRuntimeRules()[ruleName]
    assert(rule ~= nil, "Unknown group: " .. tostring(ruleName))
    if rule.icon == icon and LibTimsUtilities.ValuesEqual(rule.iconColor, color)
        and (icon == nil or not rule.iconAutomatic) then return end
    local savedRules = GetRawSavedRules()
    if savedRules[ruleName] == nil then savedRules[ruleName] = {} end
    savedRules[ruleName].icon = icon
    savedRules[ruleName].iconColor = color and CopySavedValue(color) or nil
    savedRules[ruleName].iconAutomatic = nil
    PruneRule(savedRules, ruleName)
    this.InvalidateRuleCache()
end

function this.SetRuleIconAutomatic(ruleName, automatic)
    assert(type(automatic) == "boolean", "Group icon automatic mode must be boolean")
    local rule = assert(this.GetRuntimeRules()[ruleName], "Unknown group: " .. tostring(ruleName))
    assert(automatic or rule.icon ~= nil, "Manual mode requires a group icon")
    if rule.iconAutomatic == automatic then return end
    local savedRules = GetRawSavedRules()
    if savedRules[ruleName] == nil then savedRules[ruleName] = {} end
    savedRules[ruleName].iconAutomatic = automatic and true or nil
    PruneRule(savedRules, ruleName)
    this.InvalidateRuleCache()
end

function this.UpdateRuleFlag(ruleName, flagKey, value)
    assert(customDisplayDefaults[flagKey] ~= nil or extendedDisplayFlags[flagKey],
        "Unknown rule display flag: " .. tostring(flagKey))
    assert(value == nil or type(value) == "boolean", "Rule display flags must be boolean or nil")
    if flagKey == "group" then
        local defaults = GetDisplayDefaults(GetBaseline(ruleName))
        local grouped = value
        if grouped == nil then grouped = defaults.group end
        this.SetRuleDisplayMode(ruleName, grouped and "grouped" or "ungrouped")
        return
    end
    local layoutRule
    if flagKey == "isExpanded" then
        layoutRule = assert(this.GetRuntimeRules()[ruleName], "Unknown group: " .. ruleName)
    end
    local base = GetBaseline(ruleName)
    local savedRules = GetRawSavedRules()
    if savedRules[ruleName] == nil then savedRules[ruleName] = {} end
    local saved = savedRules[ruleName]
    local defaults = GetDisplayDefaults(base)
    if saved.display == nil then saved.display = {} end
    local default = defaults[flagKey]
    if extendedDisplayFlags[flagKey] then default = GetExtendedDefault(defaults, saved.display, flagKey) end
    if value == default then value = nil end
    saved.display[flagKey] = value
    PruneRule(savedRules, ruleName)
    if layoutRule then
        if value == nil then layoutRule.display.isExpanded = default
        else layoutRule.display.isExpanded = value end
    else
        this.InvalidateRuleCache()
    end
    this.AutoCategoryIntegration.OnRuleMutation("rename", ruleName)
end

this.SetRuleFlag = this.UpdateRuleFlag

function this.SetRuleTransferEnabled(ruleName, enabled)
    assert(type(enabled) == "boolean", "Transfer participation must be boolean")
    local rule = this.GetRuntimeRules()[ruleName]
    assert(rule and ruleName ~= "miscellaneous" and not rule.isVirtual,
        "Transfer participation requires an existing normal group")
    local savedRules = GetRawSavedRules()
    if savedRules[ruleName] == nil then savedRules[ruleName] = {} end
    savedRules[ruleName].transferEnabled = enabled and true or nil
    PruneRule(savedRules, ruleName)
    this.InvalidateRuleCache()
end

function this.UpdateRuleProperty(ruleName, propertyKey, value)
    assert(propertyKey == "displayName", "Use UpdateRulePatterns for pattern edits")
    assert(value == nil or type(value) == "string", "Rule display name must be a string or nil")
    local base = GetBaseline(ruleName)
    local savedRules = GetRawSavedRules()
    if savedRules[ruleName] == nil then savedRules[ruleName] = {} end
    if value == GetDefaultName(ruleName, base) then value = nil end
    savedRules[ruleName][propertyKey] = value
    PruneRule(savedRules, ruleName)
    this.InvalidateRuleCache()
    this.AutoCategoryIntegration.OnRuleMutation("rename", ruleName)
end

function this.UpdateRulePatterns(ruleName, uiPatterns)
    assert(type(uiPatterns) == "table", "Rule patterns must be a list")
    -- Validate before creating an override, so failed edits leave saved state unchanged.
    PatternSet(uiPatterns)
    local base = GetBaseline(ruleName)
    local savedRules = GetRawSavedRules()
    if savedRules[ruleName] == nil then savedRules[ruleName] = {} end
    ReconcilePatterns(base, savedRules[ruleName], uiPatterns)
    PruneRule(savedRules, ruleName)
    this.InvalidateRuleCache()
    this.AutoCategoryIntegration.OnRuleMutation("patterns", ruleName)
end

function this.UpdateRuleMarkerConditions(ruleName, conditions)
    assert(type(ruleName) == "string" and ruleName ~= "" and ruleName ~= "miscellaneous",
        "Marker conditions require an editable group")
    if conditions ~= nil then CheckMarkerConditions(conditions, "Rule marker conditions") end
    local savedRules = GetRawSavedRules()
    assert(GetBaseline(ruleName) ~= nil or savedRules[ruleName] ~= nil,
        "Marker conditions reference an unknown group: " .. ruleName)
    if savedRules[ruleName] == nil then savedRules[ruleName] = {} end
    savedRules[ruleName].markerConditions = conditions and CopySavedValue(conditions) or nil
    PruneRule(savedRules, ruleName)
    this.InvalidateRuleCache()
    this.AutoCategoryIntegration.OnRuleMutation("patterns", ruleName)
end

function this.UpdateRuleItemFilters(ruleName, conditions)
    assert(type(ruleName) == "string" and ruleName ~= "" and ruleName ~= "miscellaneous",
        "Item filters require an editable group")
    if conditions ~= nil then this.ItemFilters.Validate(conditions, "Rule item filters") end
    local savedRules = GetRawSavedRules()
    assert(GetBaseline(ruleName) ~= nil or savedRules[ruleName] ~= nil,
        "Item filters reference an unknown group: " .. ruleName)
    if savedRules[ruleName] == nil then savedRules[ruleName] = {} end
    savedRules[ruleName].itemFilters = conditions and CopySavedValue(conditions) or nil
    PruneRule(savedRules, ruleName)
    this.InvalidateRuleCache()
    this.AutoCategoryIntegration.OnRuleMutation("patterns", ruleName)
end

function this.HasResettableRuleOverrides(ruleName)
    local saved = GetRawSavedRules()[ruleName]
    return saved ~= nil and (saved.displayName ~= nil or saved.patterns ~= nil
        or saved.addedPatterns ~= nil or saved.removedPatterns ~= nil or saved.markerConditions ~= nil
        or saved.itemFilters ~= nil)
end

function this.CreateCustomRule(ruleName, displayName)
    local savedRules = GetRawSavedRules()
    assert(not this.preLoadedRulesets[ruleName] and not savedRules[ruleName], "Rule already exists: " .. ruleName)
    this.UpdateRuleProperty(ruleName, "displayName", displayName)
end

function this.DeleteCustomRule(ruleName)
    assert(not this.preLoadedRulesets[ruleName], "Built-in rules cannot be deleted")
    GetRawSavedRules()[ruleName] = nil
    for _, orders in pairs(this.GetAutoCategoryProfile().autoCategoryOrder.contexts) do
        for _, mode in ipairs({ "display", "matching" }) do
            for index = #orders[mode], 1, -1 do
                if orders[mode][index] == "ic:" .. ruleName then table.remove(orders[mode], index) end
            end
        end
        orders.displayPositions["ic:" .. ruleName] = nil
        orders.hidden["ic:" .. ruleName] = nil
    end
    local order = this.GetPanelSettings("Currency").summaryOrder
    for index = #order, 1, -1 do
        if order[index] == "group:" .. ruleName then table.remove(order, index) end
    end
    this.InvalidateRuleCache()
    this.AutoCategoryIntegration.OnRuleMutation("delete", ruleName)
end

function this.ResetRule(ruleName)
    assert(this.preLoadedRulesets[ruleName], "Only built-in rules can be reset")
    local savedRules = GetRawSavedRules()
    local saved = savedRules[ruleName]
    assert(not saved or not saved.deletedBuiltIn, "A deleted built-in rule cannot be reset")
    if saved then
        saved.displayName = nil
        saved.patterns = nil
        saved.addedPatterns = nil
        saved.removedPatterns = nil
        saved.markerConditions = nil
        saved.itemFilters = nil
        PruneRule(savedRules, ruleName)
    end
    this.InvalidateRuleCache()
    AdvanceTrackerContext()
    this.AutoCategoryIntegration.OnRuleMutation("reset", ruleName)
end

------------------------------------------------------------------
-- Profile Copying Logic
------------------------------------------------------------------
function this.GetSavedAccountProfiles()
    local saved = _G[this.SettingsName]
    assert(type(saved) == "table" and type(saved.Default) == "table", "Saved profile namespace is unavailable")
    local account = saved.Default[GetDisplayName()]
    assert(type(account) == "table", "Current account's saved profiles are unavailable")
    return account
end

function this.CopyProfile(sourceKey)
    assert(type(sourceKey) == "string" and sourceKey ~= "", "Profile source key must be a non-empty string")
    local sourceBlock = this.GetSavedAccountProfiles()[sourceKey]

    if sourceBlock == nil then return false end
    local context = "Imported profile " .. sourceKey
    assert(type(sourceBlock) == "table", context .. " must be a table")
    local destination = this.GetSettingsProfile()
    assert(sourceBlock ~= destination and sourceBlock.trackedRules ~= destination.trackedRules,
        "Cannot copy a profile onto itself")
    assert(sourceBlock.itemListInitialized ~= false, "Cannot copy an uninitialized character profile")
    if sourceBlock.trackedRules ~= nil then
        ValidateSavedRules(sourceBlock.trackedRules, context .. ".trackedRules", true)
    end
    if not ValidateAutoCategoryBoundary(sourceBlock, context) then return false end
    if sourceBlock.trackedItems ~= nil then
        CheckTrackedItems(sourceBlock.trackedItems, context .. ".trackedItems")
    end
    this.AutoCategoryIntegration.SetTTCViewEnabled(false)
    CopyItemListProfile(sourceBlock, destination)
    this.InvalidateRuleCache()
    AdvanceTrackerContext()
    this.AutoCategoryIntegration.OnProfileChanged()
    this.StartTrackerMarkerPolling()
    return true
end

function this.CaptureEditorState(panel, contextKey, mode)
    local profile = this.GetSettingsProfile()
    if panel == "currencies" then
        local settings = profile.PanelSettings.Currency
        local snapshot = { currencyPreferences = {}, capacityPreferences = {} }
        for _, name in ipairs({ "currencyPreferences", "capacityPreferences" }) do
            for key, preference in pairs(settings[name]) do
                local saved = {}
                for _, field in ipairs({ "showCompact", "order", "notify", "notifyChat", "notifyHud" }) do
                    saved[field] = preference[field]
                end
                if name == "currencyPreferences" and preference.locations ~= nil then
                    saved.locations = {}
                    for location, value in pairs(preference.locations) do
                        saved.locations[location] = { hidden = value.hidden, order = value.order }
                    end
                end
                snapshot[name][key] = saved
            end
        end
        snapshot.summaryOrder = CopySavedValue(settings.summaryOrder)
        snapshot.groupSummaries = {}
        for key, rule in pairs(profile.trackedRules) do
            if rule.summary then snapshot.groupSummaries[key] = CopySavedValue(rule.summary) end
        end
        return snapshot
    end
    if panel == "autocategory" then
        local contextOrder = profile.autoCategoryOrder.contexts[contextKey]
        return { order = CopySavedValue(contextOrder[mode]), hidden = CopySavedValue(contextOrder.hidden),
            displayPositions = CopySavedValue(contextOrder.displayPositions) }
    end
    assert(panel == "items" or panel == "groups", "Unknown editor snapshot scope")
    local snapshot = {
        trackedRules = CopySavedValue(profile.trackedRules),
        autoCategoryOrder = CopySavedValue(profile.autoCategoryOrder),
        autoCategorySetupComplete = profile.autoCategorySetupComplete,
    }
    if panel == "groups" then
        snapshot.summaryGroups = {}
        for index, reference in ipairs(profile.PanelSettings.Currency.summaryOrder) do
            if reference:sub(1, 6) == "group:" then
                snapshot.summaryGroups[#snapshot.summaryGroups + 1] = { index = index, reference = reference }
            end
        end
    end
    if panel == "items" then
        snapshot.trackedItems = CopySavedValue(profile.trackedItems)
        for _, key in ipairs({ "filterShow", "filterNotify", "filterMute", "filterUntracked", "filterCraftbag" }) do
            snapshot[key] = profile[key]
        end
    end
    return snapshot
end

function this.RestoreEditorState(panel, snapshot, contextKey, mode)
    local profile = this.GetSettingsProfile()
    if panel == "currencies" then
        local candidate = CopySavedValue(profile.PanelSettings)
        local settings = candidate.Currency
        for _, name in ipairs({ "currencyPreferences", "capacityPreferences" }) do
            local preferences, saved = settings[name], snapshot[name]
            local keys = {}
            for key in pairs(preferences) do keys[key] = true end
            for key in pairs(saved) do keys[key] = true end
            for key in pairs(keys) do
                local preference = preferences[key] or {}
                local source = saved[key] or {}
                for _, field in ipairs({ "showCompact", "order", "notify", "notifyChat", "notifyHud" }) do
                    preference[field] = source[field]
                end
                if name == "currencyPreferences" then
                    local locations = preference.locations or {}
                    local sourceLocations = source.locations or {}
                    local locationKeys = {}
                    for location in pairs(locations) do locationKeys[location] = true end
                    for location in pairs(sourceLocations) do locationKeys[location] = true end
                    for location in pairs(locationKeys) do
                        local value = locations[location] or {}
                        local original = sourceLocations[location] or {}
                        value.hidden, value.order = original.hidden, original.order
                        locations[location] = next(value) and value or nil
                    end
                    preference.locations = next(locations) and locations or nil
                end
                preferences[key] = next(preference) and preference or nil
            end
        end
        local candidateRules
        settings.summaryOrder = CopySavedValue(snapshot.summaryOrder)
        candidateRules = CopySavedValue(profile.trackedRules)
        for key, rule in pairs(candidateRules) do
            rule.summary = nil
            PruneRule(candidateRules, key)
        end
        for key, summary in pairs(snapshot.groupSummaries) do
            assert(candidateRules[key] or this.preLoadedRulesets[key],
                "Undo summary references an unknown group: " .. key)
            if candidateRules[key] == nil then candidateRules[key] = {} end
            candidateRules[key].summary = CopySavedValue(summary)
        end
        ValidateSavedRules(candidateRules, "Undo candidate.trackedRules", true)
        local candidateProfile = CopyValues(profile)
        candidateProfile.PanelSettings = candidate
        candidateProfile.trackedRules = candidateRules
        ValidateSummaryProfile(candidateProfile, "Undo candidate")
        ValidatePanelSettings(candidate, "Undo candidate.PanelSettings", true)
        profile.PanelSettings.Currency.currencyPreferences = settings.currencyPreferences
        profile.PanelSettings.Currency.capacityPreferences = settings.capacityPreferences
        profile.PanelSettings.Currency.summaryOrder = settings.summaryOrder
        profile.trackedRules = candidateRules
        this.InvalidateRuleCache()
        this.TrackingSnapshot.UpdateConsumers()
        this.InitializeCurrencyGridColumns()
        this.SeedCurrencyNotificationBaselines()
        this.RefreshCurrencyPanel()
        this.UpdateEventRegistry()
        return true
    end
    local candidate = CopyValues(profile)
    local overrides
    if panel == "autocategory" then
        candidate.autoCategoryOrder = CopySavedValue(profile.autoCategoryOrder)
        local restored = candidate.autoCategoryOrder.contexts[contextKey]
        restored[mode] = CopySavedValue(snapshot.order)
        restored.hidden = CopySavedValue(snapshot.hidden)
        restored.displayPositions = CopySavedValue(snapshot.displayPositions)
        overrides = { [contextKey] = restored }
    else
        for key, value in pairs(snapshot) do
            if key ~= "summaryGroups" then candidate[key] = CopySavedValue(value) end
        end
        if panel == "groups" then
            candidate.PanelSettings = CopySavedValue(profile.PanelSettings)
            local order = {}
            for _, reference in ipairs(candidate.PanelSettings.Currency.summaryOrder) do
                if reference:sub(1, 6) ~= "group:" then order[#order + 1] = reference end
            end
            for _, entry in ipairs(snapshot.summaryGroups) do
                table.insert(order, math.min(entry.index, #order + 1), entry.reference)
            end
            candidate.PanelSettings.Currency.summaryOrder = order
            ValidateSummaryProfile(candidate, "Undo candidate")
        end
        candidate.autoCategorySetupComplete = snapshot.autoCategorySetupComplete
        overrides = candidate.autoCategoryOrder.contexts
    end
    ValidateSavedRules(candidate.trackedRules, "Undo candidate.trackedRules")
    CheckTrackedItems(candidate.trackedItems, "Undo candidate.trackedItems")
    CheckAutoCategoryOrder(candidate.autoCategoryOrder, "Undo candidate.autoCategoryOrder", candidate.trackedRules)
    if this.AutoCategoryIntegration.IsEditorActive() then
        local rules = this.GetRuntimeRules(candidate.trackedRules, candidate.fcoTestGroupsCreated)
        for key, order in pairs(overrides) do
            local available = {}
            for _, row in ipairs(this.AutoCategoryIntegration.ResolveAutoCategoryOrder(key, { mode = "display" })) do
                available[row.reference] = true
            end
            for _, orderMode in ipairs({ "display", "matching" }) do
                for _, reference in ipairs(order[orderMode]) do
                    if reference:sub(1, 3) == "ac:" and not available[reference] then
                        LibTimsUtilities.Messages.UserError(this.LibraryRegistration, "A category in the opening state no longer exists. Close and reopen the editor.",
                            "Undo changes unavailable")
                        return false
                    end
                end
            end
        end
        local prepared = this.AutoCategoryIntegration.PreflightAutoCategory(overrides, rules)
        if not prepared then return false end
        this.AutoCategoryIntegration.ProjectAutoCategory(prepared)
        candidate.autoCategoryOrder = prepared.order
    end
    if panel ~= "autocategory" then
        profile.trackedRules = candidate.trackedRules
        profile.autoCategorySetupComplete = candidate.autoCategorySetupComplete
        if panel == "groups" then
            profile.PanelSettings.Currency.summaryOrder = candidate.PanelSettings.Currency.summaryOrder
        end
        if panel == "items" then
            profile.trackedItems = candidate.trackedItems
            for _, key in ipairs({ "filterShow", "filterNotify", "filterMute", "filterUntracked", "filterCraftbag" }) do
                profile[key] = candidate[key]
            end
        end
    end
    profile.autoCategoryOrder = candidate.autoCategoryOrder
    this.InvalidateRuleCache()
    AdvanceTrackerContext()
    this.TrackingSnapshot.UpdateConsumers()
    this.InitializeCurrencyGridColumns()
    this.UpdateEventRegistry()
    this.RefreshItemTrackerPanel()
    if panel == "groups" then this.RefreshCurrencyPanel() end
    return true
end
