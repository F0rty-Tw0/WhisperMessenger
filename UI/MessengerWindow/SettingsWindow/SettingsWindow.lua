local addonName, ns = ...
if type(ns) ~= "table" then
  ns = {}
end

local Theme = ns.Theme or require("WhisperMessenger.UI.Theme")
local Hud = ns.Hud or require("WhisperMessenger.UI.Theme.Hud")
local ChromeBuilder = ns.MessengerWindowChromeBuilder or require("WhisperMessenger.UI.MessengerWindow.ChromeBuilder")
local PointerFocus = ns.MessengerWindowWindowScriptsFramePointerFocus
  or require("WhisperMessenger.UI.MessengerWindow.WindowScripts.Frame.PointerFocus")
local EscapeOrder = ns.MessengerWindowWindowScriptsFrameEscapeOrder or require("WhisperMessenger.UI.MessengerWindow.WindowScripts.Frame.EscapeOrder")
local PickerPopup = ns.PickerPopup or require("WhisperMessenger.UI.Shared.PickerPopup")
local PopupEscape = ns.PopupEscape or require("WhisperMessenger.UI.Shared.PopupEscape")
local SettingsWindowPlacement = ns.MessengerWindowSettingsWindowPlacement
  or require("WhisperMessenger.UI.MessengerWindow.SettingsWindow.SettingsWindowPlacement")
local UIHelpers = ns.UIHelpers or require("WhisperMessenger.UI.Helpers")

-- The standalone settings window: a fixed-size top-level window that opens
-- beside the messenger, drags on its own and remembers where it was left.
local SettingsWindow = {}

local EDGE_METHODS = { "GetLeft", "GetRight", "GetTop", "GetBottom" }

-- A saved spot needs an anchor; the empty {} marker means "no spot".
local function spotOrNil(spot)
  if type(spot) == "table" and spot.anchorPoint ~= nil then
    return spot
  end
  return nil
end

-- The messenger's edges in UIParent units, or nil when it has none to read.
local function messengerRect(messenger)
  if messenger == nil then
    return nil
  end
  for _, method in ipairs(EDGE_METHODS) do
    if type(messenger[method]) ~= "function" then
      return nil
    end
  end
  local left, right, top, bottom = messenger:GetLeft(), messenger:GetRight(), messenger:GetTop(), messenger:GetBottom()
  if left == nil or right == nil or top == nil or bottom == nil then
    return nil
  end
  local scale = type(messenger.GetScale) == "function" and messenger:GetScale() or 1
  return { left = left * scale, right = right * scale, top = top * scale, bottom = bottom * scale }
end

-- Room left for panes: the template's content area on a HUD look, the frame
-- below the title bar on the modern look.
local function contentSize(frame, layout)
  local width, height = layout.SETTINGS_WINDOW_WIDTH, layout.SETTINGS_WINDOW_HEIGHT
  if frame.contentArea == nil then
    return width, height - Theme.TOP_BAR_HEIGHT
  end
  local insets = Hud.ContentInsets(layout)
  return width - insets.left - insets.right, height - insets.top - insets.bottom
end

-- Modern look: title centred, close at the right, at the messenger's offsets.
local function placeModernTitleBar(chrome, layout)
  local titleBar = chrome.titleBar
  if titleBar == nil then
    return
  end
  chrome.title:ClearAllPoints()
  chrome.title:SetPoint("CENTER", titleBar, "CENTER", 0, 0)
  local closeButton = chrome.closeButton
  closeButton:SetSize(layout.TITLE_BUTTON_SIZE, layout.TITLE_BUTTON_SIZE)
  closeButton:SetFrameLevel(titleBar:GetFrameLevel() + 1)
  closeButton:ClearAllPoints()
  closeButton:SetPoint("RIGHT", titleBar, "RIGHT", -layout.TITLE_BAR_INSET_X, 0)
end

local function isMouseOver(frame)
  local ok, over = pcall(frame.IsMouseOver, frame)
  return ok and over == true
end

-- A click on the window, its children or one of our registered popups keeps
-- it in front; any other click sends it back behind other HIGH panels.
local function attachClickStrata(frame, level)
  -- Every click in the game lands here, so skip the sets when nothing changes.
  local function setStrata(strata)
    if frame:GetFrameStrata() == strata and frame:GetFrameLevel() == level then
      return
    end
    frame:SetFrameStrata(strata)
    frame:SetFrameLevel(level)
  end
  local function isOwnedClick()
    if PointerFocus.Current() == nil then
      return isMouseOver(frame)
    end
    return PointerFocus.FindFocusAncestor(function(candidate)
      return candidate == frame or PickerPopup.IsEscapeFrame(candidate)
    end) ~= nil
  end
  frame:SetScript("OnEvent", function(_self, event)
    if event == "GLOBAL_MOUSE_DOWN" then
      setStrata(isOwnedClick() and "HIGH" or "MEDIUM")
    end
  end)
  return setStrata
end

local function buildFrame(factory, opts, layout)
  local frame, branch = ChromeBuilder.CreateWindowFrame(factory, opts.parent, opts.nativeChrome == true, "WhisperMessengerSettingsWindow")
  local chrome = branch.Build(factory, frame, { title = opts.title }, Theme)
  frame:SetSize(layout.SETTINGS_WINDOW_WIDTH, layout.SETTINGS_WINDOW_HEIGHT)
  frame:SetScale(1)
  frame:SetAlpha(1)
  frame:SetResizable(false)
  frame:SetClampedToScreen(true)
  frame:SetMovable(true)
  frame:EnableMouse(true)
  frame:RegisterForDrag("LeftButton")
  frame:Hide()
  placeModernTitleBar(chrome, layout)
  return frame, chrome
end

-- opts: parent (UIParent), nativeChrome, title, state (the saved spot),
-- onMoved(spot) after a drag, getMessengerFrame() for placement.
function SettingsWindow.Create(factory, opts)
  local layout = Theme.LAYOUT
  local parent = opts.parent
  local frame, chrome = buildFrame(factory, opts, layout)
  local spot = spotOrNil(opts.state)
  local titleText = opts.title
  local listeners = {}
  local win = { frame = frame, contentArea = frame.contentArea or frame, closeButton = chrome.closeButton }
  win.contentWidth, win.contentHeight = contentSize(frame, layout)

  local function moveTo(target)
    frame:ClearAllPoints()
    frame:SetPoint(target.anchorPoint, parent, target.relativePoint or target.anchorPoint, target.x or 0, target.y or 0)
  end

  local function report(visible)
    for _, listener in ipairs(listeners) do
      listener(visible)
    end
  end

  local setStrata = attachClickStrata(frame, layout.SETTINGS_WINDOW_FRAME_LEVEL)
  frame:SetScript("OnShow", function()
    setStrata("HIGH")
    frame:RegisterEvent("GLOBAL_MOUSE_DOWN")
    report(true)
  end)
  frame:SetScript("OnHide", function()
    frame:UnregisterEvent("GLOBAL_MOUSE_DOWN")
    report(false)
  end)
  frame:SetScript("OnDragStart", function()
    frame:StartMoving()
  end)
  frame:SetScript("OnDragStop", function()
    frame:StopMovingOrSizing()
    spot = UIHelpers.captureFramePosition(frame)
    if opts.onMoved then
      opts.onMoved(spot)
    end
  end)

  function win.placeBeside(messenger)
    local rect = messengerRect(messenger)
    frame:ClearAllPoints()
    if rect == nil then
      frame:SetPoint("CENTER", parent, "CENTER", 0, 0)
      return
    end
    local size = { width = layout.SETTINGS_WINDOW_WIDTH, height = layout.SETTINGS_WINDOW_HEIGHT }
    local screen = { width = parent:GetWidth(), height = parent:GetHeight() }
    local x, y = SettingsWindowPlacement.Beside(rect, size, screen, layout.SETTINGS_WINDOW_GAP)
    frame:SetPoint("TOPLEFT", parent, "BOTTOMLEFT", x, y)
  end

  local function placeBesideMessenger()
    win.placeBeside(opts.getMessengerFrame and opts.getMessengerFrame())
  end

  function win.show()
    if spot then
      moveTo(spot)
    else
      placeBesideMessenger()
    end
    frame:Show()
  end

  function win.hide()
    frame:Hide()
  end

  function win.isShown()
    return frame:IsShown() == true
  end

  function win.resetPosition(messenger)
    spot = nil
    win.placeBeside(messenger)
  end

  -- A spot from elsewhere (the shared slot): move there, or with none,
  -- re-place beside the messenger while shown.
  function win.applySavedSpot(nextSpot)
    spot = spotOrNil(nextSpot)
    if spot then
      moveTo(spot)
    elseif frame:IsShown() then
      placeBesideMessenger()
    end
  end

  function win.onVisibilityChanged(listener)
    table.insert(listeners, listener)
  end

  local function applyTitle()
    if titleText == nil then
      return
    end
    if frame.contentArea ~= nil and type(frame.SetTitle) == "function" then
      frame:SetTitle(titleText)
    elseif chrome.title then
      chrome.title:SetText(titleText)
    end
  end

  function win.setTitle(text)
    titleText = text
    applyTitle()
  end

  -- The modern paint re-applies the build-time title, so set ours after it.
  function win.refreshTheme(theme)
    chrome.applyChromePaint(theme or Theme)
    applyTitle()
  end

  if chrome.closeButton then
    chrome.closeButton:SetScript("OnClick", win.hide)
  end

  -- ESC closes settings before the messenger, whatever the messenger's ESC
  -- setting; the messenger's pad nav and pad B leave it alone. Its own order
  -- lets a popup or menu over it close first and keeps it open through Alt+Z.
  PopupEscape.RegisterEscape("WhisperMessengerSettingsWindow", frame, { gamepadPopup = false, hideFromMessenger = false })
  EscapeOrder.New(frame, nil, nil, "settings")

  return win
end

ns.MessengerWindowSettingsWindow = SettingsWindow
return SettingsWindow
