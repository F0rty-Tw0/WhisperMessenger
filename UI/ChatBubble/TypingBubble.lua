local addonName, ns = ...
if type(ns) ~= "table" then
  ns = {}
end

local Theme = ns.Theme or require("WhisperMessenger.UI.Theme")
local Fonts = ns.ThemeFonts or require("WhisperMessenger.UI.Theme.Fonts")
local Hud = ns.Hud or require("WhisperMessenger.UI.Theme.Hud")
local UIHelpers = ns.UIHelpers or require("WhisperMessenger.UI.Helpers")
local BubbleStructure = ns.ChatBubbleBubbleStructure or require("WhisperMessenger.UI.ChatBubble.BubbleStructure")
local BubbleIcon = ns.ChatBubbleBubbleIcon or require("WhisperMessenger.UI.ChatBubble.BubbleIcon")
local FramePool = ns.ChatBubbleFramePool or require("WhisperMessenger.UI.ChatBubble.FramePool")

-- The "..." bubble of a message with kind "typing": three pulsing dots in a
-- pill with a thought-bubble tail, or in the bordered bubble under the
-- Native WoW HUD.
local TypingBubble = {}

local POOL_KEY = "typing"
local CIRCLE_TEX = "Interface\\CHARACTERFRAME\\TempPortraitAlphaMaskSmall"

-- Sizes at the default font. Media/typing_bubble.png is a 64x32 canvas with
-- the pill at x 8, y 0.5; the tail fills the rest, left of and below it.
local PILL_WIDTH, PILL_HEIGHT = 47, 28
local CANVAS_WIDTH, CANVAS_HEIGHT = 64, 32
local CANVAS_PILL_X, CANVAS_PILL_Y = 8, 0.5
local DOT_COUNT = 3
local DOT_SIZE = 7
local DOT_SPACING = 10

-- The dots light up one after another; the delays give all three the same
-- period, so they stay in step.
local PULSE_PERIOD = 1.2
local PULSE_STAGGER = 0.2
local PULSE_FADE = 0.3
local DIM_ALPHA = 0.35
local BRIGHT_ALPHA = 1

-- As tall as a one-line message. Text below the default size keeps the base.
local function pillHeight()
  return math.max(Fonts.GetFontSize(), Fonts.DEFAULT_BASE_SIZE) + 2 * Theme.LAYOUT.BUBBLE_PADDING_V
end

-- Row height the bubble takes: the native border, or the tail below the pill.
function TypingBubble.Height()
  local height = pillHeight()
  if Hud.IsOn() then
    return height + 2 * Theme.LAYOUT.NATIVE_BORDER_INSET
  end
  return math.ceil(height * CANVAS_HEIGHT / PILL_HEIGHT)
end

local function addFade(group, order, fromAlpha, toAlpha, startDelay, endDelay)
  local fade = group:CreateAnimation("Alpha")
  fade:SetOrder(order)
  fade:SetFromAlpha(fromAlpha)
  fade:SetToAlpha(toAlpha)
  fade:SetDuration(PULSE_FADE)
  fade:SetStartDelay(startDelay)
  fade:SetEndDelay(endDelay)
end

local function createPulse(dot, index)
  local group = dot:CreateAnimationGroup()
  group:SetLooping("REPEAT")
  local delay = (index - 1) * PULSE_STAGGER
  addFade(group, 1, DIM_ALPHA, BRIGHT_ALPHA, delay, 0)
  addFade(group, 2, BRIGHT_ALPHA, DIM_ALPHA, 0, PULSE_PERIOD - 2 * PULSE_FADE - delay)
  return group
end

local function stopPulse(frame)
  for _, pulse in ipairs(frame._wmTypingPulses) do
    pulse:Stop()
  end
end

local function restartPulse(frame)
  stopPulse(frame)
  for _, pulse in ipairs(frame._wmTypingPulses) do
    pulse:Play()
  end
end

-- Built once per pooled frame. The Native WoW HUD only changes on /reload.
local function createParts(frame, persistentFactory)
  if Hud.IsOn() then
    frame._bgFills, frame._bgCorners = {}, {}
    frame._nativeBackdrop = BubbleStructure.createNativeBackdrop(persistentFactory, frame)
  else
    local silhouette = frame:CreateTexture(nil, "BACKGROUND")
    silhouette:SetTexture(Theme.TEXTURES.typing_bubble)
    UIHelpers.unsnapTexture(silhouette)
    frame._wmTypingSilhouette = silhouette
  end

  local dots, pulses = {}, {}
  for index = 1, DOT_COUNT do
    local dot = frame:CreateTexture(nil, "ARTWORK")
    dot:SetTexture(CIRCLE_TEX)
    UIHelpers.unsnapTexture(dot)
    dots[index] = dot
    -- Test stubs have no animation groups; the dots just stay still.
    if dot.CreateAnimationGroup then
      pulses[index] = createPulse(dot, index)
    end
  end
  frame._wmTypingDots = dots
  frame._wmTypingPulses = pulses

  -- Also fired when the whole window closes and opens again, which stops
  -- animations for good unless they are played again.
  frame:SetScript("OnShow", restartPulse)
  frame:SetScript("OnHide", stopPulse)
end

local function paintBackground(frame, scale)
  local fill = Theme.COLORS.bg_bubble_in
  local silhouette = frame._wmTypingSilhouette
  if silhouette == nil then
    BubbleStructure.showNativeBackdrop(frame)
    BubbleStructure.applyColor(frame, fill)
    return
  end
  silhouette:SetSize(CANVAS_WIDTH * scale, CANVAS_HEIGHT * scale)
  silhouette:ClearAllPoints()
  silhouette:SetPoint("TOPLEFT", frame, "TOPLEFT", -CANVAS_PILL_X * scale, CANVAS_PILL_Y * scale)
  silhouette:SetVertexColor(fill[1], fill[2], fill[3], fill[4] or 1)
  silhouette:Show()
end

local function paintDots(frame, scale)
  local color = Theme.COLORS.text_secondary
  for index, dot in ipairs(frame._wmTypingDots) do
    dot:SetSize(DOT_SIZE * scale, DOT_SIZE * scale)
    dot:ClearAllPoints()
    dot:SetPoint("CENTER", frame, "CENTER", (index - (DOT_COUNT + 1) / 2) * DOT_SPACING * scale, 0)
    dot:SetVertexColor(color[1], color[2], color[3])
    dot:SetAlpha(DIM_ALPHA)
    dot:Show()
  end
end

-- Called like BubbleFrame.CreateBubble, with the same options. The bubble has
-- a frame pool of its own, built from the unpooled persistentFactory. The
-- caller places the returned frame.
function TypingBubble.Create(factory, contentFrame, message, options)
  local persistentFactory = options.persistentFactory or factory
  local frame = FramePool.getFactory(persistentFactory, contentFrame, POOL_KEY).CreateFrame("Frame", nil, contentFrame)
  if frame._wmTypingDots == nil then
    createParts(frame, persistentFactory)
  end

  local height = pillHeight()
  local scale = height / PILL_HEIGHT
  if frame._nativeBackdrop then
    local inset = Theme.LAYOUT.NATIVE_BORDER_INSET
    frame:SetSize(PILL_WIDTH * scale + 2 * inset, height + 2 * inset)
  else
    frame:SetSize(PILL_WIDTH * scale, height)
  end
  paintBackground(frame, scale)
  paintDots(frame, scale)
  restartPulse(frame)

  local icon
  if options.showIcon then
    icon = BubbleIcon.CreateIcon(options.iconFactory or factory, contentFrame, frame, message, "in", options)
  end

  return {
    frame = frame,
    silhouette = frame._wmTypingSilhouette,
    dots = frame._wmTypingDots,
    iconFrame = icon and icon.frame or nil,
    height = TypingBubble.Height(),
  }
end

ns.ChatBubbleTypingBubble = TypingBubble
return TypingBubble
