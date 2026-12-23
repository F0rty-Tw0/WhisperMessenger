local GroupChatOpen = require("WhisperMessenger.Core.Bootstrap.WindowRuntime.GroupChatOpen")

local WHISPER = { conversationKey = "wow::jaina", channel = "WOW", unreadCount = 2, countsOnIcons = true }

local function guild(key, countsOnIcons)
  return { conversationKey = key, channel = "GUILD", unreadCount = 1, countsOnIcons = countsOnIcons }
end

-- Returns the opener and the log of the runtime calls it makes.
local function build(competitive)
  local log = {}
  local window = {
    hidePanel = function()
      log[#log + 1] = "hidePanel"
    end,
    setTabMode = function(mode, openKey)
      log[#log + 1] = "tab:" .. mode .. "/" .. tostring(openKey)
    end,
  }
  local runtime
  runtime = {
    isCompetitiveContent = function()
      return competitive == true
    end,
    isMythicLockdown = function()
      return false
    end,
    isWindowVisible = function()
      return false
    end,
    ensureWindow = function()
      log[#log + 1] = "ensure"
      runtime.window = window
    end,
    setWindowVisible = function(visible)
      log[#log + 1] = "visible:" .. tostring(visible)
    end,
  }
  local open = GroupChatOpen.Create({
    runtime = runtime,
    selectConversation = function(key)
      log[#log + 1] = "select:" .. key
    end,
  })
  return open, log
end

local function test_opens_the_first_counted_group_chat_on_its_tab()
  local open, log = build()
  local contacts = { WHISPER, guild("guild::list", false), guild("guild::x", true), guild("guild::y", true) }
  assert(open(contacts) == true, "opened")
  assert(table.concat(log, ",") == "ensure,tab:groups/guild::x,visible:true,hidePanel,select:guild::x", table.concat(log, ","))
end

local function test_nothing_waiting_opens_nothing()
  local open, log = build()
  assert(open({ WHISPER, guild("guild::list", false) }) == false, "nothing to open")
  assert(#log == 0, table.concat(log, ","))
end

local function test_a_refused_open_opens_nothing()
  local open, log = build(true)
  assert(open({ guild("guild::x", true) }) == false, "refused")
  assert(#log == 0, table.concat(log, ","))
end

return function()
  test_opens_the_first_counted_group_chat_on_its_tab()
  test_nothing_waiting_opens_nothing()
  test_a_refused_open_opens_nothing()
end
