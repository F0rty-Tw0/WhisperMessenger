-- Options.ResolveLook draws the settings page's sample widgets; it must read
-- each setting the way the real widget's getters do.
local Options = require("WhisperMessenger.UI.MessengerWindow.IconSettings.Options")
local IconRuntime = require("WhisperMessenger.Core.Bootstrap.WindowRuntime.IconRuntime")
local Theme = require("WhisperMessenger.UI.Theme")

local GETTERS = {
  showUnreadBadge = "getShowUnreadBadge",
  badgePulse = "getBadgePulse",
  iconDesaturated = "getIconDesaturated",
  iconBackground = "getIconBackground",
  iconBorder = "getIconBorder",
  iconBorderThemed = "getIconBorderThemed",
  widgetShape = "getWidgetShape",
  widgetTransparency = "getWidgetTransparency",
}

-- The look the real widget would draw from these settings.
local function realLook(settings)
  local toggleOptions
  IconRuntime.Create({
    accountState = { settings = settings },
    characterState = { icon = {} },
    toggleIcon = {
      Create = function(_, options)
        toggleOptions = options
        return {}
      end,
    },
  })
  local look = { iconSize = toggleOptions.iconSize or Theme.LAYOUT.ICON_SIZE }
  for key, getter in pairs(GETTERS) do
    look[key] = toggleOptions[getter]()
  end

  return look
end

local function assertParity(name, settings)
  local expected = realLook(settings)
  local look = Options.ResolveLook(settings, nil)
  for key, value in pairs(expected) do
    assert(look[key] == value, name .. ": " .. key .. " got " .. tostring(look[key]) .. ", widget " .. tostring(value))
  end
end

return function()
  -- test_nil_config_matches_the_widget
  do
    assertParity("test_nil_config_matches_the_widget", {})
  end

  -- test_all_toggles_off_match_the_widget
  do
    local settings = {}
    for key in pairs(GETTERS) do
      settings[key] = false
    end
    assertParity("test_all_toggles_off_match_the_widget", settings)
  end

  -- test_square_shape_matches_the_widget
  do
    assertParity("test_square_shape_matches_the_widget", { widgetShape = "square" })
  end

  -- test_unknown_shape_matches_the_widget
  do
    assertParity("test_unknown_shape_matches_the_widget", { widgetShape = "diamond" })
  end

  -- test_transparency_matches_the_widget
  do
    assertParity("test_transparency_matches_the_widget", { widgetTransparency = 0.5 })
  end

  -- test_icon_size_matches_the_widget
  do
    assertParity("test_icon_size_matches_the_widget", { iconSize = 30 })
  end

  -- test_look_keys_are_the_keys_resolve_look_builds
  do
    local look = Options.ResolveLook({}, nil)
    local listed = {}
    for _, key in ipairs(Options.LOOK_KEYS) do
      assert(look[key] ~= nil, "test_look_keys_are_the_keys_resolve_look_builds: " .. key .. " missing")
      listed[key] = true
    end
    for key in pairs(look) do
      assert(listed[key], "test_look_keys_are_the_keys_resolve_look_builds: " .. key .. " not listed")
    end
  end

  -- test_override_wins_over_the_saved_value
  do
    local look = Options.ResolveLook({ iconBorder = true }, { iconBorder = false })
    assert(look.iconBorder == false, "test_override_wins_over_the_saved_value")
  end
end
