-- Tracking/ItemDatabase.lua
local this = InventoryCompanion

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
