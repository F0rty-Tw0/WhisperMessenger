-- The Say / Yell button: a "!" that switches how the next Nearby message goes out.
local BubbleColors = require("WhisperMessenger.UI.Theme.BubbleColors")
local FakeUI = require("tests.helpers.fake_ui")
local FindUI = require("tests.helpers.find_ui")
local Fonts = require("WhisperMessenger.UI.Theme.Fonts")
local Hud = require("WhisperMessenger.UI.Theme.Hud")
local SpeechButton = require("WhisperMessenger.UI.Composer.SpeechButton")
local Theme = require("WhisperMessenger.UI.Theme")

local ICON_GLOW = "Interface\\Buttons\\UI-Common-MouseHilight"

-- options.enabled: false builds a switched-off button.
local function build(options)
  local factory = FakeUI.NewFactory()
  local pane = factory.CreateFrame("Frame", "pane", nil)
  local env = { changes = 0 }
  local button = SpeechButton.Create(factory, pane, {
    isEnabled = function()
      return options == nil or options.enabled ~= false
    end,
    onChanged = function()
      env.changes = env.changes + 1
    end,
  })
  return button, env
end

local function click(button)
  button.scripts.OnClick(button)
end

-- What the tooltip says while the mouse is on the button.
local function hover(button)
  local shown = {}
  local saved = rawget(_G, "GameTooltip")
  rawset(_G, "GameTooltip", {
    SetOwner = function() end,
    SetText = function(_, text)
      shown.title = text
    end,
    AddLine = function(_, text)
      shown.hint = text
    end,
    Show = function() end,
    Hide = function() end,
  })
  button.scripts.OnEnter(button)
  button.scripts.OnLeave(button)
  rawset(_G, "GameTooltip", saved)
  return shown
end

local function assertColor(button, expected, label)
  local r, g, b, a = button.icon:GetTextColor()
  local same = r == expected[1] and g == expected[2] and b == expected[3] and a == (expected[4] or 1)
  assert(same, label .. ", got " .. table.concat({ r, g, b, a }, "/"))
end

return function()
  local previousPreset = Theme.GetPreset()
  local previousTypes = rawget(_G, "ChatTypeInfo")
  Theme.SetPreset("wow_default")
  rawset(_G, "ChatTypeInfo", { YELL = { r = 1, g = 0.2, b = 0.4 } })

  -- test_starts_at_say
  do
    local button = build()
    local tooltip = hover(button)
    assert(button.current() == "SAY", "starts at Say, got " .. tostring(button.current()))
    assert(tooltip.title == "Say" and tooltip.hint == "Click to yell the next message.", "the tooltip names Say, got " .. tostring(tooltip.title))
  end

  -- test_shows_an_exclamation_mark_in_the_neighbors_color
  do
    local button = build()
    assert(button.icon:GetText() == "!", "the mark is a '!', got " .. tostring(button.icon:GetText()))
    assertColor(button, Theme.COLORS.action_icon, "Say has the normal icon color")
  end

  -- test_click_switches_to_yell
  do
    local button, env = build()
    click(button)
    local tooltip = hover(button)
    assert(button.current() == "YELL", "a click switches to Yell, got " .. tostring(button.current()))
    assert(env.changes == 1, "the click is reported once, got " .. env.changes)
    assert(tooltip.title == "Yell" and tooltip.hint == "Click to go back to say.", "the tooltip names Yell, got " .. tostring(tooltip.title))
    assertColor(button, BubbleColors.YellColor(), "Yell has the game's yell color")
  end

  -- test_second_click_goes_back_to_say
  do
    local button = build()
    click(button)
    click(button)
    local tooltip = hover(button)
    assert(button.current() == "SAY", "a second click goes back, got " .. tostring(button.current()))
    assert(tooltip.hint == "Click to yell the next message.", "the tooltip is back too, got " .. tostring(tooltip.hint))
    assertColor(button, Theme.COLORS.action_icon, "the color is back too")
  end

  -- test_reset_goes_back_to_say
  do
    local button = build()
    click(button)
    button.reset()
    assert(button.current() == "SAY", "reset goes back to Say, got " .. tostring(button.current()))
    assertColor(button, Theme.COLORS.action_icon, "reset repaints the mark")
  end

  -- test_disabled_button_ignores_clicks_and_hover
  do
    local button, env = build({ enabled = false })
    click(button)
    assert(button.current() == "SAY" and env.changes == 0, "a click changes nothing")
    assert(hover(button).title == nil, "no tooltip either")
  end

  -- test_theme_change_repaints_the_mark
  do
    local button = build()
    Theme.SetPreset("plumber_warm")
    button.refreshTheme()
    assertColor(button, Theme.COLORS.action_icon, "Say follows the new theme")
    Theme.SetPreset("wow_default")
  end

  -- test_theme_change_keeps_a_yell_in_the_yell_color
  do
    local button = build()
    click(button)
    button.refreshTheme()
    assertColor(button, BubbleColors.YellColor(), "Yell keeps its color")
  end

  -- test_mark_follows_the_font_settings
  do
    Fonts.Initialize("default")
    local button = build()
    local _, before = button.icon:GetFont()
    Fonts.SetFontSize(Fonts.DEFAULT_BASE_SIZE + 4)
    local _, after = button.icon:GetFont()
    Fonts.Initialize("default")
    assert(after == before + 4, "the mark grows with the text size, got " .. tostring(before) .. " -> " .. tostring(after))
  end

  -- test_native_hud_hovers_with_the_blizzard_glow
  do
    Hud.Configure("classic")
    local button = build()
    Hud.Configure("off")
    local glow = assert(
      FindUI.find(button, function(node)
        return node.texturePath == ICON_GLOW
      end),
      "has the mouse-over glow"
    )
    button.paint(true)
    assert(glow.shown == true and button.bg == nil, "glow on hover, no rounded background")
  end

  rawset(_G, "ChatTypeInfo", previousTypes)
  Theme.SetPreset(previousPreset)
end
