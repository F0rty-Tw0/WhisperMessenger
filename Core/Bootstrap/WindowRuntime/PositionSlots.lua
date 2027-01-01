local addonName, ns = ...
if type(ns) ~= "table" then
  ns = {}
end

local IconPosition = ns.BootstrapWindowRuntimeIconPosition or require("WhisperMessenger.Core.Bootstrap.WindowRuntime.IconPosition")

local PositionSlots = {}

-- The window fields one account spot carries. Everything else a window state
-- holds (collapsed rail, minimized, compact layout) stays per character.
PositionSlots.SHARED_WINDOW_FIELDS = { "anchorPoint", "relativePoint", "x", "y", "width", "height", "contactsWidth" }

local SHARED_WINDOW_SET = {}
for _, field in ipairs(PositionSlots.SHARED_WINDOW_FIELDS) do
  SHARED_WINDOW_SET[field] = true
end

-- character = this character's key; account = the shared account key.
-- fields = true: only the shared window fields go to the account.
-- markerWhenMissing = true: no character spot reads as the default marker {}.
local SLOTS = {
  icon = { character = "icon", account = "sharedWidgetPosition" },
  detachedPreview = { character = "detachedPreview", account = "sharedDetachedPreview" },
  minimapIcon = { character = "minimapIcon", account = "sharedMinimapIcon" },
  window = { character = "window", account = "sharedWindow", fields = true },
  compactWindow = { character = "compactWindow", account = "sharedCompactWindow", fields = true, markerWhenMissing = true },
  settingsWindow = { character = "settingsWindow", account = "sharedSettingsWindow" },
}

-- Name of the active Edit Mode layout, or nil when the client does not expose it.
function PositionSlots.ActiveLayoutKey()
  local manager = _G.EditModeManagerFrame
  if manager and manager.GetActiveLayoutInfo then
    local ok, info = pcall(manager.GetActiveLayoutInfo, manager)
    if ok and type(info) == "table" and type(info.layoutName) == "string" and info.layoutName ~= "" then
      return info.layoutName
    end
  end
  return nil
end

-- Without sharing, a character's spots are kept per Edit Mode layout: the
-- slot's character key gets "@<layout>" appended, and `legacy` is the plain
-- slot. Every save also lands on the plain key, so a layout with nothing saved
-- yet (a new or renamed one, or one never placed in) opens where the last save
-- was. The minimap button's radial spot is not layout bound. Account-shared
-- spots are never layout bound: the plain slot is used whenever `layoutKey` is nil.
local function slotFor(name, layoutKey)
  local slot = SLOTS[name]
  if not slot then
    error("unknown position slot: " .. tostring(name), 3)
  end
  local key = layoutKey and layoutKey()
  if not key or name == "minimapIcon" then
    return slot
  end
  local scoped = {}
  for field, value in pairs(slot) do
    scoped[field] = value
  end
  scoped.character = slot.character .. "@" .. key
  scoped.legacy = slot
  return scoped
end

-- Splits a window state into its shared fields and the rest.
local function splitWindowState(state)
  local shared, rest = {}, {}
  for key, value in pairs(state or {}) do
    local target = SHARED_WINDOW_SET[key] and shared or rest
    target[key] = value
  end
  return shared, rest
end

function PositionSlots.Create(options)
  local accountState = options.accountState
  local characterState = options.characterState
  local copyState = options.tableUtils.copyState
  local layoutKey = options.layoutKey or PositionSlots.ActiveLayoutKey

  local slots = {}
  local writesHeld = false

  local function slotNamed(name)
    return slotFor(name, not slots.isShared() and layoutKey or nil)
  end

  -- A missing spot is the "default spot" marker: a table with no anchor.
  local function accountSpotFromCharacter(slot)
    local own = characterState[slot.character]
    if slot.fields then
      return (splitWindowState(own))
    end
    return own and copyState(own) or {}
  end

  local function seedAccountSpot(slot)
    if accountState[slot.account] == nil then
      accountState[slot.account] = accountSpotFromCharacter(slot)
    end
  end

  local function readCharacterSpot(slot)
    local own = characterState[slot.character]
    if own == nil and slot.legacy then
      own = characterState[slot.legacy.character]
    end
    if own == nil and slot.markerWhenMissing then
      return {}
    end
    return own
  end

  -- Shared window: this character's non-geometry fields + the account geometry.
  local function readSharedWindow(slot)
    local _, rest = splitWindowState(characterState[slot.character])
    for key, value in pairs(accountState[slot.account]) do
      rest[key] = value
    end
    return rest
  end

  local function writeSharedWindow(slot, nextState)
    local shared, rest = splitWindowState(nextState)
    accountState[slot.account] = shared
    local own = characterState[slot.character] or {}
    for key, value in pairs(rest) do
      own[key] = value
    end
    characterState[slot.character] = own
  end

  function slots.isShared()
    local settings = accountState.settings or {}
    return settings.shareWidgetPosition == true
  end

  function slots.read(name)
    local slot = slotNamed(name)
    if not slots.isShared() then
      return readCharacterSpot(slot)
    end
    seedAccountSpot(slot)
    if slot.fields then
      return readSharedWindow(slot)
    end
    return accountState[slot.account]
  end

  function slots.write(name, nextState)
    if writesHeld then
      return
    end
    local slot = slotNamed(name)
    if not slots.isShared() then
      characterState[slot.character] = copyState(nextState)
      if slot.legacy then
        characterState[slot.legacy.character] = copyState(nextState)
      end
    elseif slot.fields then
      writeSharedWindow(slot, nextState)
    else
      accountState[slot.account] = copyState(nextState)
    end
  end

  -- Runs fn with every write ignored: putting surfaces at spots already saved must
  -- not save anything (a window sent to a layout's spot would become the widget's).
  function slots.holdWrites(fn)
    writesHeld = true
    local ok, err = pcall(fn)
    writesHeld = false
    if not ok then
      error(err, 0)
    end
  end

  function slots.reset(name, default)
    local slot = slotNamed(name)
    if name == "compactWindow" or name == "settingsWindow" then
      if slots.isShared() then
        -- {} (not nil) keeps the next login from re-seeding the account spot.
        accountState[slot.account] = {}
      else
        -- In a layout, {} (not nil) keeps the plain spot from showing there.
        characterState[slot.character] = slot.legacy and {} or nil
        if slot.legacy then
          characterState[slot.legacy.character] = nil
        end
      end
      return nil
    end
    slots.write(name, default)
    return slots.read(name)
  end

  function slots.seedAll()
    if not slots.isShared() then
      return
    end
    for _, slot in pairs(SLOTS) do
      seedAccountSpot(slot)
    end
  end

  function slots.onToggle(enabled)
    if not enabled then
      return
    end
    for _, slot in pairs(SLOTS) do
      accountState[slot.account] = accountSpotFromCharacter(slot)
    end
  end

  return slots
end

-- Moves every created surface to its slot's spot. Each surface may be nil
-- (the widget, minimap button and preview are created lazily).
function PositionSlots.Reapply(slots, surfaces)
  if surfaces.icon then
    IconPosition.Apply(surfaces.icon, slots.read("icon"), surfaces.uiParent)
  end
  if surfaces.window then
    local windowSlot = surfaces.compactLayoutActive and "compactWindow" or "window"
    surfaces.window.applySavedState(slots.read(windowSlot))
  end
  if surfaces.minimap then
    surfaces.minimap.applyRadialPosition(slots.read("minimapIcon"))
  end
  if surfaces.detached then
    surfaces.detached.applySavedSpot()
  end
  if surfaces.settingsWindow then
    surfaces.settingsWindow.applySavedSpot(slots.read("settingsWindow"))
  end
end

-- Calls onChange when the active Edit Mode layout is no longer the one last seen.
-- A layout is picked or loaded (EDIT_MODE_LAYOUTS_UPDATED) or follows a spec
-- change (PLAYER_SPECIALIZATION_CHANGED); the game switches it a little after
-- the event, so it is read a frame later and once more a second after.
local LAYOUT_EVENTS = { "EDIT_MODE_LAYOUTS_UPDATED", "PLAYER_SPECIALIZATION_CHANGED" }
local LATE_CHECK_SECONDS = 1

function PositionSlots.WatchLayout(uiFactory, onChange)
  local frame = uiFactory.CreateFrame and uiFactory.CreateFrame("Frame")
  if not (frame and frame.RegisterEvent and frame.SetScript) then
    return nil
  end
  local seen = PositionSlots.ActiveLayoutKey()
  local function check()
    local current = PositionSlots.ActiveLayoutKey()
    if current ~= seen then
      seen = current
      onChange()
    end
  end
  for _, event in ipairs(LAYOUT_EVENTS) do
    pcall(frame.RegisterEvent, frame, event)
  end
  frame:SetScript("OnEvent", function()
    local timer = _G.C_Timer
    if type(timer) == "table" and type(timer.After) == "function" then
      timer.After(0, check)
      timer.After(LATE_CHECK_SECONDS, check)
    else
      check()
    end
  end)
  return frame
end

ns.BootstrapWindowRuntimePositionSlots = PositionSlots

return PositionSlots
