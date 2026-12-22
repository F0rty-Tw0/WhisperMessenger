local FakeUI = require("tests.helpers.fake_ui")
local RestrictionState = require("tests.helpers.restriction_state")
local Bootstrap = require("WhisperMessenger.Bootstrap")
local IncomingAlerts = require("WhisperMessenger.Core.Bootstrap.EventBridge.IncomingAlerts")
local NearbyEvents = require("WhisperMessenger.Core.NearbyEvents")
local Migrations = require("WhisperMessenger.Persistence.Migrations")
local Store = require("WhisperMessenger.Model.ConversationStore")

-- Nearby listens to says and yells on its own frame, and only while the
-- player ticked it and no Mythic+ suspend is on.
local OWN_KEY = "channel::arthas-area52::nearby"

-- The module keeps one frame, so every test reads this one.
local frame = { registered = {}, registrations = 0 }

function frame:RegisterEvent(event)
  self.registered[event] = true
  self.registrations = self.registrations + 1
end

function frame:UnregisterEvent(event)
  self.registered[event] = nil
end

function frame:SetScript(_script, handler)
  self.onEvent = handler
end

local function listening()
  local registered = frame.registered
  assert(registered.CHAT_MSG_SAY == registered.CHAT_MSG_YELL, "both events go together")
  assert(registered.CHAT_MSG_EMOTE == nil, "emotes are never watched")
  return registered.CHAT_MSG_SAY == true
end

local function newRuntime(ticked)
  local runtime = {
    localProfileId = "arthas-area52",
    localPlayerGuid = "Player-1-SELF",
    store = Store.New({ maxMessagesPerConversation = 50 }),
    accountState = {
      settings = { enabledChannels = { nearby = ticked } },
      filters = { ignored = {}, rules = {} },
    },
    refreshedKeys = {},
    paused = false,
    now = function()
      return 100
    end,
  }
  runtime.isChannelIngestSuspended = function()
    return runtime.paused
  end
  runtime.scheduleIncomingRefresh = function(key)
    runtime.refreshedKeys[#runtime.refreshedKeys + 1] = key
  end
  return runtime
end

local function start(ticked)
  local runtime = newRuntime(ticked)
  NearbyEvents.Init(runtime)
  return runtime
end

local nextLineID = 9500

-- The arguments as the live client sends them.
local function fire(text, event)
  nextLineID = nextLineID + 1
  local sender = "Jaina-Proudmoore"
  frame.onEvent(frame, event or "CHAT_MSG_SAY", text, sender, "", "", "Jaina", "", 0, 0, "", 0, nextLineID, "Player-1-JAINA", 0, false, false, false)
end

local function messageCount(runtime)
  local row = runtime.store.conversations[OWN_KEY]
  return row and #row.messages or 0
end

-- Runs fn and returns the alerts it caused.
local function alertsDuring(fn)
  local alerts = {}
  local realNotify = IncomingAlerts.Notify
  rawset(IncomingAlerts, "Notify", function(settings, kind)
    alerts[#alerts + 1] = { settings = settings, kind = kind }
  end)
  local ok, err = pcall(fn)
  rawset(IncomingAlerts, "Notify", realNotify)
  assert(ok, err)
  return alerts
end

local function runTests()
  -- test_init_listens_only_when_ticked
  do
    local runtime = start(false)
    assert(runtime.nearbyEvents == NearbyEvents, "the runtime can reach the events")
    assert(listening() == false, "unticked at login")
    start(true)
    assert(listening() == true, "ticked at login")
  end

  -- test_refresh_follows_the_tick
  do
    local runtime = start(true)
    runtime.accountState.settings.enabledChannels = { nearby = false }
    NearbyEvents.Refresh()
    assert(listening() == false, "unticked")
    runtime.accountState.settings.enabledChannels = { nearby = true }
    NearbyEvents.Refresh()
    assert(listening() == true, "ticked again")
  end

  -- test_refresh_twice_registers_once
  do
    start(false)
    local runtime = start(true)
    local before = frame.registrations
    NearbyEvents.Refresh()
    NearbyEvents.Refresh()
    assert(listening() and runtime.nearbyEvents ~= nil, "still listening")
    assert(frame.registrations == before, "no second registration")
  end

  -- test_refresh_stays_off_while_suspended
  do
    start(true)
    RestrictionState.SetSuspended(true)
    NearbyEvents.Refresh()
    local whileSuspended = listening()
    RestrictionState.SetSuspended(false)
    assert(whileSuspended == false, "off while Mythic+ suspends the addon")
    NearbyEvents.Refresh()
    assert(listening() == true, "back after the resume")
  end

  -- test_set_enabled_false_stops_a_ticked_nearby
  do
    start(true)
    NearbyEvents.SetEnabled(false)
    assert(listening() == false, "the suspend turns the events off")
  end

  -- test_lines_reach_the_nearby_row
  do
    local runtime = start(true)
    fire("hello")
    fire("HELP", "CHAT_MSG_YELL")
    local messages = runtime.store.conversations[OWN_KEY].messages
    assert(#messages == 2, "both stored")
    assert(messages[1].text == "hello" and messages[1].speech == "SAY", "the say")
    assert(messages[2].text == "HELP" and messages[2].speech == "YELL", "the yell")
    assert(messages[1].playerName == "Jaina-Proudmoore" and messages[1].guid == "Player-1-JAINA", "who spoke")
    assert(messages[1].lineID == nextLineID - 1, "which chat line")
    assert(runtime.refreshedKeys[1] == OWN_KEY and #runtime.refreshedKeys == 2, "the window repaints for each")
  end

  -- test_the_language_argument_reaches_the_line
  do
    local saved = rawget(_G, "GetAlternativeDefaultLanguage")
    rawset(_G, "GetAlternativeDefaultLanguage", function()
      return "Common"
    end)
    local runtime = start(true)
    frame.onEvent(frame, "CHAT_MSG_SAY", "zug", "Thrall-Draenor", "Orcish", "", "Thrall", "", 0, 0, "", 0, 9400, "Player-1-THRALL")
    rawset(_G, "GetAlternativeDefaultLanguage", saved)
    assert(runtime.store.conversations[OWN_KEY].messages[1].text == "[Orcish] zug", "tagged")
  end

  -- test_a_pause_drops_lines_and_keeps_the_events
  do
    local runtime = start(true)
    runtime.paused = true
    fire("in the fight")
    assert(messageCount(runtime) == 0, "dropped while paused")
    assert(listening() == true, "still registered")
    runtime.paused = false
    fire("after the fight")
    assert(messageCount(runtime) == 1, "collected again")
  end

  -- test_an_unticked_nearby_stores_nothing
  do
    local runtime = start(false)
    fire("hello")
    assert(messageCount(runtime) == 0, "nothing stored")
  end

  -- test_a_mention_alerts_once
  do
    local runtime = start(true)
    local alerts = alertsDuring(function()
      fire("just talking")
      fire("hey Arthas")
    end)
    assert(#alerts == 1, "one alert, got " .. #alerts)
    assert(alerts[1].settings == runtime.accountState.settings and alerts[1].kind == "mention", "the mention alert")
    assert(runtime.refreshedKeys[2] == OWN_KEY, "the window repaints")
  end

  -- test_a_muted_nearby_does_not_alert
  do
    local runtime = start(true)
    fire("first")
    runtime.store.conversations[OWN_KEY].muted = true
    local alerts = alertsDuring(function()
      fire("hey Arthas")
    end)
    assert(#alerts == 0, "muted")
    assert(messageCount(runtime) == 2, "still stored")
  end

  -- test_login_starts_listening
  do
    start(false)
    local factory = FakeUI.NewFactory()
    local savedUIParent = _G.UIParent
    _G.UIParent = factory.CreateFrame("Frame", "UIParent", nil)
    local ok, runtime = pcall(Bootstrap.Initialize, factory, {
      localProfileId = "arthas-area52",
      accountState = {
        schemaVersion = Migrations.CURRENT_VERSION,
        conversations = {},
        settings = { enabledChannels = { nearby = true } },
      },
      characterState = { window = {}, icon = {} },
    })
    _G.UIParent = savedUIParent
    assert(ok, runtime)
    assert(runtime.nearbyEvents == NearbyEvents, "wired at login")
    assert(listening() == true, "listening after login")
  end
end

return function()
  local savedCreateFrame = _G.CreateFrame
  local savedUnitName = _G.UnitName
  local savedSuspended = RestrictionState.Suspended()
  rawset(_G, "UnitName", function()
    return "Arthas"
  end)
  RestrictionState.SetSuspended(false)
  rawset(_G, "CreateFrame", function()
    return frame
  end)
  NearbyEvents.Init(newRuntime(false))
  rawset(_G, "CreateFrame", savedCreateFrame)

  local ok, err = pcall(runTests)
  NearbyEvents.SetEnabled(false)
  RestrictionState.SetSuspended(savedSuspended)
  rawset(_G, "UnitName", savedUnitName)
  assert(ok, err)
end
