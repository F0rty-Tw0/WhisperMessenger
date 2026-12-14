local FakeUI = require("tests.helpers.fake_ui")
local GrowRig = require("tests.helpers.grow_rig")
local RetailHud = require("tests.helpers.retail_hud")
local Theme = require("WhisperMessenger.UI.Theme")
local Hud = require("WhisperMessenger.UI.Theme.Hud")
local PopupEscape = require("WhisperMessenger.UI.Shared.PopupEscape")
local SettingsWindow = require("WhisperMessenger.UI.MessengerWindow.SettingsWindow.SettingsWindow")

local SPOT = { anchorPoint = "CENTER", relativePoint = "CENTER", x = 0, y = 0 }

local function build(nativeChrome, factory, messenger)
  factory = factory or FakeUI.NewFactory()
  local parent = factory.CreateFrame("Frame", "UIParent", nil)
  parent:SetSize(1920, 1080)
  local moved = {}
  local win = SettingsWindow.Create(factory, {
    parent = parent,
    nativeChrome = nativeChrome,
    title = "Settings",
    state = SPOT,
    onMoved = function(spot)
      table.insert(moved, spot)
    end,
    getMessengerFrame = function()
      return messenger
    end,
  })
  return win, parent, moved, factory
end

local function withFocus(getFocus, fn)
  local saved = rawget(_G, "GetMouseFoci")
  rawset(_G, "GetMouseFoci", function()
    return { getFocus() }
  end)
  local ok, err = pcall(fn)
  rawset(_G, "GetMouseFoci", saved)
  assert(ok, err)
end

local function click(win)
  win.frame.scripts.OnEvent(win.frame, "GLOBAL_MOUSE_DOWN", "LeftButton")
end

return function()
  -- test_modern_look_builds_a_named_fixed_size_top_level_window
  do
    local win, parent = build(false)
    local frame = win.frame
    assert(frame.name == "WhisperMessengerSettingsWindow" and frame:GetParent() == parent, "named, parented to UIParent")
    assert(frame.width == 720 and frame.height == 580, "fixed 720 x 580")
    assert(frame:GetScale() == 1 and frame:GetAlpha() == 1, "scale 1, opaque")
    assert(frame.resizable ~= true and frame.clamped == true and frame:IsMovable(), "not resizable, clamped, movable")
    assert(frame.title.text == "Settings", "title")
    assert(win.contentArea == frame and win.contentWidth == 720 and win.contentHeight == 580 - Theme.TOP_BAR_HEIGHT, "modern content")
    assert(not win.isShown(), "built hidden")
  end

  -- test_classic_hud_look_uses_the_inset_template_and_its_content_area
  do
    Hud.Configure("classic")
    local ok, err = pcall(function()
      local win = build(true)
      local insets = Hud.ContentInsets(Theme.LAYOUT)
      assert(win.frame.template == "BasicFrameTemplateWithInset" and win.frame.title == "Settings", "template title")
      assert(win.contentArea == win.frame.contentArea, "panes parent to the template content area")
      assert(win.contentWidth == 720 - insets.left - insets.right and win.contentHeight == 580 - insets.top - insets.bottom, "HUD content size")
    end)
    Hud.Configure("off")
    assert(ok, err)
  end

  -- test_retail_hud_look_uses_the_button_frame_template
  RetailHud.With(function()
    local calls = {}
    local factory = RetailHud.Factory(FakeUI, {
      decorate = function(frame, template)
        if template == "ButtonFrameTemplate" then
          function frame:SetTitle(text)
            calls.title = text
          end
        end
      end,
    })
    local win = build(true, factory)
    assert(win.frame.template == "ButtonFrameTemplate" and calls.title == "Settings", "retail template with the title")
  end)

  -- test_close_button_hides_the_window
  do
    local win = build(false)
    win.show()
    win.closeButton.scripts.OnClick(win.closeButton)
    assert(not win.isShown(), "close hides settings")
  end

  -- test_show_and_hide_report_to_every_listener
  do
    local win = build(false)
    local seen = {}
    win.onVisibilityChanged(function(visible)
      table.insert(seen, "a" .. tostring(visible))
    end)
    win.onVisibilityChanged(function(visible)
      table.insert(seen, "b" .. tostring(visible))
    end)
    win.show()
    win.frame:Hide() -- ESC and the close-all sweep hide the frame directly
    assert(table.concat(seen, ",") == "atrue,btrue,afalse,bfalse", "frame scripts are the only reporter: " .. table.concat(seen, ","))
  end

  -- test_show_raises_to_high_3000_and_listens_for_clicks_only_while_shown
  do
    local win = build(false)
    assert(not win.frame:IsEventRegistered("GLOBAL_MOUSE_DOWN"), "hidden: no click listener")
    win.show()
    assert(win.frame:GetFrameStrata() == "HIGH" and win.frame:GetFrameLevel() == 3000, "front on show")
    assert(win.frame:IsEventRegistered("GLOBAL_MOUSE_DOWN"), "shown: listens")
    win.hide()
    assert(not win.frame:IsEventRegistered("GLOBAL_MOUSE_DOWN"), "hidden again: stops listening")
  end

  -- test_click_outside_sends_it_back_and_an_owned_click_brings_it_front
  do
    local win, parent, _, factory = build(false)
    local outside = factory.CreateFrame("Frame", nil, parent)
    local row = factory.CreateFrame("Button", nil, win.frame)
    local popup = factory.CreateFrame("Frame", "WhisperMessengerTestOwnedPopup", parent)
    PopupEscape.RegisterEscape("WhisperMessengerTestOwnedPopup")
    local focus = outside
    withFocus(function()
      return focus
    end, function()
      win.show()
      click(win)
      assert(win.frame:GetFrameStrata() == "MEDIUM" and win.frame:GetFrameLevel() == 3000, "outside click: back")
      focus = row
      click(win)
      assert(win.frame:GetFrameStrata() == "HIGH", "click on a settings row: front")
      focus = outside
      click(win)
      focus = popup
      click(win)
      assert(win.frame:GetFrameStrata() == "HIGH", "click in a registered popup counts as owned")
    end)
  end

  -- test_a_click_that_keeps_the_strata_sets_nothing
  do
    local win, _, _, factory = build(false)
    local row = factory.CreateFrame("Button", nil, win.frame)
    win.show()
    local sets = 0
    local setStrata, setLevel = win.frame.SetFrameStrata, win.frame.SetFrameLevel
    rawset(win.frame, "SetFrameStrata", function(self, strata)
      sets = sets + 1
      return setStrata(self, strata)
    end)
    rawset(win.frame, "SetFrameLevel", function(self, level)
      sets = sets + 1
      return setLevel(self, level)
    end)
    withFocus(function()
      return row
    end, function()
      click(win)
    end)
    assert(sets == 0, "already HIGH 3000: no strata or level set, got " .. sets)
  end

  -- test_a_click_puts_back_a_level_that_drifted
  do
    local win, _, _, factory = build(false)
    local row = factory.CreateFrame("Button", nil, win.frame)
    win.show()
    win.frame:SetFrameLevel(3001)
    withFocus(function()
      return row
    end, function()
      click(win)
    end)
    assert(win.frame:GetFrameStrata() == "HIGH" and win.frame:GetFrameLevel() == 3000, "same strata, level back to 3000")
  end

  -- test_drag_stop_saves_the_spot
  do
    local win, parent, moved = build(false)
    win.show()
    win.frame.scripts.OnDragStart(win.frame)
    win.frame:ClearAllPoints()
    win.frame:SetPoint("TOPLEFT", parent, "BOTTOMLEFT", 40, 700)
    win.frame.scripts.OnDragStop(win.frame)
    local spot = moved[1]
    assert(
      #moved == 1 and spot.anchorPoint == "TOPLEFT" and spot.relativePoint == "BOTTOMLEFT" and spot.x == 40 and spot.y == 700,
      "drag stop saves the spot"
    )
  end

  -- test_reopen_after_a_drag_returns_to_the_dragged_spot
  do
    local win, parent = build(false)
    win.show()
    win.frame.scripts.OnDragStart(win.frame)
    win.frame:ClearAllPoints()
    win.frame:SetPoint("TOPLEFT", parent, "BOTTOMLEFT", 40, 700)
    win.frame.scripts.OnDragStop(win.frame)
    win.hide()
    win.show()
    local p, _, _, x, y = win.frame:GetPoint(1)
    assert(p == "TOPLEFT" and x == 40 and y == 700, "reopens where dragged, got " .. tostring(p) .. " " .. tostring(x) .. "," .. tostring(y))
  end

  -- test_clearing_the_spot_while_shown_re_places_beside_the_messenger
  do
    local factory = FakeUI.NewFactory()
    local messenger = factory.CreateFrame("Frame", nil, nil)
    GrowRig.rect(messenger, 100, 120, 500, 620)
    local win = build(false, factory, messenger)
    win.show()
    win.applySavedSpot({})
    local p, _, rp, x, y = win.frame:GetPoint(1)
    assert(
      p == "TOPLEFT" and rp == "BOTTOMLEFT" and x == 512 and y == 620,
      "beside the messenger, got " .. tostring(p) .. " " .. tostring(x) .. "," .. tostring(y)
    )
  end

  -- test_an_applied_spot_is_used_on_the_next_show
  do
    local win = build(false)
    win.applySavedSpot({ anchorPoint = "TOPLEFT", relativePoint = "BOTTOMLEFT", x = 40, y = 700 })
    win.show()
    local p, _, _, x, y = win.frame:GetPoint(1)
    assert(p == "TOPLEFT" and x == 40 and y == 700, "opens at the applied spot, got " .. tostring(p) .. " " .. tostring(x) .. "," .. tostring(y))
  end

  -- test_set_title_survives_a_theme_repaint
  do
    local win = build(false)
    win.setTitle("Einstellungen")
    win.refreshTheme(Theme)
    assert(win.frame.title.text == "Einstellungen", "repaint keeps the new title")
  end
end
