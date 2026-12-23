-- Login applies the saved unread badge colors before anything is drawn.
local FakeUI = require("tests.helpers.fake_ui")
local Bootstrap = require("WhisperMessenger.Bootstrap")
local Theme = require("WhisperMessenger.UI.Theme")

local function boot(settings)
  local savedWindowRuntime = package.loaded["Core.Bootstrap.WindowRuntime"]
  local savedUIParent = _G.UIParent
  package.loaded["Core.Bootstrap.WindowRuntime"] = {
    Create = function()
      return {
        getIcon = function()
          return nil
        end,
        getWindow = function()
          return nil
        end,
        isWindowVisible = function()
          return false
        end,
      }
    end,
  }
  local factory = FakeUI.NewFactory()
  _G.UIParent = factory.CreateFrame("Frame", "UIParent", nil)

  local ok, err = pcall(Bootstrap.Initialize, factory, {
    accountState = { schemaVersion = 1, conversations = {}, settings = settings },
    characterState = { window = {}, icon = {} },
  })

  package.loaded["Core.Bootstrap.WindowRuntime"] = savedWindowRuntime
  _G.UIParent = savedUIParent
  if not ok then
    error(err, 0)
  end
end

local function resetLooks()
  Theme.SetBadgeColors(nil, nil)
  Theme.SetPreset(Theme.DEFAULT_PRESET)
end

return function()
  -- test_saved_colors_apply_at_login
  do
    boot({ firstRunTipShown = true, badgeColor = "ff0000", badgeTextColor = "ffffff" })
    local bg, text = Theme.BadgeColors()
    assert(bg[1] == 1 and bg[2] == 0 and text[2] == 1, "custom colors before the first paint")
    resetLooks()
  end

  -- test_unset_or_broken_values_use_the_theme
  do
    Theme.SetBadgeColors("ff0000", "ffffff")
    boot({ firstRunTipShown = true, badgeTextColor = 42 })
    local bg, text = Theme.BadgeColors()
    assert(bg == Theme.COLORS.unread_badge and text == Theme.COLORS.unread_badge_text, "login resets to the theme")
    resetLooks()
  end
end
