-- The messenger's own message box in a guild chat: what the player types for
-- one guild never goes to another.
local Rig = require("tests.helpers.guild_preview_rig")

-- body(rig, runtime, box): the messenger open on the chat of the first guild
-- line, and what the player sent in rig.sent.
local function run(guildName, body)
  Rig.Run(nil, function(rig, runtime)
    rig.sent = {}
    runtime.chatApi = {
      SendChatMessage = function(text, channel)
        rig.sent[#rig.sent + 1] = channel .. ":" .. text
      end,
    }
    rig.guild("First line")
    runtime.toggle()
    runtime.window.setTabMode("groups")
    assert(runtime.window.selectConversation(runtime.store.pendingGuildKey or Rig.GUILD))
    local input = runtime.window.composer.input
    local box = {}
    function box.type(text)
      input:SetFocus()
      input:SetText(text)
      input.scripts.OnTextChanged(input)
    end
    function box.enter()
      input.scripts.OnEnterPressed(input)
    end
    function box.text()
      return input:GetText()
    end
    body(rig, runtime, box)
  end, function(rig)
    rig.guildName = guildName
  end)
end

-- The window repaints two seconds after a guild change, and not at all in a
-- lockdown: the text is sent before that.
local function joinNextGuild(rig)
  rawset(_G.C_Timer, "After", function() end)
  rig.inGuild, rig.guildName = false, nil
  rig.guildEvent()
  rig.inGuild, rig.guildName = true, "Raiders"
  rig.guildEvent()
end

local function typeAndJoinNextGuild(rig, box)
  box.type("Only for my guild")
  joinNextGuild(rig)
  box.enter()
  assert(#rig.sent == 0, "sent to the wrong guild: " .. tostring(rig.sent[1]))
  assert(box.text() == "Only for my guild", "the text stays in the box")
end

return function()
  -- test_text_typed_for_a_guild_the_player_left_never_reaches_the_next_one
  run("Knights", function(rig, _runtime, box)
    typeAndJoinNextGuild(rig, box)
  end)

  -- test_text_typed_before_the_guild_name_arrived_never_reaches_the_next_guild
  run(nil, function(rig, _runtime, box)
    typeAndJoinNextGuild(rig, box)
  end)

  -- test_the_open_guild_chat_still_sends_after_its_stored_history_was_removed
  run("Knights", function(rig, runtime, box)
    box.type("Hi all")
    runtime.store.conversations[Rig.GUILD] = nil
    box.enter()
    assert(rig.sent[1] == "GUILD:Hi all", "sent to guild, got " .. tostring(rig.sent[1]))
  end)

  -- test_a_login_chat_sends_before_the_guild_name_arrives
  run(nil, function(rig, _runtime, box)
    box.type("Hi all")
    box.enter()
    assert(rig.sent[1] == "GUILD:Hi all", "sent to guild, got " .. tostring(rig.sent[1]))
  end)

  -- test_a_login_chat_sends_after_the_guild_name_arrives
  run(nil, function(rig, _runtime, box)
    box.type("Hi all")
    rig.guildName = "Knights"
    rig.guildEvent()
    box.enter()
    assert(rig.sent[1] == "GUILD:Hi all", "sent to guild, got " .. tostring(rig.sent[1]))
  end)
end
