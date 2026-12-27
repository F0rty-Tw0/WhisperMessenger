local FakeUI = require("tests.helpers.fake_ui")
local FindUI = require("tests.helpers.find_ui")
local Localization = require("WhisperMessenger.Locale.Localization")
local WhispersSettings = require("WhisperMessenger.UI.MessengerWindow.WhispersSettings")
local AddonGreetingsSelector = require("WhisperMessenger.UI.MessengerWindow.WhispersSettings.AddonGreetingsSelector")

local PREVIEW = "Show widget message preview"
local GUILD = "Show guild messages in the preview"
local REPLY = "Reply from widget preview"

local function create(config)
  local factory = FakeUI.NewFactory()
  local parent = factory.CreateFrame("Frame", "UIParent", nil)
  local changes = {}
  local result = WhispersSettings.Create(factory, parent, config, {
    onChange = function(key, value)
      changes[key] = value
    end,
  })
  return result, changes
end

-- The reason a disabled row shows on hover; nil while it is enabled.
local function disabledReason(result, label)
  local cover = FindUI.disabledCover(FindUI.byLabel(result.frame, label))
  if cover == nil then
    return nil
  end
  local saved, reason = rawget(_G, "GameTooltip"), nil
  rawset(_G, "GameTooltip", {
    SetOwner = function() end,
    SetText = function(_self, value)
      reason = value
    end,
    Show = function() end,
  })
  cover:GetScript("OnEnter")(cover)
  rawset(_G, "GameTooltip", saved)
  return reason
end

return function()
  Localization.Configure({ language = "enUS" })

  -- test_preview_rows_follow_channel_context
  do
    local result = create({})
    local contextRow = FindUI.byLabel(result.frame, "Show their last channel message")
    local previewRow = FindUI.byLabel(result.frame, PREVIEW)
    local guildRow = FindUI.byLabel(result.frame, GUILD)
    local replyRow = FindUI.byLabel(result.frame, REPLY)
    assert(previewRow.points[1][2] == contextRow, "test_preview_rows_follow_channel_context: preview row hangs under Show their last channel message")
    assert(guildRow.points[1][2] == previewRow, "test_preview_rows_follow_channel_context: guild row hangs under the preview row")
    assert(replyRow.points[1][2] == guildRow, "test_preview_rows_follow_channel_context: reply row hangs under the guild row")
  end

  -- test_addon_greetings_sits_under_reply_row
  do
    local result = create({})
    local replyRow = FindUI.byLabel(result.frame, REPLY)
    local greetingsRow = FindUI.byLabel(result.frame, AddonGreetingsSelector.LABEL)
    assert(greetingsRow.points[1][2] == replyRow, "test_addon_greetings_sits_under_reply_row")
  end

  -- test_preview_defaults_on_reply_defaults_off
  do
    local result = create({})
    assert(FindUI.isToggleOn(FindUI.toggle(result.frame, PREVIEW)) == true, "test_preview_defaults_on_reply_defaults_off: preview on")
    assert(FindUI.isToggleOn(FindUI.toggle(result.frame, REPLY)) == false, "test_preview_defaults_on_reply_defaults_off: reply off")
  end

  -- test_preview_toggle_writes_its_key
  do
    local result, changes = create({})
    FindUI.click(FindUI.toggle(result.frame, PREVIEW))
    assert(changes.showWidgetMessagePreview == false, "test_preview_toggle_writes_its_key: got " .. tostring(changes.showWidgetMessagePreview))
  end

  -- test_reply_toggle_writes_its_key
  do
    local result, changes = create({})
    FindUI.click(FindUI.toggle(result.frame, REPLY))
    assert(changes.widgetPreviewReply == true, "test_reply_toggle_writes_its_key: got " .. tostring(changes.widgetPreviewReply))
  end

  -- test_guild_toggle_defaults_off_and_shows_the_saved_value
  do
    assert(FindUI.isToggleOn(FindUI.toggle(create({}).frame, GUILD)) == false, "guild messages default off")
    assert(FindUI.isToggleOn(FindUI.toggle(create({ widgetPreviewGuild = true }).frame, GUILD)) == true, "saved on shows on")
  end

  -- test_guild_toggle_writes_its_key
  do
    local result, changes = create({})
    FindUI.click(FindUI.toggle(result.frame, GUILD))
    assert(changes.widgetPreviewGuild == true, "test_guild_toggle_writes_its_key: got " .. tostring(changes.widgetPreviewGuild))
  end

  -- test_guild_and_reply_say_why_they_are_off_limits_while_the_preview_is_off
  for _, label in ipairs({ GUILD, REPLY }) do
    local result = create({ showWidgetMessagePreview = false })
    local reason = disabledReason(result, label)
    assert(reason == 'Turn on "Show widget message preview" to use this.', label .. ": got " .. tostring(reason))
    FindUI.click(FindUI.toggle(result.frame, PREVIEW))
    assert(disabledReason(result, label) == nil, label .. ": usable once the preview is on")
    FindUI.click(FindUI.toggle(result.frame, PREVIEW))
    assert(disabledReason(result, label) ~= nil, label .. ": off limits again")
  end

  -- test_reset_turns_guild_messages_off_and_frees_the_row
  do
    local result, changes = create({ showWidgetMessagePreview = false, widgetPreviewGuild = true })
    FindUI.click(FindUI.byLabel(result.frame, "Reset to Defaults"))
    assert(changes.widgetPreviewGuild == false, "reset saves off, got " .. tostring(changes.widgetPreviewGuild))
    assert(FindUI.isToggleOn(FindUI.toggle(result.frame, GUILD)) == false, "the switch shows off")
    assert(disabledReason(result, GUILD) == nil, "the row is usable")
  end

  -- test_reply_toggle_shows_saved_value
  do
    local result = create({ widgetPreviewReply = true })
    assert(FindUI.isToggleOn(FindUI.toggle(result.frame, REPLY)) == true, "test_reply_toggle_shows_saved_value")
  end

  -- test_reply_disabled_while_preview_off
  do
    local result = create({ showWidgetMessagePreview = false })
    assert(result.widgetPreviewReplyAvailability.isEnabled() == false, "test_reply_disabled_while_preview_off")
  end

  -- test_turning_preview_on_enables_reply
  do
    local result = create({ showWidgetMessagePreview = false })
    FindUI.click(FindUI.toggle(result.frame, PREVIEW))
    assert(result.widgetPreviewReplyAvailability.isEnabled() == true, "test_turning_preview_on_enables_reply")
  end

  -- test_preview_off_then_on_reenables_reply
  do
    local result = create({})
    FindUI.click(FindUI.toggle(result.frame, PREVIEW))
    assert(result.widgetPreviewReplyAvailability.isEnabled() == false, "test_preview_off_then_on_reenables_reply: off disables")
    FindUI.click(FindUI.toggle(result.frame, PREVIEW))
    assert(result.widgetPreviewReplyAvailability.isEnabled() == true, "test_preview_off_then_on_reenables_reply: on re-enables")
  end

  -- test_reset_reenables_reply_and_writes_both_defaults
  do
    local result, changes = create({ showWidgetMessagePreview = false, widgetPreviewReply = true })
    FindUI.click(FindUI.byLabel(result.frame, "Reset to Defaults"))
    assert(result.widgetPreviewReplyAvailability.isEnabled() == true, "test_reset_reenables_reply_and_writes_both_defaults: row enabled")
    assert(changes.showWidgetMessagePreview == true, "test_reset_reenables_reply_and_writes_both_defaults: preview default")
    assert(changes.widgetPreviewReply == false, "test_reset_reenables_reply_and_writes_both_defaults: reply default")
  end
end
