local FakeUI = require("tests.helpers.fake_ui")
local FindUI = require("tests.helpers.find_ui")
local AppearanceSettings = require("WhisperMessenger.UI.MessengerWindow.AppearanceSettings")
local Options = require("WhisperMessenger.UI.MessengerWindow.AppearanceSettings.Options")
local Fonts = require("WhisperMessenger.UI.Theme.Fonts")
local Hud = require("WhisperMessenger.UI.Theme.Hud")
local Localization = require("WhisperMessenger.Locale.Localization")
local TimeFormat = require("WhisperMessenger.Util.TimeFormat")
local Theme = require("WhisperMessenger.UI.Theme")
local Presets = require("WhisperMessenger.UI.Theme.Presets")

-- TimeFormat reads the game's date global; plain Lua has only os.date.
_G.date = _G.date or os.date

local EXPRESSWAY = "Interface\\AddOns\\SharedMedia\\Expressway.ttf"
local OPEN_SANS = "Interface\\AddOns\\SharedMedia\\OpenSans.ttf"
local INCOMING = "Ready for the raid tonight?"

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

local function create(hudStyle)
  Hud.Configure(hudStyle or "off")
  local factory = FakeUI.NewFactory()
  local case = { config = { fontFamily = "default" }, changes = {} }
  case.result = AppearanceSettings.Create(factory, factory.CreateFrame("Frame", "UIParent", nil), case.config, {
    onChange = function(key, value)
      case.changes[#case.changes + 1] = key
      if case.apply then
        case.apply(key, value)
      end
    end,
  })
  Hud.Configure("off")
  case.row = FindUI.byLabel(case.result.frame, "Font Family")
  case.cardFont = function()
    return (FindUI.text(case.result.frame, INCOMING).parent._textFS:GetFont())
  end
  -- The Font Outline "Outline" button's label font path.
  case.outlineFace = function()
    for _, btn in ipairs(FindUI.selectorButtons(case.result.frame, "Font Outline")) do
      if btn._key == "OUTLINE" then
        return (btn.label:GetFont())
      end
    end
  end
  return case
end

-- Opens the own Font Family menu; returns its rows by label.
local function openOwn(case)
  FindUI.click(FindUI.ofType(case.row, "Button")[1])
  local rows = {}
  for _, row in ipairs(FindUI.dropdownOptions(case.row)) do
    rows[row.label.text] = row
  end
  return rows
end

return function()
  Localization.Configure({ language = "enUS" })
  Fonts.Initialize("default")

  -- test_font_options_carry_their_font_path
  withSharedMedia({ Expressway = EXPRESSWAY }, function()
    local options = Options.BuildFontOptions()
    assert(options[1].key == "default" and options[1].fontPath == nil, "Default has no face")
    assert(options[2].key == "Expressway" and options[2].fontPath == EXPRESSWAY, "Expressway option carries its font path")
  end)

  -- test_font_rows_draw_in_their_face_and_follow_fonts_added_later
  local fonts = { Expressway = EXPRESSWAY }
  withSharedMedia(fonts, function()
    local case = create()
    fonts["Open Sans"] = OPEN_SANS -- registered after the page was built
    local rows = openOwn(case)
    assert(rows.Expressway.label:GetFont() == EXPRESSWAY and rows["Open Sans"].label:GetFont() == OPEN_SANS, "rows in their face")
    assert(rows.Default.label:GetFont() ~= EXPRESSWAY, "Default row in the row font")
  end)

  -- test_hovering_a_font_row_previews_it_without_saving
  withSharedMedia({ Expressway = EXPRESSWAY }, function()
    local case = create()
    local saved = case.cardFont()
    assert(saved ~= EXPRESSWAY, "precondition: saved font is not Expressway")
    local row = openOwn(case).Expressway
    row:GetScript("OnEnter")(row)
    assert(case.cardFont() == EXPRESSWAY, "hover shows the font on the card")
    assert(#case.changes == 0 and case.config.fontFamily == "default", "hover saves nothing")
    row:GetScript("OnLeave")(row)
    assert(case.cardFont() == saved, "leave restores the saved font")
  end)

  -- test_hovering_a_font_row_shows_it_on_the_card_times_too
  TimeFormat.Configure({ timeFormat = "24h", timeSource = "local" })
  withSharedMedia({ Expressway = EXPRESSWAY }, function()
    local case = create()
    local timeFS = assert(FindUI.text(case.result.frame, "14:30"), "incoming time")
    local savedPath = timeFS:GetFont()
    assert(savedPath ~= EXPRESSWAY, "precondition: saved time font is not Expressway")
    local row = openOwn(case).Expressway
    row:GetScript("OnEnter")(row)
    local path, size = timeFS:GetFont()
    assert(path == EXPRESSWAY, "hover shows the font on the time, got " .. tostring(path))
    assert(size == select(2, rawget(_G, "WM_DisableSmall"):GetFont()), "time keeps the small size")
    row:GetScript("OnLeave")(row)
    assert(timeFS:GetFont() == savedPath, "leave restores the time font")
  end)

  -- test_closing_the_menu_on_a_hovered_row_restores_the_card (ESC / click outside)
  withSharedMedia({ Expressway = EXPRESSWAY }, function()
    local case = create()
    local saved = case.cardFont()
    local row = openOwn(case).Expressway
    row:GetScript("OnEnter")(row)
    FindUI.dropdownMenu(case.row):Hide()
    assert(case.cardFont() == saved, "closed menu restores the card")
  end)

  -- test_native_font_row_hover_previews_and_menu_release_restores
  withSharedMedia({ Expressway = EXPRESSWAY }, function()
    local savedMenuUtil = rawget(_G, "MenuUtil")
    local generator
    rawset(_G, "MenuUtil", {
      CreateContextMenu = function(_owner, gen)
        generator = gen
      end,
    })
    local ok, err = pcall(function()
      local case = create("classic")
      local saved = case.cardFont()
      FindUI.click(FindUI.ofType(case.row, "Button")[1])
      local radios, released = {}, {}
      generator(nil, {
        CreateRadio = function(_self, text)
          local radio = {}
          function radio:SetOnEnter(fn)
            self.onEnter = fn
          end
          function radio:SetOnLeave(fn)
            self.onLeave = fn
          end
          radios[text] = radio
          return radio
        end,
        AddMenuReleasedCallback = function(_self, fn)
          released[#released + 1] = fn
        end,
      })
      radios.Expressway.onEnter({}, radios.Expressway)
      assert(case.cardFont() == EXPRESSWAY, "native hover shows the font")
      released[1]({}, "closed")
      assert(case.cardFont() == saved and #case.changes == 0, "release restores, nothing saved")
    end)
    rawset(_G, "MenuUtil", savedMenuUtil)
    assert(ok, err)
  end)

  -- test_font_family_click_reapplies_outline_faces
  withSharedMedia({ Expressway = EXPRESSWAY }, function()
    local case = create()
    case.apply = function(key, value)
      if key == "fontFamily" then
        Fonts.SetMode(value)
      end
    end
    assert(case.outlineFace() ~= EXPRESSWAY, "precondition: outline button not in Expressway")
    FindUI.click(openOwn(case).Expressway)
    local face = case.outlineFace()
    Fonts.SetMode("default")
    assert(case.changes[#case.changes] == "fontFamily" and face == EXPRESSWAY, "outline button follows the clicked font, got " .. tostring(face))
  end)

  -- test_theme_refresh_rebuilds_default_bubble_swatches
  do
    local case = create()
    Theme.SetPreset("elvui_dark")
    case.result.refreshTheme()
    local dot
    for _, btn in ipairs(FindUI.selectorButtons(case.result.frame, "Bubble Colors")) do
      if btn._key == "default" then
        dot = btn.swatchDots[1].vertexColor
      end
    end
    Theme.SetPreset("wow_default")
    local want = Presets.Get("elvui_dark").bg_bubble_in
    assert(dot[1] == want[1] and dot[2] == want[2] and dot[3] == want[3], "default bubble dot follows the refreshed theme")
  end
end
