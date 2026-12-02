-- Delete all title-bar button: starts hidden, names its action in the
-- tooltip, and lists the chats on the current tab that are not pinned.
local FakeUI = require("tests.helpers.fake_ui")
local Theme = require("WhisperMessenger.UI.Theme")
local DeleteAllButton = require("WhisperMessenger.UI.MessengerWindow.ChromeBuilder.DeleteAllButton")
local Localization = require("WhisperMessenger.Locale.Localization")

local function keysOf(items)
  local keys = {}
  for index, item in ipairs(items) do
    keys[index] = item.conversationKey
  end
  return table.concat(keys, ",")
end

local function withTooltip(fn)
  local saved = _G.GameTooltip
  local state = {}
  _G.GameTooltip = {
    SetOwner = function() end,
    SetText = function(_, text)
      state.text = text
    end,
    Show = function() end,
    Hide = function() end,
  }
  local ok, err = pcall(fn, state)
  _G.GameTooltip = saved
  assert(ok, err)
end

local CONTACTS = {
  { conversationKey = "w1", channel = "WOW" },
  { conversationKey = "w2", channel = "WOW", pinned = true },
  { conversationKey = "w3", channel = "BN" },
  { conversationKey = "g1", channel = "PARTY" },
  { conversationKey = "g2", channel = "PARTY", pinned = true },
  { conversationKey = "r1", channel = "WOW", isRequest = true },
}

return function()
  Localization.Configure({ language = "enUS" })

  -- test_whispers_tab_returns_unpinned_whispers_only
  assert(keysOf(DeleteAllButton.DeletableChats(CONTACTS, "whispers", true)) == "w1,w3", "whispers: unpinned whispers only")

  -- test_groups_tab_returns_unpinned_groups_only
  assert(keysOf(DeleteAllButton.DeletableChats(CONTACTS, "groups", true)) == "g1", "groups: unpinned groups only")

  -- test_groups_tab_with_group_chats_off_falls_back_to_whispers
  assert(keysOf(DeleteAllButton.DeletableChats(CONTACTS, "groups", false)) == "w1,w3", "groups off: whispers fallback")

  -- test_requests_tab_returns_only_requests
  assert(keysOf(DeleteAllButton.DeletableChats(CONTACTS, "requests", true)) == "r1", "requests: requests only")

  -- test_empty_or_nil_input_returns_empty_list
  local fromEmpty = DeleteAllButton.DeletableChats({}, "whispers", true)
  assert(type(fromEmpty) == "table" and #fromEmpty == 0, "empty input: empty list")
  local fromNil = DeleteAllButton.DeletableChats(nil, "whispers", true)
  assert(type(fromNil) == "table" and #fromNil == 0, "nil input: empty list")

  local factory = FakeUI.NewFactory()
  local parent = factory.CreateFrame("Frame", "UIParent", nil)
  local deleteAll = DeleteAllButton.Create(factory, parent, Theme)
  local button = deleteAll.button

  -- test_button_uses_delete_all_glyph
  assert(button._wmGlyph.texturePath == Theme.TEXTURES.title_delete_all_icon, "trash glyph")
  assert(Theme.TEXTURES.title_delete_all_icon == "Interface\\AddOns\\WhisperMessenger\\Media\\remove.png", "remove.png texture")

  -- test_button_starts_hidden
  assert(button:IsShown() == false, "hidden at start")

  -- test_set_shown_true_shows_button
  deleteAll.setShown(true)
  assert(button:IsShown() == true, "setShown(true) shows")

  -- test_set_shown_false_hides_button
  deleteAll.setShown(false)
  assert(button:IsShown() == false, "setShown(false) hides")

  -- test_hover_tooltip_says_delete_all
  withTooltip(function(tooltip)
    button:GetScript("OnEnter")(button)
    assert(tooltip.text == "Delete all", "tooltip names the action")
  end)

  -- test_apply_theme_is_exposed
  assert(type(deleteAll.applyTheme) == "function", "applyTheme exposed")
end
