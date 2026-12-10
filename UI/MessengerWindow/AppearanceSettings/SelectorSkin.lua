local addonName, ns = ...
if type(ns) ~= "table" then
  ns = {}
end

local Theme = ns.Theme or require("WhisperMessenger.UI.Theme")
local UIHelpers = ns.UIHelpers or require("WhisperMessenger.UI.Helpers")
local NativeControls = ns.UIHelpersNativeControls or require("WhisperMessenger.UI.Helpers.NativeControls")
local HoverFade = ns.UIHelpersHoverFade or require("WhisperMessenger.UI.Helpers.HoverFade")
local Hud = ns.Hud or require("WhisperMessenger.UI.Theme.Hud")

-- Choice-button sizing and look. Buttons are never narrower than their
-- widest label plus PADDING_X on each side, so long or localized labels and
-- bigger fonts keep breathing room. Subtle surface at rest, accent tint +
-- accent underline when selected, faint white wash on hover.
local SelectorSkin = {}

SelectorSkin.PADDING_X = 12
SelectorSkin.MIN_BUTTON_WIDTH = 40
SelectorSkin.UNDERLINE_HEIGHT = 2
-- Colour dots drawn left of an option's label (option.swatches).
SelectorSkin.SWATCH_SIZE = 8
SelectorSkin.SWATCH_SPACING = 3
SelectorSkin.SWATCH_GAP = 4
SelectorSkin.MAX_SWATCHES = 3
SelectorSkin.SWATCH_TEXTURE = "Interface\\CHARACTERFRAME\\TempPortraitAlphaMask"
-- Light ring under each dot, so dark colours still read on red HUD buttons
-- and dark modern ones.
SelectorSkin.SWATCH_RING = 1
local SWATCH_RING_COLOR = { 1, 1, 1, 0.6 }

-- Width the dots plus their gap to the label take up.
function SelectorSkin.SwatchWidth(count)
  if count <= 0 then
    return 0
  end
  return count * SelectorSkin.SWATCH_SIZE + (count - 1) * SelectorSkin.SWATCH_SPACING + SelectorSkin.SWATCH_GAP
end

function SelectorSkin.FitWidth(buttons)
  local widest = 0
  for _, btn in ipairs(buttons) do
    local width = btn.label and btn.label.GetStringWidth and btn.label:GetStringWidth() or 0
    width = width + SelectorSkin.SwatchWidth(btn._swatchCount or 0)
    if width > widest then
      widest = width
    end
  end
  return math.max(SelectorSkin.MIN_BUTTON_WIDTH, math.ceil(widest + 2 * SelectorSkin.PADDING_X))
end

local function swatchDot(btn, index)
  btn.swatchDots = btn.swatchDots or {}
  btn.swatchRings = btn.swatchRings or {}
  local dot = btn.swatchDots[index]
  if not dot then
    dot = btn:CreateTexture(nil, "ARTWORK", nil, 2)
    dot:SetTexture(SelectorSkin.SWATCH_TEXTURE)
    dot:SetSize(SelectorSkin.SWATCH_SIZE, SelectorSkin.SWATCH_SIZE)
    local ring = btn:CreateTexture(nil, "ARTWORK", nil, 1)
    ring:SetTexture(SelectorSkin.SWATCH_TEXTURE)
    local ringSize = SelectorSkin.SWATCH_SIZE + 2 * SelectorSkin.SWATCH_RING
    ring:SetSize(ringSize, ringSize)
    ring:SetPoint("CENTER", dot, "CENTER", 0, 0)
    ring:SetVertexColor(SWATCH_RING_COLOR[1], SWATCH_RING_COLOR[2], SWATCH_RING_COLOR[3], SWATCH_RING_COLOR[4])
    btn.swatchDots[index] = dot
    btn.swatchRings[index] = ring
  end
  return dot
end

-- Dots stay opaque so semi-transparent bubble colours still read as dots;
-- the nearest dot sits against the label, the rest chain leftwards.
local function drawSwatches(btn, swatches, count)
  for i = 1, count do
    local rgba = swatches[i]
    swatchDot(btn, i):SetVertexColor(rgba[1], rgba[2], rgba[3], 1)
  end
  for i = count, 1, -1 do
    local dot = btn.swatchDots[i]
    dot:ClearAllPoints()
    if i == count then
      dot:SetPoint("RIGHT", btn.label, "LEFT", -SelectorSkin.SWATCH_GAP, 0)
    else
      dot:SetPoint("RIGHT", btn.swatchDots[i + 1], "LEFT", -SelectorSkin.SWATCH_SPACING, 0)
    end
    dot:Show()
    btn.swatchRings[i]:Show()
  end
  for i = count + 1, #(btn.swatchDots or {}) do
    btn.swatchDots[i]:Hide()
    btn.swatchRings[i]:Hide()
  end
end

-- fontFlags string: the label keeps the system label font at its current
-- size but takes these flags ("" = no outline). Read path and size from the
-- font object, never from the label, so a size change is picked up.
function SelectorSkin.ApplyFontFlags(btn)
  if type(btn._fontFlags) == "string" then
    local fontObject = _G[Theme.FONTS.system_text]
    local path, size = nil, nil
    if fontObject and fontObject.GetFont then
      path, size = fontObject:GetFont()
    end
    if path then
      btn.label:SetFont(path, size, btn._fontFlags)
      btn._fontFlagsSet = true
    end
  elseif btn._fontFlagsSet then
    btn.label:SetFontObject(Theme.FONTS.system_text)
    btn._fontFlagsSet = nil
  end
end

-- Option visuals: up to MAX_SWATCHES colour dots left of the label (dots +
-- label centred as one group) and the label's outline flags.
function SelectorSkin.ApplyVisuals(btn, option)
  local swatches = type(option.swatches) == "table" and option.swatches or {}
  local count = math.min(#swatches, SelectorSkin.MAX_SWATCHES)
  btn._swatchCount = count
  btn._fontFlags = option.fontFlags
  drawSwatches(btn, swatches, count)
  btn.label:ClearAllPoints()
  btn.label:SetPoint("CENTER", btn, "CENTER", SelectorSkin.SwatchWidth(count) / 2, 0)
  SelectorSkin.ApplyFontFlags(btn)
end

function SelectorSkin.Attach(btn)
  local hover = btn:CreateTexture(nil, "BACKGROUND", nil, 1)
  hover:SetAllPoints(btn)
  hover:Hide()
  local underline = btn:CreateTexture(nil, "ARTWORK")
  underline:SetPoint("BOTTOMLEFT", btn, "BOTTOMLEFT", 0, 0)
  underline:SetPoint("BOTTOMRIGHT", btn, "BOTTOMRIGHT", 0, 0)
  underline:SetHeight(SelectorSkin.UNDERLINE_HEIGHT)
  underline:Hide()
  btn.hover = hover
  btn.hoverFade = HoverFade.Attach(hover)
  btn.underline = underline
end

function SelectorSkin.Paint(btn, selected, hovered)
  local colors = Theme.COLORS
  UIHelpers.applyColorTexture(btn.bg, selected and colors.option_button_active or colors.option_button_bg)
  UIHelpers.applyColorTexture(btn.underline, colors.accent_bar)
  btn.underline:SetShown(selected)
  btn.hoverFade.paintColor(colors.bg_contact_hover)
  btn.hoverFade.set(hovered and not selected)
  UIHelpers.setTextColor(btn.label, (selected or hovered) and colors.text_primary or colors.text_secondary)
end

-- Native WoW HUD option: a Blizzard panel button, or nil in modern mode or
-- when the client lacks the template. The caller adds its own label: the
-- button swaps its own text's font object on hover and highlight, which
-- would wipe the preset colour.
function SelectorSkin.CreateNative(factory, parent)
  if not Hud.IsOn() then
    return nil
  end
  local btn = UIHelpers.createTemplatedFrame(factory, "Button", nil, parent, NativeControls.BUTTON_TEMPLATE)
  if btn then
    btn._native = true
  end
  return btn
end

-- The chosen option keeps the button's highlight locked on; labels keep the
-- preset's option colours.
function SelectorSkin.PaintNative(btn, selected)
  local colors = Theme.COLORS
  local highlight = selected and btn.LockHighlight or btn.UnlockHighlight
  if type(highlight) == "function" then
    highlight(btn)
  end
  UIHelpers.setTextColor(btn.label, selected and colors.option_button_text_active or colors.option_button_text)
end

ns.MessengerWindowSelectorSkin = SelectorSkin
return SelectorSkin
