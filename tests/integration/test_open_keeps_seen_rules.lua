local ConversationStore = require("WhisperMessenger.Model.ConversationStore")
local MessageRequests = require("WhisperMessenger.Model.MessageRequests")
local PublicApi = require("WhisperMessenger.Core.PublicApi")
local SeenWorld = require("tests.helpers.seen_world")

-- What an open keeps: the chat it does show is read and gets one "Seen", and
-- each tab comes back to its last chat. The Requests tab follows both rules.

local LAST, TARGET = SeenWorld.LAST, SeenWorld.TARGET
local CLASSIC = { compactLayout = false }
local WITH_REQUESTS = { compactLayout = false, requestsInbox = true }
local closeOnWhispers = SeenWorld.CLOSINGS["on the Whispers tab"]
local closeOnGroups = SeenWorld.CLOSINGS["on the Groups tab"]

-- Checks the "Seen" only; returns the unread count for the caller to check.
local function assertOneSeen(runtime, seen)
  local sent = table.concat(seen, ", ")
  assert(sent == SeenWorld.LAST_SEEN, "one Seen for the chat on screen, sent [" .. sent .. "]")
  return runtime.store.conversations[LAST].unreadCount
end

local function test_opening_on_the_last_chat_reads_it_and_sends_one_seen()
  for _, open in ipairs({
    function(runtime)
      runtime.toggle()
    end,
    function(runtime)
      runtime.onAutoOpen(LAST)
    end,
  }) do
    SeenWorld.Run(CLASSIC, function(runtime, seen)
      closeOnWhispers(runtime)
      ConversationStore.MarkRead(runtime.store, TARGET)
      SeenWorld.Receive(runtime, LAST)
      open(runtime)
      assert(assertOneSeen(runtime, seen) == 0, "read")
    end)
  end
end

local function test_each_tab_comes_back_to_its_last_chat_after_an_open()
  SeenWorld.Run(CLASSIC, function(runtime)
    closeOnGroups(runtime)
    local guildKey = runtime.activeConversationKey
    runtime.onAutoOpen(TARGET)
    runtime.window.setTabMode("groups")
    assert(runtime.activeConversationKey == guildKey, "Groups: " .. tostring(runtime.activeConversationKey))
    runtime.window.setTabMode("whispers")
    assert(runtime.activeConversationKey == TARGET, "Whispers: " .. tostring(runtime.activeConversationKey))
  end)
end

local function test_a_page_that_fails_to_open_leaves_the_chat_on_screen_and_seen()
  SeenWorld.Run(CLASSIC, function(runtime, seen)
    closeOnWhispers(runtime)
    SeenWorld.Receive(runtime, LAST)
    local api = PublicApi.Build(runtime)
    api.RegisterPanel("page", { title = "Page", onShow = function() end })
    runtime.window.showPanel = function()
      return false
    end
    assert(api.ShowPanel("page") == false, "the page did not open")
    assert(runtime.isWindowVisible() and runtime.window.isConversationPaneShown(), "the chat is on screen")
    assertOneSeen(runtime, seen)
  end)
end

local function test_a_failed_open_conversation_hides_the_window_and_sends_nothing()
  SeenWorld.Run(CLASSIC, function(runtime, seen)
    closeOnWhispers(runtime)
    SeenWorld.Receive(runtime, LAST)
    runtime.hiddenByCombat = true
    local shownWhileStarting
    runtime.startConversation = function()
      shownWhileStarting = runtime.isWindowVisible()
      return false
    end
    assert(PublicApi.Build(runtime).OpenConversation("Bob") == false, "the chat did not open")
    assert(shownWhileStarting == true, "the window opened first")
    assert(not runtime.isWindowVisible() and runtime.hiddenByCombat == true, "closed, still marked as hidden by combat")
    SeenWorld.AssertUnseen(runtime, seen, "")
  end)
end

local function test_opening_a_request_keeps_the_whispers_tabs_last_chat()
  SeenWorld.Run(WITH_REQUESTS, function(runtime, seen)
    closeOnGroups(runtime)
    runtime.store.conversations[TARGET].request = true
    SeenWorld.Receive(runtime, LAST)
    SeenWorld.Receive(runtime, TARGET)
    runtime.onAutoOpen(TARGET)
    SeenWorld.AssertUnseen(runtime, seen, SeenWorld.TARGET_SEEN)
    assert(runtime.window.getTabMode() == "requests" and runtime.activeConversationKey == TARGET, "on the request")
    runtime.window.setTabMode("whispers")
    assert(runtime.activeConversationKey == LAST, "Whispers: " .. tostring(runtime.activeConversationKey))
  end)
end

local function test_opening_a_request_leaves_the_last_request_unread_and_unseen()
  SeenWorld.Run(WITH_REQUESTS, function(runtime, seen)
    runtime.store.conversations[LAST].request = true
    runtime.store.conversations[TARGET].request = true
    runtime.toggle()
    runtime.window.setTabMode("requests")
    SeenWorld.Select(runtime, LAST)
    runtime.window.setTabMode("whispers")
    runtime.toggle()
    SeenWorld.Receive(runtime, LAST)
    SeenWorld.Receive(runtime, TARGET)
    runtime.onAutoOpen(TARGET)
    SeenWorld.AssertUnseen(runtime, seen, SeenWorld.TARGET_SEEN)
  end)
end

local function test_accepting_a_request_leaves_the_whispers_tabs_last_chat_unread_and_unseen()
  SeenWorld.Run(WITH_REQUESTS, function(runtime, seen)
    runtime.store.conversations[TARGET].request = true
    runtime.toggle()
    SeenWorld.Select(runtime, LAST)
    runtime.window.setTabMode("requests")
    SeenWorld.Select(runtime, TARGET)
    SeenWorld.Receive(runtime, LAST)
    -- The reply accepts the request, and the open chat follows to Whispers.
    MessageRequests.Accept(runtime.store, TARGET)
    runtime.refreshWindow()
    assert(runtime.window.getTabMode() == "whispers" and runtime.activeConversationKey == TARGET, "still on the accepted chat")
    SeenWorld.AssertUnseen(runtime, seen, "")
  end)
end

local function test_a_request_accepted_while_closed_stays_unread_under_an_addon_page()
  SeenWorld.Run(WITH_REQUESTS, function(runtime, seen)
    runtime.store.conversations[LAST].request = true
    runtime.toggle()
    runtime.window.setTabMode("requests")
    SeenWorld.Select(runtime, LAST)
    runtime.toggle()
    MessageRequests.Accept(runtime.store, LAST)
    SeenWorld.Receive(runtime, LAST)
    local api = PublicApi.Build(runtime)
    api.RegisterPanel("page", { title = "Page", onShow = function() end })
    assert(api.ShowPanel("page") == true)
    runtime.refreshWindow()
    SeenWorld.AssertUnseen(runtime, seen, "")
    runtime.window.hidePanel()
    assert(runtime.window.getTabMode() == "whispers", "the accepted chat moved to " .. runtime.window.getTabMode())
    assert(assertOneSeen(runtime, seen) == 0, "read once on screen")
  end)
end

return function()
  test_opening_on_the_last_chat_reads_it_and_sends_one_seen()
  test_each_tab_comes_back_to_its_last_chat_after_an_open()
  test_a_page_that_fails_to_open_leaves_the_chat_on_screen_and_seen()
  test_a_failed_open_conversation_hides_the_window_and_sends_nothing()
  test_opening_a_request_keeps_the_whispers_tabs_last_chat()
  test_opening_a_request_leaves_the_last_request_unread_and_unseen()
  test_accepting_a_request_leaves_the_whispers_tabs_last_chat_unread_and_unseen()
  test_a_request_accepted_while_closed_stays_unread_under_an_addon_page()
end
