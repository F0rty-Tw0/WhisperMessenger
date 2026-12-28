local addonName, ns = ...
if type(ns) ~= "table" then
  ns = {}
end

local Competitive = ns.BootstrapLifecycleHandlersCompetitive or require("WhisperMessenger.Core.Bootstrap.LifecycleHandlers.Competitive")
local Presence = ns.BootstrapLifecycleHandlersPresence or require("WhisperMessenger.Core.Bootstrap.LifecycleHandlers.Presence")
local Logout = ns.BootstrapLifecycleHandlersLogout or require("WhisperMessenger.Core.Bootstrap.LifecycleHandlers.Logout")
local RestrictionState = ns.BootstrapLifecycleHandlersRestrictionState
  or require("WhisperMessenger.Core.Bootstrap.LifecycleHandlers.RestrictionState")
local GroupMembership = ns.BootstrapLifecycleHandlersGroupMembership or require("WhisperMessenger.Core.Bootstrap.LifecycleHandlers.GroupMembership")
local OnlineNotify = ns.BootstrapLifecycleHandlersOnlineNotify or require("WhisperMessenger.Core.Bootstrap.LifecycleHandlers.OnlineNotify")
local RelationshipRefresh = ns.BootstrapLifecycleHandlersRelationshipRefresh
  or require("WhisperMessenger.Core.Bootstrap.LifecycleHandlers.RelationshipRefresh")
local CurrentGroupChat = ns.CurrentGroupChat or require("WhisperMessenger.Core.CurrentGroupChat")
local ConversationKey = ns.GroupChatIngestConversationKey or require("WhisperMessenger.Core.Ingest.GroupChatIngest.ConversationKey")
local GuildPreview = ns.BootstrapWindowRuntimeGuildPreview or require("WhisperMessenger.Core.Bootstrap.WindowRuntime.GuildPreview")
local MessageReactions = ns.MessageReactions or require("WhisperMessenger.Model.MessageReactions")

local LifecycleHandlers = {}

function LifecycleHandlers.Handle(Bootstrap, event, deps, ...)
  -- Runs first and never consumes the event: the branches below return.
  RelationshipRefresh.handle(Bootstrap, event, ...)
  -- The guild name can arrive after the first guild lines of a login.
  if event == "PLAYER_GUILD_UPDATE" or event == "GUILD_ROSTER_UPDATE" or event == "PLAYER_ENTERING_WORLD" then
    local runtime = Bootstrap.runtime
    local moved = ConversationKey.RefreshGuild(runtime)
    -- Rebind the composer before another keystroke can write to the old key.
    if moved and runtime.isWindowVisible and runtime.isWindowVisible() then
      runtime.refreshWindow()
    end
    -- Joining, leaving or a late name changes the guild the icons show. Only
    -- then: roster updates are frequent. A redraw between the name and this
    -- event has noted the new guild already, but not its moved lines.
    local changed = GuildPreview.NoteLiveKey(runtime)
    if (changed or moved) and runtime.updateIconSurfaces then
      runtime.updateIconSurfaces()
    end
  end
  if event == "PLAYER_GUILD_UPDATE" then
    return true
  end

  if event == "ADDON_RESTRICTION_STATE_CHANGED" then
    local restrictionType, newState = ...
    return RestrictionState.handleAddonRestrictionStateChanged(Bootstrap, restrictionType, newState, deps)
  end

  if event == "BN_FRIEND_LIST_SIZE_CHANGED" or event == "BN_FRIEND_INFO_CHANGED" then
    -- The friend list may now know a character it did not know before (a
    -- friend added, the list loading late, a friend logging on to it), so
    -- characters it missed are looked up again.
    if Bootstrap.runtime then
      Bootstrap.runtime.characterMergeMisses = nil
    end
    return Presence.handleBNetFriendEvent(Bootstrap, deps)
  end

  if event == "FRIENDLIST_UPDATE" then
    return OnlineNotify.handleFriendListUpdate(Bootstrap)
  end

  if event == "BN_FRIEND_ACCOUNT_ONLINE" or event == "BN_FRIEND_ACCOUNT_OFFLINE" then
    local bnetAccountID = ...
    return OnlineNotify.handleBNetAccountEvent(Bootstrap, bnetAccountID, event == "BN_FRIEND_ACCOUNT_ONLINE")
  end

  if event == "PLAYER_LOGOUT" then
    if Bootstrap.runtime then
      MessageReactions.FlushControls(Bootstrap.runtime)
      ConversationKey.RefreshGuild(Bootstrap.runtime, true)
      MessageReactions.ClearTransient(Bootstrap.runtime)
    end
    -- Group chats (party, raid, instance) are persisted across /reload and
    -- logout so the user can keep recent history. Membership transitions
    -- are tracked separately via GROUP_ROSTER_UPDATE.
    return Logout.handlePlayerLogout(Bootstrap)
  end

  if event == "GROUP_FORMED" or event == "GROUP_JOINED" then
    local category, partyGUID = ...
    return GroupMembership.handleGroupJoined(Bootstrap, category, partyGUID)
  end

  if event == "GROUP_LEFT" then
    local category, partyGUID = ...
    return GroupMembership.handleGroupLeft(Bootstrap, category, partyGUID)
  end

  if event == "GROUP_ROSTER_UPDATE" then
    return GroupMembership.handleGroupRosterUpdate(Bootstrap)
  end

  if Competitive.handleChallengeModeEvent(Bootstrap, event) then
    return true
  end

  if Competitive.handleEncounterEvent(Bootstrap, event, deps) then
    return true
  end

  if event == "PLAYER_REGEN_DISABLED" then
    return Competitive.handleCombatStart(Bootstrap)
  end

  if event == "PLAYER_REGEN_ENABLED" then
    return Competitive.handleCombatEnd(Bootstrap, deps)
  end

  if event == "ZONE_CHANGED_NEW_AREA" then
    return Competitive.handleZoneChangedNewArea(Bootstrap, deps)
  end

  if event == "PLAYER_ENTERING_WORLD" then
    if CurrentGroupChat.Sync(Bootstrap.runtime) and Bootstrap.runtime.refreshWindow then
      Bootstrap.runtime.refreshWindow()
    end
    return Presence.handlePlayerEnteringWorld(Bootstrap, deps)
  end

  if event == "UPDATE_BINDINGS" or event == "HOUSE_EDITOR_MODE_CHANGED" then
    -- User remapped REPLY, or opened/closed the house editor (which needs R
    -- for "remove decor"). Re-run syncReplyKey so our override follows.
    if Bootstrap.runtime and Bootstrap.runtime.syncReplyKey then
      Bootstrap.runtime.syncReplyKey()
    end
    return true
  end

  if event == "GUILD_ROSTER_UPDATE" or event == "CLUB_MEMBER_UPDATED" or event == "CLUB_MEMBER_ADDED" or event == "CLUB_MEMBER_REMOVED" then
    return Presence.handlePresenceInvalidation(Bootstrap, deps)
  end

  return false
end

ns.BootstrapLifecycleHandlers = LifecycleHandlers
return LifecycleHandlers
