local addonName, ns = ...
if type(ns) ~= "table" then
  ns = {}
end

local FontResolve = {}

-- Languages whose script may not be present in the user's locale-specific
-- primary font (FRIZQT__.TTF on an English Classic client lacks CJK glyphs
-- AND lacks Cyrillic). For these we inherit from a Blizzard FontObject
-- whose FontFamily chain includes the script as a fallback — the same
-- chain GameTooltip uses, which is why tooltip text renders correctly on
-- any client. We do NOT call SetFont(path, size, flags) here because that
-- would replace the chain with a single path and the engine renders
-- fallback glyphs at the fallback font's natural size — the size slider
-- would only move glyphs covered by the primary path, leaving the rest
-- frozen. Trade-off: font-size and outline customization don't apply
-- when the addon's display language differs from the WoW client locale.
local MULTI_SCRIPT_LANGUAGES = {
  koKR = true,
  zhCN = true,
  zhTW = true,
  ruRU = true,
}

-- Probed in order. The first FontObject that exists wins. GameTooltipText
-- is the most reliable on Classic — its FontFamily chain carries CJK
-- and Cyrillic fallback on every flavor we support.
local MULTI_SCRIPT_FONT_OBJECT_NAMES = {
  "GameTooltipText",
  "SystemFont_Med1",
  "GameFontNormal",
}

function FontResolve.OutlineFlags(outline)
  if outline == "OUTLINE" or outline == "THICKOUTLINE" then
    return outline
  end
  return ""
end

function FontResolve.ClientLocale()
  local getLocale = _G and _G.GetLocale
  if type(getLocale) == "function" then
    local ok, locale = pcall(getLocale)
    if ok and type(locale) == "string" then
      return locale
    end
  end
  return nil
end

function FontResolve.IsMultiScript(locale)
  return MULTI_SCRIPT_LANGUAGES[locale or ""] == true
end

-- `language` is the addon's display language; "auto" or nil means the client's.
function FontResolve.InheritedSource(language)
  local client = FontResolve.ClientLocale()
  if language == "auto" or language == nil then
    language = client
  end
  if language == nil or not MULTI_SCRIPT_LANGUAGES[language] then
    return nil
  end
  -- When the WoW client's locale matches the addon language, the
  -- locale-specific primary fonts already cover the script natively, so
  -- SetFont with a customized size works without losing any glyphs.
  -- Skip the inheritance override and keep size customization for users
  -- on a matched client.
  if client == language then
    return nil
  end
  for _, name in ipairs(MULTI_SCRIPT_FONT_OBJECT_NAMES) do
    local obj = _G[name]
    if obj then
      return obj
    end
  end
  return nil
end

ns.ThemeFontResolve = FontResolve
return FontResolve
