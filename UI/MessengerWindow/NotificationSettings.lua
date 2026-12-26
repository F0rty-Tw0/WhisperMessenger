local addonName, ns = ...
if type(ns) ~= "table" then
  ns = {}
end

local Theme = ns.Theme or require("WhisperMessenger.UI.Theme")
local UIHelpers = ns.UIHelpers or require("WhisperMessenger.UI.Helpers")
local SettingsControls = ns.SettingsControls or require("WhisperMessenger.UI.Shared.SettingsControls")
local PageFooter = ns.SettingsControlsPageFooter or require("WhisperMessenger.UI.Shared.SettingsControls.PageFooter")
local SoundSelector = ns.NotificationSettingsSoundSelector or require("WhisperMessenger.UI.MessengerWindow.NotificationSettings.SoundSelector")
local UnreadCountRows = ns.NotificationSettingsUnreadCountRows or require("WhisperMessenger.UI.MessengerWindow.NotificationSettings.UnreadCountRows")
local Localization = ns.Localization or require("WhisperMessenger.Locale.Localization")

local NotificationSettings = {}

local DEFAULTS = {
  muteAllSounds = false,
  playSoundOnWhisper = false,
  notificationSound = SoundSelector.DEFAULT_SOUND,
  flashTaskbarOnWhisper = true,
  playSoundOnRequest = false,
  requestSound = "ping",
  mentionSound = SoundSelector.DEFAULT_SOUND,
  playSoundOnGuild = false,
  guildSound = "bell",
  playSoundOnSend = false,
  sentSound = "chime",
}

local function text(key)
  return Localization.Text(key)
end

function NotificationSettings.Create(factory, parent, config, options)
  local onChange = options.onChange or function(...)
    local _ = ...
  end

  local frame = factory.CreateFrame("Frame", nil, parent)
  frame:SetAllPoints(parent)

  local header = SettingsControls.CreateHeader(frame, {
    title = text("Notifications"),
    hint = text("Configure alerts for incoming messages."),
  })
  local hint = header.hint

  local toggleColors = SettingsControls.ToggleColors(Theme)
  local toggleLayout = { width = Theme.LAYOUT.SETTINGS_CONTROL_WIDTH, height = 24 }
  local selectorColors = SettingsControls.SelectorColors(Theme)
  local rowSpacing = -Theme.LAYOUT.SETTINGS_TOGGLE_ROW_SPACING
  local panel = SettingsControls.NewPanelRegistry()

  -- The sound toggles below only matter while mute is off; they keep their values while greyed.
  local muted = config.muteAllSounds == true
  local refreshMuted

  -- The mute toggle and Reset to Defaults both land here, so the greying follows at once.
  local function changed(key, value)
    if key == "muteAllSounds" then
      muted = value
      refreshMuted()
    end
    onChange(key, value)
  end

  local muteToggle = panel:bind(
    UIHelpers.createToggleRow(factory, frame, text("Mute all sounds"), muted, toggleColors, toggleLayout, function(value)
      changed("muteAllSounds", value)
    end, {
      text("Mute all sounds"),
      text("Silences every sound Whisper Messenger plays. Your sound choices below are kept."),
    }),
    { type = "toggle", key = "muteAllSounds", default = DEFAULTS.muteAllSounds }
  )
  muteToggle.row:SetPoint("TOPLEFT", hint, "BOTTOMLEFT", 0, -24)

  local playSoundToggle = panel:bind(
    UIHelpers.createToggleRow(
      factory,
      frame,
      text("Play sound on new whisper"),
      config.playSoundOnWhisper == true,
      toggleColors,
      toggleLayout,
      function(value)
        onChange("playSoundOnWhisper", value)
      end,
      {
        text("Play sound on new whisper"),
        text("Plays a sound alert when you receive a new whisper. Use the selector below to pick which sound."),
      }
    ),
    { type = "toggle", key = "playSoundOnWhisper", default = DEFAULTS.playSoundOnWhisper }
  )
  playSoundToggle.row:SetPoint("TOPLEFT", muteToggle.row, "BOTTOMLEFT", 0, rowSpacing)

  local function soundPicker(key, label, anchor, fallback)
    local selector = panel:bind(
      SoundSelector.Create(factory, frame, {
        labelText = text(label),
        initial = config[key] or fallback or DEFAULTS[key],
        colors = selectorColors,
        onChange = function(value)
          onChange(key, value)
        end,
      }),
      { type = "selector", key = key, default = DEFAULTS[key] }
    )
    selector.row:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, rowSpacing)
    return selector
  end

  local soundSelector = soundPicker("notificationSound", "Notification sound", playSoundToggle.row)

  local requestSoundToggle = panel:bind(
    UIHelpers.createToggleRow(
      factory,
      frame,
      text("Play sound on message request"),
      config.playSoundOnRequest == true,
      toggleColors,
      toggleLayout,
      function(value)
        onChange("playSoundOnRequest", value)
      end,
      {
        text("Play sound on message request"),
        text("Plays a sound when a whisper from a stranger lands in Requests. Pick the sound below."),
        text('Turn on "Put whispers from strangers in Requests" to use this.'),
      }
    ),
    { type = "toggle", key = "playSoundOnRequest", default = DEFAULTS.playSoundOnRequest }
  )
  requestSoundToggle.row:SetPoint("TOPLEFT", soundSelector.row, "BOTTOMLEFT", 0, rowSpacing)

  local requestSoundSelector = soundPicker("requestSound", "Request sound", requestSoundToggle.row)
  -- Unset, a mention plays the whisper pick, so the picker shows that.
  local mentionSoundSelector = soundPicker("mentionSound", "Mention sound", requestSoundSelector.row, config.notificationSound)

  local guildLabel = "Play sound on guild message"
  local guildSoundToggle = panel:bind(
    UIHelpers.createToggleRow(factory, frame, text(guildLabel), config.playSoundOnGuild == true, toggleColors, toggleLayout, function(value)
      onChange("playSoundOnGuild", value)
    end, {
      text(guildLabel),
      text("Plays a sound for unread guild messages. Pick the sound below."),
    }),
    { type = "toggle", key = "playSoundOnGuild", default = DEFAULTS.playSoundOnGuild }
  )
  guildSoundToggle.row:SetPoint("TOPLEFT", mentionSoundSelector.row, "BOTTOMLEFT", 0, rowSpacing)
  local guildSoundSelector = soundPicker("guildSound", "Guild message sound", guildSoundToggle.row)

  local sentSoundToggle = panel:bind(
    UIHelpers.createToggleRow(
      factory,
      frame,
      text("Play sound when you send a whisper"),
      config.playSoundOnSend == true,
      toggleColors,
      toggleLayout,
      function(value)
        onChange("playSoundOnSend", value)
      end,
      {
        text("Play sound when you send a whisper"),
        text("Plays a sound each time a whisper you write here is sent. Pick the sound below."),
      }
    ),
    { type = "toggle", key = "playSoundOnSend", default = DEFAULTS.playSoundOnSend }
  )
  sentSoundToggle.row:SetPoint("TOPLEFT", guildSoundSelector.row, "BOTTOMLEFT", 0, rowSpacing)

  local sentSoundSelector = soundPicker("sentSound", "Sent whisper sound", sentSoundToggle.row)

  local soundToggleStates = {}
  for _, toggle in ipairs({ playSoundToggle, requestSoundToggle, guildSoundToggle, sentSoundToggle }) do
    soundToggleStates[#soundToggleStates + 1] = UIHelpers.attachDisabledState(factory, toggle.row)
  end
  refreshMuted = function()
    local reason = muted and text("Turn off Mute all sounds to change this.") or nil
    for _, state in ipairs(soundToggleStates) do
      state.set(not muted, reason)
    end
  end
  refreshMuted()

  local flashToggle = panel:bind(
    UIHelpers.createToggleRow(
      factory,
      frame,
      text("Flash taskbar on new whisper"),
      config.flashTaskbarOnWhisper ~= false,
      toggleColors,
      toggleLayout,
      function(value)
        onChange("flashTaskbarOnWhisper", value)
      end,
      {
        text("Flash taskbar on new whisper"),
        text("Flashes the game's taskbar icon when a whisper or a mention arrives while you are tabbed out."),
      }
    ),
    { type = "toggle", key = "flashTaskbarOnWhisper", default = DEFAULTS.flashTaskbarOnWhisper }
  )
  flashToggle.row:SetPoint("TOPLEFT", sentSoundSelector.row, "BOTTOMLEFT", 0, rowSpacing)

  local unreadCountRows = UnreadCountRows.Create(factory, frame, panel, config, onChange, {
    rowSpacing = rowSpacing,
    anchor = flashToggle.row,
  })

  local resetButton = PageFooter.CreateResetButton(factory, frame, panel, text("Reset to Defaults"), function()
    panel:reset(changed)
  end)
  resetButton:SetPoint("TOPLEFT", unreadCountRows.lastRow, "BOTTOMLEFT", 0, -24)
  PageFooter.AddBottomMarker(factory, frame, resetButton)

  local function refreshTheme(activeTheme)
    activeTheme = activeTheme or Theme
    header.refreshTheme(activeTheme)
    panel:refreshTheme(activeTheme)
  end

  refreshTheme(Theme)

  local function setLanguage()
    header.title:SetText(text("Notifications"))
    header.hint:SetText(text("Configure alerts for incoming messages."))
    muteToggle.label:SetText(text("Mute all sounds"))
    refreshMuted()
    playSoundToggle.label:SetText(text("Play sound on new whisper"))
    soundSelector.label:SetText(text("Notification sound"))
    soundSelector.setOptionsList(SoundSelector.Options())
    requestSoundToggle.label:SetText(text("Play sound on message request"))
    requestSoundSelector.label:SetText(text("Request sound"))
    requestSoundSelector.setOptionsList(SoundSelector.Options())
    mentionSoundSelector.label:SetText(text("Mention sound"))
    mentionSoundSelector.setOptionsList(SoundSelector.Options())
    guildSoundToggle.label:SetText(text(guildLabel))
    guildSoundSelector.label:SetText(text("Guild message sound"))
    guildSoundSelector.setOptionsList(SoundSelector.Options())
    sentSoundToggle.label:SetText(text("Play sound when you send a whisper"))
    sentSoundSelector.label:SetText(text("Sent whisper sound"))
    sentSoundSelector.setOptionsList(SoundSelector.Options())
    flashToggle.label:SetText(text("Flash taskbar on new whisper"))
    unreadCountRows.setLanguage()
    resetButton.label:SetText(text("Reset to Defaults"))
  end

  local function refreshLayout(width)
    local effective = PageFooter.ClampPanelWidth(width)
    if not effective then
      return
    end
    header.refreshLayout(effective)
    panel:refreshLayout(effective)
  end

  return {
    frame = frame,
    refreshTheme = refreshTheme,
    refreshLayout = refreshLayout,
    setLanguage = setLanguage,
  }
end

ns.NotificationSettings = NotificationSettings
return NotificationSettings
