-- Unread badge colors: the handler saves the value, hands both saved colors to
-- the theme, then repaints the badges and nothing else.
local SettingsHandler = require("WhisperMessenger.Core.Bootstrap.WindowRuntime.SettingsHandler")
local Badge = require("WhisperMessenger.UI.Badge")

-- A handler whose theme and repaints write what they do into one log.
local function build(accountSettings, log)
  local function logs(entry)
    return function()
      log[#log + 1] = entry
    end
  end
  return SettingsHandler.Create({
    accountSettings = accountSettings,
    theme = {
      SetBadgeColors = function(circle, number)
        log[#log + 1] = "theme:" .. tostring(circle) .. "/" .. tostring(number)
      end,
    },
    runtime = {
      store = { config = {} },
      window = { refreshTheme = logs("window") },
      refreshWindow = logs("rows"),
    },
    refreshSurfacesTheme = logs("surfaces"),
  })
end

-- Runs body(log) with the badge repaint logged instead of done.
local function withLoggedBadges(body)
  local log = {}
  local savedRepaint = Badge.RepaintAll
  Badge.RepaintAll = function()
    log[#log + 1] = "badges"
  end
  local ok, err = pcall(body, log)
  Badge.RepaintAll = savedRepaint
  if not ok then
    error(err, 0)
  end
end

return function()
  -- test_each_key_is_saved_then_reaches_the_theme_then_the_badges
  withLoggedBadges(function(log)
    local accountSettings = {}
    local handler = build(accountSettings, log)
    handler("badgeColor", "ff0000")
    assert(accountSettings.badgeColor == "ff0000", "saved")
    assert(table.concat(log, ",") == "theme:ff0000/nil,badges", "no window, surface or row refresh: " .. table.concat(log, ","))
    handler("badgeTextColor", "ffffff")
    assert(log[3] == "theme:ff0000/ffffff" and log[4] == "badges" and #log == 4, "both saved colors go to the theme")
  end)

  -- test_other_keys_leave_the_badges_alone
  withLoggedBadges(function(log)
    local handler = build({}, log)
    handler("lockWindowPosition", true)
    assert(#log == 0, "nothing repainted")
  end)

  -- test_a_theme_without_badge_colors_is_safe
  withLoggedBadges(function()
    local bare = SettingsHandler.Create({ runtime = { store = { config = {} } }, accountSettings = {}, theme = {} })
    assert(pcall(bare, "badgeColor", "ff0000"), "nothing to color yet")
  end)
end
