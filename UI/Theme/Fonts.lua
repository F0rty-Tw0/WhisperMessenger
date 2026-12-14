local addonName, ns = ...
if type(ns) ~= "table" then
  ns = {}
end

local FontFamilies = ns.ThemeFontFamilies or require("WhisperMessenger.UI.Theme.FontFamilies")
local FontColors = ns.ThemeFontColors or require("WhisperMessenger.UI.Theme.FontColors")
local GlyphCoverage = ns.ThemeGlyphCoverage or require("WhisperMessenger.UI.Theme.GlyphCoverage")
local FontResolve = ns.ThemeFontResolve or require("WhisperMessenger.UI.Theme.FontResolve")

local Fonts = {}

-- WM_ font objects act as stable references that all FontStrings point at.
-- Mode switching calls SetFontObject (for the engine's glyph fallback chain)
-- then SetFont (to propagate the change to every FontString).

local FRIZQT_PATH = "Fonts\\FRIZQT__.TTF"

local DEFAULT_BASE_SIZE = 12

-- { wmName, gameFont, sizeOffset, hasShadow }
-- sizeOffset is relative to the base size (0 = base, -2 = small, +4 = large).
-- hasShadow bakes a drop shadow into the font object itself: a shadow set at
-- runtime on a FontString may not render on current Retail.
local FONT_DEFS = {
  { "WM_Normal", "GameFontNormal", 0 },
  { "WM_DisableSmall", "GameFontDisableSmall", -2 },
  { "WM_Highlight", "GameFontHighlight", 0 },
  { "WM_HighlightSmall", "GameFontHighlightSmall", -2 },
  { "WM_HighlightLarge", "GameFontHighlightLarge", 4 },
  { "WM_ChatNormal", "GameFontHighlight", 0 },
  { "WM_Title", "GameFontHighlight", 0, true },
  -- The "×" close glyph draws far smaller than letters of the same size.
  { "WM_CloseGlyph", "GameFontHighlightLarge", 10 },
}

local SHADOW_OFFSET_X, SHADOW_OFFSET_Y = 1, -1
local SHADOW_ALPHA = 0.85

local FONT_MAP = {
  contact_name = "WM_Normal",
  contact_preview = "WM_DisableSmall",
  contact_time = "WM_DisableSmall",
  message_text = "WM_Highlight",
  message_time = "WM_DisableSmall",
  header_name = "WM_HighlightLarge",
  header_status = "WM_DisableSmall",
  date_separator = "WM_DisableSmall",
  system_text = "WM_HighlightSmall",
  unread_badge = "WM_HighlightSmall",
  composer_input = "WM_ChatNormal",
  icon_label = "WM_Highlight",
  empty_state = "WM_Highlight",
  window_title = "WM_Title",
  close_glyph = "WM_CloseGlyph",
}

local currentMode = "default"
local currentFontSize = DEFAULT_BASE_SIZE
local currentOutline = "NONE"
local currentFontColor = "default"
local currentLanguage = "auto"
-- Font the theme preset brings (EllesmereUI's); used under the Default family.
local themeFontPath = nil
local revision = 0

local function selectMode(mode)
  if FontFamilies.FetchPath(mode) then
    currentMode = mode
  else
    currentMode = "default"
  end
end

-- One resolver for real text and previews. Returns path, size, flags, or
-- nil, nil, nil, inheritedObject when a multi-script chain must stay whole;
-- the 5th value is the game font object the path came from, if any.
-- `themeFont` is the theme's font path, or nil for none.
local function resolveFont(mode, size, outline, gameFont, themeFont)
  local inherited = FontResolve.InheritedSource(currentLanguage)
  if inherited then
    return nil, nil, nil, inherited
  end
  local flags = FontResolve.OutlineFlags(outline)
  local path = FontFamilies.FetchPath(mode)
  -- The theme's font may lack CJK or Cyrillic glyphs: those clients keep the game's locale font.
  if path == nil and not FontResolve.IsMultiScript(FontResolve.ClientLocale()) then
    path = themeFont
  end
  if path then
    return path, size, flags
  end
  local source = _G[gameFont]
  if source then
    return source:GetFont() or FRIZQT_PATH, size, flags, nil, source
  end
  return FRIZQT_PATH, size, flags
end

local function applyFonts()
  local CreateFont = _G.CreateFont
  for _, def in ipairs(FONT_DEFS) do
    local wmName, gameFont, sizeOffset, hasShadow = def[1], def[2], def[3], def[4]
    local size = currentFontSize + sizeOffset
    local flags = FontResolve.OutlineFlags(currentOutline)
    local fontObj = _G[wmName]
    if not fontObj then
      fontObj = CreateFont(wmName)
    end

    local path, _, _, inherited, gameSource = resolveFont(currentMode, size, currentOutline, gameFont, themeFontPath)
    if inherited then
      -- Inherit the multi-script FontFamily chain so the engine can fall
      -- back to a glyph file that covers the locale's script. Calling
      -- SetFont after this would replace the chain with a single path
      -- and we'd be back to squares (CJK) or frozen-size fallback glyphs
      -- (Cyrillic on a non-Russian client).
      fontObj:SetFontObject(inherited)
    else
      if gameSource then
        fontObj:SetFontObject(gameSource)
      end
      fontObj:SetFont(path, size, flags)
    end

    if hasShadow and fontObj.SetShadowOffset then
      fontObj:SetShadowOffset(SHADOW_OFFSET_X, SHADOW_OFFSET_Y)
      fontObj:SetShadowColor(0, 0, 0, SHADOW_ALPHA)
    end

    -- An inherited multi-script chain must stay whole: no chat-font twin then.
    GlyphCoverage.UpdateTwin(wmName, fontObj, size, flags, inherited == nil)
  end
  GlyphCoverage.RefreshInputs()
  revision = revision + 1
end

-- Goes up on every font change, so cached text measurements can tell they are stale.
function Fonts.Revision()
  return revision
end

-- What applyFonts would set for these inputs, without touching any font object.
-- `size` already includes the font's size offset. `themeFont`: a theme font
-- path, false for none, nil for the active theme's.
function Fonts.ResolveFor(mode, size, outline, gameFont, themeFont)
  if themeFont == nil then
    themeFont = themeFontPath
  end
  local path, resolvedSize, flags, inherited = resolveFont(mode, size, outline, gameFont, themeFont or nil)
  return path, resolvedSize, flags, inherited
end

function Fonts.Initialize(mode)
  selectMode(mode)
  currentFontSize = DEFAULT_BASE_SIZE
  currentOutline = "NONE"
  currentFontColor = "default"
  currentLanguage = "auto"
  applyFonts()
end

function Fonts.SetLanguage(language)
  currentLanguage = language or "auto"
  applyFonts()
end

function Fonts.GetLanguage()
  return currentLanguage
end

function Fonts.SetMode(mode)
  selectMode(mode)
  applyFonts()
end

function Fonts.GetMode()
  return currentMode
end

-- A chosen font family still wins; nil drops the theme's font.
function Fonts.SetThemeFontPath(path)
  if type(path) ~= "string" or path == "" then
    path = nil
  end
  if path == themeFontPath then
    return
  end
  themeFontPath = path
  applyFonts()
end

Fonts.ListFontFamilies = FontFamilies.List

function Fonts.SetFontSize(size)
  currentFontSize = size or DEFAULT_BASE_SIZE
  applyFonts()
end

function Fonts.GetFontSize()
  return currentFontSize
end

Fonts.DEFAULT_BASE_SIZE = DEFAULT_BASE_SIZE

function Fonts.SetOutline(outline)
  currentOutline = outline or "NONE"
  applyFonts()
end

function Fonts.GetOutline()
  return currentOutline
end

function Fonts.SetFontColor(key)
  if type(key) == "string" and FontColors.Get(key) then
    currentFontColor = key
  else
    currentFontColor = "default"
  end
end

function Fonts.GetFontColorRGBA()
  local preset = FontColors.Get(currentFontColor)
  return preset and preset.rgba or nil
end

Fonts.ListFontColorPresets = FontColors.List

for key, value in pairs(FONT_MAP) do
  Fonts[key] = value
end

ns.ThemeFonts = Fonts
return Fonts
