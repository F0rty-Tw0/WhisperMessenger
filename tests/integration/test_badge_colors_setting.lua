local CompactRuntime = require("tests.helpers.compact_runtime")
local FakeColorPicker = require("tests.helpers.fake_color_picker")
local FindUI = require("tests.helpers.find_ui")
local TabParts = require("tests.helpers.tab_toggle_parts")
local ColorPicker = require("WhisperMessenger.UI.MessengerWindow.AppearanceSettings.ColorPicker")
local Theme = require("WhisperMessenger.UI.Theme")
local Hud = require("WhisperMessenger.UI.Theme.Hud")

-- The "Unread Badge Colors" row, used in the real settings window.

local RED = { 1, 0, 0, 1 }

local function openAppearance(runtime)
  runtime.window.setOptionsVisible(true)
  FindUI.click(FindUI.byLabel(runtime.window.optionsPanel, "Appearance"))
end

local function clickCircle(runtime)
  FindUI.click(FindUI.selectorButtons(runtime.window.optionsPanel, "Unread Badge Colors")[1])
end

-- Opening the messenger selects this chat and marks it read; count it again.
local function makeUnread(runtime)
  runtime.store.conversations[CompactRuntime.KEY].unreadCount = 2
  runtime.refreshWindow()
end

-- Looked up again each time: rows are pooled.
local function rowBadge(runtime)
  for _, row in ipairs(runtime.window.contacts.rows) do
    if row.item and row.item.conversationKey == CompactRuntime.KEY then
      return row.unreadBadge
    end
  end
  error("no whisper row")
end

local function whispersTabBadge(runtime)
  return TabParts.whispers(runtime.window.tabToggle).badge
end

local function hasColor(texture, color)
  for i = 1, 4 do
    if math.abs((texture.vertexColor[i] or 1) - color[i]) > 0.0001 then
      return false
    end
  end
  return true
end

local function assertEveryBadge(runtime, color, context)
  assert(hasColor(rowBadge(runtime).background, color), context .. ": the row")
  assert(hasColor(TabParts.badgeBg(whispersTabBadge(runtime)), color), context .. ": the Whispers tab")
  assert(hasColor(runtime.icon.badgeBackground, color), context .. ": the floating button")
end

-- body(runtime, picker) on a fresh boot with the game's picker faked.
local function run(settings, body)
  settings.compactLayout = false
  FakeColorPicker.With("retail", function(picker)
    CompactRuntime.Run(settings, function(runtime)
      local ok, err = pcall(body, runtime, picker)
      ColorPicker.Close()
      assert(ok, err)
    end)
  end)
end

local function runAll()
  -- test_a_drag_recolors_the_open_messenger
  run({}, function(runtime, picker)
    runtime.toggle()
    openAppearance(runtime)
    makeUnread(runtime)
    assert(rowBadge(runtime).frame.shown == true and whispersTabBadge(runtime).shown == true, "2 unread whispers show")
    assertEveryBadge(runtime, Theme.COLORS.unread_badge, "at first")

    clickCircle(runtime)
    picker:drag(1, 0, 0)
    assertEveryBadge(runtime, RED, "after a drag")

    picker:cancel()
    assertEveryBadge(runtime, Theme.COLORS.unread_badge, "after a cancel")
  end)

  -- test_a_muted_row_stays_gray
  run({ badgeColor = "ff0000" }, function(runtime)
    runtime.toggle()
    runtime.store.conversations[CompactRuntime.KEY].muted = true
    makeUnread(runtime)
    assert(rowBadge(runtime).frame.shown == true, "the muted row still shows its number")
    assert(hasColor(rowBadge(runtime).background, Theme.COLORS.option_toggle_off), "muted stays gray")
  end)

  -- test_the_requests_tab_number_stays_gray
  run({ requestsInbox = true, badgeColor = "ff0000", badgeTextColor = "00ff00" }, function(runtime)
    runtime.toggle()
    local stranger = runtime.store.conversations[CompactRuntime.OTHER]
    stranger.request = true
    stranger.unreadCount = 3
    makeUnread(runtime)
    local badge = TabParts.requests(runtime.window.tabToggle).badge
    assert(badge.shown == true and TabParts.badgeLabel(badge).text == "3", "3 unread requests show")
    assert(hasColor(TabParts.badgeBg(badge), Theme.COLORS.option_toggle_off), "the circle stays gray")
    assert(hasColor({ vertexColor = TabParts.badgeLabel(badge).textColor }, Theme.COLORS.text_primary), "the number keeps its own color")
    assert(hasColor(TabParts.badgeBg(whispersTabBadge(runtime)), RED), "the Whispers tab is red")
  end)

  -- test_picking_while_the_messenger_is_closed
  run({}, function(runtime, picker)
    runtime.toggle()
    openAppearance(runtime)
    runtime.toggle()
    assert(not runtime.isWindowVisible(), "messenger closed, settings still open")
    makeUnread(runtime)
    assert(runtime.icon.badge.shown == true, "the floating button shows its number")

    clickCircle(runtime)
    picker:drag(1, 0, 0)
    assert(hasColor(runtime.icon.badgeBackground, RED), "the floating button turns red at once")
    runtime.toggle()
    assert(hasColor(rowBadge(runtime).background, RED), "the row is red when the messenger opens")
  end)

  -- test_native_hud_tabs_follow
  run({ hudStyle = "classic" }, function(runtime, picker)
    assert(Hud.IsOn(), "the Native HUD is running")
    runtime.toggle()
    openAppearance(runtime)
    makeUnread(runtime)
    local badge = whispersTabBadge(runtime)
    assert(badge.shown == true, "the Whispers tab shows its number")
    -- A dark rim sits below the circle on these tabs.
    local circle = FindUI.ofType(badge, "Texture")[2]
    assert(hasColor(circle, Theme.COLORS.unread_badge), "starts in theme colors")
    clickCircle(runtime)
    picker:drag(1, 0, 0)
    assert(hasColor(circle, RED), "the tab turns red at once")
  end)
end

return function()
  -- The ESC order polls an open picker through C_Timer.After, and the stub
  -- runs callbacks at once: that would never end.
  local savedTimer = _G.C_Timer
  _G.C_Timer = { After = function() end }
  local ok, err = pcall(runAll)
  _G.C_Timer = savedTimer
  Hud.Configure("off")
  Theme.SetBadgeColors(nil, nil)
  assert(ok, err)
end
