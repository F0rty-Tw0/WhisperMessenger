local CompactRuntime = require("tests.helpers.compact_runtime")
local EventBridge = require("WhisperMessenger.Core.Bootstrap.EventBridge")

-- The real runtime with a guilded player, lines through the real event router
-- and clicks on the real widget icon, for the unread count tests.
local UnreadCountsRig = {}

UnreadCountsRig.GUILD_KEY = "guild::knights"

local lastLineID = 0

function UnreadCountsRig.Receive(runtime, event, text)
  lastLineID = lastLineID + 1
  EventBridge.RouteGroupEvent(runtime, event, text, "Jaina-Area52", "", "", "", "", 0, 0, "", 0, lastLineID, "Player-1-JAINA")
end

function UnreadCountsRig.GuildLine(runtime)
  UnreadCountsRig.Receive(runtime, "CHAT_MSG_GUILD", "hi")
end

function UnreadCountsRig.ClickIcon(runtime)
  local savedShift = rawget(_G, "IsShiftKeyDown")
  rawset(_G, "IsShiftKeyDown", function()
    return false
  end)
  local button = runtime.icon.frame
  local ok, err = pcall(button.scripts.OnClick, button, "LeftButton")
  rawset(_G, "IsShiftKeyDown", savedShift)
  assert(ok, err)
  CompactRuntime.FinishSlide(runtime)
end

-- body(runtime) runs on a fresh boot, on the classic layout unless settings
-- say otherwise.
function UnreadCountsRig.Run(settings, body)
  if settings.compactLayout == nil then
    settings.compactLayout = false
  end
  local savedGetGuildInfo = rawget(_G, "GetGuildInfo")
  rawset(_G, "GetGuildInfo", function()
    return "Knights"
  end)
  local ok, err = pcall(CompactRuntime.Run, settings, body)
  rawset(_G, "GetGuildInfo", savedGetGuildInfo)
  assert(ok, err)
end

return UnreadCountsRig
