local addonName, ns = ...
if type(ns) ~= "table" then
  ns = {}
end

local Theme = ns.Theme or require("WhisperMessenger.UI.Theme")
local UIHelpers = ns.UIHelpers or require("WhisperMessenger.UI.Helpers")
local applyColorTexture = UIHelpers.applyColorTexture
local setTextColor = UIHelpers.setTextColor

local ThemeApply = {}

-- Repaints a pane background, leaving the Retail HUD's panel art alone.
local function repaintPane(texture, color)
  if texture and not texture._wmNativeArt then
    applyColorTexture(texture, color)
  end
end

-- Repaints a search box ({ input, placeholder, clearLabel, applySkin }).
-- The Native WoW HUD box keeps Blizzard's own text colours.
local function paintSearch(search, native, activeTheme)
  if not native then
    local input = search.input
    if input and input.SetTextColor then
      local textPrimary = activeTheme.COLORS.text_primary
      input:SetTextColor(textPrimary[1], textPrimary[2], textPrimary[3], textPrimary[4] or 1)
    end
    setTextColor(search.placeholder, activeTheme.COLORS.text_secondary)
    setTextColor(search.clearLabel, activeTheme.COLORS.text_secondary)
  end
  if search.applySkin then
    search.applySkin(activeTheme)
  end
end

function ThemeApply.Create(options)
  options = options or {}

  local fallbackTheme = options.theme or Theme
  local contactsPaneBg = options.contactsPaneBg
  local nativeChrome = options.nativeChrome == true
  local contactsSearch = {
    input = options.contactsSearchInput,
    placeholder = options.contactsSearchPlaceholder,
    clearLabel = options.contactsSearchClearLabel,
    applySkin = options.applySearchSkin,
  }
  local nativeSearch = options.nativeSearch == true
  -- Optional: the settings sidebar's search box (a ContactsSearchUI result).
  local settingsSearch = options.settingsSearch
  local contactsDivider = options.contactsDivider
  local optionsMenuBg = options.optionsMenuBg
  local optionsMenuDivider = options.optionsMenuDivider
  local optionsContentBg = options.optionsContentBg
  local optionsHint = options.optionsHint
  local settingsTabs = options.settingsTabs or {}
  local resetWindowButton = options.resetWindowButton
  local resetIconButton = options.resetIconButton
  local clearAllChatsButton = options.clearAllChatsButton

  local function paintOptionButton(button, backgroundColor, textColor, hoverBackgroundColor, hoverTextColor)
    if not button then
      return
    end

    if button.applyThemeColors then
      button.applyThemeColors({
        bg = backgroundColor,
        bgHover = hoverBackgroundColor or backgroundColor,
        text = textColor,
        textHover = hoverTextColor or textColor,
      })
      return
    end

    if button.bg then
      applyColorTexture(button.bg, backgroundColor)
    end
    if button.label then
      setTextColor(button.label, textColor)
    end
  end

  local function applyTheme(activeTheme)
    activeTheme = activeTheme or fallbackTheme

    -- Native WoW HUD keeps the pane clear so the template texture shows
    -- through, unless the Retail HUD painted its panel art there.
    repaintPane(contactsPaneBg, nativeChrome and UIHelpers.TRANSPARENT or activeTheme.COLORS.bg_secondary)
    paintSearch(contactsSearch, nativeSearch, activeTheme)
    applyColorTexture(contactsDivider, activeTheme.COLORS.contacts_divider or activeTheme.COLORS.divider)
    if settingsSearch then
      paintSearch(settingsSearch, settingsSearch.native == true, activeTheme)
    end

    -- Native WoW HUD keeps the options panes clear, like the contacts pane;
    -- the menu/content divider stays the preset hairline.
    repaintPane(optionsMenuBg, nativeChrome and UIHelpers.TRANSPARENT or activeTheme.COLORS.bg_secondary)
    applyColorTexture(optionsMenuDivider, activeTheme.COLORS.divider)
    repaintPane(optionsContentBg, nativeChrome and UIHelpers.TRANSPARENT or activeTheme.COLORS.bg_primary)
    setTextColor(optionsHint, activeTheme.COLORS.text_secondary)

    local activeTabBg = activeTheme.COLORS.option_button_active or activeTheme.COLORS.bg_contact_selected
    local activeTabHoverBg = activeTheme.COLORS.option_button_active_hover or activeTabBg
    local activeTabText = activeTheme.COLORS.option_button_text_active or activeTheme.COLORS.text_primary
    local inactiveTabBg = activeTheme.COLORS.option_button_bg
    local inactiveTabHoverBg = activeTheme.COLORS.option_button_hover
    local inactiveTabText = activeTheme.COLORS.option_button_text
    local inactiveTabHoverText = activeTheme.COLORS.option_button_text_hover

    for _, tab in ipairs(settingsTabs) do
      if tab and tab._wmIsActiveTab then
        paintOptionButton(tab, activeTabBg, activeTabText, activeTabHoverBg, activeTabText)
      else
        paintOptionButton(tab, inactiveTabBg, inactiveTabText, inactiveTabHoverBg, inactiveTabHoverText)
      end
    end

    paintOptionButton(
      resetWindowButton,
      activeTheme.COLORS.option_button_bg,
      activeTheme.COLORS.option_button_text,
      activeTheme.COLORS.option_button_hover,
      activeTheme.COLORS.option_button_text_hover
    )
    paintOptionButton(
      resetIconButton,
      activeTheme.COLORS.option_button_bg,
      activeTheme.COLORS.option_button_text,
      activeTheme.COLORS.option_button_hover,
      activeTheme.COLORS.option_button_text_hover
    )
    paintOptionButton(
      clearAllChatsButton,
      activeTheme.COLORS.danger_button_bg,
      activeTheme.COLORS.option_button_text,
      activeTheme.COLORS.danger_button_hover,
      activeTheme.COLORS.option_button_text_hover
    )
  end

  return {
    applyTheme = applyTheme,
  }
end

ns.MessengerWindowLayoutThemeApply = ThemeApply

return ThemeApply
