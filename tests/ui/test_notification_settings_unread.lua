local FakeUI = require("tests.helpers.fake_ui")
local NotificationSettings = require("WhisperMessenger.UI.MessengerWindow.NotificationSettings")
local RowText = require("WhisperMessenger.UI.MessengerWindow.SettingsSearch.RowText")
local Localization = require("WhisperMessenger.Locale.Localization")
local Theme = require("WhisperMessenger.UI.Theme")
local UnreadVisibility = require("WhisperMessenger.Model.UnreadVisibility")
local FindUI = require("tests.helpers.find_ui")

-- The four rows of the "Unread counts" table; their buttons stand for these values, in order.
local VALUES = { "hidden", "list", "widget" }

local WHISPERS_KEY = "unreadCountWhispers"
local ROWS = {
  { key = WHISPERS_KEY, label = "Whispers", defaultButton = 3 },
  { key = "unreadCountGuild", label = "Guild", defaultButton = 2 },
  { key = "unreadCountGroups", label = "Party, raid, instance", defaultButton = 2 },
  { key = "unreadCountCommunities", label = "Communities", defaultButton = 2 },
}

-- Fake frames and texts start hidden; the game shows them, and search reads
-- only shown ones.
local function newShowingFactory()
  local plain = FakeUI.NewFactory()
  return {
    CreateFrame = function(...)
      local frame = plain.CreateFrame(...)
      frame:Show()
      local createFontString = frame.CreateFontString
      rawset(frame, "CreateFontString", function(...)
        local fontString = createFontString(...)
        fontString:Show()
        return fontString
      end)
      return frame
    end,
  }
end

return function()
  local factory = newShowingFactory()
  local parent = factory.CreateFrame("Frame", "UIParent", nil)

  -- Builds the page; changes[key] and changes.count record what it saves.
  local function build(config)
    local changes = { count = 0, times = {} }
    local page = NotificationSettings.Create(factory, parent, config, {
      onChange = function(key, value)
        changes[key] = value
        changes.count = changes.count + 1
        changes.times[key] = (changes.times[key] or 0) + 1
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
      assert(changes.times[row.key] == 1, "reset saves " .. row.key .. " once")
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
    for _, german in ipairs({ "Ungelesen-Zähler", "Ausgeblendet", "Chatliste", "Überall", "Flüstern", "Communitys" }) do
      assert(FindUI.text(page.frame, german), german .. " after a language change")
    end
    assert(FindUI.selectorButtons(page.frame, "Gilde")[1]._tooltipTitle == "Ausgeblendet", "tooltips follow too")
  end

  -- test_the_table_hangs_between_its_neighbours_on_the_page
  do
    local page = build({})
    local unreadTable = FindUI.byLabel(page.frame, "Unread counts").parent
    local function assertBelow(region, above, case)
      local point, relative, relativePoint, _, offsetY = unpack(region.point or {})
      assert(point == "TOPLEFT" and relative == above and relativePoint == "BOTTOMLEFT", case)
      assert((offsetY or 0) < 0, case .. ", with a gap and no overlap")
    end
    assertBelow(unreadTable, FindUI.byLabel(page.frame, "Flash taskbar on new whisper"), "table below the taskbar row")
    assertBelow(FindUI.byLabel(page.frame, "Reset to Defaults"), unreadTable, "reset button below the table")
  end

  -- test_a_theme_change_on_the_page_repaints_the_table
  do
    local page = build({})
    local newColor = { 0.11, 0.22, 0.33, 1 }
    local colors = setmetatable({ text_secondary = newColor }, { __index = Theme.COLORS })
    page.refreshTheme(setmetatable({ COLORS = colors }, { __index = Theme }))
    local painted = FindUI.text(page.frame, "Everywhere").textColor
    for i = 1, 3 do
      assert(painted[i] == newColor[i], "column name takes the new theme, colour part " .. i)
    end
  end

  -- test_search_finds_the_table_by_every_word_on_it
  do
    local unreadTable = FindUI.byLabel(build({}).frame, "Unread counts").parent
    local found = RowText.Collect(unreadTable)
    for _, word in ipairs({ "unread counts", "guild", "everywhere", "minimap", "mention" }) do
      assert(string.find(found, word, 1, true), "search finds " .. word)
    end
    local _, count = string.gsub(found, "everywhere", "")
    assert(count == 5, "its column and four tooltips, not the hidden measuring text, got " .. count)
  end
end
