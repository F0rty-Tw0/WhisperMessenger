-- While the window is closed only chats that count on the icons, or can show
-- in the widget preview, refresh it.
-- Every other line costs nothing: no timer, no refresh.

local IncomingRefresh = require("WhisperMessenger.Core.Bootstrap.WindowCoordinator.IncomingRefresh")
local WindowCoordinator = require("WhisperMessenger.Core.Bootstrap.WindowCoordinator")

local function harness(visible)
  local h = { timers = {}, delays = {}, calls = {}, visible = visible }
  h.refresh = IncomingRefresh.Create({
    cTimer = {
      After = function(delay, fn)
        h.delays[#h.delays + 1] = delay
        h.timers[#h.timers + 1] = fn
      end,
    },
    isWindowVisible = function()
      return h.visible
    end,
    countsWhileClosed = function(key)
      return key == "counted" or key == "counted2"
    end,
    getSelectedKey = function()
      return "sel"
    end,
    refreshWindow = function(key, dirty)
      h.calls[#h.calls + 1] = { key = key, dirty = dirty }
    end,
  })
  function h.runNewestTimer()
    h.timers[#h.timers]()
  end
  return h
end

local function assertDirty(call, expected, message)
  assert(call ~= nil and type(call.dirty) == "table", message .. ": expected a keyed refresh")
  for key in pairs(call.dirty) do
    assert(expected[key] == true, message .. ": unexpected key " .. tostring(key))
  end
  for key in pairs(expected) do
    assert(call.dirty[key] == true, message .. ": missing key " .. tostring(key))
  end
end

return function()
  -- test_a_counted_chat_refreshes_a_closed_window
  do
    local h = harness(false)
    h.refresh.schedule("counted")
    assert(#h.timers == 1 and h.delays[1] == 0.2, "one timer of 0.2 s, got " .. #h.timers)
    h.runNewestTimer()
    assert(#h.calls == 1, "one refresh, got " .. #h.calls)
    assertDirty(h.calls[1], { counted = true }, "closed window, counted chat")
  end

  -- test_other_chats_do_nothing_while_closed
  do
    local h = harness(false)
    for _ = 1, 50 do
      h.refresh.schedule("quiet")
    end
    assert(#h.timers == 0 and #h.calls == 0, "a quiet chat arms no timer and refreshes nothing")
  end

  -- test_a_busy_counted_chat_is_coalesced
  do
    local h = harness(false)
    for index = 1, 50 do
      h.refresh.schedule(index % 2 == 0 and "counted" or "counted2")
    end
    assert(#h.timers == 1, "50 lines arm one timer, got " .. #h.timers)
    h.runNewestTimer()
    assert(#h.calls == 1, "50 lines refresh once, got " .. #h.calls)
    assertDirty(h.calls[1], { counted = true, counted2 = true }, "busy counted chats")
  end

  -- test_closing_before_the_flush_keeps_counted_keys
  do
    local h = harness(true)
    h.refresh.schedule("quiet")
    h.refresh.schedule("counted")
    h.visible = false
    h.runNewestTimer()
    assert(#h.calls == 1, "the counted chat still refreshes, got " .. #h.calls)
    assertDirty(h.calls[1], { counted = true }, "closed before the flush")
  end

  -- test_closing_before_the_flush_with_only_quiet_keys
  do
    local h = harness(true)
    h.refresh.schedule("quiet")
    h.visible = false
    h.runNewestTimer()
    assert(#h.calls == 0, "nothing counted is left to refresh, got " .. #h.calls)
  end

  -- test_a_line_without_a_key_does_nothing_while_closed
  do
    local h = harness(false)
    h.refresh.schedule(nil)
    assert(#h.timers == 0, "a keyless line arms no timer while closed")
    h.visible = true
    h.refresh.schedule("counted")
    h.runNewestTimer()
    assertDirty(h.calls[1], { counted = true }, "a keyless line while closed must not force a full rebuild later")
  end

  -- test_a_pending_full_rebuild_ends_when_the_window_closes
  do
    local h = harness(true)
    h.refresh.schedule(nil)
    h.refresh.schedule("counted")
    h.visible = false
    h.runNewestTimer()
    assertDirty(h.calls[1], { counted = true }, "a closed window drops the full rebuild")
    h.visible = true
    h.refresh.schedule("quiet")
    h.runNewestTimer()
    assertDirty(h.calls[2], { quiet = true }, "the dropped rebuild must not come back")
  end

  -- test_a_keyless_line_alone_ends_when_the_window_closes
  do
    local h = harness(true)
    h.refresh.schedule(nil)
    h.visible = false
    h.runNewestTimer()
    assert(#h.calls == 0, "a keyless line refreshes nothing once closed, got " .. #h.calls)
    h.visible = true
    h.refresh.schedule("quiet")
    h.runNewestTimer()
    assertDirty(h.calls[1], { quiet = true }, "the dropped rebuild must not come back")
  end

  -- test_group_chat_counts_reads_store_and_settings
  do
    local runtime = {
      store = { conversations = { ["guild::x"] = { channel = "GUILD" }, ["wow::y"] = { channel = "WOW" } } },
      accountState = { settings = { unreadCountGuild = "widget" } },
    }
    local counts = IncomingRefresh.GroupChatCounts(runtime)
    assert(counts("guild::x") == true and counts("wow::y") == false and counts("gone") == false, "group chats that count only")
    runtime.accountState.settings.unreadCountGuild = "list"
    assert(counts("guild::x") == false, "read at call time")
  end

  -- test_coordinator_refreshes_a_closed_window_for_counted_group_chats
  do
    local timers, builds = {}, {}
    local settings = {}
    local coordinator = WindowCoordinator.Create({
      runtime = {
        store = { conversations = { ["guild::x"] = { channel = "GUILD" } } },
        accountState = { settings = settings },
      },
      buildContacts = function(dirtyKeys)
        builds[#builds + 1] = dirtyKeys or false
        return {}
      end,
      cTimer = {
        After = function(_delay, fn)
          timers[#timers + 1] = fn
        end,
      },
    })
    coordinator.scheduleIncomingRefresh("guild::x")
    assert(#timers == 0, "the default setting costs a closed window nothing")
    settings.unreadCountGuild = "widget"
    coordinator.scheduleIncomingRefresh("guild::x")
    assert(#timers == 1, "a counted guild line arms the refresh, got " .. #timers)
    timers[1]()
    assert(#builds == 1 and builds[1] and builds[1]["guild::x"] == true, "only the counted chat is rebuilt")
  end

  -- test_a_busy_guild_refreshes_a_closed_window_once_when_it_can_show_in_the_preview
  do
    local savedInfo = rawget(_G, "GetGuildInfo")
    rawset(_G, "GetGuildInfo", function()
      return "Knights"
    end)
    local timers, builds = {}, 0
    local settings = {}
    local coordinator = WindowCoordinator.Create({
      runtime = {
        localProfileId = "me",
        store = { conversations = { ["guild::knights"] = { channel = "GUILD" }, ["guild::raiders"] = { channel = "GUILD" } } },
        accountState = { settings = settings },
      },
      buildContacts = function()
        builds = builds + 1
        return {}
      end,
      cTimer = {
        After = function(_delay, fn)
          timers[#timers + 1] = fn
        end,
      },
    })
    local function tenLines(key)
      timers, builds = {}, 0
      for _ = 1, 10 do
        coordinator.scheduleIncomingRefresh(key)
      end
      for _, fire in ipairs(timers) do
        fire()
      end
      return #timers, builds
    end

    local armed, built = tenLines("guild::knights")
    local wasOff = armed == 0 and built == 0
    settings.widgetPreviewGuild = true
    armed, built = tenLines("guild::knights")
    local foreignArmed = tenLines("guild::raiders")
    rawset(_G, "GetGuildInfo", savedInfo)
    assert(wasOff, "switched off, a closed window does nothing")
    assert(armed == 1 and built == 1, "ten lines refresh once, got " .. armed .. " timers and " .. built .. " builds")
    assert(foreignArmed == 0, "another guild's chat never refreshes for the preview")
  end
end
