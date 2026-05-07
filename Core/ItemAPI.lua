-- Refactor Addon - Item API Compatibility Layer
--
-- WoW 16.0 ("Forever") removed the legacy global item APIs GetItemInfo and
-- GetItemInfoInstant. Calling them now raises "attempt to call a nil value".
-- This module exposes normalized accessors that behave the same on every
-- client version: the modern C_Item namespace is used when available, the
-- legacy globals are only used as a fallback on older clients.
--
-- Layout reference (modern C_Item namespace):
--   C_Item.GetItemInfo(item)       -> name, link, quality, itemLevel, reqLevel,
--                                     class, subclass, maxStack, equipLoc, icon,
--                                     vendorPrice, classID, subClassID, ...
--   C_Item.GetItemInfoInstant(item) -> itemID, itemType, itemSubType, equipLoc,
--                                     icon, classID, subClassID
--
-- Layout reference (legacy globals, removed in 16.0):
--   GetItemInfo(item)       -> name, link, quality, itemLevel, reqLevel,
--                              classID, subClassID, maxStack, equipLoc, texture,
--                              sellPrice, ...
--   GetItemInfoInstant(item) -> itemID, itemName, itemLink, itemType,
--                              itemSubType, classID, subClassID, equipLoc, icon

local addonName, addon = ...

local C_ItemGetItemInfo = C_Item and C_Item.GetItemInfo or nil
local C_ItemGetItemInfoInstant = C_Item and C_Item.GetItemInfoInstant or nil
local LegacyGetItemInfo = _G.GetItemInfo
local LegacyGetItemInfoInstant = _G.GetItemInfoInstant

local ItemAPI = {}
addon.ItemAPI = ItemAPI

----------------------------------------------
-- Internal fetchers
----------------------------------------------

-- Returns: itemID, itemType, itemSubType, classID, subClassID
local function FetchInstant(item)
    if not item then return nil end

    if C_ItemGetItemInfoInstant then
        local itemID, itemType, itemSubType, _, _, classID, subClassID = C_ItemGetItemInfoInstant(item)
        if itemID then
            return itemID, itemType, itemSubType, classID, subClassID
        end
    end

    if LegacyGetItemInfoInstant then
        local itemID, _, _, itemType, itemSubType, classID, subClassID = LegacyGetItemInfoInstant(item)
        if itemID then
            return itemID, itemType, itemSubType, classID, subClassID
        end
    end

    return nil
end

-- Returns: name, link, quality, itemLevel, reqLevel, classID, subClassID,
--          maxStack, equipLoc, texture, sellPrice
local function FetchInfo(item)
    if not item then return nil end

    if C_ItemGetItemInfo then
        local name, link, quality, itemLevel, reqLevel, class, subclass
        local maxStack, equipLoc, texture, sellPrice, classID, subClassID
        name, link, quality, itemLevel, reqLevel, class, subclass, maxStack,
            equipLoc, texture, sellPrice, classID, subClassID = C_ItemGetItemInfo(item)

        if name then
            -- classID / subClassID live at positions 12/13 in the C_Item layout
            if type(classID) ~= "number" and type(class) == "number" then
                classID = class
            end
            if type(subClassID) ~= "number" and type(subclass) == "number" then
                subClassID = subclass
            end

            return name, link, quality, itemLevel, reqLevel, classID, subClassID,
                maxStack, equipLoc, texture, sellPrice
        end
    end

    if LegacyGetItemInfo then
        return LegacyGetItemInfo(item)
    end

    return nil
end

----------------------------------------------
-- Public accessors
----------------------------------------------

-- Full item info, classic layout
function ItemAPI.GetItemInfo(item)
    return FetchInfo(item)
end

-- itemID, itemType, itemSubType, classID, subClassID
function ItemAPI.GetItemInfoInstant(item)
    return FetchInstant(item)
end

-- Numeric item id
function ItemAPI.GetItemID(item)
    if not item then return nil end

    local itemID = FetchInstant(item)
    if itemID then return itemID end

    -- Last resort: parse the id out of an item link
    if type(item) == "string" then
        return tonumber(item:match("^%[?[Ii]tem:(%d+)"))
    end

    return nil
end

-- itemType ("Armor", "Weapon", ...) and itemSubType ("Cloth", "Housing Decor", ...)
function ItemAPI.GetItemType(item)
    local _, itemType, itemSubType = FetchInstant(item)
    if not itemType then return nil end
    return itemType, itemSubType
end

-- Numeric class id and sub class id
function ItemAPI.GetItemClassIDs(item)
    local _, _, _, classID, subClassID = FetchInstant(item)
    if not classID then return nil end
    return classID, subClassID
end

-- Rarity / quality (0 = poor ... 8 = wow token)
function ItemAPI.GetItemQuality(item)
    local _, _, quality = FetchInfo(item)
    return quality
end

-- Item level
function ItemAPI.GetItemLevel(item)
    local _, _, _, itemLevel = FetchInfo(item)
    return itemLevel
end

-- Vendor sell price
function ItemAPI.GetItemSellPrice(item)
    local _, _, _, _, _, _, _, _, _, _, sellPrice = FetchInfo(item)
    return sellPrice
end
