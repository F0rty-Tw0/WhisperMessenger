local addonName, ns = ...
if type(ns) ~= "table" then
  ns = {}
end

local PickerStyles = ns.PickerStyles or require("WhisperMessenger.UI.Shared.PickerStyles")
local Assets = ns.ChatBubbleReactionAssets or require("WhisperMessenger.UI.ChatBubble.ReactionAssets")
local Popover = ns.ComposerPopover or require("WhisperMessenger.UI.Composer.Popover")
local PickerPopup = ns.PickerPopup or require("WhisperMessenger.UI.Shared.PickerPopup")
local NativeArt = ns.UIHelpersNativeArt or require("WhisperMessenger.UI.Helpers.NativeArt")
local Hud = ns.Hud or require("WhisperMessenger.UI.Theme.Hud")
local Theme = ns.Theme or require("WhisperMessenger.UI.Theme")
local UIHelpers = ns.UIHelpers or require("WhisperMessenger.UI.Helpers")
local Localization = ns.Localization or require("WhisperMessenger.Locale.Localization")
local TwitchEmoteSource = ns.TwitchEmoteSource or require("WhisperMessenger.UI.TwitchEmotes.Source")
local TwitchEmoteGrid = ns.ComposerTwitchEmoteGrid or require("WhisperMessenger.UI.Composer.TwitchEmoteGrid")

local EmojiPicker = {}

-- Gap between the panel edge and the emoji grid, on every side.
local PADDING = 6
-- Height kept for the "Twitch Emotes" title line (a small font).
local TITLE_HEIGHT = 12

-- onInsert(text) puts Twitch emote names in the message; nil leaves the
-- picker emoji-only.
function EmojiPicker.Create(factory, parent, anchorFrame, onSelect, onInsert)
  local popover = Popover.Create(factory, parent, anchorFrame)
  local frame = popover.frame

  local picker = {
    frame = frame,
    buttons = {},
    enabled = true,
  }

  local layout = Assets.GetPickerLayout()
  local iconSize = layout.iconSize
  local buttonSize = layout.buttonSize
  -- A tooltip-border (HUD) panel shifts its cells clear of the border.
  local inset = PickerPopup.BorderInset(frame)
  local pad = PADDING + inset
  local emojiHeight = buttonSize * layout.rows + PADDING * 2 + inset * 2
  frame:SetSize(layout.frameWidth + inset * 2, emojiHeight)

  for index, key in ipairs(Assets.KEYS) do
    local slot = index - 1
    local column = slot % layout.columns
    local row = math.floor(slot / layout.columns)
    local button = factory.CreateFrame("Button", nil, frame)
    button:SetSize(buttonSize, buttonSize)
    button:SetPoint("TOPLEFT", frame, "TOPLEFT", pad + column * buttonSize, -pad - row * buttonSize)

    local highlight = Hud.IsOn() and NativeArt.AddHighlight(button, PickerPopup.ICON_HIGHLIGHT) or PickerPopup.CreateHoverFill(button)
    highlight:Hide()
    button._highlight = highlight

    local icon = button:CreateTexture(nil, "ARTWORK")
    icon:SetPoint("CENTER", button, "CENTER", 0, 0)
    icon:SetSize(iconSize, iconSize)
    icon:SetTexture(Assets.TEXTURE)
    local coords = Assets.GetTexCoords(key)
    icon:SetTexCoord(coords[1], coords[2], coords[3], coords[4])

    button:SetScript("OnEnter", function(self)
      if picker.enabled then
        highlight:Show()
        PickerStyles.ShowTooltip(self, key)
      end
    end)
    button:SetScript("OnLeave", function()
      highlight:Hide()
      PickerStyles.HideTooltip()
    end)
    button:SetScript("OnClick", function()
      PickerStyles.HideTooltip()
      if not picker.enabled then
        return
      end
      popover.close()
      onSelect(key)
    end)
    picker.buttons[index] = button
  end

  -- Twitch emotes sit under a 1 px line below the emojis. The frame is
  -- anchored at its bottom, so the extra height grows upwards.
  local dividerY = -(pad + layout.rows * buttonSize + PADDING)
  local divider = frame:CreateTexture(nil, "ARTWORK")
  divider:SetSize(layout.copyWidth, 1)
  divider:SetPoint("TOPLEFT", frame, "TOPLEFT", pad, dividerY)
  divider:Hide()
  picker.twitchDivider = divider
  -- A Native HUD picker is Blizzard art only: its line stays a blank gap.
  local native = Hud.IsOn()
  -- A small title under the line names where these emotes come from.
  local titleY = dividerY - 1 - PADDING
  local title = frame:CreateFontString(nil, "OVERLAY", Theme.FONTS.system_text)
  title:SetPoint("TOPLEFT", frame, "TOPLEFT", pad, titleY)
  title:SetText(Localization.Text("Twitch Emotes"))
  title:Hide()
  picker.twitchTitle = title
  local function paintTwitchSection()
    if not native then
      PickerStyles.ApplyColor(divider, Theme.COLORS.divider)
    end
    UIHelpers.setTextColor(title, Theme.COLORS.text_secondary)
  end
  paintTwitchSection()

  local function buildTwitchGrid()
    local grid = TwitchEmoteGrid.Create(factory, frame, {
      layout = layout,
      isEnabled = function()
        return picker.enabled
      end,
      onSelect = function(name)
        popover.close()
        onInsert(name .. " ")
      end,
    })
    grid.frame:SetPoint("TOPLEFT", frame, "TOPLEFT", pad, titleY - TITLE_HEIGHT - PADDING)
    if picker.nav then
      grid:attachNav(picker.nav)
    end
    picker.twitchGrid = grid
    return grid
  end

  -- Shows the Twitch section when there are emotes to list, else hides it.
  function picker:refreshTwitch()
    local names = onInsert and TwitchEmoteSource.IsActive() and TwitchEmoteSource.Names()
    if not names or #names == 0 then
      divider:Hide()
      title:Hide()
      if self.twitchGrid then
        self.twitchGrid.frame:Hide()
      end
      frame:SetHeight(emojiHeight)
      return
    end
    local grid = self.twitchGrid or buildTwitchGrid()
    local rows = grid:setNames(names)
    divider:Show()
    title:Show()
    grid.frame:Show()
    -- Divider, a padding, the title, a padding, the rows, and a padding under them.
    frame:SetHeight(emojiHeight + 1 + PADDING + TITLE_HEIGHT + PADDING + rows * buttonSize + PADDING)
  end

  -- The window's gamepad nav; a grid built later gets it too.
  function picker:attachNav(nav)
    self.nav = nav
    if self.twitchGrid then
      self.twitchGrid:attachNav(nav)
    end
  end

  function picker:open()
    self:refreshTwitch()
    if not self.enabled then
      return false
    end
    popover.open()
    return true
  end

  function picker:close()
    popover.close()
  end

  function picker:toggle()
    if frame:IsShown() then
      popover.close()
      return false
    end
    return self:open()
  end

  function picker:setEnabled(enabled)
    self.enabled = enabled == true
    if not self.enabled then
      popover.close()
    end
  end

  function picker:refreshTheme()
    popover.refreshTheme()
    local highlightColor = PickerStyles.HighlightColor(PickerStyles.HOVER_ALPHA)
    for _, button in ipairs(self.buttons) do
      PickerStyles.ApplyColor(button._highlight, highlightColor)
    end
    paintTwitchSection()
    if self.twitchGrid then
      self.twitchGrid:refreshTheme()
    end
  end

  return picker
end

ns.ComposerEmojiPicker = EmojiPicker
return EmojiPicker
