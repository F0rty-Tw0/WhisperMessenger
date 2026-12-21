local FakeUI = require("tests.helpers.fake_ui")
local NotificationSettings = require("WhisperMessenger.UI.MessengerWindow.NotificationSettings")
local RowText = require("WhisperMessenger.UI.MessengerWindow.SettingsSearch.RowText")
local Localization = require("WhisperMessenger.Locale.Localization")
local FindUI = require("tests.helpers.find_ui")

local SWITCHES = {
  { key = "showUnreadWhispers", label = "Show unread counts for whispers" },
  { key = "showUnreadGuild", label = "Show unread counts for guild" },
  { key = "showUnreadGroups", label = "Show unread counts for party, raid and instance" },
  { key = "showUnreadCommunities", label = "Show unread counts for communities" },
}

return function()
  local factory = FakeUI.NewFactory()
  local parent = factory.CreateFrame("Frame", "UIParent", nil)

  -- Builds the page; changes[key] and changes.count record what it saves.
  local function build(config)
    local changes = { count = 0 }
    local page = NotificationSettings.Create(factory, parent, config, {
      onChange = function(key, value)
        changes[key] = value
        changes.count = changes.count + 1
      end,
    })
    return page, changes
  end

  for _, switch in ipairs(SWITCHES) do
    -- test_switch_is_on_when_unset
    do
      local page = build({})
      assert(FindUI.isToggleOn(FindUI.toggle(page.frame, switch.label)) == true, switch.key .. " starts on")
    end

    -- test_switch_shows_saved_off
    do
      local page = build({ [switch.key] = false })
      assert(FindUI.isToggleOn(FindUI.toggle(page.frame, switch.label)) == false, switch.key .. " shows saved off")
    end

    -- test_click_saves_only_its_own_key
    do
      local page, changes = build({})
      FindUI.click(FindUI.toggle(page.frame, switch.label))
      assert(changes[switch.key] == false and changes.count == 1, switch.key .. " saves only itself")
    end

    -- test_reset_turns_it_back_on
    do
      local page, changes = build({ [switch.key] = false })
      FindUI.click(FindUI.byLabel(page.frame, "Reset to Defaults"))
      assert(changes[switch.key] == true, "reset turns " .. switch.key .. " back on")
    end

    -- test_only_the_whispers_tooltip_drops_the_mention_promise
    do
      local page = build({})
      local rowText = RowText.Collect(FindUI.byLabel(page.frame, switch.label))
      assert(string.find(rowText, "hides the unread number", 1, true), switch.key .. " explains itself")
      local promisesMention = string.find(rowText, "a mention of your name", 1, true) ~= nil
      assert(promisesMention == (switch.key ~= "showUnreadWhispers"), switch.key .. " mention promise")
    end
  end

  -- test_labels_follow_the_language
  do
    local page = build({})
    Localization.Configure({ language = "deDE" })
    page.setLanguage()
    local ok, toggle = pcall(FindUI.toggle, page.frame, "Ungelesen-Zähler für Gilde anzeigen")
    Localization.Configure({ language = "enUS" })
    assert(ok and toggle ~= nil, "labels are set again on a language change")
  end
end
