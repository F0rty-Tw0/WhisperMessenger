local CompactRuntime = require("tests.helpers.compact_runtime")
local FindUI = require("tests.helpers.find_ui")
local EventBridge = require("WhisperMessenger.Core.Bootstrap.EventBridge")
local Theme = require("WhisperMessenger.UI.Theme")

local function receive(runtime, text, id, sender, event)
  EventBridge.RouteGroupEvent(runtime, event or "CHAT_MSG_GUILD", text, sender or "Jaina-Area52", "", "", "", "", 0, 0, "", 0, id, "Player-1-JAINA")
end

local widget = FindUI.guildWidget

local function card(text)
  local label = FindUI.text(widget(), text)
  return label and label.parent:IsVisible() and label.parent or nil
end

return function()
  local original = rawget(_G, "GetGuildInfo")
  rawset(_G, "GetGuildInfo", function()
    return "Knights"
  end)

  -- test_incoming_line_shows_sender_and_message_beside_guild_only
  CompactRuntime.Run({ showGuildWidget = true, showGuildPreview = true }, function(runtime)
    receive(runtime, "Dungeon tonight?", 1)
    local preview = assert(card("Dungeon tonight?"), "a new message should pop up beside the Guild circle")
    assert(FindUI.text(preview, "Jaina-Area52"), "show the sender")
    local crest = FindUI.find(preview, function(node)
      return node.texturePath == Theme.ChannelIcon("GUILD")
    end)
    assert(crest, "a sender with unknown class uses the guild icon")
    local point, anchor, target = preview:GetPoint()
    assert(point == "LEFT" and anchor == widget() and target == "RIGHT", "default to the right of Guild")
    assert(not runtime.window and not runtime.icon.previewFrame:IsShown(), "keep the window closed and whispers separate")
  end)

  -- test_newest_line_replaces_the_preview_and_expires_without_clearing_unread
  CompactRuntime.Run({ showGuildWidget = true, widgetPreviewAutoDismissSeconds = 60, guildPreviewAutoDismissSeconds = 5 }, function(runtime)
    local timers = {}
    local originalTimer = _G.C_Timer
    rawset(_G, "C_Timer", {
      NewTimer = function(seconds, expire)
        if seconds == 5 then
          table.insert(timers, expire)
        end
        return {}
      end,
    })
    receive(runtime, "First", 1)
    receive(runtime, "Second", 2, "Thrall-Area52")
    receive(runtime, "Second", 3, "Thrall-Area52")
    rawset(_G, "C_Timer", originalTimer)
    assert(#timers == 3, "even identical new lines get a full display time")
    timers[1]()
    timers[2]()
    local preview = assert(card("Second"))
    assert(not card("First") and FindUI.text(preview, "Thrall-Area52"), "a newer sender replaces the old card")
    timers[3]()
    runtime.updateIconSurfaces()
    assert(not card("Second") and FindUI.text(widget(), "3"), "expiry hides only the card and a refresh does not replay it")
  end)

  -- test_opening_the_card_goes_to_guild_and_clears_both_surfaces
  CompactRuntime.Run({ showGuildWidget = true, showGuildPreview = true }, function(runtime)
    receive(runtime, "Meet at the bank", 1)
    local preview = assert(card("Meet at the bank"))
    preview:GetScript("OnMouseUp")(preview, "LeftButton")
    assert(runtime.isWindowVisible() and runtime.activeConversationKey == "guild::knights", "click the card to read Guild")
    assert(not preview:IsShown() and not FindUI.text(widget(), "1"), "reading clears the card and badge")
    CompactRuntime.FinishSlide(runtime)
    receive(runtime, "Already here", 2)
    assert(not card("Already here"), "no preview for a visible guild line")
  end)

  -- test_dismissing_a_card_does_not_read_it_or_allow_old_lines_to_pop_up_again
  CompactRuntime.Run({ showGuildWidget = true, showGuildPreview = true }, function(runtime)
    receive(runtime, "Still unread", 1)
    local preview = assert(card("Still unread"))
    preview:GetScript("OnMouseUp")(preview, "RightButton")
    assert(not preview:IsShown() and FindUI.text(widget(), "1") and not runtime.window)
    receive(runtime, "New line", 2)
    assert(card("New line"), "a new incoming line is eligible again")
  end)

  -- test_officer_chat_does_not_replay_a_dismissed_guild_line
  CompactRuntime.Run({ showGuildWidget = true }, function(runtime)
    receive(runtime, "Guild only", 1)
    local preview = assert(card("Guild only"))
    preview:GetScript("OnMouseUp")(preview, "RightButton")
    receive(runtime, "Officer only", 2, nil, "CHAT_MSG_OFFICER")
    assert(not preview:IsShown() and FindUI.text(widget(), "1"))
  end)

  -- test_my_own_replies_do_not_replace_a_preview
  CompactRuntime.Run({ showGuildWidget = true }, function(runtime)
    receive(runtime, "Still here", 1)
    runtime.localPlayerGuid = "Player-1-JAINA"
    receive(runtime, "My own reply", 2)
    assert(card("Still here") and FindUI.text(widget(), "1"))
  end)

  -- test_shift_click_also_dismisses_the_guild_preview
  CompactRuntime.Run({ showGuildWidget = true }, function(runtime)
    receive(runtime, "Guild news", 1)
    local preview = assert(card("Guild news"))
    local saved = _G.IsShiftKeyDown
    rawset(_G, "IsShiftKeyDown", function()
      return true
    end)
    FindUI.click(widget())
    rawset(_G, "IsShiftKeyDown", saved)
    assert(not preview:IsShown() and not runtime.window, "Shift-click clears the popup too")
  end)

  -- test_guild_uses_its_own_saved_position_even_when_the_main_preview_is_detached
  for _, main in ipairs({ "left", "detached" }) do
    CompactRuntime.Run({ showGuildWidget = true, widgetPreviewPosition = main, guildPreviewPosition = "bottom" }, function(runtime)
      receive(runtime, "Ready?", 1)
      local _, anchor, target = assert(card("Ready?")):GetPoint()
      assert(anchor == widget() and target == "BOTTOM", "expected below Guild with main position " .. main)
    end)
  end

  -- test_guild_preview_can_be_disabled_independently_without_losing_unread
  CompactRuntime.Run({ showGuildWidget = true, showWidgetMessagePreview = false }, function(runtime)
    receive(runtime, "Before", 1)
    assert(card("Before"), "the Guild circle has its own preview preference")
    runtime.toggle()
    runtime.window.setOptionsVisible(true)
    FindUI.click(runtime.window.iconsTab)
    local toggle = FindUI.toggle(runtime.window.iconSettings.frame, "Show guild message preview")
    assert(FindUI.isToggleOn(toggle), "default on with the Guild circle")
    FindUI.click(toggle)
    assert(not card("Before"), "stop showing the current message immediately")
    receive(runtime, "While off", 2)
    assert(not card("While off") and FindUI.text(widget(), "2"))
    FindUI.click(toggle)
    assert(not card("While off"), "do not replay old messages when turned back on")
    receive(runtime, "After", 3)
    assert(card("After") and runtime.accountState.settings.showWidgetMessagePreview == false)
  end)

  -- test_hiding_guild_and_returning_never_reveals_a_previous_card
  CompactRuntime.Run({ showGuildWidget = true }, function(runtime)
    receive(runtime, "Private line", 1)
    local preview = assert(card("Private line"))
    runtime.toggle()
    runtime.window.setOptionsVisible(true)
    FindUI.click(runtime.window.iconsTab)
    local toggle = FindUI.toggle(runtime.window.iconSettings.frame, "Show separate guild widget")
    FindUI.click(toggle)
    FindUI.click(toggle)
    assert(not preview:IsShown() and FindUI.text(widget(), "1"), "re-enable the badge without resurfacing the old message")
  end)

  -- test_only_the_line_mentioning_me_can_break_through_a_muted_guild
  CompactRuntime.Run({ showGuildWidget = true }, function(runtime)
    FindUI.click(widget())
    CompactRuntime.FinishSlide(runtime)
    runtime.toggle()
    local guild = runtime.store.conversations["guild::knights"]
    guild.muted = true
    receive(runtime, "Quiet", 1)
    assert(not card("Quiet"))
    local savedName = _G.UnitName
    rawset(_G, "UnitName", function()
      return "Arthas"
    end)
    receive(runtime, "Arthas, ready?", 2)
    rawset(_G, "UnitName", savedName)
    assert(card("Arthas, ready?"), "a direct mention can alert")
    receive(runtime, "No mention", 3)
    assert(not card("No mention") and card("Arthas, ready?"), "an earlier unread mention does not unmute the next line")
  end)

  -- test_opening_and_closing_guild_preserves_the_active_whisper_and_its_timer
  for _, compact in ipairs({ false, true }) do
    CompactRuntime.Run({ showGuildWidget = true, compactLayout = compact }, function(runtime)
      local savedTimer, savedTime = _G.C_Timer, _G.time
      local expires = {}
      rawset(_G, "time", os.time)
      rawset(_G, "C_Timer", {
        NewTimer = function(seconds, expire)
          if seconds == 30 then
            table.insert(expires, expire)
          end
          return {}
        end,
      })
      EventBridge.RouteLiveEvent(
        runtime,
        runtime.refreshWindow,
        "CHAT_MSG_WHISPER",
        "Hello!",
        "Arthas-Area52",
        "",
        "",
        "",
        "",
        0,
        0,
        "",
        0,
        42,
        "Player-1-0ABC"
      )
      runtime.updateIconSurfaces()
      local whisper = runtime.icon.previewFrame
      assert(whisper:IsVisible() and #expires == 1, "a whisper is waiting")
      receive(runtime, "Guild line", 43)
      assert(card("Guild line"))
      FindUI.click(widget())
      assert(whisper:IsVisible() and not card("Guild line"), "Guild must not dismiss an unrelated whisper")
      runtime.toggle()
      assert(whisper:IsVisible() and #expires == 2, "closing Guild does not restart or hide the whisper")
      expires[1]()
      assert(not whisper:IsShown() and runtime.icon.badgeLabel.text == "3", "original timer expires without reading whispers")
      rawset(_G, "C_Timer", savedTimer)
      rawset(_G, "time", savedTime)
    end)
  end

  -- test_hiding_guild_counts_clears_both_surfaces_without_reading_history
  CompactRuntime.Run({ showGuildWidget = true }, function(runtime)
    receive(runtime, "First", 1)
    assert(card("First"))
    runtime.accountState.settings.unreadCountGuild = "hidden"
    runtime.updateIconSurfaces()
    assert(not card("First") and not FindUI.text(widget(), "1"), "remove existing preview and count")
    receive(runtime, "Second", 2)
    assert(not card("Second") and not FindUI.text(widget(), "2"), "stay hidden")
    local chat = runtime.store.conversations["guild::knights"]
    assert(chat.unreadCount == 2)
    runtime.accountState.settings.unreadCountGuild = "list"
    runtime.updateIconSurfaces()
    assert(FindUI.text(widget(), "2") and not card("Second"), "restore count without replaying previews")
  end)

  -- test_only_the_guild_position_selector_moves_a_live_guild_card
  CompactRuntime.Run({ showGuildWidget = true, widgetPreviewPosition = "left" }, function(runtime)
    receive(runtime, "Position", 1)
    local preview = assert(card("Position"))
    assert(select(3, preview:GetPoint()) == "RIGHT", "Guild starts on the right regardless of the main preview")
    runtime.toggle()
    runtime.window.setOptionsVisible(true)
    FindUI.click(runtime.window.iconsTab)
    local panel = runtime.window.iconSettings.frame
    assert(FindUI.text(panel, "Guild widget"), "group Guild options together")
    local guild = FindUI.selectorButtons(panel, "Guild widget preview position")
    assert(#guild == 4, "Guild stays attached to its circle")
    FindUI.click(guild[3])
    assert(select(3, preview:GetPoint()) == "TOP", "Guild should move above its circle immediately")
    assert(runtime.accountState.settings.widgetPreviewPosition == "left", "preserve main preview position")
    FindUI.click(FindUI.selectorButtons(panel, "Main widget preview position")[4])
    assert(select(3, preview:GetPoint()) == "TOP", "moving the main preview should leave Guild alone")
    receive(runtime, "Next", 2)
    assert(select(3, assert(card("Next")):GetPoint()) == "TOP", "next Guild message uses the new side")
  end)

  -- test_guild_timer_restores_the_saved_delay_and_can_be_switched_off_independently
  CompactRuntime.Run({ showGuildWidget = true, widgetPreviewAutoDismissSeconds = 60, guildPreviewAutoDismissSeconds = 15 }, function(runtime)
    runtime.toggle()
    runtime.window.setOptionsVisible(true)
    FindUI.click(runtime.window.iconsTab)
    local page = runtime.window.iconSettings.frame
    local slider = FindUI.slider(page, "Auto-dismiss guild preview")
    assert(slider:GetValue() == 15, "restore the saved Guild delay")
    slider:SetValue(0)
    local originalTimer = _G.C_Timer
    local delays = {}
    rawset(_G, "C_Timer", {
      NewTimer = function(seconds, expire)
        delays[seconds] = expire
        return {}
      end,
    })
    receive(runtime, "Stay", 1)
    assert(card("Stay") and not delays[60] and not delays[15], "Off leaves the Guild preview visible")
    slider:SetValue(10)
    receive(runtime, "Timed", 2)
    rawset(_G, "C_Timer", originalTimer)
    assert(delays[10], "the next message uses the new duration")
    delays[10]()
    assert(not card("Timed") and FindUI.text(widget(), "2"), "dismiss only the preview")
    assert(FindUI.slider(page, "Auto-dismiss main preview"):GetValue() == 60, "leave the main timer alone")
  end)

  -- test_the_guild_selector_opens_with_its_own_saved_direction
  CompactRuntime.Run({ showGuildWidget = true, guildPreviewPosition = "left", widgetPreviewPosition = "top" }, function(runtime)
    runtime.toggle()
    runtime.window.setOptionsVisible(true)
    FindUI.click(runtime.window.iconsTab)
    local panel = runtime.window.iconSettings.frame
    assert(FindUI.selectorButtons(panel, "Guild widget preview position")[2]._selected, "restore Guild on the left")
    assert(FindUI.selectorButtons(panel, "Main widget preview position")[3]._selected, "restore main above")
  end)

  rawset(_G, "GetGuildInfo", original)
end
