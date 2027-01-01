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
local ValidateCoordinate = checks.ValidateCoordinate
local ValidateGroupPresentation = checks.ValidateGroupPresentation
local ValidateSavedRules = checks.ValidateSavedRules
local ValidateAutoCategoryProfile = checks.ValidateAutoCategoryProfile
local ValidateAutoCategoryBoundary = checks.ValidateAutoCategoryBoundary
local LoadSavedRules = checks.LoadSavedRules
local GetBaseline = checks.GetBaseline
local GetDisplayDefaults = checks.GetDisplayDefaults
local GetDefaultName = checks.GetDefaultName
local PatternSet = checks.PatternSet
local GetPatternList = checks.GetPatternList
local ReconcilePatterns = checks.ReconcilePatterns
local PruneRule = checks.PruneRule
local NormalizeRule = checks.NormalizeRule
local CopyValues = checks.CopyValues
local CopySavedValue = checks.CopySavedValue
local preferenceFields = checks.preferenceFields
local knownSceneLayouts = checks.knownSceneLayouts
local IsKnownPanelKey = checks.IsKnownPanelKey
local ValidateSummaryProfile = checks.ValidateSummaryProfile
local ValidatePanelSettings = checks.ValidatePanelSettings
local PrepareProfilePreferences = checks.PrepareProfilePreferences

local itemCountsCache = {}
local cacheInvalid = true
local runtimeRules, cachedSavedRules, cachedBaseline

local function SplitStoredPatterns(patterns)
    local includes, excludes = {}, {}
    local suffix = this.constants.RULE_PATTERN_EXCLUSION_SUFFIX
    for _, pattern in ipairs(patterns) do
        if pattern:sub(-#suffix) == suffix then
            table.insert(excludes, pattern:sub(1, #pattern - #suffix))
        else
            table.insert(includes, pattern)
        end
    end
    return includes, excludes
end

function this.InvalidateRuleCache()
    cacheInvalid = true
end

-- Items
function this.GetActiveTrackedItems()
    return this.GetSettingsProfile().trackedItems
end

------------------------------------------------------------------
-- Rules
------------------------------------------------------------------
local function GetRawSavedRules()
    assert(type(this.character.useCharacterItemList) == "boolean", "Character list preference must be boolean")
    if this.character.useCharacterItemList then
        return LoadSavedRules(this.character, "Character")
    else
        return LoadSavedRules(this.accountWide, "Account-wide")
    end
end

local trackerContextRevision = 0

function this.RunWithIsolatedRuleState(callback)
    local counts, invalid = itemCountsCache, cacheInvalid
    local rules, saved, baseline = runtimeRules, cachedSavedRules, cachedBaseline
    local revision = trackerContextRevision
    itemCountsCache, cacheInvalid = {}, true
    runtimeRules, cachedSavedRules, cachedBaseline = nil, nil, nil
    trackerContextRevision = 0
    local ok, result = pcall(callback)
    itemCountsCache, cacheInvalid = counts, invalid
    runtimeRules, cachedSavedRules, cachedBaseline = rules, saved, baseline
    trackerContextRevision = revision
    if not ok then error(result, 0) end
    return result
end

function this.GetSettingsProfile()
    if this.character.useCharacterItemList then return this.character end
    return this.accountWide
end

function this.GetItemTransfersPanelPosition(context)
    assert(context == "bank" or context == "houseBank", "Unknown Quick Transfers position context")
    return this.character.itemTransfersPanelPositions[context]
end

function this.SaveItemTransfersPanelPosition(context, offsetX, offsetY)
    assert(context == "bank" or context == "houseBank", "Unknown Quick Transfers position context")
    ValidateCoordinate(offsetX, "Quick Transfers offsetX", true)
    ValidateCoordinate(offsetY, "Quick Transfers offsetY", true)
    this.character.itemTransfersPanelPositions[context] = { offsetX = offsetX, offsetY = offsetY }
end

function this.GetPanelSettings(panelKey)
    assert(IsKnownPanelKey(panelKey), "Unknown panel ID: " .. tostring(panelKey))
    local settings = this.GetSettingsProfile().PanelSettings[panelKey]
    assert(type(settings) == "table", "Panel settings were not prepared for " .. panelKey)
    return settings
end

local function ValidateLayoutKey(layoutKey)
    assert(layoutKey == "Layout_NoScene" or knownSceneLayouts[layoutKey] == true,
        "Unknown panel layout ID: " .. tostring(layoutKey))
end

function this.GetPanelLayout(panelKey, layoutKey, characterId)
    assert(IsKnownPanelKey(panelKey), "Unknown panel ID: " .. tostring(panelKey))
    ValidateLayoutKey(layoutKey)
    local panel = this.GetPanelSettings(panelKey)
    if layoutKey == "Layout_NoScene" then
        local position = panel.Layout_NoScene
        assert(type(position) == "table", "Normal panel layout was not prepared for " .. panelKey)
        return position
    end
    assert(type(characterId) == "string" and characterId ~= "",
        "Scene panel layouts require a non-empty character ID")
    local layout = panel[layoutKey]
    if layout == nil then return nil end
    assert(type(layout) == "table", "Panel layout must be a table: " .. layoutKey)
    return layout[characterId]
end

function this.SavePanelLayout(panelKey, layoutKey, characterId, offsetX, offsetY)
    assert(IsKnownPanelKey(panelKey), "Unknown panel ID: " .. tostring(panelKey))
    ValidateLayoutKey(layoutKey)
    local allowNegative = panelKey == "Tracker" or panelKey == "Currency"
    ValidateCoordinate(offsetX, "Panel offsetX", allowNegative)
    ValidateCoordinate(offsetY, "Panel offsetY", allowNegative)
    local panel = this.GetPanelSettings(panelKey)
    if layoutKey == "Layout_NoScene" then
        local position = panel.Layout_NoScene
        assert(type(position) == "table", "Normal panel layout was not prepared for " .. panelKey)
        position.offsetX, position.offsetY = offsetX, offsetY
        return
    end
    assert(type(characterId) == "string" and characterId ~= "",
        "Scene panel layouts require a non-empty character ID")
    local layout = panel[layoutKey]
    if layout == nil then
        layout = {}
        panel[layoutKey] = layout
    end
    assert(type(layout) == "table", "Panel layout must be a table: " .. layoutKey)
    local position = layout[characterId]
    if position == nil then
        position = {}
        layout[characterId] = position
    end
    assert(type(position) == "table", "Panel scene position must be a table")
    position.offsetX, position.offsetY = offsetX, offsetY
end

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

function this.GetRuntimeRules(candidateSavedRules, candidateFCOCreated)
    local savedRules = candidateSavedRules or GetRawSavedRules()
    if candidateSavedRules then ValidateSavedRules(savedRules, "Candidate rules") end
    local fcoGroupsCreated = candidateSavedRules and candidateFCOCreated == true or candidateFCOCreated
    if fcoGroupsCreated == nil and candidateSavedRules == nil then
        fcoGroupsCreated = this.GetAutoCategoryProfile().fcoTestGroupsCreated == true
    end
    if candidateSavedRules == nil and not cacheInvalid and cachedSavedRules == savedRules and cachedBaseline == this.preLoadedRulesets then
        return runtimeRules
    end
    cacheInvalid = true
    for ruleName in pairs(this.preLoadedRulesets) do GetBaseline(ruleName) end
    for ruleName in pairs(savedRules) do NormalizeRule(savedRules, ruleName) end
    local resolvedRules = {}
    local function Resolve(ruleName, base)
        local saved = savedRules[ruleName]
        if saved == nil then saved = {} end
        local display = {}
        for key, value in pairs(GetDisplayDefaults(base)) do
            display[key] = value
        end
        if saved.display ~= nil then
            for key, value in pairs(saved.display) do display[key] = value end
        end
        display.displayMode = display.displayMode or (display.group and "grouped" or "ungrouped")
        display.group = display.displayMode == "grouped"
        local patterns = GetPatternList(base, saved)
        local includePatterns, excludePatterns = SplitStoredPatterns(patterns)
        local displayName = saved.displayName
        if displayName == nil then displayName = GetDefaultName(ruleName, base) end
        resolvedRules[ruleName] = {
            displayName = displayName,
            patterns = patterns,
            compiledPatterns = LibTimsUtilities.Text.PrepareWildcards(includePatterns),
            compiledExcludedPatterns = LibTimsUtilities.Text.PrepareWildcards(excludePatterns),
            display = this.ResolveItemDisplay(display),
            isPreloaded = base ~= nil,
            autoCategoryEnabled = saved.autoCategoryEnabled == true,
            transferEnabled = saved.transferEnabled == true,
            isVirtual = base and base.isVirtual == true or false,
            isFCOGroup = base and base.isFCOGroup == true or false,
            markerKey = base and base.markerKey or nil,
            markerId = base and base.isFCOGroup and this.FCOItemSaver.GetMarkerId(ruleName) or nil,
            slotMatcher = base and base.slotMatcher or nil,
            markerConditions = saved.markerConditions,
            itemFilters = saved.itemFilters,
            icon = saved.icon,
            iconColor = saved.iconColor,
            iconAutomatic = saved.icon == nil or saved.iconAutomatic == true,
            summary = saved.summary,
        }
        if base and base.isFCOGroup then
            assert(fcoGroupsCreated == true,
                "FCO test group is not configured in the selected profile: " .. ruleName)
            resolvedRules[ruleName].inactiveReason = this.FCOItemSaver.GetInactiveReason(ruleName)
            resolvedRules[ruleName].isInactive = resolvedRules[ruleName].inactiveReason ~= nil
        elseif saved.markerConditions then
            resolvedRules[ruleName].inactiveReason = this.FCOItemSaver.GetConditionsInactiveReason(saved.markerConditions)
            resolvedRules[ruleName].isInactive = resolvedRules[ruleName].inactiveReason ~= nil
        end
        if saved.itemFilters then
            local reason = this.TamrielTradeCentre.GetConditionsInactiveReason(saved.itemFilters)
            if reason then
                local previous = resolvedRules[ruleName].inactiveReason
                resolvedRules[ruleName].inactiveReason = previous and (previous .. "; " .. reason) or reason
                resolvedRules[ruleName].isInactive = true
            end
        end
    end
    for ruleName, base in pairs(this.preLoadedRulesets) do
        if (not savedRules[ruleName] or not savedRules[ruleName].deletedBuiltIn)
            and (not base.isFCOGroup or fcoGroupsCreated) then Resolve(ruleName, base) end
    end
    for ruleName in pairs(savedRules) do
        if not this.preLoadedRulesets[ruleName] then Resolve(ruleName) end
    end
    if candidateSavedRules then return resolvedRules end
    runtimeRules = resolvedRules
    cachedSavedRules, cachedBaseline = savedRules, this.preLoadedRulesets
    cacheInvalid = false
    return runtimeRules
end

function this.GetActiveTrackedRules(includeHidden)
    local rules = {}
    for ruleName, rule in pairs(this.GetRuntimeRules()) do
        if includeHidden or ruleName == "miscellaneous" or not rule.display.isHidden then
            -- Editors and HUD layout may change their view without changing cached rules.
            rules[ruleName] = {
                displayName = rule.displayName,
                patterns = CopyValues(rule.patterns),
                compiledPatterns = rule.compiledPatterns,
                compiledExcludedPatterns = rule.compiledExcludedPatterns,
                display = CopyValues(rule.display),
                isPreloaded = rule.isPreloaded,
                autoCategoryEnabled = rule.autoCategoryEnabled,
                transferEnabled = rule.transferEnabled,
                isVirtual = rule.isVirtual,
                isFCOGroup = rule.isFCOGroup,
                markerKey = rule.markerKey,
                markerId = rule.markerId,
                slotMatcher = rule.slotMatcher,
                markerConditions = rule.markerConditions,
                itemFilters = rule.itemFilters,
                icon = rule.icon,
                iconColor = rule.iconColor and CopyValues(rule.iconColor),
                iconAutomatic = rule.iconAutomatic,
                summary = rule.summary and CopyValues(rule.summary),
                isInactive = rule.isInactive,
                inactiveReason = rule.inactiveReason,
            }
        end
    end
    return rules
end

function this.GetTrackerContext()
    return GetRawSavedRules(), trackerContextRevision
end

function this.GetAutoCategoryProfile()
    if this.character.useCharacterItemList then return this.character end
    return this.accountWide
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
    trackerContextRevision = trackerContextRevision + 1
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
    trackerContextRevision = trackerContextRevision + 1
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
    trackerContextRevision = trackerContextRevision + 1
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
    trackerContextRevision = trackerContextRevision + 1
    this.TrackingSnapshot.UpdateConsumers()
    this.InitializeCurrencyGridColumns()
    this.UpdateEventRegistry()
    this.RefreshItemTrackerPanel()
    if panel == "groups" then this.RefreshCurrencyPanel() end
    return true
end

------------------------------------------------------------------
-- Pattern Matching
------------------------------------------------------------------
function this.ItemMatchesCompiledRule(lowerName, rule, bagId, slotIndex, markerAnswers, filterFacts)
    if lowerName == nil or rule.isInactive then return false end
    local conditions = rule.markerConditions
    local itemFilters = rule.itemFilters
    if itemFilters then
        assert(filterFacts ~= nil, "Item filter matching requires the item's fact context")
    end
    if conditions then
        assert(type(bagId) == "number" and type(slotIndex) == "number",
            "FCO group matching requires the item's bag and slot")
    end
    local supportsMarkers = bagId == BAG_BACKPACK or bagId == BAG_BANK or bagId == BAG_SUBSCRIBER_BANK
    if conditions and markerAnswers == nil and supportsMarkers then
        local ids, seen = {}, {}
        for _, list in ipairs({ conditions.include, conditions.exclude }) do
            for _, markerId in ipairs(list) do
                if not seen[markerId] then
                    seen[markerId] = true
                    ids[#ids + 1] = markerId
                end
            end
        end
        local _, answers = this.FCOItemSaver.ReadMarkers(ids, bagId, slotIndex)
        markerAnswers = answers
    end
    -- Many groups have no patterns, and this runs for every item and group, so skip the call for those.
    local included = next(rule.compiledPatterns) ~= nil
        and LibTimsUtilities.Text.MatchesWildcards(lowerName, rule.compiledPatterns)
    if not included and conditions and supportsMarkers then
        for _, markerId in ipairs(conditions.include) do
            if markerAnswers[markerId] then included = true; break end
        end
    end
    if not included and rule.slotMatcher and (rule.markerId == nil or supportsMarkers) then
        if markerAnswers ~= nil and rule.markerId ~= nil and markerAnswers[rule.markerId] ~= nil then
            included = markerAnswers[rule.markerId]
        else
            assert(type(bagId) == "number" and type(slotIndex) == "number",
                "FCO group matching requires the item's bag and slot")
            included = rule.slotMatcher(bagId, slotIndex)
        end
        assert(type(included) == "boolean", "FCO slot matcher must return a boolean")
    end
    if not included and itemFilters then
        for _, condition in ipairs(itemFilters.include) do
            if this.ItemFilters.Evaluate(condition, filterFacts) == true then included = true; break end
        end
    end
    if not included then return false end

    if next(rule.compiledExcludedPatterns) ~= nil
        and LibTimsUtilities.Text.MatchesWildcards(lowerName, rule.compiledExcludedPatterns) then return false end
    if conditions and supportsMarkers then
        for _, markerId in ipairs(conditions.exclude) do
            if markerAnswers[markerId] then return false end
        end
    end
    if itemFilters then
        for _, condition in ipairs(itemFilters.exclude) do
            if this.ItemFilters.Evaluate(condition, filterFacts) ~= false then return false end
        end
    end
    return true
end

function this.ItemMatchesRuntimeRule(itemLink, rule, bagId, slotIndex)
    if rule.isInactive then return false end
    local name = GetItemLinkName(itemLink)
    if not name then return false end
    local facts = rule.itemFilters and this.ItemFilters.NewFacts(itemLink, bagId, slotIndex) or nil
    return this.ItemMatchesCompiledRule(name:lower(), rule, bagId, slotIndex, nil, facts)
end

------------------------------------------------------------------
-- Update Display List
------------------------------------------------------------------
function this.GetTrackedItemCount(itemId)
    if not itemId then return 0 end

    local bagList = { BAG_BACKPACK }
    if IsESOPlusSubscriber() then
        table.insert(bagList, BAG_VIRTUAL)
    end

    local contents = this.InventoryScanner.GetBagContents(bagList, function(item)
        return item.itemId == itemId
    end)

    local total = 0
    for _, item in ipairs(contents) do
        total = total + item.count
    end

    return total
end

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

------------------------------------------------------------------
-- Internal Helpers & Scan Engine
------------------------------------------------------------------
local function addToRuleIndex(ruleIndex, ruleIndexSets, ruleName, itemId)
    if ruleIndexSets then
        if ruleIndexSets[ruleName][itemId] then return end
        ruleIndexSets[ruleName][itemId] = true
        ruleIndex[ruleName] = ruleIndex[ruleName] or {}
        table.insert(ruleIndex[ruleName], itemId)
        return
    end

    local list = ruleIndex[ruleName]
    if list then
        for _, id in ipairs(list) do
            if id == itemId then return end
        end
    else
        list = {}
        ruleIndex[ruleName] = list
    end
    table.insert(list, itemId)
end

local function findMatchingRulesCompiled(lowerName, compiledRules, itemData)
    local matchedRules = {}
    if lowerName == nil then return matchedRules end
    local markerIds, seen = {}, {}
    for _, rule in pairs(compiledRules) do
        if not rule.isInactive and rule.markerConditions then
            for _, list in ipairs({ rule.markerConditions.include, rule.markerConditions.exclude }) do
                for _, markerId in ipairs(list) do
                    if not seen[markerId] then
                        seen[markerId] = true
                        markerIds[#markerIds + 1] = markerId
                    end
                end
            end
        end
    end
    local markerAnswers
    if #markerIds > 0 and (itemData.bagId == BAG_BACKPACK or itemData.bagId == BAG_BANK
        or itemData.bagId == BAG_SUBSCRIBER_BANK) then
        local _
        _, markerAnswers = this.FCOItemSaver.ReadMarkers(markerIds, itemData.bagId, itemData.slotIndex)
    end
    local filterFacts
    for ruleName, rule in pairs(compiledRules) do
        if rule.itemFilters and not rule.isInactive and filterFacts == nil then
            filterFacts = this.ItemFilters.NewFacts(itemData.link, itemData.bagId, itemData.slotIndex)
        end
        if this.ItemMatchesCompiledRule(lowerName, rule, itemData.bagId, itemData.slotIndex, markerAnswers, filterFacts) then
            matchedRules[ruleName] = true
        end
    end
    return matchedRules
end

local function hasAnyMatch(matchedRules)
    for _ in pairs(matchedRules) do return true end
    return false
end

local function updateItemCounts(itemRecord, count, isBank)
    if not isBank then
        itemRecord.bagCount = itemRecord.bagCount + count
    end
    itemRecord.bankCount = itemRecord.bankCount + count
end

local function registerItemRules(itemRecord, groups, ruleIndex, ruleIndexSets, matchedRules, itemData, isBank)
    for ruleName in pairs(matchedRules) do
        itemRecord.matchedRules[ruleName] = true
        addToRuleIndex(ruleIndex, ruleIndexSets, ruleName, itemData.itemId)

        if groups then
            local group = groups[ruleName]
            local groupItem = group.items[itemData.itemId]
            if not groupItem then
                groupItem = {
                    itemId = itemData.itemId,
                    link = itemData.link,
                    icon = itemData.icon or GetItemLinkIcon(itemData.link),
                    bagCount = 0,
                    bankCount = 0,
                }
                group.items[itemData.itemId] = groupItem
            end
            updateItemCounts(groupItem, itemData.count, isBank)
            updateItemCounts(group, itemData.count, isBank)
        end
    end
end

local function recordMatchedItem(masterItems, groups, ruleIndex, ruleIndexSets, trackedItems,
    matchedRules, itemData, isBank)
    local itemId = itemData.itemId
    local link = itemData.link
    local isTracked = trackedItems and trackedItems[itemId] ~= nil

    if not isTracked and not hasAnyMatch(matchedRules) then return end

    if not masterItems[itemId] then
        masterItems[itemId] = {
            itemId = itemId,
            link = link,
            icon = itemData.icon or GetItemLinkIcon(link),
            bagCount = 0,
            bankCount = 0,
            matchedRules = {},
        }
    end

    local itemRecord = masterItems[itemId]
    updateItemCounts(itemRecord, itemData.count, isBank)
    registerItemRules(itemRecord, groups, ruleIndex, ruleIndexSets, matchedRules, itemData, isBank)
end

local function evaluateAndRecordItem(masterItems, groups, ruleIndex, ruleIndexSets, trackedItems,
    compiledRules, itemData, isBank, diagnostic)
    if diagnostic and diagnostic.Checkpoint then diagnostic.Checkpoint() end
    local itemName = diagnostic and diagnostic.GetName(itemData.link) or GetItemLinkName(itemData.link)
    local lowerName = itemName and (diagnostic and diagnostic.NormalizeName(itemName) or itemName:lower())
    local matchedRules = findMatchingRulesCompiled(lowerName, compiledRules, itemData)
    recordMatchedItem(masterItems, groups, ruleIndex, ruleIndexSets, trackedItems,
        matchedRules, itemData, isBank)
end

local function addRescuePassForTrackedItems(masterItems, trackedItems)
    if not trackedItems then return end
    
    for itemId, data in pairs(trackedItems) do
        if not masterItems[itemId] then
            masterItems[itemId] = {
                itemId = itemId,
                link = data.link,
                icon = data.icon or GetItemLinkIcon(data.link),
                bagCount = 0,
                bankCount = 0,
                matchedRules = {},
            }
        end
    end
end

local function BuildMasterItemList(trackedItems, activeRules, bagIdList, collectGroupBookkeeping,
    diagnostic, groupSlotLists, prepareIndexedGroups)
    assert(type(collectGroupBookkeeping) == "boolean", "collectGroupBookkeeping must be a boolean")
    local masterItems = {}
    local groups = collectGroupBookkeeping and {} or nil
    local ruleIndex = {}
    local ruleIndexSets = collectGroupBookkeeping and {} or nil

    local compiledRules = {}
    for ruleName, ruleData in pairs(activeRules) do
        if diagnostic and diagnostic.Checkpoint then diagnostic.Checkpoint() end
        assert(type(ruleData.compiledPatterns) == "table", "Rule " .. ruleName .. " is missing compiledPatterns")
        assert(type(ruleData.compiledExcludedPatterns) == "table",
            "Rule " .. ruleName .. " is missing compiledExcludedPatterns")
        compiledRules[ruleName] = {
            compiledPatterns = ruleData.compiledPatterns,
            compiledExcludedPatterns = ruleData.compiledExcludedPatterns,
            slotMatcher = ruleData.slotMatcher,
            markerKey = ruleData.markerKey,
            markerId = ruleData.markerId,
            markerConditions = ruleData.markerConditions,
            itemFilters = ruleData.itemFilters,
            isInactive = ruleData.isInactive,
        }
        if collectGroupBookkeeping then
            groups[ruleName] = {
                displayName = ruleData.displayName,
                items = {},
                bagCount = 0,
                bankCount = 0,
            }
            ruleIndexSets[ruleName] = {}
        end
    end

    local indexed = groupSlotLists ~= nil or prepareIndexedGroups == true
    local capturedBags = indexed and {}
    for _, bagId in ipairs(bagIdList) do
        local isBank = (bagId ~= BAG_BACKPACK)
        local contents = this.InventoryScanner.GetBagContents({ bagId }, nil, diagnostic and diagnostic.Checkpoint)
        if diagnostic then diagnostic.OnBagRead(bagId, contents) end
        if indexed then
            capturedBags[bagId] = contents
        else
            for _, itemData in ipairs(contents) do
                evaluateAndRecordItem(masterItems, groups, ruleIndex, ruleIndexSets, trackedItems,
                    compiledRules, itemData, isBank, diagnostic)
            end
        end
    end

    if indexed then
        if prepareIndexedGroups then groupSlotLists = diagnostic.PrepareGroupSlotLists(compiledRules) end
        local matches = diagnostic.MatchIndexedGroups(compiledRules, groupSlotLists)
        for _, bagId in ipairs(bagIdList) do
            for _, itemData in ipairs(capturedBags[bagId]) do
                if diagnostic.Checkpoint then diagnostic.Checkpoint() end
                if diagnostic.CaptureSlot then diagnostic.CaptureSlot(itemData, matches[itemData]) end
                recordMatchedItem(masterItems, groups, ruleIndex, ruleIndexSets, trackedItems,
                    matches[itemData], itemData, bagId ~= BAG_BACKPACK)
            end
        end
    end

    addRescuePassForTrackedItems(masterItems, trackedItems, diagnostic and diagnostic.Checkpoint)

    return {
        items = masterItems,
        groups = groups,
        ruleIndex = ruleIndex,
    }
end

function this.GetMasterItemList(trackedItems, activeRules, bagIdList)
    return this.TrackingSnapshot.GetPreparedMasterItemList(trackedItems, activeRules, bagIdList)
end

function this.GetMasterItemListForPreparedMatchingDiagnostics(trackedItems, activeRules, bagIdList, diagnostic)
    assert(type(diagnostic) == "table" and type(diagnostic.PrepareGroupSlotLists) == "function"
        and type(diagnostic.MatchIndexedGroups) == "function" and type(diagnostic.OnBagRead) == "function",
        "Prepared matching requires its complete scan context")
    local slotIndex = { bagIds = {}, bags = {}, ruleNames = {}, markerIds = diagnostic.markerIds }
    for index, bagId in ipairs(bagIdList) do
        slotIndex.bagIds[index] = bagId
        slotIndex.bags[bagId] = { order = {}, ordered = {}, slots = {} }
    end
    for ruleKey in pairs(activeRules) do slotIndex.ruleNames[ruleKey] = true end
    local capture = diagnostic.CaptureSlot
    diagnostic.CaptureSlot = function(item, matchedRules)
        capture(item, matchedRules, slotIndex)
    end
    local snapshot = BuildMasterItemList(trackedItems, activeRules, bagIdList, true,
        diagnostic, nil, true)
    return snapshot, slotIndex
end

function this.GetMasterItemListWithoutGroupBookkeepingForPerformanceTest(trackedItems, activeRules, bagIdList)
    return BuildMasterItemList(trackedItems, activeRules, bagIdList, false)
end

function this.EvaluateTrackerSlot(bagId, slotIndex, activeRules)
    local itemData = this.InventoryScanner.ReadSlot(bagId, slotIndex)
    if not itemData then return nil end
    local itemName = GetItemLinkName(itemData.link)
    local lowerName = itemName and itemName:lower()
    return {
        itemData = itemData,
        matchedRules = findMatchingRulesCompiled(lowerName, activeRules, itemData),
    }
end

function this.BuildTrackerSnapshotFromSlotIndex(slotIndex, trackedItems, activeRules)
    local masterItems, groups, ruleIndex, ruleIndexSets = {}, {}, {}, {}
    for ruleName, ruleData in pairs(activeRules) do
        assert(slotIndex.ruleNames[ruleName], "Slot index was not evaluated for rule " .. ruleName)
        groups[ruleName] = {
            displayName = ruleData.displayName,
            items = {},
            bagCount = 0,
            bankCount = 0,
        }
        ruleIndexSets[ruleName] = {}
    end
    for _, bagId in ipairs(slotIndex.bagIds) do
        local bag = slotIndex.bags[bagId]
        for _, slot in ipairs(bag.order) do
            local record = bag.slots[slot]
            if record then
                local matched = {}
                for ruleName in pairs(record.matchedRules) do
                    if activeRules[ruleName] and not activeRules[ruleName].isInactive then
                        matched[ruleName] = true
                    end
                end
                recordMatchedItem(masterItems, groups, ruleIndex, ruleIndexSets, trackedItems,
                    matched, record.itemData, bagId ~= BAG_BACKPACK)
            end
        end
    end
    addRescuePassForTrackedItems(masterItems, trackedItems)
    return { items = masterItems, groups = groups, ruleIndex = ruleIndex }
end

function this.GetTrackerBagIdList()
    local bagIdList = { BAG_BACKPACK, BAG_BANK, BAG_SUBSCRIBER_BANK }
    if IsESOPlusSubscriber() then
        table.insert(bagIdList, BAG_VIRTUAL)
    end
    return bagIdList
end
