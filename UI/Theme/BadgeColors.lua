local addonName, ns = ...
if type(ns) ~= "table" then
  ns = {}
end

-- The player's own unread badge colors. The values are text ("default" or six
-- hex digits), so the settings page, the theme and the saved settings never
-- share a color table.
local BadgeColors = {}

BadgeColors.DEFAULT = "default"

local HEX_PATTERN = "^%x%x%x%x%x%x$"

local function channel(hex, first)
  return tonumber(string.sub(hex, first, first + 1), 16) / 255
end

local function byte(value)
  return math.floor(value * 255 + 0.5)
end

-- { r, g, b, 1 }, or nil for anything that is not six hex digits.
function BadgeColors.Parse(value)
  if type(value) ~= "string" or not string.find(value, HEX_PATTERN) then
    return nil
  end
  return { channel(value, 1), channel(value, 3), channel(value, 5), 1 }
end

function BadgeColors.Hex(r, g, b)
  return string.format("%02x%02x%02x", byte(r), byte(g), byte(b))
end

-- The badge pair (bg, text): each saved color, or the palette's own.
function BadgeColors.Resolve(circle, number, palette)
  return BadgeColors.Parse(circle) or palette.unread_badge, BadgeColors.Parse(number) or palette.unread_badge_text
end

ns.ThemeBadgeColors = BadgeColors
return BadgeColors
