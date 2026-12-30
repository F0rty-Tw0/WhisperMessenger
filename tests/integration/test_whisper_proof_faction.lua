local EventBridge = require("WhisperMessenger.Core.Bootstrap.EventBridge")
local SeenWorld = require("tests.helpers.seen_world")

-- Pandaren, Dracthyr and Earthen play on both sides, so their race does not
-- tell the faction. Neither does a whisper from them: the other side can
-- whisper too. Only the game's own whisper check settles it.

local NEUTRAL_RACES = { "Pandaren", "Dracthyr", "EarthenDwarf" }
local CAN_WHISPER = 0

-- body(runtime, conversation) after Jaina, of that race, whispered an
-- Alliance player.
local function withWhisperFrom(race, body)
  local savedInfo = rawget(_G, "GetPlayerInfoByGUID")
  rawset(_G, "GetPlayerInfoByGUID", function()
    return "Mage", "MAGE", race, race, 2, "Jaina", "Area52"
  end)
  local ok, err = pcall(SeenWorld.Run, { compactLayout = false }, function(runtime)
    runtime.localFaction = "Alliance"
    runtime.toggle()
    SeenWorld.Receive(runtime, SeenWorld.LAST)
    runtime.refreshWindow()
    body(runtime, runtime.store.conversations[SeenWorld.LAST])
  end)
  rawset(_G, "GetPlayerInfoByGUID", savedInfo)
  assert(ok, err)
end

local function test_a_whisper_from_a_neutral_race_saves_no_faction()
  for _, race in ipairs(NEUTRAL_RACES) do
    withWhisperFrom(race, function(_runtime, conversation)
      assert(conversation.raceTag == race, "race saved: " .. tostring(conversation.raceTag))
      assert(conversation.factionName == nil, race .. " saved as " .. tostring(conversation.factionName))
    end)
  end
end

local function test_the_games_whisper_check_after_the_whisper_saves_the_faction()
  withWhisperFrom("Pandaren", function(runtime, conversation)
    EventBridge.RouteLiveEvent(runtime, runtime.refreshWindow, "CAN_LOCAL_WHISPER_TARGET_RESPONSE", conversation.guid, CAN_WHISPER)
    runtime.refreshWindow()
    assert(conversation.factionName == "Alliance", "faction: " .. tostring(conversation.factionName))
  end)
end

return function()
  test_the_games_whisper_check_after_the_whisper_saves_the_faction()
  test_a_whisper_from_a_neutral_race_saves_no_faction()
end
