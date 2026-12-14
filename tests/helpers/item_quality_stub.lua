-- Stubs the game's item quality lookup for one call: every item is rare
-- (quality 3, colour "|cff0070dd"). Restores the real globals afterwards.
local ItemQualityStub = {}

ItemQualityStub.RARE_HEX = "|cff0070dd"

function ItemQualityStub.WithRareItems(fn)
  local savedItem, savedColors, savedInfo = _G.C_Item, _G.ITEM_QUALITY_COLORS, _G.GetItemInfo
  _G.C_Item = {
    GetItemQualityByID = function()
      return 3
    end,
  }
  _G.ITEM_QUALITY_COLORS = { [3] = { hex = ItemQualityStub.RARE_HEX } }
  _G.GetItemInfo = nil
  local ok, err = pcall(fn)
  _G.C_Item, _G.ITEM_QUALITY_COLORS, _G.GetItemInfo = savedItem, savedColors, savedInfo
  if not ok then
    error(err, 0)
  end
end

return ItemQualityStub
