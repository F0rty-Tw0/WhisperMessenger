local addonName, ns = ...
if type(ns) ~= "table" then
  ns = {}
end

local Theme = ns.Theme or require("WhisperMessenger.UI.Theme")
local Hud = ns.Hud or require("WhisperMessenger.UI.Theme.Hud")
local UIHelpers = ns.UIHelpers or require("WhisperMessenger.UI.Helpers")
local Badge = ns.Badge or require("WhisperMessenger.UI.Badge")
local BubbleStructure = ns.ChatBubbleBubbleStructure or require("WhisperMessenger.UI.ChatBubble.BubbleStructure")
local TimeFormat = ns.TimeFormat or require("WhisperMessenger.Util.TimeFormat")
local Localization = ns.Localization or require("WhisperMessenger.Locale.Localization")

-- The sample chat at the top of Appearance: a caption, one incoming and one
-- outgoing bubble with their times, and an unread badge, drawn in a look from
-- opts.resolve. Plain frames with the mouse off, so it takes no clicks and no
-- gamepad focus.
local PreviewCard = {}

local PAD = 8
local SURFACE_RADIUS = 6
local CAPTION_GAP = 6
local TIME_GAP = 2
local BUBBLE_PAD_H = 8
local BUBBLE_PAD_V = 5
-- Bubble text keeps to one line this wide, so each bubble stays one line
-- tall; a longer translation ends in "...".
local BUBBLE_MAX_WIDTH_PCT = 0.75
local FIT_EPSILON = 0.01
local BADGE_GAP = 8
local SAMPLE_UNREAD = 3

-- Sample times: 14:30 local and a minute later. The game's time global, or
-- the stdlib one outside it.
local toEpoch = type(_G.time) == "function" and _G.time or os.time
local SAMPLE_IN = toEpoch({ year = 2026, month = 1, day = 1, hour = 14, min = 30, sec = 0 })
local SAMPLE_OUT = SAMPLE_IN + 60

-- Passed to the resolver when nothing is hovered; never written to.
local NO_OVERRIDES = {}

local function metaText(parent)
  local fs = parent:CreateFontString(nil, "OVERLAY", Theme.FONTS.message_time)
  if fs.SetWordWrap then
    fs:SetWordWrap(false)
  end
  return fs
end

local function newBubble(factory, parent)
  local bubble = factory.CreateFrame("Frame", nil, parent)
  BubbleStructure.createStructure(bubble, factory)
  UIHelpers.setFontObject(bubble._textFS, Theme.FONTS.message_text)
  bubble:EnableMouse(false)
  if bubble._textFS.SetWordWrap then
    bubble._textFS:SetWordWrap(false)
  end
  bubble._textFS:SetJustifyH("LEFT")
  bubble._textFS:SetPoint("TOPLEFT", bubble, "TOPLEFT", BUBBLE_PAD_H, -BUBBLE_PAD_V)
  return bubble
end

local function applyFont(fs, font)
  if font.object ~= nil then
    fs:SetFontObject(font.object)
  else
    fs:SetFont(font.path, font.size, font.flags)
  end
end

-- Caption and times: the look's face at the small size, as message_time is
-- to message_text. An inherited multi-script chain has no size to shrink, so
-- they keep the live small font then.
local META_SIZE_DROP = 2

local function applyMetaFont(fs, font)
  if font.object ~= nil then
    UIHelpers.setFontObject(fs, Theme.FONTS.message_time)
  else
    fs:SetFont(font.path, font.size - META_SIZE_DROP, font.flags)
  end
end

-- Sizes a bubble to its text: one column up to maxTextWidth wide, as
-- BubbleFrame measures real bubbles.
local function fitBubble(bubble, maxTextWidth)
  local fs = bubble._textFS
  local text = fs:GetText()
  local height = BubbleStructure.measureTextHeight(fs, text, maxTextWidth)
  local column = maxTextWidth
  local raw = type(fs.GetStringWidth) == "function" and fs:GetStringWidth() or 0
  if raw > 0 and raw < maxTextWidth then
    column = raw
    height = BubbleStructure.measureTextHeight(fs, text, column)
  end
  bubble:SetSize(column + BUBBLE_PAD_H * 2, height + BUBBLE_PAD_V * 2)
end

local function paintBubble(bubble, fill, textColor, font)
  BubbleStructure.showNativeBackdrop(bubble)
  BubbleStructure.applyColor(bubble, fill)
  applyFont(bubble._textFS, font)
  UIHelpers.setTextColor(bubble._textFS, textColor)
end

-- factory: CreateFrame host (not a pool). opts.width: card width;
-- opts.getSaved() -> the page's saved look settings; opts.resolve(saved,
-- overrides) -> look (LookPreview.Resolve); opts.onResize(height), optional,
-- after a saved look change resizes the card.
function PreviewCard.Create(factory, parent, opts)
  local frame = factory.CreateFrame("Frame", nil, parent)
  frame:SetWidth(opts.width)

  -- Under the HUD the page's native panel shows through; otherwise the card
  -- gets its own rounded surface.
  local surface
  if not Hud.IsOn() then
    local rounded = UIHelpers.createRoundedBackground(frame, SURFACE_RADIUS)
    surface = { _bgFills = rounded.fills, _bgCorners = rounded.corners }
  end

  local caption = metaText(frame)
  caption:SetPoint("TOPLEFT", frame, "TOPLEFT", PAD, -PAD)
  caption:SetWidth(opts.width - PAD * 2)
  caption:SetJustifyH("LEFT")

  local inBubble = newBubble(factory, frame)
  inBubble:SetPoint("TOPLEFT", caption, "BOTTOMLEFT", 0, -CAPTION_GAP)
  local inTime = metaText(frame)
  inTime:SetPoint("TOPLEFT", inBubble, "BOTTOMLEFT", 0, -TIME_GAP)

  -- Reads the look the card shows, so Badge.RepaintAll never changes it.
  local shownLook = {}
  local badge = Badge.Create(factory, frame, {
    getColors = function()
      return shownLook.badgeBg, shownLook.badgeText
    end,
  })
  badge.frame:SetPoint("LEFT", inBubble, "RIGHT", BADGE_GAP, 0)
  badge.setCount(SAMPLE_UNREAD)

  -- Placed in render, once the incoming bubble has its height.
  local outBubble = newBubble(factory, frame)
  local outTime = metaText(frame)
  outTime:SetPoint("TOPRIGHT", outBubble, "BOTTOMRIGHT", 0, -TIME_GAP)

  local metas = { caption, inTime, outTime }
  local maxTextWidth = math.floor(opts.width * BUBBLE_MAX_WIDTH_PCT) - BUBBLE_PAD_H * 2
  local override

  local card = { frame = frame }

  -- Fits the card to its content after a saved look change. A hover alone
  -- never calls this, so pointing at an option never moves the rows below;
  -- a slightly taller hovered face may overhang into the row gap. The small
  -- epsilon keeps float noise (94.0000004) from adding a pixel.
  local function fitHeight()
    local _, _, _, _, outTop = outBubble:GetPoint(1)
    local height = math.ceil(-outTop + outBubble:GetHeight() + TIME_GAP + outTime:GetStringHeight() + PAD - FIT_EPSILON)
    if height == card.height then
      return
    end
    local first = card.height == nil
    card.height = height
    frame:SetHeight(height)
    if not first and opts.onResize then
      opts.onResize(height)
    end
  end

  function card.render(look)
    shownLook = look
    badge.paint()
    if surface then
      BubbleStructure.applyColor(surface, look.surface)
    end
    paintBubble(inBubble, look.bubbleIn, look.textIn, look.font)
    paintBubble(outBubble, look.bubbleOut, look.textOut, look.font)
    for _, fs in ipairs(metas) do
      applyMetaFont(fs, look.font)
      UIHelpers.setTextColor(fs, look.meta)
    end
    fitBubble(inBubble, maxTextWidth)
    fitBubble(outBubble, maxTextWidth)
    -- The outgoing bubble starts level with the incoming time row. One
    -- TOPRIGHT point: a TOP + RIGHT pair would also pin its centre and
    -- override its size.
    local top = PAD + caption:GetStringHeight() + CAPTION_GAP + inBubble:GetHeight() + TIME_GAP
    outBubble:ClearAllPoints()
    outBubble:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -PAD, -top)
  end

  -- The saved look with the hovered option, if any, on top. fit: a saved
  -- change (refresh, or hover cleared); a click lands while still hovered.
  local function draw(fit)
    card.render(opts.resolve(opts.getSaved(), override or NO_OVERRIDES))
    if fit then
      fitHeight()
    end
  end

  function card.refresh()
    caption:SetText(Localization.Text("Hover an option to preview it."))
    inBubble._textFS:SetText(Localization.Text("Ready for the raid tonight?"))
    outBubble._textFS:SetText(Localization.Text("On my way!"))
    inTime:SetText(TimeFormat.MessageTime(SAMPLE_IN))
    outTime:SetText(TimeFormat.MessageTime(SAMPLE_OUT))
    draw(true)
  end

  -- One hovered option at a time: a new hover replaces the last.
  function card.setHover(settingKey, optionKey)
    override = { [settingKey] = optionKey }
    draw(false)
  end

  function card.clearHover()
    override = nil
    draw(true)
  end

  frame:SetScript("OnHide", function()
    card.clearHover()
  end)

  card.refresh()
  return card
end

ns.AppearanceSettingsPreviewCard = PreviewCard
return PreviewCard
