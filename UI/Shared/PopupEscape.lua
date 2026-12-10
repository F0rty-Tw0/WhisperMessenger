local addonName, ns = ...
if type(ns) ~= "table" then
  ns = {}
end

-- ESC for our popups and the game menus the window opens: registered
-- frames close on ESC (UISpecialFrames), and each opening is reported to
-- the window's ESC order.
local PopupEscape = {}

local escapeFrameNames = {}
local hookedEscapeFrames = setmetatable({}, { __mode = "k" })
-- One { owner, handler } per window with an ESC order (messenger, settings).
local escapeFrameShownHandlers = {}
local DEFAULT_OWNER = "messenger"
-- Opening order of the registered frames, for HideShownEscapeFrame.
local shownSerial = setmetatable({}, { __mode = "k" })
local shownCounter = 0
-- Second listener, for the WoW: Forever gamepad UI (GamepadWiring).
local gamepadShown, gamepadHidden = nil, nil
-- Frames registered with opts.gamepadPopup = false / opts.hideFromMessenger
-- = false (a window of its own, like settings).
local notGamepadPopup = setmetatable({}, { __mode = "k" })
local notHiddenByMessenger = setmetatable({}, { __mode = "k" })

local function notifyEscapeFrameShown(shown, isGameMenu)
  for _, entry in ipairs(escapeFrameShownHandlers) do
    entry.handler(shown, isGameMenu)
  end
end

local function reportEscapeFrameShown(popup)
  shownCounter = shownCounter + 1
  shownSerial[popup] = shownCounter
  notifyEscapeFrameShown(popup)
  if gamepadShown and not notGamepadPopup[popup] then
    gamepadShown(popup)
  end
end

local function reportEscapeFrameHidden(popup)
  if gamepadHidden and not notGamepadPopup[popup] then
    gamepadHidden(popup)
  end
end

-- onShown(popup) / onHidden(popup) run when a popup registered with its
-- frame opens or closes, beside the ESC handler. Game menus never reach
-- them. nil, nil clears both.
function PopupEscape.SetGamepadPopupHooks(onShown, onHidden)
  gamepadShown, gamepadHidden = onShown, onHidden
end

-- `handler(popup)` runs whenever a popup registered with its frame opens,
-- `handler(menu, true)` for a game menu reported with ReportMenuShown.
-- Each `owner` (default "messenger") holds one handler; nil clears it.
function PopupEscape.SetEscapeFrameShownHandler(handler, owner)
  owner = owner or DEFAULT_OWNER
  for index, entry in ipairs(escapeFrameShownHandlers) do
    if entry.owner == owner then
      table.remove(escapeFrameShownHandlers, index)
      break
    end
  end
  if handler then
    table.insert(escapeFrameShownHandlers, { owner = owner, handler = handler })
  end
end

-- Escape closes the named frame. Pass `frame` to report its opening to the
-- handlers set with SetEscapeFrameShownHandler (and its opening and closing
-- to the gamepad hooks). opts.gamepadPopup = false keeps the frame from the
-- gamepad hooks; opts.hideFromMessenger = false keeps HideShownEscapeFrame
-- off it. Either way ESC still closes it and it still reports its opening.
function PopupEscape.RegisterEscape(frameName, frame, opts)
  if frame and opts then
    notGamepadPopup[frame] = opts.gamepadPopup == false or nil
    notHiddenByMessenger[frame] = opts.hideFromMessenger == false or nil
  end
  if frame and not hookedEscapeFrames[frame] and type(frame.HookScript) == "function" then
    hookedEscapeFrames[frame] = true
    frame:HookScript("OnShow", reportEscapeFrameShown)
    frame:HookScript("OnHide", reportEscapeFrameHidden)
  end
  local known = false
  for _, name in ipairs(escapeFrameNames) do
    known = known or name == frameName
  end
  if not known then
    table.insert(escapeFrameNames, frameName)
  end
  if type(_G.UISpecialFrames) ~= "table" then
    _G.UISpecialFrames = {}
  end
  for _, name in ipairs(_G.UISpecialFrames) do
    if name == frameName then
      return
    end
  end
  table.insert(_G.UISpecialFrames, frameName)
end

-- Hides the most recently opened popup registered with its frame.
-- Returns false when none is shown. Skips frames registered with
-- opts.hideFromMessenger = false.
function PopupEscape.HideShownEscapeFrame()
  local top, topSerial = nil, -1
  for frame in pairs(hookedEscapeFrames) do
    local serial = shownSerial[frame] or 0
    if not notHiddenByMessenger[frame] and frame:IsShown() and serial > topSerial then
      top, topSerial = frame, serial
    end
  end
  if not top then
    return false
  end
  top:Hide()
  return true
end

-- A shown frame registered with opts.hideFromMessenger = false (a window of
-- its own, like settings), or nil.
function PopupEscape.ShownWindowFrame()
  for frame in pairs(notHiddenByMessenger) do
    if frame:IsShown() then
      return frame
    end
  end
  return nil
end

-- The game menu open now: the Menu system's (Retail, Classic, WoW:
-- Forever) or the old dropdown list.
local function openGameMenu()
  local menuApi = _G["Menu"]
  if type(menuApi) == "table" and type(menuApi.GetManager) == "function" then
    local manager = menuApi.GetManager()
    local open = manager and type(manager.GetOpenMenu) == "function" and manager:GetOpenMenu() or nil
    if open ~= nil then
      return open
    end
  end
  local dropDownList = _G["DropDownList1"]
  if dropDownList ~= nil and dropDownList:IsShown() then
    return dropDownList
  end
  return nil
end

-- Call right after the window opens a game menu (MenuUtil, UnitPopup, a
-- dropdown): ESC must close it first. Pass the menu frame when known.
-- The handler gets (menu, true).
function PopupEscape.ReportMenuShown(menu)
  menu = menu or openGameMenu()
  if menu ~= nil then
    notifyEscapeFrameShown(menu, true)
  end
end

-- True when `frame` is one of the popups registered here.
function PopupEscape.IsEscapeFrame(frame)
  local name = type(frame.GetName) == "function" and frame:GetName() or nil
  for _, known in ipairs(escapeFrameNames) do
    if name ~= nil and known == name then
      return true
    end
  end
  return false
end

ns.PopupEscape = PopupEscape
return PopupEscape
