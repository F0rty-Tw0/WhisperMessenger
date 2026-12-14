local addonName, ns = ...
if type(ns) ~= "table" then
  ns = {}
end

local Identity = ns.Identity or require("WhisperMessenger.Model.Identity")
local CharacterMergeMap = ns.CharacterMergeMap or require("WhisperMessenger.Model.CharacterMergeMap")
local SecretValue = ns.SecretValue or require("WhisperMessenger.Util.SecretValue")

-- Closes the game's own temporary whisper tab for a conversation or for a
-- whisper line's sender, keeping the player's selected chat tab. The game
-- opens one per whisper partner when whispers pop out into new tabs; such a
-- frame has isTemporary, chatType WHISPER / BN_WHISPER and chatTarget = the
-- partner (character name, or the Battle.net account name for BN).
-- Player-made chat windows (not temporary) are never touched.
local GameWhisperTab = {}

local CHAT_TYPE_BY_CHANNEL = {
  WOW = "WHISPER",
  BN = "BN_WHISPER",
}

local WOW_KEY_PREFIX = "^wow::WOW::(.+)$"

-- Lowercased, same-realm realm dropped (the game's names may carry it,
-- WhisperMessenger's keys don't). nil for anything not comparable.
local function comparable(value)
  if SecretValue.Is(value) or type(value) ~= "string" or value == "" then
    return nil
  end
  local ok, lowered = pcall(string.lower, Identity.ShortName(value))
  if ok and type(lowered) == "string" then
    return lowered
  end
  return nil
end

local function battleNetAccountName(bnetAccountID)
  local bnetApi = _G.C_BattleNet
  if bnetAccountID == nil or type(bnetApi) ~= "table" or type(bnetApi.GetAccountInfoByID) ~= "function" then
    return nil
  end
  local ok, accountInfo = pcall(bnetApi.GetAccountInfoByID, bnetAccountID)
  return ok and type(accountInfo) == "table" and accountInfo.accountName or nil
end

local function targetsFor(conversationKey, conversation)
  local targets = {}
  local function add(value)
    local target = comparable(value)
    if target then
      targets[target] = true
    end
  end
  if conversation.channel == "BN" then
    add(battleNetAccountName(conversation.bnetAccountID))
    add(conversation.battleTag)
  elseif type(conversationKey) == "string" then
    add(string.match(conversationKey, WOW_KEY_PREFIX))
  end
  return targets
end

local function isOpenWhisperTab(frame, chatType)
  if type(frame) ~= "table" or SecretValue.Is(frame.chatType) then
    return false
  end
  return frame.isTemporary == true and frame.inUse ~= false and frame.chatType == chatType
end

-- The main dock's selected tab and the one selected before it, kept by a
-- post-hook on the game's tab selection (TrackDockSelection).
local dockSelection = { tracking = false }

local function isDocked(dock, frame)
  for _, docked in ipairs(type(dock.DOCKED_CHAT_FRAMES) == "table" and dock.DOCKED_CHAT_FRAMES or {}) do
    if docked == frame then
      return true
    end
  end
  return false
end

-- Closing the selected tab makes the game select its first docked tab. When
-- the closed tab was selected, the player goes back to the tab they had
-- before it, if that one is still docked.
local function closeKeepingSelection(close, frame)
  local dock = _G.GENERAL_CHAT_DOCK
  local wasSelected = type(dock) == "table" and dock.selected == frame
  local previous = dockSelection.previous
  pcall(close, frame)
  local selectFrame = _G.FCF_SelectDockFrame
  if not wasSelected or previous == nil or type(selectFrame) ~= "function" then
    return
  end
  if isDocked(dock, previous) then
    pcall(selectFrame, previous)
  end
end

-- A temporary tab gets lines while the game chat shows whispers (our
-- filters off), and the game moves that partner's older lines from the main
-- chat into it. Closing it would lose them.
local function holdsLines(frame)
  if type(frame.GetNumMessages) ~= "function" then
    return false
  end
  local ok, count = pcall(frame.GetNumMessages, frame)
  if not ok then
    return false
  end
  if SecretValue.Is(count) then
    return true
  end
  return type(count) == "number" and count > 0
end

-- keepLines: leave a tab that holds lines. A whisper line closes only a
-- blank tab; deleting the chat (the player asked) closes it either way.
local function closeTabs(chatType, targets, keepLines)
  local frameNames = _G.CHAT_FRAMES
  -- The game's own Close for whisper tabs is PopIn: it also lets the main
  -- chat show that player's whispers again. FCF_Close is the fallback.
  local close = _G.FCF_PopInWindow
  if type(close) ~= "function" then
    close = _G.FCF_Close
  end
  if type(frameNames) ~= "table" or type(close) ~= "function" then
    return
  end
  for _, frameName in ipairs(frameNames) do
    local frame = _G[frameName]
    if isOpenWhisperTab(frame, chatType) then
      local target = comparable(frame.chatTarget)
      if target and targets[target] and not (keepLines and holdsLines(frame)) then
        closeKeepingSelection(close, frame)
      end
    end
  end
end

-- Post-hooks the game's dock tab selection to remember the tab the player had
-- before the game selected a new whisper tab. Installs once.
function GameWhisperTab.TrackDockSelection()
  if dockSelection.tracking or type(_G.hooksecurefunc) ~= "function" or type(_G.FCFDock_SelectWindow) ~= "function" then
    return
  end
  local dock = _G.GENERAL_CHAT_DOCK
  dockSelection.current = type(dock) == "table" and dock.selected or nil
  dockSelection.tracking = pcall(_G.hooksecurefunc, "FCFDock_SelectWindow", function(selectedDock, frame)
    if selectedDock ~= _G.GENERAL_CHAT_DOCK or frame == dockSelection.current then
      return
    end
    dockSelection.previous = dockSelection.current
    dockSelection.current = frame
  end)
end

function GameWhisperTab.CloseFor(conversationKey, conversation)
  local chatType = type(conversation) == "table" and CHAT_TYPE_BY_CHANNEL[conversation.channel] or nil
  if chatType == nil then
    return
  end
  closeTabs(chatType, targetsFor(conversationKey, conversation))
end

-- Closes the game's blank temporary whisper tab a whisper line opened: the
-- game keys it by the line's chat type (WHISPER / BN_WHISPER) and sender name.
function GameWhisperTab.CloseForSender(chatType, sender)
  local target = comparable(sender)
  if target == nil then
    return
  end
  closeTabs(chatType, { [target] = true }, true)
end

-- The key of the conversation a game whisper tab belongs to, or nil. The tab's
-- chat type must match the conversation's channel, so a character tab "X"
-- never matches a Battle.net conversation whose account is called X. With
-- merges (optional), a character tab whose chat was merged gives the
-- Battle.net chat's key.
function GameWhisperTab.ConversationKeyFor(frame, conversations, merges)
  if type(frame) ~= "table" or type(conversations) ~= "table" then
    return nil
  end
  local target = comparable(frame.chatTarget)
  if target == nil then
    return nil
  end
  for conversationKey, conversation in pairs(conversations) do
    local chatType = type(conversation) == "table" and CHAT_TYPE_BY_CHANNEL[conversation.channel] or nil
    if chatType ~= nil and isOpenWhisperTab(frame, chatType) and targetsFor(conversationKey, conversation)[target] then
      return conversationKey
    end
  end
  if merges ~= nil and isOpenWhisperTab(frame, CHAT_TYPE_BY_CHANNEL.WOW) then
    return CharacterMergeMap.BnetKeyForName(merges, conversations, target)
  end
  return nil
end

ns.BootstrapWindowRuntimeGameWhisperTab = GameWhisperTab
return GameWhisperTab
