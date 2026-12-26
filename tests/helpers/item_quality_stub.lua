local ItemLinkColor = require("WhisperMessenger.UI.Hyperlinks.ItemLinkColor")

-- Stubs the game's item quality lookup for one call: items are rare
-- (quality 3, colour "|cff0070dd"). Restores the real globals afterwards.
local ItemQualityStub = {}

ItemQualityStub.RARE_HEX = "|cff0070dd"

local function withQuality(qualityOf, fn)
  local savedItem, savedColors, savedInfo = _G.C_Item, _G.ITEM_QUALITY_COLORS, _G.GetItemInfo
  _G.C_Item = { GetItemQualityByID = qualityOf }
  _G.ITEM_QUALITY_COLORS = { [3] = { hex = ItemQualityStub.RARE_HEX } }
  _G.GetItemInfo = nil
  local ok, err = pcall(fn)
  _G.C_Item, _G.ITEM_QUALITY_COLORS, _G.GetItemInfo = savedItem, savedColors, savedInfo
  if not ok then
    error(err, 0)
  end
end

-- Every item is loaded.
function ItemQualityStub.WithRareItems(fn)
  withQuality(function()
    return 3
  end, fn)
end

-- No item is loaded until body(load) calls load(itemID).
function ItemQualityStub.WithUnloadedItems(body)
  local loaded = {}
  withQuality(function(itemID)
    return loaded[itemID] and 3 or nil
  end, function()
    body(function(itemID)
      loaded[itemID] = true
      ItemLinkColor.HandleItemInfo(itemID, true)
    end)
  end)
end

return ItemQualityStub
