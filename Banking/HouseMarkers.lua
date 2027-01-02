-- Banking/HouseMarkers.lua
-- Markers over the chests, assistants and furnishing vault in the player's own house. Those of chests show how many items
-- Auto-Merge would put in, and are also pins on the map. The library draws them.
local this = InventoryCompanion
local merging = this.ChestMerging
local roles = this.AssistantRoles
local WorldMarkers = LibTimsUtilities.WorldMarkers

local houseMarkers = {}
this.HouseMarkers = houseMarkers

local NAME = this.Name .. "_HouseMarkers"
local REFRESH_DELAY_MS, FOLLOW_MS = 500, 200
local CM_ABOVE = 45
local GROWTH = 50 -- percent
local MIN_MAP_SHARE = 0.01 -- No pins on a map where 10 m is less than this: all chests would be one spot.
local GOLD, GREY, LIGHT_BLUE = { 1, 0.75, 0 }, { 0.55, 0.55, 0.55 }, { 0.4, 0.75, 1 }

-- What is marked now, or nil away from an owned house and while the feature is off:
-- { chestSet, otherSet, chests, assistants, all = { { furnitureId, name, marker, x, y, z, bagId, count } }, listeners, isOutdated }
local house
local queue = LibTimsUtilities.CreateRefreshQueue(REFRESH_DELAY_MS)

local function IsInHouse()
    return house ~= nil
end

-- The number of different items that Auto-Merge would move into this chest
function houseMarkers.CountDeposits(bagId, backpackMap)
    local names, count = {}, 0
    for _, entry in ipairs(merging.BuildChestMergePlan(bagId, backpackMap)) do
        if not names[entry.itemName] then
            names[entry.itemName] = true
            count = count + 1
        end
    end
    return count
end

-- Only chests have a count.
local function HasDeposits(thing)
    return thing.count ~= nil and thing.count > 0
end

local function GetColor(thing)
    if not thing.count then return LIGHT_BLUE end
    return HasDeposits(thing) and GOLD or GREY
end

local function GetText(thing)
    local settings = this.accountWide.houseMarkers
    local name, deposits
    if settings.showNames then name = thing.name end
    if settings.showDepositNumbers and HasDeposits(thing) then
        deposits = thing.count .. (thing.count == 1 and " deposit" or " deposits")
    end
    return name, deposits
end

local function GetPosition(furnitureId)
    local minX, _, minZ, maxX, maxY, maxZ = HousingEditorGetFurnitureWorldBounds(furnitureId)
    return (minX + maxX) / 2, maxY + CM_ABOVE, (minZ + maxZ) / 2
end

local function GetSetOptions(showPins)
    local settings = this.accountWide.houseMarkers
    return {
        visibleUpTo = settings.visibleUpTo, startFadingAt = settings.startFadingAt, showTextWithin = settings.showTextWithin,
        textSize = settings.nameSize, detailSize = settings.depositNumberSize,
        growth = GROWTH, minMapShare = MIN_MAP_SHARE, showPins = showPins,
    }
end

local function UpdateCounts()
    if #house.chests == 0 then return end
    local backpackMap = merging.ReadBackpack()
    for _, chest in ipairs(house.chests) do
        local count = houseMarkers.CountDeposits(chest.bagId, backpackMap)
        if count ~= chest.count then
            chest.count = count
            chest.marker.SetColor(GetColor(chest))
            chest.marker.SetPriority(HasDeposits(chest))
            chest.marker.SetText(GetText(chest))
        end
    end
end

local function UpdatePositions(things)
    if house.isOutdated then return end
    for _, thing in ipairs(things) do
        local x, y, z = GetPosition(thing.furnitureId)
        if x ~= thing.x or y ~= thing.y or z ~= thing.z then
            thing.x, thing.y, thing.z = x, y, z
            thing.marker.Move(x, y, z)
        end
    end
end

local function GetNameOfAssistant(collectibleId)
    if GetCollectibleNickname(collectibleId) == "" and roles[collectibleId] then return roles[collectibleId] end
    return merging.GetNameOfCollectible(collectibleId)
end

-- The chests, assistants and vault that are placed. A furniture ID can't be a table key or be compared with ==, as it isn't
-- a valid number to Lua.
local function FindThings()
    local bagOfChest = {}
    for bagId = BAG_HOUSE_BANK_ONE, BAG_HOUSE_BANK_TEN do bagOfChest[GetCollectibleForBag(bagId)] = bagId end
    local vaultId = GetCollectibleForBag(BAG_FURNITURE_VAULT)

    local chests, assistants, all = {}, {}, {}
    local furnitureId = GetNextPlacedHousingFurnitureId(nil)
    while furnitureId do
        local collectibleId = GetCollectibleIdFromFurnitureId(furnitureId)
        if collectibleId ~= 0 then -- Ordinary furniture and bags without a chest have 0.
            local thing = { furnitureId = furnitureId }
            if bagOfChest[collectibleId] then
                thing.name, thing.bagId = merging.GetNameOfCollectible(collectibleId), bagOfChest[collectibleId]
                chests[#chests + 1] = thing
            elseif collectibleId == vaultId then
                thing.name = merging.GetNameOfCollectible(collectibleId)
            elseif GetCollectibleCategoryType(collectibleId) == COLLECTIBLE_CATEGORY_TYPE_ASSISTANT then
                thing.name = GetNameOfAssistant(collectibleId)
                assistants[#assistants + 1] = thing
            end
            if thing.name then all[#all + 1] = thing end
        end
        furnitureId = GetNextPlacedHousingFurnitureId(furnitureId)
    end
    return chests, assistants, all
end

local function AddMarker(set, thing)
    thing.x, thing.y, thing.z = GetPosition(thing.furnitureId)
    local text, detail = GetText(thing)
    thing.marker = set.AddMarker({
        look = WorldMarkers.Looks.Place, x = thing.x, y = thing.y, z = thing.z,
        color = GetColor(thing), hasPriority = HasDeposits(thing), text = text, detail = detail,
    })
end

local function LeaveHouse()
    if not house then return end
    for name, eventCode in pairs(house.listeners) do EVENT_MANAGER:UnregisterForEvent(name, eventCode) end
    EVENT_MANAGER:UnregisterForUpdate(NAME .. "Follow")
    house.chestSet.Remove()
    house.otherSet.Remove()
    house = nil
end

local EnterHouse

local function RequestCounts()
    queue.Request("Counts", UpdateCounts, IsInHouse)
end

local function RequestPositions()
    queue.Request("Positions", function() UpdatePositions(house.all) end, IsInHouse)
end

local function OnFurniturePlacedOrRemoved(_, _, collectibleId)
    if collectibleId == 0 then return end
    house.isOutdated = true -- Until the rebuild, as nobody knows what the game gives as the position of something that is gone
    queue.Request("Rebuild", function()
        LeaveHouse()
        EnterHouse()
    end, IsInHouse)
end

local function Listen(suffix, eventCode, callback)
    local name = NAME .. suffix
    EVENT_MANAGER:RegisterForEvent(name, eventCode, callback)
    house.listeners[name] = eventCode
    return name
end

-- Only for what is there: no listeners for items without a chest, and nothing to follow without an assistant.
local function StartListening()
    Listen("Placed", EVENT_HOUSING_FURNITURE_PLACED, OnFurniturePlacedOrRemoved)
    Listen("Removed", EVENT_HOUSING_FURNITURE_REMOVED, OnFurniturePlacedOrRemoved)
    Listen("Moved", EVENT_HOUSING_FURNITURE_MOVED, RequestPositions)
    if #house.chests > 0 then
        local bagIds = { BAG_BACKPACK }
        for _, chest in ipairs(house.chests) do bagIds[#bagIds + 1] = chest.bagId end
        for _, bagId in ipairs(bagIds) do
            local name = Listen("Bag" .. bagId, EVENT_INVENTORY_SINGLE_SLOT_UPDATE, RequestCounts)
            EVENT_MANAGER:AddFilterForEvent(name, EVENT_INVENTORY_SINGLE_SLOT_UPDATE, REGISTER_FILTER_BAG_ID, bagId)
        end
        Listen("AllItems", EVENT_INVENTORY_FULL_UPDATE, RequestCounts)
    end
    if #house.assistants > 0 then
        EVENT_MANAGER:RegisterForUpdate(NAME .. "Follow", FOLLOW_MS, function() UpdatePositions(house.assistants) end)
    end
end

EnterHouse = function()
    local chests, assistants, all = FindThings()
    local backpackMap = #chests > 0 and merging.ReadBackpack()
    for _, chest in ipairs(chests) do chest.count = houseMarkers.CountDeposits(chest.bagId, backpackMap) end

    local chestSet = WorldMarkers.CreateSet(GetSetOptions(this.accountWide.houseMarkers.showMapPins))
    local otherSet = WorldMarkers.CreateSet(GetSetOptions(false))
    for _, thing in ipairs(all) do AddMarker(thing.bagId and chestSet or otherSet, thing) end
    house = { chestSet = chestSet, otherSet = otherSet, chests = chests, assistants = assistants, all = all, listeners = {} }
    StartListening()
end

local function OnArrived()
    LeaveHouse()
    queue.DropUnneeded()
    if GetCurrentZoneHouseId() == 0 or not IsOwnerOfCurrentHouse() then return end
    EnterHouse()
    -- Once more a little later, in case the game hasn't placed everything yet.
    RequestPositions()
    RequestCounts()
end

local function Start()
    EVENT_MANAGER:RegisterForEvent(NAME, EVENT_PLAYER_ACTIVATED, OnArrived)
end

local function Stop()
    EVENT_MANAGER:UnregisterForEvent(NAME, EVENT_PLAYER_ACTIVATED)
    LeaveHouse()
    queue.DropUnneeded()
end

function houseMarkers.Initialize()
    if this.accountWide.houseMarkers.enabled then Start() end
end

-- Saves a setting and shows its effect at once.
function houseMarkers.ChangeSetting(key, value)
    local settings = this.accountWide.houseMarkers
    assert(type(settings[key]) == type(value), "Not a setting of house markers: " .. tostring(key) .. " = " .. tostring(value))
    if settings[key] == value then return end -- The Defaults button sends every setting, also unchanged ones.
    settings[key] = value
    if key == "enabled" then
        if not value then return Stop() end
        Start()
        OnArrived()
    elseif house then
        house.chestSet.ChangeOptions(GetSetOptions(settings.showMapPins))
        house.otherSet.ChangeOptions(GetSetOptions(false))
        for _, thing in ipairs(house.all) do thing.marker.SetText(GetText(thing)) end
    end
end
