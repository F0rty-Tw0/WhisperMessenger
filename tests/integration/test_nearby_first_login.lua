local FakeUI = require("tests.helpers.fake_ui")
local FindUI = require("tests.helpers.find_ui")
local Bootstrap = require("WhisperMessenger.Bootstrap")

-- The first login after the update that brings Nearby, through the real
-- runtime: an old account finds the chat already on, and unticking it lasts.
local NEARBY_KEY = "channel::me::nearby"
local SPEECH_EVENTS = { "CHAT_MSG_SAY", "CHAT_MSG_YELL" }

-- What the account saved before Nearby existed: one whisper, no channel.
local function oldAccount()
  return {
    schemaVersion = 1,
    settings = { compactLayout = false },
    conversations = {
      ["wow::WOW::jaina-area52"] = {
        displayName = "Jaina-Area52",
        channel = "WOW",
        lastActivityAt = os.time(),
        unreadCount = 0,
        messages = { { direction = "in", kind = "user", playerName = "Jaina-Area52", text = "Hi", sentAt = os.time() } },
      },
    },
  }
end

local function logIn(accountState)
  local factory = FakeUI.NewFactory()
  _G.UIParent = factory.CreateFrame("Frame", "UIParent", nil)
  _G.UIParent:SetSize(1920, 1080)
  _G.SlashCmdList = {}
  local runtime = Bootstrap.Initialize(factory, {
    localProfileId = "me",
    accountState = accountState,
    characterState = { window = { x = 0, y = 0, width = 900, height = 560 }, icon = {} },
  })
  runtime.toggle()
  return runtime
end

local function channelsTabShown(runtime)
  return FindUI.byLabel(runtime.window.tabToggle.frame, "Channels").shown == true
end

local function listedNearby(runtime)
  for _, row in ipairs(runtime.window.contacts.rows) do
    if row.item and row.item.conversationKey == NEARBY_KEY and row.shown ~= false then
      return row.item
    end
  end
  return nil
end

local function untickNearby(runtime)
  runtime.window.setOptionsVisible(true)
  local options = runtime.window.optionsPanel
  FindUI.click(FindUI.byLabel(options, "Chats"))
  FindUI.click(FindUI.toggle(options, "Nearby"))
end

-- How many of the two speech events some frame listens to.
local function countSpeechEvents(frames)
  local count = 0
  for _, event in ipairs(SPEECH_EVENTS) do
    for _, frame in ipairs(frames) do
      if frame.events and frame.events[event] then
        count = count + 1
      end
    end
  end
  return count
end

local function runAll(frames)
  local accountState = oldAccount()

  -- test_an_old_account_finds_nearby_on
  local runtime = logIn(accountState)
  assert(channelsTabShown(runtime), "the Channels tab shows without a ticked channel")
  runtime.window.setTabMode("channels")
  local item = listedNearby(runtime)
  assert(item ~= nil and item.displayName == "Nearby", "the tab holds Nearby")
  assert(#runtime.store.conversations[NEARBY_KEY].messages == 0, "Nearby starts empty")
  assert(countSpeechEvents(frames) == 2, "says and yells are heard, got " .. countSpeechEvents(frames))

  -- test_unticking_nearby_takes_it_all_away
  untickNearby(runtime)
  assert(not channelsTabShown(runtime), "the Channels tab leaves")
  assert(listedNearby(runtime) == nil and runtime.store.conversations[NEARBY_KEY] == nil, "the empty row leaves")
  assert(countSpeechEvents(frames) == 0, "nothing listens any more, got " .. countSpeechEvents(frames))

  -- test_nearby_stays_off_at_the_next_login
  local nextRuntime = logIn(accountState)
  assert(not channelsTabShown(nextRuntime), "still no Channels tab")
  assert(nextRuntime.store.conversations[NEARBY_KEY] == nil, "still no Nearby row")
  assert(countSpeechEvents(frames) == 0, "still nothing listens, got " .. countSpeechEvents(frames))
end

return function()
  local savedParent, savedSlash = _G.UIParent, _G.SlashCmdList
  local createFrame = _G.CreateFrame
  local frames = {}
  rawset(_G, "CreateFrame", function(...)
    local frame = createFrame(...)
    frames[#frames + 1] = frame
    return frame
  end)
  local ok, err = pcall(runAll, frames)
  rawset(_G, "CreateFrame", createFrame)
  _G.UIParent, _G.SlashCmdList = savedParent, savedSlash
  assert(ok, err)
end
