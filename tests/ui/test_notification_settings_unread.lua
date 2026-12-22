local FakeUI = require("tests.helpers.fake_ui")
local NotificationSettings = require("WhisperMessenger.UI.MessengerWindow.NotificationSettings")
local RowText = require("WhisperMessenger.UI.MessengerWindow.SettingsSearch.RowText")
local Localization = require("WhisperMessenger.Locale.Localization")
local UnreadVisibility = require("WhisperMessenger.Model.UnreadVisibility")
local FindUI = require("tests.helpers.find_ui")

-- The four "Unread counts" rows; their buttons stand for these values, in order.
local VALUES = { "hidden", "list", "widget" }

local WHISPERS_KEY = "unreadCountWhispers"
local ROWS = {
  { key = WHISPERS_KEY, label = "Unread counts: whispers", defaultButton = 3 },
  { key = "unreadCountGuild", label = "Unread counts: guild", defaultButton = 2 },
  { key = "unreadCountGroups", label = "Unread counts: party, raid and instance", defaultButton = 2 },
  { key = "unreadCountCommunities", label = "Unread counts: communities", defaultButton = 2 },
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

  local function assertOnlyLit(page, row, expected, case)
    local buttons = FindUI.selectorButtons(page.frame, row.label)
    assert(#buttons == #VALUES, row.key .. " has three buttons, got " .. #buttons)
    for index, button in ipairs(buttons) do
      assert(button._selected == (index == expected), row.key .. " " .. case .. ": button " .. index)
    end
  end

  -- Lowercased label and tooltip of one button.
  local function buttonText(page, row, index)
    return RowText.Collect(FindUI.selectorButtons(page.frame, row.label)[index])
  end

  for _, row in ipairs(ROWS) do
    local isGroupRow = row.key ~= WHISPERS_KEY

    -- test_unset_lights_the_default
    do
      assertOnlyLit(build({}), row, row.defaultButton, "unset")
    end

    -- test_a_saved_choice_is_lit
    do
      for index, value in ipairs(VALUES) do
        assertOnlyLit(build({ [row.key] = value }), row, index, "saved " .. value)
      end
      assertOnlyLit(build({ [row.key] = "sideways" }), row, row.defaultButton, "broken value")
      assertOnlyLit(build({ [row.key] = false }), row, row.defaultButton, "saved false")
    end

    -- test_a_click_saves_only_its_own_key
    do
      for index, value in ipairs(VALUES) do
        local page, changes = build({})
        FindUI.click(FindUI.selectorButtons(page.frame, row.label)[index])
        assert(changes[row.key] == value and changes.count == 1, row.key .. " saves only " .. value)
        assertOnlyLit(page, row, index, "clicked " .. value)
      end
    end

    -- test_reset_restores_the_default
    do
      local page, changes = build({ [row.key] = "hidden" })
      FindUI.click(FindUI.byLabel(page.frame, "Reset to Defaults"))
      assert(changes[row.key] == UnreadVisibility.DEFAULTS[row.key], "reset saves the default of " .. row.key)
      assertOnlyLit(page, row, row.defaultButton, "after reset")
    end

    -- test_only_group_rows_promise_a_mention
    do
      local hiddenText = buttonText(build({}), row, 1)
      assert(string.find(hiddenText, "unread messages are still kept", 1, true), row.key .. " explains Hidden")
      local promisesMention = string.find(hiddenText, "a mention of your name", 1, true) ~= nil
      assert(promisesMention == isGroupRow, row.key .. " mention promise")
    end

    -- test_only_group_rows_warn_about_the_games_chat
    do
      local widgetText = buttonText(build({}), row, 3)
      assert(string.find(widgetText, "the widget and the minimap button", 1, true), row.key .. " explains the widget")
      local warns = string.find(widgetText, "not in the game's own chat", 1, true) ~= nil
      assert(warns == isGroupRow, row.key .. " game chat warning")
    end
  end

  -- test_labels_follow_the_language
  do
    local page = build({})
    Localization.Configure({ language = "deDE" })
    page.setLanguage()
    Localization.Configure({ language = "enUS" })
    local germanGuild = FindUI.selectorButtons(page.frame, "Ungelesen-Zähler: Gilde")
    assert(germanGuild[1].label:GetText() == "Ausgeblendet", "buttons are set again on a language change")
  end
end
