local SettingsHandler = require("WhisperMessenger.Core.Bootstrap.WindowRuntime.SettingsHandler")
local Localization = require("WhisperMessenger.Locale.Localization")
local Store = require("WhisperMessenger.Model.ConversationStore")

-- Picking channels on the Chats page persists the new table and refreshes
-- the window so channel chats appear or disappear right away. Channel and
-- filter changes resync the game-chat filters.
return function()
  -- test_enabled_channels_change_refreshes_the_window
  do
    local refreshes = 0
    local runtime = {
      store = { config = {} },
      refreshWindow = function()
        refreshes = refreshes + 1
      end,
    }
    local settings = {}
    local nextChannels = { trade = true }
    SettingsHandler.Create({ runtime = runtime, accountSettings = settings })("enabledChannels", nextChannels)
    assert(settings.enabledChannels == nextChannels, "setting persisted")
    assert(refreshes == 1, "window refreshed once, got " .. refreshes)
  end

  local function syncCounter()
    local counter = { syncs = 0 }
    counter.runtime = {
      store = { config = {} },
      syncChatFilters = function()
        counter.syncs = counter.syncs + 1
      end,
    }
    return counter
  end

  -- test_hide_channels_change_resyncs_chat_filters
  do
    local counter = syncCounter()
    SettingsHandler.Create({ runtime = counter.runtime, accountSettings = {} })("hideChannelsFromDefaultChat", false)
    assert(counter.syncs == 1, "chat filters resynced once, got " .. counter.syncs)
  end

  -- test_enabled_channels_change_resyncs_chat_filters
  do
    local counter = syncCounter()
    SettingsHandler.Create({ runtime = counter.runtime, accountSettings = {} })("enabledChannels", { trade = true })
    assert(counter.syncs == 1, "chat filters resynced once, got " .. counter.syncs)
  end

  -- test_filters_change_resyncs_without_saving_a_setting
  do
    local counter = syncCounter()
    local settings = {}
    SettingsHandler.Create({ runtime = counter.runtime, accountSettings = settings })("filters")
    assert(counter.syncs == 1, "chat filters resynced once, got " .. counter.syncs)
    assert(settings.filters == nil, "the ignore list and rules are not a setting")
  end

  -- test_filters_change_refreshes_the_window
  do
    local refreshes = 0
    local runtime = {
      store = { config = {} },
      refreshWindow = function()
        refreshes = refreshes + 1
      end,
    }
    SettingsHandler.Create({ runtime = runtime, accountSettings = {} })("filters")
    assert(refreshes == 1, "window refreshed so the header shows the block state, got " .. refreshes)
  end

  -- Applies one setting and returns the Nearby name the refresh then drew.
  local function nearbyNameAtRefresh(settings, key, value)
    local drawn
    local runtime = {
      localProfileId = "arthas-area52",
      store = Store.New({}),
      accountState = { settings = settings },
    }
    runtime.refreshWindow = function()
      local row = runtime.store.conversations["channel::arthas-area52::nearby"]
      drawn = row and row.displayName
    end
    SettingsHandler.Create({ runtime = runtime, accountSettings = settings })(key, value)
    return drawn
  end

  -- test_ticking_nearby_adds_its_row_before_the_refresh
  do
    Localization.Configure({ language = "enUS" })
    local drawn = nearbyNameAtRefresh({}, "enabledChannels", { nearby = true })
    assert(drawn == "Nearby", "row drawn at the refresh, got " .. tostring(drawn))
  end

  -- test_a_language_change_renames_nearby_before_the_refresh
  do
    local drawn = nearbyNameAtRefresh({ enabledChannels = { nearby = true } }, "interfaceLanguage", "deDE")
    Localization.Configure({ language = "enUS" })
    assert(drawn == "In der Nähe", "German name drawn at the refresh, got " .. tostring(drawn))
  end

  -- test_ticking_channels_refreshes_the_nearby_events
  do
    local tickedAtRefresh
    local settings = {}
    local runtime = {
      store = { config = {} },
      nearbyEvents = {
        Refresh = function()
          tickedAtRefresh = settings.enabledChannels and settings.enabledChannels.nearby
        end,
      },
    }
    SettingsHandler.Create({ runtime = runtime, accountSettings = settings })("enabledChannels", { nearby = true })
    assert(tickedAtRefresh == true, "events follow the new tick, got " .. tostring(tickedAtRefresh))
  end
end
