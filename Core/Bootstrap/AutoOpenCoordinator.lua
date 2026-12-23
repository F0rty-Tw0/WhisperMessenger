local addonName, ns = ...
if type(ns) ~= "table" then
  ns = {}
end

-- stylua: ignore start
local AutoOpenHooks = ns.BootstrapAutoOpenHooks or require("WhisperMessenger.Core.Bootstrap.AutoOpenHooks")
local Identity = ns.Identity or require("WhisperMessenger.Model.Identity")
local ConversationOps = ns.BootstrapAutoOpenConversationOps or require("WhisperMessenger.Core.Bootstrap.AutoOpenCoordinator.ConversationOps")
local Poller = ns.BootstrapAutoOpenPoller or require("WhisperMessenger.Core.Bootstrap.AutoOpenCoordinator.Poller")
local GameChatRead = ns.BootstrapGameChatRead or require("WhisperMessenger.Core.Bootstrap.GameChatRead")
local GameWhisperTab = ns.BootstrapWindowRuntimeGameWhisperTab or require("WhisperMessenger.Core.Bootstrap.WindowRuntime.GameWhisperTab")
local ConversationSelector = ns.BootstrapWindowRuntimeConversationSelector or require("WhisperMessenger.Core.Bootstrap.WindowRuntime.ConversationSelector")
local WhoLookup = ns.WhoLookup or require("WhisperMessenger.Transport.WhoLookup")
local RestrictedActions = ns.BootstrapRestrictedActions or require("WhisperMessenger.Core.Bootstrap.RestrictedActions")
-- stylua: ignore end

local AutoOpenCoordinator = {}

local function focusComposer(runtime)
  local window = runtime.window
  if not (window and window.composer and window.composer.input and window.composer.input.SetFocus) then
    return
  end

  local input = window.composer.input
  input:SetFocus()

  -- Reissue on the next frame: the synchronous SetFocus above races with
  -- OnShow → refreshWindow → strata promotion, any of which can steal
  -- focus before the frame has finished laying out. Reissuing once the
  -- layout settles makes the reply flow land on the input consistently.
  local timer = _G.C_Timer
  if type(timer) == "table" and type(timer.After) == "function" then
    timer.After(0, function()
      if input and input.SetFocus then
        input:SetFocus()
      end
    end)
  end
end

-- Another addon's preview card onClick is running: SendWho is blocked once
-- its code has run, so a whisper it starts asks nothing (its `who` asked first).
local function insideCardClick(runtime)
  local preview = runtime.externalPreview
  return preview ~= nil and preview.isRunningClick ~= nil and preview.isRunningClick() == true
end

function AutoOpenCoordinator.Attach(options)
  options = options or {}

  local runtime = options.runtime or {}
  local accountState = options.accountState or runtime.accountState or {}
  local windowRuntime = options.windowRuntime or {}
  local autoOpenHooksModule = options.AutoOpenHooks or AutoOpenHooks
  local identity = options.Identity or Identity
  local controller = {}

  local autoOpenHooks = autoOpenHooksModule.Create({
    getSettings = function()
      return accountState.settings
    end,
    isInCombat = options.isInCombat or function()
      return type(_G.InCombatLockdown) == "function" and _G.InCombatLockdown()
    end,
    isCompetitive = function()
      return runtime.isCompetitiveContent()
    end,
    ensureWindow = runtime.ensureWindow,
    setWindowVisible = runtime.setWindowVisible,
    selectConversation = windowRuntime.selectConversation,
    focusComposer = function()
      focusComposer(runtime)
    end,
    findConversationKeyByName = function(name)
      return ConversationOps.findConversationKeyByName(runtime, name)
    end,
    buildConversationKeyFromName = function(name)
      return ConversationOps.buildConversationKeyFromName(runtime, identity, name)
    end,
    ensureConversation = function(conversationKey, displayName)
      return ConversationOps.ensureConversation(runtime, conversationKey, displayName)
    end,
    markRead = function(conversationKey)
      return GameChatRead.Mark(runtime, conversationKey)
    end,
    -- Quiet /who for a whisper the player started with a click or key press.
    askWho = function(conversationKey)
      if not insideCardClick(runtime) then
        pcall(WhoLookup.TryFor, runtime, conversationKey)
      end
    end,
    askWhoForName = function(playerName, conversationKey)
      if not insideCardClick(runtime) then
        pcall(WhoLookup.TryForName, runtime, playerName, conversationKey)
      end
    end,
    getLastReplyKey = function()
      return runtime.lastIncomingWhisperKey
    end,
    isWindowVisible = function()
      return windowRuntime.isWindowVisible and windowRuntime.isWindowVisible() or false
    end,
    getActiveConversationKey = function()
      return runtime.activeConversationKey
    end,
    -- Quiet: the hook selects the whisper's chat itself right after.
    uncoverChat = function()
      local window = runtime.window
      if window and window.hidePanel then
        window.hidePanel(true)
      end
    end,
    showTabFor = function(conversationKey)
      ConversationSelector.ShowTabFor(runtime, runtime.window, conversationKey)
    end,
  })

  runtime.onAutoOpen = autoOpenHooks.onIncomingWhisper
  runtime.onAutoOpenOutgoing = autoOpenHooks.onOutgoingWhisper
  runtime.autoOpenHooks = autoOpenHooks

  function controller.installPoller()
    local isSuspended = options.isSuspended or RestrictedActions.IsSuspended
    GameChatRead.InstallTabHook(runtime, isSuspended)
    GameWhisperTab.TrackDockSelection()
    return Poller.Install(runtime, autoOpenHooks, {
      identity = identity,
      isSuspended = isSuspended,
      isInCombat = options.isInCombat or function()
        return type(_G.InCombatLockdown) == "function" and _G.InCombatLockdown()
      end,
      isWindowVisible = options.isWindowVisible or function()
        return windowRuntime.isWindowVisible and windowRuntime.isWindowVisible() or false
      end,
      getNumChatWindows = options.getNumChatWindows or function()
        return _G.NUM_CHAT_WINDOWS or 10
      end,
      getEditBox = options.getEditBox or function(index)
        return _G["ChatFrame" .. index .. "EditBox"]
      end,
      bnetApi = options.bnetApi or _G.C_BattleNet,
      getNumFriends = options.BNGetNumFriends or (type(_G.BNGetNumFriends) == "function" and _G.BNGetNumFriends or function()
        return 0, 0
      end),
      deactivateChat = options.ChatEdit_DeactivateChat or _G.ChatEdit_DeactivateChat,
    })
  end

  function controller.installDeferredPoller()
    local timer = options.C_Timer or _G.C_Timer
    if not runtime.autoOpenHooks or type(timer) ~= "table" or type(timer.After) ~= "function" then
      return
    end

    timer.After(0, function()
      controller.installPoller()
    end)
  end

  runtime.autoOpenCoordinator = controller

  return controller
end

ns.BootstrapAutoOpenCoordinator = AutoOpenCoordinator
return AutoOpenCoordinator
