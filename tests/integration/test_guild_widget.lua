local CompactRuntime = require("tests.helpers.compact_runtime")
local FindUI = require("tests.helpers.find_ui")
local EventBridge = require("WhisperMessenger.Core.Bootstrap.EventBridge")
local LifecycleHandlers = require("WhisperMessenger.Core.Bootstrap.LifecycleHandlers")

local function receive(runtime, event, id)
  EventBridge.RouteGroupEvent(runtime, event, "hello " .. id, "Jaina-Area52", "", "", "", "", 0, 0, "", 0, id, "Player-1-JAINA")
end

local function widget()
  return FindUI.find(_G.UIParent, function(frame)
    return frame.name == "WhisperMessengerGuildWidget"
  end)
end

return function()
  local original = rawget(_G, "GetGuildInfo")
  ---@type string?
  local guildName = "Knights"
  rawset(_G, "GetGuildInfo", function()
    return guildName
  end)

  -- test_guild_widget_is_opt_in_and_toggles_without_reloading
  CompactRuntime.Run(nil, function(runtime)
    runtime.toggle()
    runtime.window.setOptionsVisible(true)
    FindUI.click(runtime.window.iconsTab)
    local toggle = FindUI.toggle(runtime.window.iconSettings.frame, "Show separate guild widget")
    assert(not FindUI.isToggleOn(toggle) and not widget(), "a fresh install has only the whisper widget")
    FindUI.click(toggle)
    assert(runtime.accountState.settings.showGuildWidget and widget():IsShown(), "enable the guild widget immediately")
    FindUI.click(toggle)
    assert(not widget():IsShown(), "disable the guild widget immediately")
  end)

  -- test_click_opens_the_current_guild_even_before_its_first_message
  for _, compact in ipairs({ false, true }) do
    CompactRuntime.Run({ showGuildWidget = true, compactLayout = compact }, function(runtime)
      assert(not runtime.store.conversations["guild::knights"], "displaying the button should not create an empty chat")
      FindUI.click(widget())
      if compact then
        CompactRuntime.FinishSlide(runtime)
      end
      assert(runtime.isWindowVisible() and runtime.window.getTabMode() == "groups", "the button opens Groups")
      assert(runtime.isConversationOpen("guild::knights"), "Guild should be readable")
      assert(not compact or runtime.window.contentPane:IsShown(), "compact layout should slide to the conversation")
      assert(runtime.store.conversations["guild::knights"].channel == "GUILD", "the composer must target Guild")
      assert(runtime.store.conversations[CompactRuntime.KEY].unreadCount == 2, "opening Guild leaves whispers unread")
    end)
  end

  -- test_hidden_guild_lines_update_only_the_guild_badge_and_opening_clears_it
  CompactRuntime.Run({ showGuildWidget = true }, function(runtime)
    receive(runtime, "CHAT_MSG_GUILD", 1)
    receive(runtime, "CHAT_MSG_OFFICER", 2)
    receive(runtime, "CHAT_MSG_GUILD", 3)
    assert(FindUI.text(widget(), "2"), "the guild widget should show both guild messages")
    assert(runtime.icon.badgeLabel.text == "2" and not runtime.icon.previewFrame:IsShown(), "the whisper widget is unchanged")
    assert(not runtime.window, "the messenger stays unbuilt")
    FindUI.click(widget())
    assert(not FindUI.text(widget(), "2") and widget():IsShown(), "opening Guild clears the count but keeps the circle")
    assert(runtime.store.conversations["officer::me"].unreadCount == 1, "officer lines stay unread")
  end)

  -- test_the_badge_counts_new_messages_after_closing_guild
  CompactRuntime.Run({ showGuildWidget = true }, function(runtime)
    FindUI.click(widget())
    CompactRuntime.FinishSlide(runtime)
    receive(runtime, "CHAT_MSG_GUILD", 1)
    assert(not FindUI.text(widget(), "1"), "a message on screen is already read")
    runtime.toggle()
    receive(runtime, "CHAT_MSG_GUILD", 2)
    assert(FindUI.text(widget(), "1"), "closing Guild should let the next line reach the badge")
  end)

  -- test_drag_and_reset_use_a_separate_position
  CompactRuntime.Run({ showGuildWidget = true }, function(runtime)
    local button = assert(widget())
    local _, _, _, _, y = button:GetPoint()
    local whisper = runtime.characterState.icon
    assert(y ~= (whisper.y or 0), "the initial circles should not overlap")
    button:GetScript("OnDragStart")(button)
    assert(button.moving, "the guild circle is movable")
    button:ClearAllPoints()
    button:SetPoint("CENTER", _G.UIParent, "CENTER", 109, -120)
    button:GetScript("OnDragStop")(button)
    assert(runtime.characterState.guildIcon.x == 109 and runtime.characterState.guildIcon.y == -120, "save the guild position")
    assert(runtime.characterState.icon == whisper and whisper.x ~= 109, "the whisper position stays intact")
    runtime.toggle()
    FindUI.click(runtime.window.resetIconButton)
    assert(select(5, button:GetPoint()) == y, "reset restores the separate guild position")
  end)

  -- test_guild_changes_update_the_hidden_window_without_showing_an_alts_count
  CompactRuntime.Run({ showGuildWidget = true }, function(runtime)
    local bootstrap = { runtime = runtime }
    receive(runtime, "CHAT_MSG_GUILD", 1)
    guildName = nil
    LifecycleHandlers.Handle(bootstrap, "PLAYER_GUILD_UPDATE", {}, "player")
    assert(not widget():IsShown(), "hide the widget after leaving the guild")
    guildName = "Raiders"
    LifecycleHandlers.Handle(bootstrap, "PLAYER_GUILD_UPDATE", {}, "player")
    assert(widget():IsShown() and not FindUI.text(widget(), "1"), "the old guild's number should disappear")
    FindUI.click(widget())
    assert(runtime.activeConversationKey == "guild::raiders", "open the new guild")
    assert(runtime.store.conversations["guild::knights"].unreadCount == 1, "other guild history stays unread")
    guildName = "Knights"
  end)

  -- test_switching_to_guild_skips_the_previous_group_and_keeps_settings_open
  CompactRuntime.Run({ showGuildWidget = true, compactLayout = false }, function(runtime)
    receive(runtime, "CHAT_MSG_PARTY", 1)
    runtime.toggle()
    local window = runtime.window
    window.setTabMode("groups")
    assert(window.selectConversation("party::me"))
    window.setTabMode("whispers")
    assert(window.selectConversation(CompactRuntime.OTHER))
    receive(runtime, "CHAT_MSG_PARTY", 2)
    assert(runtime.store.conversations["party::me"].unreadCount == 1)
    window.setOptionsVisible(true)
    FindUI.click(widget())
    assert(window.isConversationPaneShown() and runtime.activeConversationKey == "guild::knights", "go straight to Guild")
    assert(window.optionsPanel:IsShown(), "settings stay open in their own window")
    assert(runtime.store.conversations["party::me"].unreadCount == 1, "skip the last selected party chat")
  end)

  local function withWidgetSettings(check)
    CompactRuntime.Run({ showGuildWidget = true }, function(runtime)
      runtime.toggle()
      runtime.window.setOptionsVisible(true)
      FindUI.click(runtime.window.iconsTab)
      check(runtime.window.iconSettings.frame, assert(widget()), runtime)
    end)
  end

  -- test_guild_circle_follows_widget_size
  withWidgetSettings(function(panel, button)
    FindUI.slider(panel, "Icon Size"):SetValue(54)
    assert(button:GetWidth() == 54, "both widgets should resize")
  end)

  -- test_lock_prevents_guild_dragging
  withWidgetSettings(function(panel, button)
    FindUI.click(FindUI.toggle(panel, "Lock icon position"))
    assert(not button:IsMovable(), "locking the buttons should prevent dragging")
  end)

  -- test_hiding_the_badge_preserves_the_count
  withWidgetSettings(function(panel, button, runtime)
    receive(runtime, "CHAT_MSG_GUILD", 1)
    FindUI.click(FindUI.toggle(panel, "Show unread badge"))
    assert(not FindUI.text(button, "1"), "hide the guild badge")
    FindUI.click(FindUI.toggle(panel, "Show unread badge"))
    assert(FindUI.text(button, "1"), "restore the count without losing it")
  end)

  -- test_icon_mode_controls_both_circles
  withWidgetSettings(function(panel, button)
    local modes = FindUI.selectorButtons(panel, "Icon Mode")
    FindUI.click(modes[2])
    assert(not button:IsShown(), "minimap only hides both circles")
    FindUI.click(modes[3])
    assert(button:IsShown(), "both mode restores the guild circle")
  end)

  -- test_disabling_group_chats_hides_the_circle_without_forgetting_the_preference
  CompactRuntime.Run({ showGuildWidget = true }, function(runtime)
    runtime.toggle()
    runtime.window.setOptionsVisible(true)
    FindUI.click(runtime.window.chatsTab)
    local toggle = FindUI.toggle(runtime.window.chatsSettings.frame, "Show group chats")
    FindUI.click(toggle)
    assert(not widget():IsShown() and runtime.accountState.settings.showGuildWidget, "group visibility takes precedence")
    FindUI.click(toggle)
    assert(widget():IsShown(), "restoring groups brings the guild button back")
  end)

  -- test_shared_guild_position_leaves_character_and_whisper_positions_alone
  withWidgetSettings(function(panel, button, runtime)
    local toggle = FindUI.toggle(panel, "Same position on every character")
    local home = select(5, button:GetPoint())
    FindUI.click(toggle)
    button:GetScript("OnDragStart")(button)
    button:ClearAllPoints()
    button:SetPoint("CENTER", _G.UIParent, "CENTER", 95, 120)
    button:GetScript("OnDragStop")(button)
    assert(runtime.accountState.sharedGuildWidgetPosition.y == 120, "save a separate account position")
    assert(runtime.accountState.sharedWidgetPosition.y ~= 120, "keep the whisper position")
    FindUI.click(toggle)
    assert(select(5, button:GetPoint()) == home, "restore the character position")
    FindUI.click(toggle)
    assert(select(5, button:GetPoint()) == home, "enabling sharing seeds the account from this character")
  end)

  -- test_muted_guild_keeps_row_unread_and_mentions_break_through
  CompactRuntime.Run({ showGuildWidget = true }, function(runtime)
    FindUI.click(widget())
    CompactRuntime.FinishSlide(runtime)
    runtime.toggle()
    local guild = runtime.store.conversations["guild::knights"]
    guild.muted = true
    receive(runtime, "CHAT_MSG_GUILD", 1)
    assert(guild.unreadCount == 1 and not FindUI.text(widget(), "1"), "muted chat keeps unread in Groups")
    guild.hasUnreadMention = true
    receive(runtime, "CHAT_MSG_GUILD", 2)
    assert(FindUI.text(widget(), "2"), "unread mentions bypass mute like other badges")
  end)

  -- test_guild_is_unread_after_switching_to_a_tab_with_no_selection
  CompactRuntime.Run({ showGuildWidget = true, compactLayout = false }, function(runtime)
    FindUI.click(widget())
    runtime.window.setTabMode("whispers")
    receive(runtime, "CHAT_MSG_GUILD", 1)
    assert(FindUI.text(widget(), "1"), "an empty Whispers pane is not showing Guild")
    FindUI.click(widget())
    assert(not FindUI.text(widget(), "1"), "opening Guild again clears the count")
  end)

  -- test_shift_click_marks_only_the_current_guild_read_without_opening
  CompactRuntime.Run({ showGuildWidget = true }, function(runtime)
    receive(runtime, "CHAT_MSG_GUILD", 1)
    receive(runtime, "CHAT_MSG_OFFICER", 2)
    local saved = _G.IsShiftKeyDown
    rawset(_G, "IsShiftKeyDown", function()
      return true
    end)
    FindUI.click(widget())
    rawset(_G, "IsShiftKeyDown", saved)
    assert(not runtime.window, "Shift-click should leave the messenger closed")
    assert(not FindUI.text(widget(), "1") and runtime.store.conversations["guild::knights"].unreadCount == 0)
    assert(runtime.store.conversations["officer::me"].unreadCount == 1 and runtime.icon.badgeLabel.text == "2")
  end)

  -- test_guild_opens_from_its_own_button_and_returns_it_home
  for _, compact in ipairs({ true, false }) do
    CompactRuntime.Run({ showGuildWidget = true, compactLayout = compact }, function(runtime)
      local guild = assert(widget())
      local _, parent, _, x, y = guild:GetPoint()
      FindUI.click(guild)
      assert(not runtime.icon.isRiding(), "opening Guild should leave the whisper button at home")
      assert(select(2, guild:GetPoint()) ~= parent, "the guild circle docks on the window")
      runtime.toggle()
      local _, restored, _, homeX, homeY = guild:GetPoint()
      assert(restored == parent and homeX == x and homeY == y, "closing returns Guild to its own position")
      runtime.toggle()
      assert(runtime.icon.isRiding() and select(2, guild:GetPoint()) == parent, "the next normal open uses the whisper button")
    end)
  end

  -- test_the_animation_starts_at_guild_even_when_neither_button_docks
  CompactRuntime.Run({ showGuildWidget = true, iconDock = false, windowAnimation = true }, function(runtime)
    local rig = require("tests.helpers.grow_rig")
    runtime.ensureWindow()
    local window = runtime.window.frame
    local guild = assert(widget())
    rig.rect(window, 300, 100, 700, 800)
    rig.rect(runtime.icon.frame, 100, 300, 142, 342)
    rig.rect(guild, 800, 500, 842, 542)
    FindUI.click(guild)
    local ghost = rig.ghostOf(window)
    assert(rig.running(ghost), "the window should grow from the floating circle")
    local x, y = rig.center(ghost)
    assert(math.abs(x - 821) <= 1 and math.abs(y - 521) <= 1, "the animation begins at the centre of Guild")
    rig.tick(ghost, 1)
    FindUI.click(guild)
    assert(not runtime.isWindowVisible(), "clicking the same guild button closes its chat")
  end)

  -- test_my_own_guild_lines_do_not_add_to_the_badge
  CompactRuntime.Run({ showGuildWidget = true }, function(runtime)
    runtime.localPlayerGuid = "Player-1-JAINA"
    receive(runtime, "CHAT_MSG_GUILD", 1)
    local guild = runtime.store.conversations["guild::knights"]
    assert(#guild.messages == 1 and guild.unreadCount == 0 and not FindUI.text(widget(), "1"), "my message belongs in history only")
  end)

  -- test_opening_an_empty_guild_does_not_evict_a_whisper_at_capacity
  for _, compact in ipairs({ true, false }) do
    CompactRuntime.Run({ showGuildWidget = true, compactLayout = compact, maxConversations = 2 }, function(runtime)
      local saved = runtime.accountState.conversations
      local whisper = saved[CompactRuntime.KEY]
      whisper.lastActivityAt = os.time() - 60
      FindUI.click(widget())
      assert(saved[CompactRuntime.KEY] == whisper and whisper.unreadCount == 2, "opening Guild must keep the oldest whisper")
      runtime.toggle()
      FindUI.click(widget())
      assert(saved[CompactRuntime.KEY] == whisper, "retention on reopen must keep it too")
      runtime.store.lastRetentionSweepAt = runtime.now()
      receive(runtime, "CHAT_MSG_GUILD", 1)
      assert(saved[CompactRuntime.KEY] == nil and saved[CompactRuntime.OTHER], "the first real line enforces the limit")
    end)
  end

  rawset(_G, "GetGuildInfo", original)
end
