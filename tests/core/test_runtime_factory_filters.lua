local RuntimeFactory = require("WhisperMessenger.Core.Bootstrap.RuntimeFactory")

-- Loading the runtime backfills the filter lists, sweeps ignore entries that
-- expired while the player was offline, and starts an empty collapse index.
return function()
  local accountState = {
    conversations = {},
    filters = {
      ignored = {
        expired = { name = "Expired", addedAt = 0, expiresAt = 50, blocked = 0 },
        forever = { name = "Forever", addedAt = 0, blocked = 9 },
      },
      rules = { { words = { "wts" }, enabled = true, blocked = 4 } },
    },
  }
  local runtime = RuntimeFactory.CreateRuntimeState(accountState, { activeConversationKey = nil }, "testplayer", {
    now = function()
      return 100
    end,
  })

  assert(accountState.filters.ignored.expired == nil, "an entry that expired offline is swept at load")
  assert(accountState.filters.ignored.forever ~= nil, "a forever entry stays")
  assert(type(accountState.filters.rules) == "table", "missing keyword rules are backfilled")
  assert(accountState.filters.rules[2] ~= nil and accountState.filters.rules[2].presetId ~= nil, "preset rules are seeded at load")
  -- test_blocked_counts_reset_every_session
  assert(accountState.filters.ignored.forever.blocked == 0, "a saved player count never carries into a new session")
  assert(accountState.filters.rules[1].blocked == 0, "a saved rule count never carries into a new session")
  assert(type(runtime.collapseIndex) == "table" and next(runtime.collapseIndex) == nil, "the collapse index starts empty")

  local Store = require("WhisperMessenger.Model.ConversationStore")
  Store.EnsureConversation(runtime.store, "channel::testplayer::trade")
  runtime.collapseIndex["channel::testplayer::trade"] = {}
  Store.Remove(runtime.store, "channel::testplayer::trade")
  assert(runtime.collapseIndex["channel::testplayer::trade"] == nil, "a removed chat drops its collapse entries")

  local fresh = { conversations = {} }
  RuntimeFactory.CreateRuntimeState(fresh, { activeConversationKey = nil }, "testplayer", {})
  assert(type(fresh.filters) == "table" and type(fresh.filters.ignored) == "table", "old saved variables get filters")
  assert(type(fresh.settings) == "table" and type(fresh.settings.enabledChannels) == "table", "old saved variables get a channel picker")
  -- test_only_nearby_is_on_by_default
  assert(fresh.settings.enabledChannels.nearby == true, "Nearby is on until the player unticks it")
  fresh.settings.enabledChannels.nearby = nil
  assert(next(fresh.settings.enabledChannels) == nil, "no other channel is a chat until the player turns it on")

  local function channelsAfterLogin(enabledChannels)
    local account = { conversations = {}, settings = { enabledChannels = enabledChannels } }
    RuntimeFactory.CreateRuntimeState(account, { activeConversationKey = nil }, "testplayer", {})
    return account.settings.enabledChannels
  end

  -- test_nearby_joins_the_channels_already_ticked
  local ticked = channelsAfterLogin({ trade = true })
  assert(ticked.nearby == true, "an account that never decided gets Nearby")
  assert(ticked.trade == true, "Trade stays ticked")

  -- test_an_unticked_nearby_stays_off
  assert(channelsAfterLogin({ nearby = false }).nearby == false, "an unticked Nearby is not ticked again")

  -- test_hide_channels_from_default_chat_is_opt_in
  assert(fresh.settings.hideChannelsFromDefaultChat ~= true, "channel lines stay in game chat until the player opts in")
  local optedIn = { conversations = {}, settings = { hideChannelsFromDefaultChat = true } }
  RuntimeFactory.CreateRuntimeState(optedIn, { activeConversationKey = nil }, "testplayer", {})
  assert(optedIn.settings.hideChannelsFromDefaultChat == true, "a saved choice to hide channel lines stays")
end
