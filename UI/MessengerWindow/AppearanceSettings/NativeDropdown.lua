local addonName, ns = ...
if type(ns) ~= "table" then
  ns = {}
end

local Theme = ns.Theme or require("WhisperMessenger.UI.Theme")
local UIHelpers = ns.UIHelpers or require("WhisperMessenger.UI.Helpers")
local NativeControls = ns.UIHelpersNativeControls or require("WhisperMessenger.UI.Helpers.NativeControls")
local Hud = ns.Hud or require("WhisperMessenger.UI.Theme.Hud")
local PopupEscape = ns.PopupEscape or require("WhisperMessenger.UI.Shared.PopupEscape")

-- Native WoW HUD dropdown row. Prefers the game's dropdown (template
-- WowStyle1DropdownTemplate + SetupMenu); else a panel button opens MenuUtil's
-- context menu. Each option is a radio; a { header = true, label } entry is a
-- menu title (left out where the menu has none). Create returns nil when the
-- HUD is off or the client has neither API; the caller then builds the modern
-- dropdown. On Forever DropdownSwap decides when this is built (only with the
-- gamepad UI off: the game's menus taint from addon code under it). Same
-- handle and spec contract as DropdownSelector, onHover and fontPath too.
local NativeDropdown = {}

NativeDropdown.DROPDOWN_TEMPLATE = "WowStyle1DropdownTemplate"

-- Option for `key`, else `fallbackKey`'s, else the first choice. Header
-- entries only label a group, so they never resolve.
function NativeDropdown.ResolveOption(optionsList, key, fallbackKey)
  local fallback, first = nil, nil
  for _, option in ipairs(optionsList) do
    if not option.header then
      if option.key == key then
        return option
      end
      if option.key == fallbackKey then
        fallback = option
      end
      first = first or option
    end
  end
  return fallback or first
end

local DEFAULT_ROW_WIDTH = 280
local DEFAULT_LABEL_SPACING = 6
local DEFAULT_BUTTON_HEIGHT = 26
local DEFAULT_MENU_HEIGHT = 156
local LABEL_BLOCK_HEIGHT = 20

local function createDropdown(factory, row)
  local dropdown = UIHelpers.createTemplatedFrame(factory, "DropdownButton", nil, row, NativeDropdown.DROPDOWN_TEMPLATE)
  if not dropdown then
    return nil
  end
  if type(dropdown.SetupMenu) == "function" and type(dropdown.GenerateMenu) == "function" then
    return dropdown
  end
  dropdown:Hide()
  return nil
end

local function menuUtil()
  local util = _G.MenuUtil
  if type(util) == "table" and type(util.CreateContextMenu) == "function" then
    return util
  end
  return nil
end

-- The game's dropdown opens its menu itself; its OnMenuOpen callback
-- reports the menu so ESC closes it before the window.
local function reportOpenedMenus(dropdown, owner)
  local mixin = _G["DropdownButtonMixin"]
  local event = type(mixin) == "table" and type(mixin.Event) == "table" and mixin.Event.OnMenuOpen or nil
  if event == nil or type(dropdown.RegisterCallback) ~= "function" then
    return
  end
  dropdown:RegisterCallback(event, function()
    PopupEscape.ReportMenuShown(dropdown.menu)
  end, owner)
end

-- Panel button with its own value label: the button swaps its own text's
-- font object on hover, which would wipe the preset colour.
local function createMenuButton(factory, row)
  if not menuUtil() then
    return nil
  end
  local button = UIHelpers.createTemplatedFrame(factory, "Button", nil, row, NativeControls.BUTTON_TEMPLATE)
  if not button then
    return nil
  end
  local label = button:CreateFontString(nil, "OVERLAY", Theme.FONTS.system_text)
  label:SetPoint("CENTER", button, "CENTER", 0, 0)
  button.label = label
  return button
end

-- Font row label in its own face at the menu's size, after the radio's own
-- initializer. No reset for other rows: the game resets pooled font strings.
local function addFontInitializer(radio, option)
  if type(option.fontPath) ~= "string" or type(radio.AddInitializer) ~= "function" then
    return
  end
  radio:AddInitializer(function(frame)
    local fs = frame.fontString
    if not fs or type(fs.GetFont) ~= "function" or type(fs.SetFont) ~= "function" then
      return
    end
    local _, size, flags = fs:GetFont()
    if size == nil then
      return
    end
    fs:SetFont(option.fontPath, size, flags)
    if type(fs.SetTextToFit) == "function" then
      fs:SetTextToFit(option.label)
    end
  end)
end

local function decorateRadio(radio, option, onHover) -- no radio or hooks on older clients; hover never picks
  if type(radio) ~= "table" then
    return
  end
  addFontInitializer(radio, option)
  if type(onHover) ~= "function" then
    return
  end
  if type(radio.SetOnEnter) == "function" then
    radio:SetOnEnter(function()
      onHover(option.key)
    end)
  end
  if type(radio.SetOnLeave) == "function" then
    radio:SetOnLeave(function()
      onHover(nil)
    end)
  end
end

-- Pick, ESC and a click outside all release the menu, with or without OnLeave.
local function clearHoverOnRelease(rootDescription, onHover)
  if type(onHover) ~= "function" or type(rootDescription.AddMenuReleasedCallback) ~= "function" then
    return
  end
  rootDescription:AddMenuReleasedCallback(function()
    onHover(nil)
  end)
end

function NativeDropdown.Create(factory, parent, options)
  if not Hud.IsOn() then
    return nil
  end
  options = options or {}

  local row = factory.CreateFrame("Frame", nil, parent)
  local dropdown = createDropdown(factory, row)
  local control = dropdown or createMenuButton(factory, row)
  if not control then
    row:Hide()
    return nil
  end
  local isDropdown = control == dropdown

  local optionsList = type(options.optionsList) == "table" and options.optionsList or {}
  local getOptions = options.getOptions
  local fallbackKey = options.fallbackKey
  local onChange = options.onChange
  local onHover = options.onHover
  local rowWidth = options.rowWidth or DEFAULT_ROW_WIDTH
  local buttonHeight = options.buttonHeight or DEFAULT_BUTTON_HEIGHT
  local menuHeight = options.menuHeight or DEFAULT_MENU_HEIGHT
  local rowHeight = buttonHeight + LABEL_BLOCK_HEIGHT
  -- WowStyle1DropdownTemplate's value text; the child key is not guaranteed.
  local valueText = control.label
  if isDropdown then
    valueText = type(control.Text) == "table" and control.Text or nil
  end
  -- Saved key, kept while the list lacks it; `selected` is what it resolves to.
  local requested = nil
  local selected = nil

  local labelFs = row:CreateFontString(nil, "OVERLAY", Theme.FONTS.icon_label)
  labelFs:SetPoint("TOPLEFT", row, "TOPLEFT", 0, 0)
  labelFs:SetText(options.labelText)
  UIHelpers.setTextColor(labelFs, Theme.COLORS.text_primary)
  control:SetPoint("TOPLEFT", labelFs, "BOTTOMLEFT", 0, -(options.labelSpacing or DEFAULT_LABEL_SPACING))

  local function size()
    row:SetSize(rowWidth, rowHeight)
    if isDropdown then
      control:SetWidth(rowWidth)
    else
      control:SetSize(rowWidth, buttonHeight)
    end
  end

  local function paintValue(colors)
    if valueText then
      UIHelpers.setTextColor(valueText, colors.text_primary)
    end
  end

  -- The game's dropdown redraws its value after a radio click on its own;
  -- refresh=true redraws it for programmatic changes.
  local function select(key, refresh)
    requested = key
    local option = NativeDropdown.ResolveOption(optionsList, key, fallbackKey)
    selected = option and option.key or fallbackKey
    if not isDropdown then
      control.label:SetText(option and option.label or "")
    elseif refresh then
      control:GenerateMenu()
    end
    paintValue(Theme.COLORS)
  end

  local function isSelected(key)
    return key == selected
  end

  local function choose(key)
    select(key, false)
    if onChange then
      onChange(key)
    end
  end

  local function generator(_owner, rootDescription)
    if type(getOptions) == "function" then
      local refreshed = getOptions()
      if type(refreshed) == "table" then
        optionsList = refreshed
      end
    end
    -- No GenerateMenu here: the menu is being generated already.
    select(requested, false)
    if type(rootDescription.SetScrollMode) == "function" then
      rootDescription:SetScrollMode(menuHeight)
    end
    clearHoverOnRelease(rootDescription, onHover)
    for index, option in ipairs(optionsList) do
      if not option.header then
        local radio = rootDescription:CreateRadio(option.label, isSelected, choose, option.key)
        decorateRadio(radio, option, onHover)
      elseif type(rootDescription.CreateTitle) == "function" then
        if index > 1 and type(rootDescription.CreateDivider) == "function" then
          rootDescription:CreateDivider()
        end
        rootDescription:CreateTitle(option.label)
      end
    end
  end

  size()
  select(options.initial, false)
  if isDropdown then
    control:SetupMenu(generator)
    reportOpenedMenus(control, row)
  else
    control:SetScript("OnClick", function()
      local util = menuUtil()
      if util then
        PopupEscape.ReportMenuShown(util.CreateContextMenu(control, generator))
      end
    end)
  end

  return {
    row = row,
    label = labelFs,
    button = control,
    setSelected = function(key)
      select(key, true)
    end,
    setOptionsList = function(nextOptions)
      if type(nextOptions) ~= "table" then
        return
      end
      optionsList = nextOptions
      select(requested, true)
    end,
    setWidth = function(nextWidth)
      if type(nextWidth) ~= "number" or nextWidth <= 0 then
        return
      end
      rowWidth = nextWidth
      size()
    end,
    applyTheme = function(activeTheme)
      if type(activeTheme) ~= "table" or type(activeTheme.COLORS) ~= "table" then
        return
      end
      UIHelpers.setTextColor(labelFs, activeTheme.COLORS.text_primary)
      paintValue(activeTheme.COLORS)
    end,
  }
end

ns.MessengerWindowNativeDropdown = NativeDropdown
return NativeDropdown
