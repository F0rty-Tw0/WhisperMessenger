local SettingsHandler = require("WhisperMessenger.Core.Bootstrap.WindowRuntime.SettingsHandler")
local WindowScale = require("WhisperMessenger.UI.MessengerWindow.WindowScale")

local function makeRuntime()
  local calls = {
    setTabMode = {},
    refreshTabToggleVisibility = 0,
    refreshWindow = 0,
    refreshTheme = 0,
    syncChatFilters = 0,
    syncReplyKey = 0,
  }
  local runtime = {
    store = { config = {} },
    window = {
      getTabMode = function()
        return "groups"
      end,
      setTabMode = function(mode)
        table.insert(calls.setTabMode, mode)
      end,
      refreshTabToggleVisibility = function()
        calls.refreshTabToggleVisibility = calls.refreshTabToggleVisibility + 1
      end,
      refreshTheme = function()
        calls.refreshTheme = calls.refreshTheme + 1
      end,
    },
    refreshWindow = function()
      calls.refreshWindow = calls.refreshWindow + 1
    end,
    syncChatFilters = function()
      calls.syncChatFilters = calls.syncChatFilters + 1
    end,
    syncReplyKey = function()
      calls.syncReplyKey = calls.syncReplyKey + 1
    end,
  }
  return runtime, calls
end

local function makeFonts()
  local log = {}
  return {
    SetMode = function(mode)
      log[#log + 1] = { "mode", mode }
    end,
    SetFontSize = function(size)
      log[#log + 1] = { "fontSize", size }
    end,
    SetOutline = function(outline)
      log[#log + 1] = { "outline", outline }
    end,
    SetFontColor = function(color)
      log[#log + 1] = { "fontColor", color }
    end,
    SetLanguage = function(language)
      log[#log + 1] = { "language", language }
    end,
  },
    log
end

local function makeIcon()
  local state = {
    unreadCount = nil,
    appliedSize = nil,
    refreshDesaturationCalls = 0,
    refreshThemeCalls = 0,
    refreshLockGlyphCalls = 0,
    refreshTransparencyCalls = 0,
    appliedPreviewPosition = nil,
  }
  return {
    setUnreadCount = function(count)
      state.unreadCount = count
    end,
    applyIconSize = function(size)
      state.appliedSize = size
    end,
    refreshDesaturation = function()
      state.refreshDesaturationCalls = state.refreshDesaturationCalls + 1
    end,
    refreshTheme = function()
      state.refreshThemeCalls = state.refreshThemeCalls + 1
    end,
    refreshLockGlyph = function()
      state.refreshLockGlyphCalls = state.refreshLockGlyphCalls + 1
    end,
    refreshTransparency = function()
      state.refreshTransparencyCalls = state.refreshTransparencyCalls + 1
    end,
    applyPreviewPosition = function(position)
      state.appliedPreviewPosition = position
    end,
  },
    state
end

return function()
  -- showGroupChats=false moves the Groups tab to Whispers and refreshes visibility.
  do
    local runtime, calls = makeRuntime()
    local accountSettings = { showGroupChats = true }
    local onChange = SettingsHandler.Create({ runtime = runtime, accountSettings = accountSettings })

    onChange("showGroupChats", false)

    assert(accountSettings.showGroupChats == false, "showGroupChats persisted as false")
    assert(#calls.setTabMode == 1 and calls.setTabMode[1] == "whispers", "setTabMode forced to whispers")
    assert(calls.refreshTabToggleVisibility == 1, "tab toggle visibility refreshed once")
    assert(calls.refreshWindow == 1, "window refreshed once")
  end

  -- showGroupChats=true preserves the user's last tab mode.
  do
    local runtime, calls = makeRuntime()
    local accountSettings = { showGroupChats = false }
    local onChange = SettingsHandler.Create({ runtime = runtime, accountSettings = accountSettings })

    onChange("showGroupChats", true)

    assert(accountSettings.showGroupChats == true, "showGroupChats persisted as true")
    assert(#calls.setTabMode == 0, "tab mode preserved when re-enabling")
    assert(calls.refreshTabToggleVisibility == 1, "visibility still refreshed")
  end

  -- showGroupChats handles a missing window without crashing (icon-before-window bootstrap).
  do
    local calls = { refreshWindow = 0 }
    local runtime = {
      store = { config = {} },
      window = nil,
      refreshWindow = function()
        calls.refreshWindow = calls.refreshWindow + 1
      end,
    }
    local accountSettings = {}
    local onChange = SettingsHandler.Create({ runtime = runtime, accountSettings = accountSettings })

    local ok = pcall(onChange, "showGroupChats", false)
    assert(ok, "must not crash when runtime.window is nil")
    assert(accountSettings.showGroupChats == false, "setting still persists")
    assert(calls.refreshWindow == 1, "refreshWindow still fires")
  end

  -- Unrelated keys never touch the tab toggle.
  do
    local runtime, calls = makeRuntime()
    local accountSettings = {}
    local onChange = SettingsHandler.Create({ runtime = runtime, accountSettings = accountSettings })

    onChange("dimWhenMoving", true)

    assert(#calls.setTabMode == 0, "no tab change for unrelated key")
    assert(calls.refreshTabToggleVisibility == 0, "no toggle refresh for unrelated key")
  end

  -- Window scale normalizes and persists before one live handoff. It remains
  -- account-only and does not rebuild window data.
  do
    local events = {}
    local accountValues = {}
    local accountSettings = setmetatable({}, {
      __index = accountValues,
      __newindex = function(_, key, value)
        accountValues[key] = value
        if key == "windowScale" then
          events[#events + 1] = "persist"
        end
      end,
    })
    local calls = { normalize = 0, scale = 0, data = 0 }
    local runtime = {
      store = { config = { windowScale = "store-sentinel" } },
      window = {
        setScale = function(value)
          calls.scale = calls.scale + 1
          events[#events + 1] = "scale"
          assert(value == 1.25, "setScale receives normalized windowScale")
          assert(accountSettings.windowScale == 1.25, "windowScale persists before setScale")
        end,
      },
      refreshWindow = function()
        calls.data = calls.data + 1
      end,
    }
    local onChange = SettingsHandler.Create({
      runtime = runtime,
      accountSettings = accountSettings,
      windowScale = {
        Normalize = function(value)
          calls.normalize = calls.normalize + 1
          assert(value == 1.274, "normalizer receives requested value")
          return 1.25
        end,
      },
    })

    onChange("windowScale", 1.274)

    assert(accountSettings.windowScale == 1.25, "normalized windowScale persists")
    assert(runtime.store.config.windowScale == "store-sentinel", "windowScale must not write Store config")
    assert(table.concat(events, ",") == "persist,scale", "windowScale persists before live scaling")
    assert(calls.normalize == 1 and calls.scale == 1, "windowScale normalizes and applies exactly once")
    assert(calls.data == 0, "windowScale must not refresh window data")
  end

  -- Invalid scale falls back safely before the lazy messenger window exists.
  do
    local calls = { data = 0 }
    local runtime = {
      store = { config = {} },
      window = nil,
      refreshWindow = function()
        calls.data = calls.data + 1
      end,
    }
    local accountSettings = {}
    local onChange = SettingsHandler.Create({
      runtime = runtime,
      accountSettings = accountSettings,
      windowScale = WindowScale,
    })

    local changed, changeErr = pcall(onChange, "windowScale", "invalid")

    assert(changed, "windowScale must not crash without a messenger window: " .. tostring(changeErr))
    assert(accountSettings.windowScale == 1.00, "invalid windowScale persists default fallback")
    assert(runtime.store.config.windowScale == nil, "invalid windowScale remains account-only")
    assert(calls.data == 0, "lazy windowScale change must not refresh data")
  end

  -- fontFamily / fontSize / fontOutline / fontColor each route to the right Fonts API
  -- and refresh the window so live transcripts re-render.
  do
    local runtime, calls = makeRuntime()
    local fonts, fontLog = makeFonts()
    local accountSettings = {}
    local onChange = SettingsHandler.Create({ runtime = runtime, accountSettings = accountSettings, fonts = fonts })

    onChange("fontFamily", "system")
    onChange("fontSize", 16)
    onChange("fontOutline", "OUTLINE")
    onChange("fontColor", "gold")

    assert(accountSettings.fontFamily == "system", "fontFamily persists")
    assert(accountSettings.fontSize == 16, "fontSize persists")
    assert(accountSettings.fontOutline == "OUTLINE", "fontOutline persists")
    assert(accountSettings.fontColor == "gold", "fontColor persists")
    assert(fontLog[1][1] == "mode" and fontLog[1][2] == "system", "fontFamily routes to Fonts.SetMode")
    assert(fontLog[2][1] == "fontSize" and fontLog[2][2] == 16, "fontSize routes to Fonts.SetFontSize")
    assert(fontLog[3][1] == "outline" and fontLog[3][2] == "OUTLINE", "fontOutline routes to Fonts.SetOutline")
    assert(fontLog[4][1] == "fontColor" and fontLog[4][2] == "gold", "fontColor routes to Fonts.SetFontColor")
    assert(calls.refreshWindow == 4, "each font key refreshes the window once")
  end

  -- Valid themePreset persists the resolved key, refreshes static chrome, and refreshes the window.
  do
    local runtime, calls = makeRuntime()
    local accountSettings = {}
    local theme = {
      DEFAULT_PRESET = "wow_default",
      ResolvePreset = function(key)
        return key, true
      end,
    }
    local onChange = SettingsHandler.Create({ runtime = runtime, accountSettings = accountSettings, theme = theme })

    onChange("themePreset", "elvui_dark")

    assert(accountSettings.themePreset == "elvui_dark", "valid preset persists")
    assert(calls.refreshTheme == 1, "static chrome refreshes once")
    assert(calls.refreshWindow == 1, "window refreshes once")
  end

  -- Invalid themePreset falls back to the default and persists the fallback key.
  do
    local runtime, calls = makeRuntime()
    local accountSettings = {}
    local theme = {
      DEFAULT_PRESET = "wow_default",
      ResolvePreset = function(key)
        if key == "unknown_preset" then
          return "wow_default", true
        end
        return key, true
      end,
    }
    local onChange = SettingsHandler.Create({ runtime = runtime, accountSettings = accountSettings, theme = theme })

    onChange("themePreset", "unknown_preset")

    assert(accountSettings.themePreset == "wow_default", "invalid preset falls back and persists default")
    assert(calls.refreshTheme == 1, "fallback still refreshes static chrome")
    assert(calls.refreshWindow == 1, "fallback still refreshes the window")
  end

  -- iconSize forwards to icon.applyIconSize.
  do
    local runtime = makeRuntime()
    local icon, iconState = makeIcon()
    local accountSettings = {}
    local onChange = SettingsHandler.Create({
      runtime = runtime,
      accountSettings = accountSettings,
      getIcon = function()
        return icon
      end,
    })

    onChange("iconSize", 48)

    assert(accountSettings.iconSize == 48, "iconSize persists")
    assert(iconState.appliedSize == 48, "icon.applyIconSize received the new size")
  end

  -- iconDesaturated forwards to icon.refreshDesaturation.
  do
    local runtime = makeRuntime()
    local icon, iconState = makeIcon()
    local accountSettings = {}
    local onChange = SettingsHandler.Create({
      runtime = runtime,
      accountSettings = accountSettings,
      getIcon = function()
        return icon
      end,
    })

    onChange("iconDesaturated", true)

    assert(accountSettings.iconDesaturated == true, "iconDesaturated persists")
    assert(iconState.refreshDesaturationCalls == 1, "icon.refreshDesaturation called once")
  end

  -- widgetShape persists and repaints the widget live, no reload.
  do
    local icon, iconState = makeIcon()
    local accountSettings = {}
    local onChange = SettingsHandler.Create({
      runtime = makeRuntime(),
      accountSettings = accountSettings,
      getIcon = function()
        return icon
      end,
    })
    onChange("widgetShape", "square")
    assert(accountSettings.widgetShape == "square", "widgetShape persists")
    assert(iconState.refreshThemeCalls == 1, "icon.refreshTheme called once, got " .. iconState.refreshThemeCalls)
  end

  -- widget transparency persists and refreshes the widget idle alpha.
  do
    local runtime = makeRuntime()
    local icon, iconState = makeIcon()
    local accountSettings = {}
    local onChange = SettingsHandler.Create({
      runtime = runtime,
      accountSettings = accountSettings,
      getIcon = function()
        return icon
      end,
    })

    onChange("widgetTransparency", 0.4)

    assert(accountSettings.widgetTransparency == 0.4, "widgetTransparency persists")
    assert(iconState.refreshTransparencyCalls == 1, "icon.refreshTransparency called once")
  end

  -- Legacy transparentWidget changes no longer refresh widget alpha.
  do
    local runtime = makeRuntime()
    local icon, iconState = makeIcon()
    local accountSettings = {}
    local onChange = SettingsHandler.Create({
      runtime = runtime,
      accountSettings = accountSettings,
      getIcon = function()
        return icon
      end,
    })

    onChange("transparentWidget", true)

    assert(iconState.refreshTransparencyCalls == 0, "transparentWidget should not refresh transparency")
  end

  -- lockToggleIcon forwards to icon.refreshLockGlyph so the padlock indicator
  -- and the SetMovable state stay in sync with the persisted setting.
  do
    local runtime = makeRuntime()
    local icon, iconState = makeIcon()
    local accountSettings = {}
    local onChange = SettingsHandler.Create({
      runtime = runtime,
      accountSettings = accountSettings,
      getIcon = function()
        return icon
      end,
    })

    onChange("lockToggleIcon", true)

    assert(accountSettings.lockToggleIcon == true, "lockToggleIcon persists")
    assert(iconState.refreshLockGlyphCalls == 1, "icon.refreshLockGlyph called once on lock")

    onChange("lockToggleIcon", false)
    assert(accountSettings.lockToggleIcon == false, "lockToggleIcon persists when toggled off")
    assert(iconState.refreshLockGlyphCalls == 2, "icon.refreshLockGlyph called again on unlock")
  end

  -- widgetPreviewPosition forwards to icon.applyPreviewPosition.
  do
    local runtime = makeRuntime()
    local icon, iconState = makeIcon()
    local accountSettings = {}
    local onChange = SettingsHandler.Create({
      runtime = runtime,
      accountSettings = accountSettings,
      getIcon = function()
        return icon
      end,
    })

    onChange("widgetPreviewPosition", "left")

    assert(accountSettings.widgetPreviewPosition == "left", "widgetPreviewPosition persists")
    assert(iconState.appliedPreviewPosition == "left", "icon.applyPreviewPosition received new value")
  end

  -- showUnreadBadge / badgePulse rebuild contacts and feed BOTH icons the same
  -- sum: only chats that count on the icons (countsOnIcons) are in it.
  do
    local runtime = makeRuntime()
    local icon, iconState = makeIcon()
    local minimapUnread
    local minimap = {
      setUnreadCount = function(count)
        minimapUnread = count
      end,
    }
    local accountSettings = {}
    local builtContacts = {
      { unreadCount = 2, countsOnIcons = true },
      { unreadCount = 5, countsOnIcons = true },
      { channel = "PARTY", unreadCount = 10 },
    }
    local builds = 0
    local onChange = SettingsHandler.Create({
      runtime = runtime,
      accountSettings = accountSettings,
      getIcon = function()
        return icon
      end,
      getMinimapIcon = function()
        return minimap
      end,
      buildContacts = function()
        builds = builds + 1
        return builtContacts
      end,
    })

    onChange("showUnreadBadge", true)
    assert(builds == 1, "showUnreadBadge rebuilt contacts once")
    assert(iconState.unreadCount == 7, "the party chat is not on the icons; got: " .. tostring(iconState.unreadCount))
    assert(minimapUnread == 7, "minimap icon received the same sum; got: " .. tostring(minimapUnread))

    onChange("badgePulse", false)
    assert(builds == 2, "badgePulse rebuilt contacts again")

    builtContacts[3].countsOnIcons = true
    onChange("showUnreadBadge", true)
    assert(iconState.unreadCount == 17, "the party chat now counts on the widget; got: " .. tostring(iconState.unreadCount))
    assert(minimapUnread == 17, "and on the minimap icon; got: " .. tostring(minimapUnread))
  end

  -- The minimap badge resyncs even when no widget icon exists.
  do
    local runtime = makeRuntime()
    local minimapUnread
    local minimap = {
      setUnreadCount = function(count)
        minimapUnread = count
      end,
    }
    local onChange = SettingsHandler.Create({
      runtime = runtime,
      accountSettings = {},
      getMinimapIcon = function()
        return minimap
      end,
      buildContacts = function()
        return { { unreadCount = 3, countsOnIcons = true } }
      end,
    })

    onChange("showUnreadBadge", false)
    assert(minimapUnread == 3, "minimap badge resyncs without a widget icon; got: " .. tostring(minimapUnread))
  end

  -- shareWidgetPosition invokes its transition callback after persistence.
  do
    local runtime = makeRuntime()
    local accountSettings = {}
    local callbackEnabled
    local persistedDuringCallback
    local onChange = SettingsHandler.Create({
      runtime = runtime,
      accountSettings = accountSettings,
      onShareWidgetPositionChanged = function(enabled)
        callbackEnabled = enabled
        persistedDuringCallback = accountSettings.shareWidgetPosition
      end,
    })

    onChange("shareWidgetPosition", true)

    assert(callbackEnabled == true, "shareWidgetPosition should invoke the enabled transition callback")
    assert(persistedDuringCallback == true, "shareWidgetPosition should persist before invoking its transition callback")
  end

  -- iconMode persists and applies icon visibility via applyIconMode.
  do
    local runtime = makeRuntime()
    local accountSettings = {}
    local applied = 0
    local onChange = SettingsHandler.Create({
      runtime = runtime,
      accountSettings = accountSettings,
      applyIconMode = function()
        applied = applied + 1
      end,
    })

    onChange("iconMode", "minimap")
    assert(accountSettings.iconMode == "minimap", "iconMode persists")
    assert(applied == 1, "iconMode change applies icon visibility")

    onChange("iconSize", 48)
    assert(applied == 1, "unrelated keys do not re-apply icon visibility")
  end

  -- hideMessagePreview / showWidgetMessagePreview persist and refresh the window.
  do
    local runtime, calls = makeRuntime()
    local accountSettings = {}
    local onChange = SettingsHandler.Create({ runtime = runtime, accountSettings = accountSettings })

    onChange("hideMessagePreview", true)
    onChange("showWidgetMessagePreview", false)

    assert(accountSettings.hideMessagePreview == true, "hideMessagePreview persists")
    assert(accountSettings.showWidgetMessagePreview == false, "showWidgetMessagePreview persists")
    assert(calls.refreshWindow == 2, "each preview-related key refreshed the window")
  end

  -- timeFormat / timeSource forward to TimeFormat.Configure.
  do
    local runtime = makeRuntime()
    local configCalls = {}
    local timeFormat = {
      Configure = function(opts)
        configCalls[#configCalls + 1] = opts
      end,
    }
    local accountSettings = {}
    local onChange = SettingsHandler.Create({ runtime = runtime, accountSettings = accountSettings, timeFormat = timeFormat })

    onChange("timeFormat", "24h")
    onChange("timeSource", "server")

    assert(accountSettings.timeFormat == "24h", "timeFormat persists")
    assert(accountSettings.timeSource == "server", "timeSource persists")
    assert(configCalls[1].timeFormat == "24h", "TimeFormat.Configure received timeFormat")
    assert(configCalls[2].timeSource == "server", "TimeFormat.Configure received timeSource")
  end

  -- interfaceLanguage configures localization, persists, and refreshes the window.
  do
    local runtime, calls = makeRuntime()
    local configCalls = {}
    local refreshLanguageCalls = {}
    runtime.window.refreshLanguage = function(language)
      refreshLanguageCalls[#refreshLanguageCalls + 1] = language
    end
    local localization = {
      Configure = function(opts)
        configCalls[#configCalls + 1] = opts
      end,
    }
    local fonts, fontLog = makeFonts()
    local accountSettings = {}
    local onChange = SettingsHandler.Create({
      runtime = runtime,
      accountSettings = accountSettings,
      localization = localization,
      fonts = fonts,
    })

    onChange("interfaceLanguage", "ruRU")

    assert(accountSettings.interfaceLanguage == "ruRU", "interfaceLanguage persists")
    assert(configCalls[1].language == "ruRU", "Localization.Configure received interfaceLanguage")
    -- Regression: Korean / Chinese require a CJK-capable font path. The
    -- handler must propagate the language to Fonts so the swap happens
    -- before the upcoming refresh paints text in the new locale.
    assert(fontLog[1] and fontLog[1][1] == "language" and fontLog[1][2] == "ruRU", "interfaceLanguage routes to Fonts.SetLanguage")
    assert(calls.refreshWindow == 1, "interfaceLanguage refreshes the window once")
    -- Regression: the language must propagate as an argument so the
    -- General settings panel keeps the user's selection. Calling
    -- refreshLanguage with no argument resets GeneralSettings' internal
    -- interfaceLanguage to the "auto" default, which deselects the user's
    -- choice in the selector and rebuilds option labels via auto-detect.
    assert(#refreshLanguageCalls == 1, "refreshLanguage fired exactly once")
    assert(refreshLanguageCalls[1] == "ruRU", "refreshLanguage must receive the new language; got: " .. tostring(refreshLanguageCalls[1]))
  end

  -- hideFromDefaultChat triggers chat filter and reply-key sync.
  do
    local runtime, calls = makeRuntime()
    local accountSettings = {}
    local onChange = SettingsHandler.Create({ runtime = runtime, accountSettings = accountSettings })

    onChange("hideFromDefaultChat", true)

    assert(accountSettings.hideFromDefaultChat == true, "setting persists")
    assert(calls.syncChatFilters == 1, "syncChatFilters fired")
    assert(calls.syncReplyKey == 1, "syncReplyKey fired")
  end

  -- Retention setting changes apply their lower bounds. Clearing the selection
  -- needs the real runtime: test_settings_handler_retention_selection.lua.
  do
    local runtime, calls = makeRuntime()
    runtime.now = function()
      return 10000
    end
    runtime.store.config = {
      maxMessagesPerConversation = 3,
      maxConversations = 3,
      messageMaxAge = 7200,
      conversationMaxAge = 7200,
    }
    runtime.store.conversations = {
      ["key::stale"] = { messages = {}, lastActivityAt = 1 },
      ["key::pinned"] = {
        pinned = true,
        messages = {
          { id = "1", sentAt = 1 },
          { id = "2", sentAt = 2 },
          { id = "3", sentAt = 3 },
        },
        lastActivityAt = 1,
      },
    }
    local onChange = SettingsHandler.Create({ runtime = runtime, accountSettings = {} })

    onChange("messageMaxAge", 3600)
    assert(runtime.store.conversations["key::stale"] == nil, "lower age limit must remove stale unpinned conversation")
    assert(#runtime.store.conversations["key::pinned"].messages == 3, "pinned history must remain age-exempt")
    assert(calls.refreshWindow == 1, "retention change refreshes the visible state once")

    onChange("maxMessagesPerConversation", 2)
    assert(#runtime.store.conversations["key::pinned"].messages == 2, "lower message limit must trim pinned conversation immediately")
    assert(calls.refreshWindow == 2, "each committed retention change refreshes once")

    runtime.store.conversations["key::other"] = { messages = {}, lastActivityAt = 9999 }
    onChange("maxConversations", 1)
    assert(runtime.store.conversations["key::other"] == nil, "lower contact limit must prune eligible conversation immediately")
    assert(calls.refreshWindow == 3, "each committed retention setting refreshes once")
  end

  -- messageMaxAge mirrors into store.config.conversationMaxAge.
  do
    local runtime = makeRuntime()
    runtime.store.config.messageMaxAge = 0
    runtime.store.config.conversationMaxAge = 0
    local accountSettings = {}
    local onChange = SettingsHandler.Create({ runtime = runtime, accountSettings = accountSettings })

    onChange("messageMaxAge", 3600)

    assert(accountSettings.messageMaxAge == 3600, "setting persists")
    assert(runtime.store.config.messageMaxAge == 3600, "store config receives the new max age")
    assert(runtime.store.config.conversationMaxAge == 3600, "conversationMaxAge mirrors messageMaxAge")
  end
end
