local addonName, ns = ...
if type(ns) ~= "table" then
  ns = {}
end
local Theme = ns.Theme or require("WhisperMessenger.UI.Theme")
local Badge = ns.Badge or require("WhisperMessenger.UI.Badge")
local PulseGlow = ns.ToggleIconPulseGlow or require("WhisperMessenger.UI.ToggleIcon.PulseGlow")
local SquareLook = ns.ToggleIconSquareLook or require("WhisperMessenger.UI.ToggleIcon.SquareLook")
local IconArt = ns.ToggleIconIconArt or require("WhisperMessenger.UI.ToggleIcon.IconArt")
local IconBorder = ns.ToggleIconIconBorder or require("WhisperMessenger.UI.ToggleIcon.IconBorder")

-- The widget face: art, rim, pulse glow, square look and the unread badge.
local IconFace = {}

IconFace.BADGE_LEVEL_OFFSET = 10 -- above the pulse glow (parent + 5)

function IconFace.Create(factory, frame, options)
  local art = IconArt.Create(frame, options.iconSize)
  -- The full ring keeps the rim's outer size and bubbles when the background goes.
  local border = IconBorder.Create(frame, {
    glyph = art.chatIcon,
    glyphRatio = IconArt.GLYPH_RATIO,
    withSquareFrame = true,
    ringScale = IconBorder.RIM_SCALE,
    ringGlyphRatio = IconArt.GLYPH_RATIO,
  })

  -- Glow pulse for unread messages (CraftScan-style looping animation)
  local pulseGlow = PulseGlow.Create(factory, frame, {
    theme = Theme,
    accent = Theme.COLORS.accent,
  })

  local squareLook = SquareLook.Create(frame, {
    background = art.background,
    glyph = art.chatIcon,
    roundBackground = IconArt.CIRCLE_TEX,
    getShowBackground = options.getIconBackground,
    getWidgetShape = options.getWidgetShape,
    getShowBorder = options.getIconBorder,
    getBorderThemed = options.getIconBorderThemed,
    border = border,
    pulse = pulseGlow,
  })

  -- Unread badge, outlined so it reads where it overlaps the circle's edge
  local badgeResult = Badge.Create(factory, frame, { outline = true })
  badgeResult.frame:SetPoint("TOPRIGHT", frame, "TOPRIGHT", 6, 6)
  badgeResult.frame:SetFrameLevel(frame:GetFrameLevel() + IconFace.BADGE_LEVEL_OFFSET)

  local face = {
    art = art,
    border = border,
    pulseGlow = pulseGlow,
    squareLook = squareLook,
    badgeResult = badgeResult,
  }

  return face
end

ns.ToggleIconIconFace = IconFace
return IconFace
