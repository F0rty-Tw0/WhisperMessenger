-- Battle.net whispers deliver item links without their quality colour
-- ("|Hitem:...|h[Name]|h" with no "|c...|r" around it). ItemLinkColor puts
-- the colour back from the item's quality; links that already carry one stay.
local ItemLinkColor = require("WhisperMessenger.UI.Hyperlinks.ItemLinkColor")
local Hyperlinks = require("WhisperMessenger.UI.Hyperlinks")

local BARE_GLOVES = "|Hitem:4768::::::::15:1489:::::::::|h[Adept's Gloves]|h"
local RARE_HEX = "|cff0070dd"
local QUALITIES = { [4768] = 3 }

local function eq(actual, expected, label)
  assert(actual == expected, label .. ": expected " .. tostring(expected) .. ", got " .. tostring(actual))
end

local function withItemApi(fn)
  local savedItem, savedColors, savedInfo = _G.C_Item, _G.ITEM_QUALITY_COLORS, _G.GetItemInfo
  _G.C_Item = {
    GetItemQualityByID = function(itemID)
      return QUALITIES[itemID]
    end,
  }
  _G.ITEM_QUALITY_COLORS = { [3] = { hex = RARE_HEX } }
  _G.GetItemInfo = nil
  local ok, err = pcall(fn)
  _G.C_Item, _G.ITEM_QUALITY_COLORS, _G.GetItemInfo = savedItem, savedColors, savedInfo
  assert(ok, err)
end

return function()
  withItemApi(function()
    -- test_apply_colours_bare_item_link_by_quality
    eq(ItemLinkColor.Apply("look " .. BARE_GLOVES .. " ok"), "look " .. RARE_HEX .. BARE_GLOVES .. "|r ok", "bare link")

    -- test_apply_keeps_link_that_already_has_a_hex_colour
    local hexLink = "|cff1eff00" .. BARE_GLOVES .. "|r"
    eq(ItemLinkColor.Apply(hexLink), hexLink, "hex-coloured link")

    -- test_apply_keeps_link_that_already_has_a_named_colour
    local namedLink = "|cnIQ2:" .. BARE_GLOVES .. "|r"
    eq(ItemLinkColor.Apply(namedLink), namedLink, "named-colour link")

    -- test_apply_leaves_link_when_quality_unknown
    local uncached = "|Hitem:999::::|h[Unknown]|h"
    eq(ItemLinkColor.Apply(uncached), uncached, "uncached item")

    -- test_apply_leaves_text_without_item_links
    eq(ItemLinkColor.Apply("|Hspell:1|h[Spell]|h"), "|Hspell:1|h[Spell]|h", "spell link")

    -- test_bubble_text_colours_bare_item_link
    eq(Hyperlinks.FormatTextForDisplay(BARE_GLOVES), RARE_HEX .. BARE_GLOVES .. "|r", "bubble text")
  end)

  -- test_apply_falls_back_to_get_item_info_without_c_item
  withItemApi(function()
    _G.C_Item = nil
    _G.GetItemInfo = function(itemID)
      return "Adept's Gloves", "link", QUALITIES[itemID]
    end
    eq(ItemLinkColor.Apply(BARE_GLOVES), RARE_HEX .. BARE_GLOVES .. "|r", "GetItemInfo fallback")
  end)

  -- test_apply_colours_every_quality_from_poor_to_heirloom
  withItemApi(function()
    _G.C_Item.GetItemQualityByID = function(itemID)
      return itemID - 100
    end
    _G.ITEM_QUALITY_COLORS = {}
    for quality = 0, 7 do
      _G.ITEM_QUALITY_COLORS[quality] = { hex = "|cff00000" .. quality }
    end
    for quality = 0, 7 do
      local link = "|Hitem:" .. (100 + quality) .. "::::|h[Item]|h"
      eq(ItemLinkColor.Apply(link), "|cff00000" .. quality .. link .. "|r", "quality " .. quality)
    end
  end)

  -- test_apply_asks_the_game_to_load_an_item_with_unknown_quality
  withItemApi(function()
    local requested = {}
    _G.C_Item.RequestLoadItemDataByID = function(itemID)
      requested[#requested + 1] = itemID
    end
    ItemLinkColor.Apply("|Hitem:999::::|h[Unknown]|h")
    eq(requested[1], 999, "requested item data")
  end)

  -- test_loaded_item_tells_watchers_once
  withItemApi(function()
    local calls = 0
    local owner = {}
    ItemLinkColor.Watch(owner, function()
      calls = calls + 1
    end)
    ItemLinkColor.Apply("|Hitem:998::::|h[Late]|h")
    ItemLinkColor.HandleItemInfo(998, true)
    ItemLinkColor.HandleItemInfo(998, true)
    ItemLinkColor.Watch(owner, nil)
    eq(calls, 1, "watcher calls")
  end)

  -- test_item_no_bubble_waits_for_does_not_tell_watchers
  withItemApi(function()
    local calls = 0
    local owner = {}
    ItemLinkColor.Watch(owner, function()
      calls = calls + 1
    end)
    ItemLinkColor.HandleItemInfo(12345, true)
    ItemLinkColor.Watch(owner, nil)
    eq(calls, 0, "watcher calls")
  end)

  -- test_items_loaded_in_one_frame_tell_watchers_once
  withItemApi(function()
    local savedTimer = _G.C_Timer
    local queued = {}
    _G.C_Timer = {
      After = function(_seconds, callback)
        queued[#queued + 1] = callback
      end,
    }
    local calls = 0
    local owner = {}
    ItemLinkColor.Watch(owner, function()
      calls = calls + 1
    end)
    ItemLinkColor.Apply("|Hitem:996::::|h[A]|h |Hitem:995::::|h[B]|h")
    ItemLinkColor.HandleItemInfo(996, true)
    ItemLinkColor.HandleItemInfo(995, true)
    for _, callback in ipairs(queued) do
      callback()
    end
    ItemLinkColor.Watch(owner, nil)
    _G.C_Timer = savedTimer
    eq(calls, 1, "watcher calls")
  end)
end
