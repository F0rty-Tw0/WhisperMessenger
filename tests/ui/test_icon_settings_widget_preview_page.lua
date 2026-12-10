-- The Widget settings page shows the Idle and Unread sample widgets under its
-- hint; hovering a shape or a look toggle previews it without saving.
local FakeUI = require("tests.helpers.fake_ui")
local FindUI = require("tests.helpers.find_ui")
local IconSettings = require("WhisperMessenger.UI.MessengerWindow.IconSettings")
local Options = require("WhisperMessenger.UI.MessengerWindow.IconSettings.Options")
local SquareLook = require("WhisperMessenger.UI.ToggleIcon.SquareLook")
local Localization = require("WhisperMessenger.Locale.Localization")

local EPSILON = 1e-6
local HINT = "Configure icon and widget settings."
local SHAPE = "Widget shape"

local function build()
  local factory = FakeUI.NewFactory()
  local parent = factory.CreateFrame("Frame", "UIParent", nil)
  local calls = {}
  local page = IconSettings.Create(factory, parent, {}, {
    onChange = function(key, value)
      calls[#calls + 1] = { key = key, value = value }
    end,
  })
  assert(page.preview, "page.preview is nil")
  return page, calls
end

local function fireHooks(frame, event)
  local hooks = assert(frame._hookScripts and frame._hookScripts[event], "hooks for " .. event)
  for _, fn in ipairs(hooks) do
    fn(frame)
  end
end

local function idleTexture(page)
  return page.preview.samples.idle.face.art.background.texturePath
end

local function squareButton(page)
  return assert(FindUI.selectorButtons(page.frame, SHAPE)[2], "square shape button")
end

local function assertAnchoredBelow(frame, target, name)
  local point, relativeTo, relativePoint, x, y = frame:GetPoint(1)
  assert(point == "TOPLEFT" and relativePoint == "BOTTOMLEFT", name .. ": points " .. tostring(point) .. " " .. tostring(relativePoint))
  assert(relativeTo == target, name .. ": anchored to the wrong frame")
  assert(x == 0 and y == -24, name .. ": offset " .. tostring(x) .. "," .. tostring(y))
end

return function()
  -- test_preview_row_sits_under_hint_and_above_icon_size
  do
    local page = build()
    local hint = assert(FindUI.text(page.frame, HINT), "hint text")
    local sizeRow = assert(FindUI.byLabel(page.frame, "Icon Size"), "Icon Size row")
    assertAnchoredBelow(page.preview.row, hint, "test_preview_row_sits_under_hint: preview row")
    assertAnchoredBelow(sizeRow, page.preview.row, "test_preview_row_sits_under_hint: size row")
  end

  -- test_shape_hover_previews_and_leave_restores
  do
    local page, calls = build()
    local circle = idleTexture(page)
    local square = squareButton(page)
    square:GetScript("OnEnter")(square)
    assert(idleTexture(page) == SquareLook.SQUARE_TEXTURE, "test_shape_hover_previews: square on hover")
    square:GetScript("OnLeave")(square)
    assert(idleTexture(page) == circle, "test_shape_hover_previews: circle after leave")
    assert(#calls == 0, "test_shape_hover_previews: nothing saved")
  end

  -- test_toggle_row_hover_previews_flip_without_saving
  do
    local page, calls = build()
    fireHooks(FindUI.byLabel(page.frame, "Button background"), "OnEnter")
    assert(page.preview.resolvedLook().iconBackground == false, "test_toggle_row_hover_previews_flip: flipped")
    assert(#calls == 0, "test_toggle_row_hover_previews_flip: nothing saved")
  end

  -- test_every_look_toggle_previews_on_hover
  do
    local rows = {
      ["Desaturate icon when idle"] = "iconDesaturated",
      ["Button background"] = "iconBackground",
      ["Show border"] = "iconBorder",
      ["Color border with theme"] = "iconBorderThemed",
      ["Show unread badge"] = "showUnreadBadge",
      ["Badge pulse animation"] = "badgePulse",
    }
    for label, key in pairs(rows) do
      local page = build()
      fireHooks(FindUI.byLabel(page.frame, label), "OnEnter")
      assert(page.preview.resolvedLook()[key] == false, "test_every_look_toggle_previews_on_hover: " .. label)
    end
  end

  -- test_toggle_click_saves_and_keeps_picture
  do
    local page, calls = build()
    local row = FindUI.byLabel(page.frame, "Show border")
    fireHooks(row, "OnEnter")
    local dot = assert(FindUI.toggle(page.frame, "Show border"), "Show border switch")
    dot.scripts.OnClick(dot)
    assert(#calls == 1 and calls[1].key == "iconBorder" and calls[1].value == false, "test_toggle_click_saves: recorder got iconBorder=false")
    assert(page.preview.resolvedLook().iconBorder == false, "test_toggle_click_saves: picture after click")
    fireHooks(row, "OnLeave")
    assert(page.preview.resolvedLook().iconBorder == false, "test_toggle_click_saves: picture kept after leave")
  end

  -- test_slider_change_reaches_preview
  do
    local page = build()
    local slider = assert(FindUI.slider(page.frame, "Widget transparency"), "transparency slider")
    slider:SetValue(0.5)
    local alpha = page.preview.samples.idle.frame:GetAlpha()
    assert(math.abs(alpha - 0.5) < EPSILON, "test_slider_change_reaches_preview: idle alpha " .. tostring(alpha))
  end

  -- test_reset_brings_samples_to_defaults
  do
    local page = build()
    FindUI.click(squareButton(page))
    assert(page.preview.resolvedLook().widgetShape == "square", "test_reset_brings_samples_to_defaults: square saved")
    FindUI.click(FindUI.byLabel(page.frame, "Reset to Defaults"))
    assert(page.preview.resolvedLook().widgetShape == Options.DEFAULTS.widgetShape, "test_reset_brings_samples_to_defaults: default shape")
  end

  -- test_refresh_theme_reaches_samples
  do
    local page = build()
    local count = 0
    local original = page.preview.refreshTheme
    page.preview.refreshTheme = function(...)
      count = count + 1
      return original(...)
    end
    page.refreshTheme()
    assert(count == 1, "test_refresh_theme_reaches_samples: called " .. count)
  end

  -- test_set_language_reaches_preview
  do
    local page = build()
    Localization.Configure({ language = "ruRU" })
    page.setLanguage()
    local caption = page.preview.caption.text
    Localization.Configure({ language = "enUS" })
    assert(
      caption == "Наведите курсор на вариант, чтобы посмотреть его.",
      "test_set_language_reaches_preview: caption " .. tostring(caption)
    )
  end

  -- test_icon_size_slider_stops_at_the_previewed_max
  do
    local page = build()
    local slider = assert(FindUI.slider(page.frame, "Icon Size"), "Icon Size slider")
    assert(slider.maxValue == Options.ICON_SIZE_MAX, "test_icon_size_slider_stops_at_the_previewed_max: got " .. tostring(slider.maxValue))
  end

  print("  All icon settings widget preview page tests passed")
end
