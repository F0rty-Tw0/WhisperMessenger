local FakeUI = require("tests.helpers.fake_ui")
local Hud = require("WhisperMessenger.UI.Theme.Hud")
local Theme = require("WhisperMessenger.UI.Theme")
local Fonts = require("WhisperMessenger.UI.Theme.Fonts")
local ButtonSelector = require("WhisperMessenger.UI.MessengerWindow.AppearanceSettings.ButtonSelector")
local SelectorSkin = require("WhisperMessenger.UI.MessengerWindow.AppearanceSettings.SelectorSkin")

local RED, GREEN, BLUE, GOLD = { 1, 0, 0, 0.5 }, { 0, 1, 0, 1 }, { 0, 0, 1, 0.84 }, { 1, 0.82, 0, 1 }

local function build(optionsList, hudStyle)
  Hud.Configure(hudStyle or "off")
  local factory = FakeUI.NewFactory()
  local parent = factory.CreateFrame("Frame", "UIParent", nil)
  local selector = ButtonSelector.Create(factory, parent, {
    labelText = "Pick",
    optionsList = optionsList,
    fallbackKey = optionsList[1].key,
    initial = optionsList[1].key,
    rowWidth = 350,
  })
  Hud.Configure("off")
  return selector
end

local function opaque(dot, rgba)
  local c = dot and dot.vertexColor
  return c ~= nil and c[1] == rgba[1] and c[2] == rgba[2] and c[3] == rgba[3] and c[4] == 1
end

local function shownDots(btn)
  local n = 0
  for _, dot in ipairs(btn.swatchDots or {}) do
    if dot.shown == true then
      n = n + 1
    end
  end
  return n
end

local function systemFont()
  return _G[Theme.FONTS.system_text]:GetFont()
end

return function()
  Fonts.Initialize("default")

  -- test_swatch_constants_and_width
  assert(SelectorSkin.SWATCH_SIZE == 8 and SelectorSkin.MAX_SWATCHES == 3, "8 px dots, at most 3")
  assert(SelectorSkin.SwatchWidth(0) == 0 and SelectorSkin.SwatchWidth(1) == 12 and SelectorSkin.SwatchWidth(3) == 34, "dots + spacing + gap")

  -- test_swatches_draw_opaque_dots_left_of_a_shifted_label
  do
    local selector = build({ { key = "a", label = "Ab", swatches = { RED, GREEN, BLUE } }, { key = "b", label = "Cd" } })
    local btn = selector.buttons[1]
    for i, rgba in ipairs({ RED, GREEN, BLUE }) do
      local dot = btn.swatchDots[i]
      assert(dot.shown == true and dot.width == 8 and dot.height == 8, "dot " .. i .. " shown at 8x8")
      assert(opaque(dot, rgba), "dot " .. i .. " takes its colour, opaque")
    end
    assert(btn.swatchDots[3].point[2] == btn.label, "nearest dot sits against the label")
    assert(btn.label.point[4] == SelectorSkin.SwatchWidth(3) / 2, "label shifts so dots + label stay centred")
    local plain = selector.buttons[2]
    assert(shownDots(plain) == 0 and plain.label.point[4] == 0, "option without swatches: no dots, centred label")
  end

  -- test_fit_width_counts_swatches
  do
    local selector = build({ { key = "a", label = "Ab", swatches = { RED, GREEN, BLUE } } })
    local expected = math.max(SelectorSkin.MIN_BUTTON_WIDTH, math.ceil(14 + SelectorSkin.SwatchWidth(3) + 2 * SelectorSkin.PADDING_X))
    assert(SelectorSkin.FitWidth(selector.buttons) == expected, "FitWidth counts the dots, got " .. SelectorSkin.FitWidth(selector.buttons))
  end

  -- test_at_most_three_dots
  do
    local selector = build({ { key = "a", label = "Ab", swatches = { RED, GREEN, BLUE, GOLD } } })
    assert(shownDots(selector.buttons[1]) == 3, "a fourth swatch is ignored")
  end

  -- test_font_flags_keep_label_font_and_replace_outline
  do
    Fonts.SetOutline("THICKOUTLINE")
    local selector = build({ { key = "NONE", label = "None", fontFlags = "" }, { key = "OUTLINE", label = "Outline", fontFlags = "OUTLINE" } })
    local path, size = systemFont()
    local p, s, f = selector.buttons[2].label:GetFont()
    assert(p == path and s == size and f == "OUTLINE", "Outline label: system font with OUTLINE")
    assert(select(3, selector.buttons[1].label:GetFont()) == "", "None label drops the global outline")
    Fonts.SetOutline("NONE")
  end

  -- test_set_options_list_reapplies_swatches_and_font_flags (Review Focus 5)
  do
    local selector = build({
      { key = "a", label = "Ab", swatches = { RED, GREEN, BLUE }, fontFlags = "OUTLINE" },
      { key = "b", label = "Cd", swatches = { GOLD } },
    })
    selector.setOptionsList({
      { key = "a", label = "Abc", swatches = { BLUE }, fontFlags = "THICKOUTLINE" },
      { key = "b", label = "Cde", swatches = { GOLD } },
    })
    local a, b = selector.buttons[1], selector.buttons[2]
    assert(opaque(a.swatchDots[1], BLUE) and shownDots(a) == 1, "relabel recolours and hides extra dots")
    assert(a.label.point[4] == SelectorSkin.SwatchWidth(1) / 2, "relabel re-centres the label")
    assert(select(3, a.label:GetFont()) == "THICKOUTLINE", "relabel re-applies fontFlags")
    assert(opaque(b.swatchDots[1], GOLD) and shownDots(b) == 1, "unchanged swatches survive a relabel")
  end

  -- test_dropping_font_flags_restores_the_font_object
  do
    local selector = build({ { key = "a", label = "Ab", fontFlags = "OUTLINE" } })
    selector.setOptionsList({ { key = "a", label = "Ab" } })
    local p, s, f = selector.buttons[1].label:GetFont()
    local path, size, flags = systemFont()
    assert(p == path and s == size and f == flags, "no fontFlags: label back on its font object")
  end

  -- test_apply_theme_reapplies_font_flags_at_the_new_size (Am. 6)
  do
    local selector = build({ { key = "OUTLINE", label = "Outline", fontFlags = "OUTLINE" } })
    Fonts.SetFontSize(15)
    selector.applyTheme(Theme)
    local _, size, flags = selector.buttons[1].label:GetFont()
    assert(size == 13 and flags == "OUTLINE", "font size change: outline label follows, got " .. tostring(size))
    Fonts.SetFontSize(12)
  end

  -- test_each_dot_sits_on_a_light_ring (owner: dark dots vanish on red HUD buttons)
  do
    local selector = build({ { key = "a", label = "Ab", swatches = { RED, GREEN } } }, "classic")
    local btn = selector.buttons[1]
    local ringSize = SelectorSkin.SWATCH_SIZE + 2 * SelectorSkin.SWATCH_RING
    assert(SelectorSkin.SWATCH_RING >= 1, "ring at least 1 px wide")
    for i = 1, 2 do
      local dot, ring = btn.swatchDots[i], btn.swatchRings and btn.swatchRings[i]
      assert(ring and ring.shown == true and ring.width == ringSize and ring.height == ringSize, "ring " .. i .. " shown, wider than its dot")
      assert(ring.point[1] == "CENTER" and ring.point[2] == dot, "ring " .. i .. " centred on its dot")
      assert(ring.drawLayer == dot.drawLayer and ring.drawSublevel < dot.drawSublevel, "ring " .. i .. " drawn under its dot")
      local c = ring.vertexColor
      assert(c[1] == 1 and c[2] == 1 and c[3] == 1 and c[4] > 0, "ring " .. i .. " light")
    end
    selector.setOptionsList({ { key = "a", label = "Ab", swatches = { GOLD } } })
    assert(btn.swatchRings[1].shown == true and btn.swatchRings[2].shown == false, "ring hides with its dot")
  end

  -- test_hud_buttons_draw_swatches_too
  do
    local selector = build({ { key = "a", label = "Ab", swatches = { RED, GREEN } } }, "classic")
    assert(selector.buttons[1]._native == true and shownDots(selector.buttons[1]) == 2, "HUD option shows its dots")
  end
end
