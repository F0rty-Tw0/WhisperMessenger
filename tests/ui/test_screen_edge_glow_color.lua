-- The edge glow's colour is always the active theme's accent.
local AnimatedFactory = require("tests.helpers.animated_factory")
local ScreenEdgeSurface = require("WhisperMessenger.UI.ToggleIcon.ScreenEdgeSurface")
local Theme = require("WhisperMessenger.UI.Theme")

local function build(settings)
  local factory = AnimatedFactory.newAnimatedFactory()
  local parent = factory.CreateFrame("Frame", "UIParent", nil)
  parent:SetSize(1920, 1080)
  return ScreenEdgeSurface.Create(factory, parent, {
    theme = Theme,
    settings = settings or {},
    getSide = function()
      return "left"
    end,
    isWindowShown = function()
      return false
    end,
  })
end

local function assertRgb(surface, want, context)
  local vc = surface.glow.pulse.glowTexture.vertexColor
  assert(
    vc[1] == want[1] and vc[2] == want[2] and vc[3] == want[3],
    context .. ": got " .. tostring(vc[1]) .. "," .. tostring(vc[2]) .. "," .. tostring(vc[3])
  )
end

return function()
  -- test_glow_uses_the_active_theme_accent
  assertRgb(build(), Theme.COLORS.accent, "active accent")

  -- test_a_theme_change_recolours_the_glow_and_a_refresh_keeps_it
  do
    local other = { COLORS = { accent = { 0.1, 0.2, 0.3, 1 } } }
    local surface = build()
    surface.refreshTheme(other)
    assertRgb(surface, other.COLORS.accent, "follows the new theme")
    surface.refresh()
    assertRgb(surface, other.COLORS.accent, "a refresh keeps the theme last painted")
  end

  -- test_an_old_saved_glow_colour_is_ignored
  do
    local surface = build({ edgeGlowColor = "custom", edgeGlowCustom = { 1, 0, 0 } })
    assertRgb(surface, Theme.COLORS.accent, "old custom colour ignored")
    assertRgb(build({ edgeGlowColor = "plumber_warm" }), Theme.COLORS.accent, "old preset choice ignored")
  end
end
