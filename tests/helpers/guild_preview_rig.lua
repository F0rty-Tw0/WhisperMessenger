local CompactRuntime = require("tests.helpers.compact_runtime")
local EventBridge = require("WhisperMessenger.Core.Bootstrap.EventBridge")
local Lifecycle = require("WhisperMessenger.Core.Bootstrap.LifecycleHandlers")
local FindUI = require("tests.helpers.find_ui")
local MinimapIcon = require("WhisperMessenger.UI.MinimapIcon.MinimapIcon")
local SettingsHandler = require("WhisperMessenger.Core.Bootstrap.WindowRuntime.SettingsHandler")

-- Boots the real runtime with "Show guild messages in the preview" on, a
-- clock and an auto-dismiss timer the test owns, and drives it with chat
-- events. The classic layout and an undocked widget, so the widget's card can
-- show while the messenger is open.
local GuildPreviewRig = {}

GuildPreviewRig.GUILD = "guild::knights"
GuildPreviewRig.WHISPER = CompactRuntime.KEY
GuildPreviewRig.PLAYER = "Arthas"

local DISMISS_SECONDS = 7
local LIFECYCLE_DEPS = {
  getPresenceCache = function()
    return nil
  end,
}
local GLOBALS = { "time", "C_Timer", "GetGuildInfo", "IsInGuild", "UnitName" }

local function baseSettings(overrides)
  local settings = {
    compactLayout = false,
    iconDock = false,
    widgetPreviewGuild = true,
    widgetPreviewAutoDismissSeconds = DISMISS_SECONDS,
  }
  for key, value in pairs(overrides or {}) do
    settings[key] = value
  end
  return settings
end

local function stubGlobals(rig)
  rawset(_G, "time", function(parts)
    return parts and os.time(parts) or rig.now
  end)
  rawset(_G, "C_Timer", {
    NewTimer = function(seconds, callback)
      local timer = {
        Cancel = function(self)
          self.cancelled = true
        end,
      }
      if seconds == DISMISS_SECONDS then
        timer.callback = callback
        table.insert(rig.timers, timer)
      end
      return timer
    end,
  })
  rawset(_G, "GetGuildInfo", function()
    return rig.guildName
  end)
  rawset(_G, "IsInGuild", function()
    return rig.inGuild
  end)
  rawset(_G, "UnitName", function()
    return GuildPreviewRig.PLAYER
  end)
end

-- options: sender, event, sameSecond (no clock tick), lineID (false: none).
local function nextLine(rig, options)
  if not options.sameSecond then
    rig.now = rig.now + 1
  end
  rig.lineID = rig.lineID + 1
  if options.lineID == false then
    return nil
  end
  return options.lineID or rig.lineID
end

local function addChat(rig, runtime)
  function rig.guild(text, options)
    options = options or {}
    local sender = options.sender or "Jaina-Area52"
    local lineID = nextLine(rig, options)
    local event = options.event or "CHAT_MSG_GUILD"
    EventBridge.RouteGroupEvent(runtime, event, text, sender, "", "", "", "", 0, 0, "", 0, lineID, "Player-1-" .. sender)
  end

  function rig.whisper(text, options)
    options = options or {}
    local lineID = nextLine(rig, options)
    local name = "Arthas-Area52"
    local route = EventBridge.RouteLiveEvent
    route(runtime, runtime.refreshWindow, "CHAT_MSG_WHISPER", text, name, "", "", "", "", 0, 0, "", 0, lineID, "Player-1-0ABC")
  end

  function rig.chat(key)
    return runtime.store.conversations[key or GuildPreviewRig.GUILD]
  end

  function rig.guildEvent(event)
    Lifecycle.Handle({ runtime = runtime }, event or "PLAYER_GUILD_UPDATE", LIFECYCLE_DEPS, "player")
  end
end

local function addCard(rig, runtime)
  -- The message on the widget's card; text nil: no card.
  function rig.expect(text, message)
    local icon = runtime.icon
    local shown = icon.previewFrame:IsVisible() and icon.previewMessageLabel.text or nil
    assert(shown == text, message .. ": expected card " .. tostring(text) .. ", got " .. tostring(shown))
  end

  -- The same for the minimap's or the detached card.
  function rig.expectOn(surface, text, message)
    local frame = surface.previewFrame
    assert(frame:IsVisible() and FindUI.text(frame, text), message .. ": expected card " .. text)
  end

  function rig.close()
    runtime.icon.previewDismissButton:GetScript("OnClick")(runtime.icon.previewDismissButton)
  end

  -- Lets the newest auto-dismiss timer run out.
  function rig.timeOut()
    local timer = rig.timers[#rig.timers]
    assert(timer and not timer.cancelled, "a timer runs for the card")
    timer.callback()
  end
end

local function addWindow(rig, runtime)
  -- Opens the messenger on Groups with the party chat on screen.
  function rig.openOnParty()
    rig.guild("Party line", { event = "CHAT_MSG_PARTY" })
    runtime.toggle()
    runtime.window.setTabMode("groups")
    assert(runtime.window.selectConversation("party::me"))
  end

  -- Changes a setting the way the settings pages do.
  function rig.set(key, value)
    runtime.ensureWindow()
    rig.onSettingChanged(key, value)
  end
end

local function run(rig, settings, body)
  CompactRuntime.Run(baseSettings(settings), function(runtime)
    addChat(rig, runtime)
    addCard(rig, runtime)
    addWindow(rig, runtime)
    body(rig, runtime)
  end)
end

-- body(rig, runtime); settings add to the ones above. before(rig) runs ahead
-- of the boot, to change guildName or inGuild.
function GuildPreviewRig.Run(settings, body, before)
  local saved = {}
  for _, name in ipairs(GLOBALS) do
    saved[name] = rawget(_G, name)
  end
  local createHandler, createMinimap = SettingsHandler.Create, MinimapIcon.Create
  local rig = { now = os.time(), lineID = 100, timers = {}, guildName = "Knights", inGuild = true }
  rawset(SettingsHandler, "Create", function(options)
    rig.onSettingChanged = createHandler(options)
    return rig.onSettingChanged
  end)
  rawset(MinimapIcon, "Create", function(...)
    rig.minimap = createMinimap(...)
    return rig.minimap
  end)
  if before then
    before(rig)
  end
  stubGlobals(rig)
  local ok, err = pcall(run, rig, settings, body)
  for _, name in ipairs(GLOBALS) do
    rawset(_G, name, saved[name])
  end
  rawset(SettingsHandler, "Create", createHandler)
  rawset(MinimapIcon, "Create", createMinimap)
  assert(ok, err)
end

return GuildPreviewRig
