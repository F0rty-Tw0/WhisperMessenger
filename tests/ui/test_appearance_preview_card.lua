local FakeUI = require("tests.helpers.fake_ui")
local FindUI = require("tests.helpers.find_ui")
local PreviewCard = require("WhisperMessenger.UI.MessengerWindow.AppearanceSettings.PreviewCard")
local Theme = require("WhisperMessenger.UI.Theme")
local Hud = require("WhisperMessenger.UI.Theme.Hud")
local TimeFormat = require("WhisperMessenger.Util.TimeFormat")

-- TimeFormat reads the game's date global; plain Lua has only os.date.
_G.date = _G.date or os.date

local INCOMING, OUTGOING = "Ready for the raid tonight?", "On my way!"
local CAPTION = "Hover an option to preview it."
local LOOK = {
  surface = { 0.11, 0.12, 0.13, 1 },
  bubbleIn = { 0.21, 0.31, 0.41, 0.9 },
  bubbleOut = { 0.51, 0.61, 0.71, 0.8 },
  textIn = { 0.91, 0.92, 0.93, 1 },
  textOut = { 0.81, 0.82, 0.83, 1 },
  meta = { 0.61, 0.62, 0.63, 1 },
  badgeBg = { 0.71, 0.72, 0.73, 1 },
  badgeText = { 0.01, 0.02, 0.03, 1 },
  font = { path = "Fonts\\FRIZQT__.TTF", size = 13, flags = "OUTLINE" },
}

local function sameColor(got, want)
  if type(got) ~= "table" then
    return false
  end
  for i = 1, 4 do
    if math.abs((got[i] or 1) - (want[i] or 1)) > 1e-6 then
      return false
    end
  end
  return true
end

local function newCard(hudStyle)
  Hud.Configure(hudStyle or "off")
  local factory = FakeUI.NewFactory()
  local parent = factory.CreateFrame("Frame", "UIParent", nil)
  local case = { calls = {}, resizes = {}, saved = { themePreset = "wow_default" } }
  case.card = PreviewCard.Create(factory, parent, {
    width = Theme.LAYOUT.SETTINGS_CONTROL_WIDTH,
    onResize = function(height)
      case.resizes[#case.resizes + 1] = height
    end,
    getSaved = function()
      return case.saved
    end,
    resolve = function(saved, overrides)
      case.calls[#case.calls + 1] = { saved = saved, overrides = overrides }
      return LOOK
    end,
  })
  Hud.Configure("off")
  case.last = function()
    return case.calls[#case.calls]
  end
  return case
end

local function bubble(card, text)
  return FindUI.text(card.frame, text).parent
end

-- Card top to the bottom of the outgoing time.
local function contentBottom(card)
  local outB = bubble(card, OUTGOING)
  local outTime = assert(FindUI.text(card.frame, "14:31"), "outgoing time not found")
  local outTop = -select(5, outB:GetPoint(1))
  return outTop + outB:GetHeight() - select(5, outTime:GetPoint(1)) + outTime:GetStringHeight()
end

-- Bubble text at textSize, caption and times at metaSize (fake line heights).
local function setLineHeights(card, textSize, metaSize)
  bubble(card, INCOMING)._textFS.lineHeight, bubble(card, OUTGOING)._textFS.lineHeight = textSize, textSize
  for _, text in ipairs({ CAPTION, "14:30", "14:31" }) do
    FindUI.text(card.frame, text).lineHeight = metaSize
  end
end

local function hasSurfaceFill(card)
  return FindUI.find(card.frame, function(node)
    return node.frameType == "Texture" and sameColor(node.color, LOOK.surface)
  end) ~= nil
end

return function()
  TimeFormat.Configure({ timeFormat = "24h", timeSource = "local" })

  -- test_card_fits_its_content_at_the_given_width (owner: big gap under the card)
  do
    local card = newCard().card
    local fitted = contentBottom(card) + 8
    assert(card.height == fitted and card.frame:GetHeight() == fitted, "card ends one pad under the outgoing time, got " .. tostring(card.height))
    assert(card.frame:GetWidth() == Theme.LAYOUT.SETTINGS_CONTROL_WIDTH, "card width")
  end

  -- test_a_bigger_saved_font_grows_the_card_and_reports_it
  do
    local case = newCard()
    local before = case.card.height
    setLineHeights(case.card, 21, 19)
    case.card.refresh()
    assert(case.card.height == contentBottom(case.card) + 8 and case.card.height > before, "card grows with its text")
    assert(#case.resizes == 1 and case.resizes[1] == case.card.height, "resize reported once with the new height")
    case.card.refresh()
    assert(#case.resizes == 1, "same height: no second report")
  end

  -- test_hover_never_resizes_the_card
  do
    local case = newCard()
    local before = case.card.height
    setLineHeights(case.card, 21, 19)
    case.card.setHover("fontFamily", "big")
    assert(case.card.height == before and case.card.frame:GetHeight() == before and #case.resizes == 0, "hover keeps the height")
    case.card.clearHover()
    assert(case.card.height > before and #case.resizes == 1, "the saved look decides the height again")
  end

  -- test_a_saved_change_under_the_mouse_refits_at_once (a click while hovered)
  do
    local case = newCard()
    local before = case.card.height
    case.card.setHover("fontFamily", "big")
    setLineHeights(case.card, 21, 19)
    case.card.refresh()
    assert(case.card.height > before and #case.resizes == 1, "refresh refits while the option is still hovered")
  end

  -- test_float_noise_does_not_add_a_pixel
  do
    local case = newCard()
    setLineHeights(case.card, 13.4, 11.3)
    case.card.refresh()
    local exact = contentBottom(case.card) + 8
    assert(case.card.height == math.ceil(exact - 0.01), "rounds up the content, got " .. case.card.height .. " for " .. exact)
    setLineHeights(case.card, 13, 11.000001)
    case.card.refresh()
    assert(case.card.height == math.floor(contentBottom(case.card) + 8), "a hair over a whole pixel stays on it")
  end

  -- test_create_shows_caption_both_bubbles_and_their_times
  do
    local case = newCard()
    for _, text in ipairs({ CAPTION, INCOMING, OUTGOING, "14:30", "14:31" }) do
      assert(FindUI.text(case.card.frame, text) ~= nil, "shows " .. text)
    end
    assert(#case.calls == 1 and case.last().saved == case.saved, "rendered once from saved")
    assert(next(case.last().overrides) == nil, "no override at build")
  end

  -- test_render_paints_bubbles_text_font_meta_and_surface
  do
    local card = newCard().card
    local inB, outB = bubble(card, INCOMING), bubble(card, OUTGOING)
    assert(sameColor(inB._bgFills[1].color, LOOK.bubbleIn) and sameColor(outB._bgFills[1].color, LOOK.bubbleOut), "fills")
    assert(sameColor(inB._textFS.textColor, LOOK.textIn) and sameColor(outB._textFS.textColor, LOOK.textOut), "text colors")
    local path, size, flags = inB._textFS:GetFont()
    assert(path == LOOK.font.path and size == 13 and flags == "OUTLINE", "incoming font")
    assert(select(2, outB._textFS:GetFont()) == 13, "outgoing font")
    for _, text in ipairs({ CAPTION, "14:30", "14:31" }) do
      assert(sameColor(FindUI.text(card.frame, text).textColor, LOOK.meta), text .. " in meta color")
    end
    assert(hasSurfaceFill(card), "rounded surface in look.surface")
  end

  -- test_render_uses_an_inherited_font_object
  do
    local card = newCard().card
    local inherited = { tag = "inherited font" }
    card.render({
      surface = LOOK.surface,
      bubbleIn = LOOK.bubbleIn,
      bubbleOut = LOOK.bubbleOut,
      textIn = LOOK.textIn,
      textOut = LOOK.textOut,
      meta = LOOK.meta,
      font = { object = inherited },
    })
    assert(bubble(card, INCOMING)._textFS.fontObject == inherited, "incoming inherits")
    assert(bubble(card, OUTGOING)._textFS.fontObject == inherited, "outgoing inherits")
  end

  -- test_set_hover_keeps_exactly_one_override
  do
    local case = newCard()
    case.card.setHover("themePreset", "jade_dark")
    assert(case.last().overrides.themePreset == "jade_dark" and case.last().saved == case.saved, "theme hover on saved")
    case.card.setHover("fontOutline", "OUTLINE")
    local o = case.last().overrides
    assert(o.fontOutline == "OUTLINE" and o.themePreset == nil, "the font hover replaces the theme hover")
  end

  -- test_clear_hover_renders_saved
  do
    local case = newCard()
    case.card.setHover("bubbleColorPreset", "ember")
    case.card.clearHover()
    assert(next(case.last().overrides) == nil, "back to saved")
  end

  -- test_refresh_rereads_saved_and_keeps_the_hover
  do
    local case = newCard()
    case.card.setHover("fontColor", "gold")
    case.saved = { themePreset = "elvui_dark" }
    case.card.refresh()
    assert(case.last().saved == case.saved and case.last().overrides.fontColor == "gold", "hover on the new saved")
  end

  -- test_hiding_the_card_clears_the_hover
  do
    local case = newCard()
    case.card.setHover("themePreset", "jade_dark")
    case.card.frame:Hide()
    assert(next(case.last().overrides) == nil, "page hidden clears hover")
  end

  -- test_hud_on_uses_the_bubble_backdrop_and_no_surface_fill
  do
    local card = newCard("classic").card
    local inB = bubble(card, INCOMING)
    assert(inB._nativeBackdrop ~= nil and sameColor(inB._nativeBackdrop.backdropColor, LOOK.bubbleIn), "HUD bubble")
    assert(not hasSurfaceFill(card), "no rounded surface under the HUD")
  end

  -- test_the_card_takes_no_pad_focus
  do
    local card = newCard().card
    assert(FindUI.find(card.frame, function(node)
      return node.frameType == "Button"
    end) == nil, "no buttons in the card")
  end

  -- test_outgoing_bubble_hangs_from_the_card_top_right_below_the_incoming_bubble
  do
    local card = newCard().card
    local inB, outB = bubble(card, INCOMING), bubble(card, OUTGOING)
    assert(outB:GetNumPoints() == 1, "one anchor, so its size is its own")
    local point, rel, relPoint, x, y = outB:GetPoint(1)
    assert(point == "TOPRIGHT" and rel == card.frame and relPoint == "TOPRIGHT" and x < 0, "top right of the card")
    local captionHeight = FindUI.text(card.frame, CAPTION):GetStringHeight()
    assert(-y > captionHeight + inB:GetHeight(), "below the incoming bubble")
  end

  -- test_content_fits_the_card_at_font_size_17
  do
    local card = newCard().card
    local inB, outB = bubble(card, INCOMING), bubble(card, OUTGOING)
    local outTime = assert(FindUI.text(card.frame, "14:31"), "outgoing time")
    -- Size 17 text; times and caption use the small font, 2 smaller.
    inB._textFS.lineHeight, outB._textFS.lineHeight = 17, 17
    for _, text in ipairs({ CAPTION, "14:30", "14:31" }) do
      FindUI.text(card.frame, text).lineHeight = 15
    end
    card.refresh()
    assert(inB:GetHeight() > 17 and outB:GetHeight() > 17, "bubbles fit their text plus padding")
    local outTop = -select(5, outB:GetPoint(1))
    local bottom = outTop + outB:GetHeight() - select(5, outTime:GetPoint(1)) + outTime:GetStringHeight()
    assert(bottom <= card.height, "content ends inside the card, got " .. bottom)
  end

  -- test_caption_and_times_draw_the_look_face_two_sizes_smaller
  do
    local card = newCard().card
    for _, text in ipairs({ CAPTION, "14:30", "14:31" }) do
      local path, size, flags = FindUI.text(card.frame, text):GetFont()
      assert(path == LOOK.font.path and size == LOOK.font.size - 2 and flags == LOOK.font.flags, text .. " in the look's small face")
    end
  end

  -- test_inherited_font_look_leaves_caption_and_times_on_the_small_font
  do
    local card = newCard().card
    local timeFS = assert(FindUI.text(card.frame, "14:30"), "incoming time")
    card.render(setmetatable({ font = { object = rawget(_G, "GameFontHighlight") } }, { __index = LOOK }))
    assert(timeFS.font == nil, "path face dropped")
    assert(timeFS:GetFontObject() ~= rawget(_G, "GameFontHighlight"), "not the bubble's full-size object")
  end

  -- test_bubble_text_stays_on_one_line
  do
    local card = newCard().card
    for _, text in ipairs({ INCOMING, OUTGOING }) do
      local fs = bubble(card, text)._textFS
      assert(fs.wordWrap == false, text .. " does not wrap")
    end
    -- A long translation is cut to the cap, not drawn across the card.
    local fs = bubble(card, INCOMING)._textFS
    fs:SetText(string.rep("Bereit für den Schlachtzug ", 3))
    card.render(LOOK)
    assert(fs:GetWidth() <= Theme.LAYOUT.SETTINGS_CONTROL_WIDTH * 0.75, "long text within three quarters of the card")
  end

  TimeFormat.Configure({ timeFormat = "12h", timeSource = "local" })
end
