local FakeUI = require("tests.helpers.fake_ui")
local FakeTwitchEmotes = require("tests.helpers.fake_twitch_emotes")
local Composer = require("WhisperMessenger.UI.Composer.Composer")
local EmojiPicker = require("WhisperMessenger.UI.Composer.EmojiPicker")
local ReactionAssets = require("WhisperMessenger.UI.ChatBubble.ReactionAssets")
local Theme = require("WhisperMessenger.UI.Theme")
local TwitchEmoteSource = require("WhisperMessenger.UI.TwitchEmotes.Source")
local TwitchEmoteGrid = require("WhisperMessenger.UI.Composer.TwitchEmoteGrid")

local PAD = 6 -- EmojiPicker PADDING
local layout = ReactionAssets.GetPickerLayout()
local SIZE, COLS = layout.buttonSize, layout.columns
local TODAY = SIZE * layout.rows + PAD * 2 -- tests/ui/composer/test_emoji_picker.lua:38
local DIVIDER_Y = -(PAD + layout.rows * SIZE + PAD)
local TITLE_H = 12 -- EmojiPicker TITLE_HEIGHT
local TITLE_Y = DIVIDER_Y - 1 - PAD
local ROWS = TwitchEmoteGrid.VISIBLE_ROWS

local function build(onInsert)
  local factory = FakeUI.NewFactory()
  local parent = factory.CreateFrame("Frame", nil, nil)
  local anchor = factory.CreateFrame("Button", nil, parent)
  return EmojiPicker.Create(factory, parent, anchor, function() end, onInsert or function() end)
end
local function setTwitch(on)
  TwitchEmoteSource.SetEnabled(on)
  TwitchEmoteSource.Invalidate()
end
local function assertToday(p, label)
  assert(p.frame.height == TODAY and p.frame.width == layout.frameWidth, label .. ": today's size, got " .. tostring(p.frame.height))
  assert(not p.twitchDivider:IsShown(), label .. ": no divider")
  assert(not p.twitchTitle:IsShown(), label .. ": no title")
  assert(not (p.twitchGrid and p.twitchGrid.frame:IsShown()), label .. ": no grid")
  assert(#p.buttons == #ReactionAssets.KEYS, label .. ": emoji cells unchanged")
end
local function wheel(p, delta)
  p.twitchGrid.frame.scripts.OnMouseWheel(p.twitchGrid.frame, delta)
end

return function()
  -- test_without_twitch_emotes_the_picker_is_todays
  do
    setTwitch(true)
    local p = build()
    p:open()
    assertToday(p, "unavailable")
    assert(p.twitchGrid == nil, "no Twitch frames built")
  end

  FakeTwitchEmotes.Install()
  -- test_setting_off_is_todays_picker
  do
    setTwitch(false)
    local p = build()
    p:open()
    assertToday(p, "setting off")
  end

  -- test_only_excluded_names_is_todays_picker (Review Focus 4)
  do
    local saved, all = _G.TwitchEmotes_ExcludedSuggestions, {}
    for name in pairs(_G.TwitchEmotes_emoticons) do
      all[#all + 1] = name
    end
    _G.TwitchEmotes_ExcludedSuggestions = all
    setTwitch(true)
    local p = build()
    p:open()
    assertToday(p, "every name excluded")
    _G.TwitchEmotes_ExcludedSuggestions = saved
  end

  -- test_on_adds_a_divider_a_title_and_the_grid_below_the_emojis
  setTwitch(true)
  local names = TwitchEmoteSource.Names()
  local rows = math.min(ROWS, math.ceil(#names / COLS))
  do
    local p = build()
    p:open()
    assert(p.frame.height == TODAY + 1 + PAD + TITLE_H + PAD + rows * SIZE + PAD, "taller by divider, title, rows and paddings")
    local d, c = p.twitchDivider, Theme.COLORS.divider
    assert(d:IsShown() and d.height == 1 and d.width == SIZE * COLS, "1 px line across the grid")
    assert(d.point[4] == PAD and d.point[5] == DIVIDER_Y, "a padding below the emoji grid")
    assert(d.color[1] == c[1] and d.color[2] == c[2] and d.color[3] == c[3], "theme divider colour")
    local t = p.twitchTitle
    assert(t:IsShown() and t:GetText() == "Twitch Emotes", "titled with the addon's name, got " .. tostring(t:GetText()))
    assert(t.point[4] == PAD and t.point[5] == TITLE_Y, "title a padding below the line")
    local g = p.twitchGrid.frame
    assert(g:IsShown() and g.point[4] == PAD and g.point[5] == TITLE_Y - TITLE_H - PAD, "grid a padding below the title")
    assert(p.buttons[1].point[5] == -PAD and #p.buttons == #ReactionAssets.KEYS, "emoji grid unchanged")
    assert(p.twitchGrid.cells[1].name == names[1], "sorted names")
    -- test_refresh_twitch_follows_the_setting_while_open
    TwitchEmoteSource.SetEnabled(false)
    p:refreshTwitch()
    assertToday(p, "turned off while open")
  end

  -- test_without_on_insert_there_is_no_twitch_section
  do
    TwitchEmoteSource.SetEnabled(true)
    local factory = FakeUI.NewFactory()
    local parent = factory.CreateFrame("Frame", nil, nil)
    local p = EmojiPicker.Create(factory, parent, factory.CreateFrame("Button", nil, parent), function() end)
    p:open()
    assertToday(p, "no onInsert")
  end

  -- test_a_disabled_picker_inserts_no_twitch_emote
  do
    local inserted = 0
    local p = build(function()
      inserted = inserted + 1
    end)
    p:open()
    local cell = p.twitchGrid.cells[1]
    cell.scripts.OnClick(cell)
    p:setEnabled(false)
    cell.scripts.OnClick(cell)
    assert(inserted == 1, "enabled inserts, disabled does not: " .. inserted)
  end

  -- test_click_inserts_name_and_space_within_the_byte_cap
  do
    local sends = 0
    local factory = FakeUI.NewFactory()
    local pane = factory.CreateFrame("Frame", nil, nil)
    pane:SetSize(600, 52)
    local composer = Composer.Create(factory, pane, { conversationKey = "me::WOW::x", displayName = "X", channel = "WOW" }, function()
      sends = sends + 1
    end, function() end)
    local picker, input = composer.emojiPicker, composer.input
    local function pick()
      composer.emojiButton.scripts.OnClick(composer.emojiButton)
      local cell = picker.twitchGrid.cells[1]
      cell.scripts.OnClick(cell)
    end
    TwitchEmoteSource.SetEnabled(true)
    input:SetText("hi ")
    input:SetCursorPosition(3)
    pick()
    local insert = names[1] .. " "
    assert(input:GetText() == "hi " .. insert, "name plus one space at the cursor: " .. input:GetText())
    assert(not picker.frame:IsShown() and input:HasFocus() and sends == 0, "closes, focuses, never sends")
    local fits = string.rep("a", 255 - #insert)
    input:SetText(fits)
    input:SetCursorPosition(#fits)
    pick()
    assert(input:GetText() == fits .. insert, "exact fit inserts")
    local over = string.rep("a", 255 - #insert + 1)
    input:SetText(over)
    input:SetCursorPosition(#over)
    pick()
    assert(input:GetText() == over and not picker.frame:IsShown(), "one byte over: nothing, closed")
  end

  -- test_reopen_resets_the_twitch_scroll
  do
    for i = 1, 40 do
      _G.TwitchEmotes_emoticons["Zz" .. i] = "zz" .. i
      _G.TwitchEmotes_defaultpack["zz" .. i] = "Interface\\AddOns\\Fake\\zz" .. i .. ".tga:28:28"
    end
    setTwitch(true)
    local all = TwitchEmoteSource.Names()
    local p = build()
    p:open()
    wheel(p, -1)
    assert(p.twitchGrid.cells[1].name == all[COLS + 1], "scrolled one row")
    p:close()
    p:open()
    assert(p.twitchGrid.cells[1].name == all[1], "reopen starts at the top")
  end

  -- test_attach_nav_reaches_a_grid_built_later
  do
    local targets = {}
    local p = build()
    p:attachNav({
      refresh = function() end,
      onJump = function() end,
      setJumpTarget = function(w, dir, t)
        targets[#targets + 1] = { w, dir, t }
      end,
    })
    p:open()
    local bottom = p.twitchGrid.cells[COLS * (ROWS - 1) + 1]
    local found = false
    for _, t in ipairs(targets) do
      found = found or (t[1] == bottom and t[2] == "DOWN" and t[3] == bottom)
    end
    assert(found, "the grid built at open got the nav")
  end

  -- test_attach_nav_reaches_a_grid_built_earlier
  do
    local jumps = 0
    local p = build()
    p:open()
    p:attachNav({
      refresh = function() end,
      onJump = function()
        jumps = jumps + 1
      end,
      setJumpTarget = function() end,
    })
    assert(jumps == COLS * 2, "the built grid got the nav: one jump per edge cell, got " .. jumps)
  end
  FakeTwitchEmotes.Uninstall()
end
