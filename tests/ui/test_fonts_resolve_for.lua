local FakeUI = require("tests.helpers.fake_ui")
local Fonts = require("WhisperMessenger.UI.Theme.Fonts")

local FRIZQT = "Fonts\\FRIZQT__.TTF"
local EXPRESSWAY = "Interface\\AddOns\\SharedMedia\\Expressway.ttf"
local THEME_FONT = "Interface\\AddOns\\EllesmereUI\\media\\Font.ttf"
local HIGHLIGHT = "WM_Highlight"

local function withClientLocale(locale, fn)
  local saved = rawget(_G, "GetLocale")
  rawset(_G, "GetLocale", function()
    return locale
  end)
  local ok, err = pcall(fn)
  rawset(_G, "GetLocale", saved)
  if not ok then
    error(err, 0)
  end
end

local function withSharedMedia(fonts, fn)
  local savedLibStub = rawget(_G, "LibStub")
  local lsm = {
    List = function(_, mediaType)
      assert(mediaType == "font", "expected LibSharedMedia font list")
      local names = {}
      for name in pairs(fonts) do
        names[#names + 1] = name
      end
      return names
    end,
    Fetch = function(_, mediaType, name, noDefault)
      assert(mediaType == "font", "expected LibSharedMedia font fetch")
      assert(noDefault == true, "expected LibSharedMedia fetch without default")
      return fonts[name]
    end,
  }

  rawset(
    _G,
    "LibStub",
    setmetatable({}, {
      __call = function(_, name)
        if name == "LibSharedMedia-3.0" then
          return lsm
        end
      end,
    })
  )

  local ok, err = pcall(fn)
  rawset(_G, "LibStub", savedLibStub)
  if not ok then
    error(err, 0)
  end
end

local function assertParity(label, wmName, gameFont, offset)
  local setPath, setSize, setFlags = _G[wmName]:GetFont()
  local path, size, flags, inherited = Fonts.ResolveFor(Fonts.GetMode(), Fonts.GetFontSize() + offset, Fonts.GetOutline(), gameFont)
  assert(inherited == nil, label .. ": unexpected inherited object")
  assert(path == setPath, label .. ": path " .. tostring(path) .. " vs applied " .. tostring(setPath))
  assert(size == setSize, label .. ": size " .. tostring(size) .. " vs applied " .. tostring(setSize))
  assert(flags == setFlags, label .. ": flags " .. tostring(flags) .. " vs applied " .. tostring(setFlags))
  return path, size, flags
end

return function()
  -- test_resolve_for_default_matches_applied_game_font
  withClientLocale("enUS", function()
    Fonts.Initialize("default")
    local path, size, flags = assertParity("default", "WM_Highlight", "GameFontHighlight", 0)
    assert(path == FRIZQT and size == 12 and flags == "", "default: expected FRIZQT 12 no flags")
    local _, smallSize = assertParity("default small", "WM_DisableSmall", "GameFontDisableSmall", -2)
    assert(smallSize == 10, "default small: expected 10")
  end)

  -- test_resolve_for_shared_media_family_matches_applied
  withClientLocale("enUS", function()
    withSharedMedia({ Expressway = EXPRESSWAY }, function()
      Fonts.Initialize("default")
      Fonts.SetMode("Expressway")
      Fonts.SetFontSize(15)
      local path, size = assertParity("lsm", "WM_Highlight", "GameFontHighlight", 0)
      assert(path == EXPRESSWAY and size == 15, "lsm: expected Expressway 15")
    end)
  end)

  -- test_resolve_for_outline_flags_match_applied
  withClientLocale("enUS", function()
    Fonts.Initialize("default")
    Fonts.SetOutline("THICKOUTLINE")
    local _, _, flags = assertParity("thick", "WM_Highlight", "GameFontHighlight", 0)
    assert(flags == "THICKOUTLINE", "thick: expected THICKOUTLINE")
    Fonts.SetOutline("NONE")
    local _, _, noneFlags = assertParity("none", "WM_Highlight", "GameFontHighlight", 0)
    assert(noneFlags == "", "none: expected empty flags")
  end)

  -- test_resolve_for_theme_font_matches_applied_and_skips_on_korean_client
  withClientLocale("enUS", function()
    Fonts.Initialize("default")
    Fonts.SetThemeFontPath(THEME_FONT)
    local path = assertParity("theme font", "WM_Highlight", "GameFontHighlight", 0)
    assert(path == THEME_FONT, "theme font: expected theme path")
  end)
  withClientLocale("koKR", function()
    Fonts.SetLanguage("auto")
    local path = assertParity("theme font koKR client", "WM_Highlight", "GameFontHighlight", 0)
    assert(path == FRIZQT, "theme font koKR client: expected game font path")
    Fonts.SetThemeFontPath(nil)
  end)

  -- test_resolve_for_inherits_chain_on_mismatched_multi_script_language
  withClientLocale("enUS", function()
    withSharedMedia({ Expressway = EXPRESSWAY }, function()
      Fonts.Initialize("default")
      Fonts.SetMode("Expressway")
      Fonts.SetLanguage("koKR")
      local path, size, flags, inherited = Fonts.ResolveFor("Expressway", 12, "OUTLINE", "GameFontHighlight")
      assert(path == nil and size == nil and flags == nil, "inherited: expected nil path/size/flags")
      assert(inherited == _G.GameTooltipText, "inherited: expected GameTooltipText")
      assert(_G[HIGHLIGHT]:GetFont() == inherited:GetFont(), "inherited: applied font must be the inherited chain")
      Fonts.SetLanguage("auto")
    end)
  end)

  -- test_resolve_for_missing_family_falls_back_to_game_font
  withClientLocale("enUS", function()
    withSharedMedia({}, function()
      local path = Fonts.ResolveFor("Gone", 12, "NONE", "GameFontHighlight")
      assert(path == FRIZQT, "missing family: expected game font path")
    end)
  end)

  -- test_resolve_for_has_no_side_effects
  withClientLocale("enUS", function()
    withSharedMedia({ Expressway = EXPRESSWAY }, function()
      Fonts.Initialize("default")
      local before, revision = _G[HIGHLIGHT]:GetFont(), Fonts.Revision()
      local path, size, flags = Fonts.ResolveFor("Expressway", 14, "OUTLINE", "GameFontHighlight")
      assert(path == EXPRESSWAY and size == 14 and flags == "OUTLINE", "preview inputs: expected Expressway 14 OUTLINE")
      assert(_G[HIGHLIGHT]:GetFont() == before and Fonts.Revision() == revision, "ResolveFor must not touch font objects")
    end)
  end)
end
