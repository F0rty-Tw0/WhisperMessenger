local FakeUI = require("tests.helpers.fake_ui")
local FindUI = require("tests.helpers.find_ui")
local GuildWidget = require("WhisperMessenger.UI.ToggleIcon.GuildWidget")
local Theme = require("WhisperMessenger.UI.Theme")
local IconArt = require("WhisperMessenger.UI.ToggleIcon.IconArt")

return function()
  local factory = FakeUI.NewFactory({ masks = true })
  local parent = factory.CreateFrame("Frame", "UIParent", nil)
  local widget = GuildWidget.Create(factory, parent, { widgetTransparency = 0.5 }, { onToggle = function() end })
  local frame = widget.frame

  -- test_round_guild_art_matches_the_groups_list
  local icon = FindUI.find(frame, function(node)
    return node.texturePath == Theme.ChannelIcon("GUILD")
  end)
  assert(icon and #icon.masks == 1, "the guild icon should be clipped to a circle")

  -- test_clients_without_mask_support_still_have_a_round_face
  local legacy = GuildWidget.Create(FakeUI.NewFactory(), parent, { iconBorder = false }, { onToggle = function() end })
  local face = FindUI.find(legacy.frame, function(node)
    return node.parent == legacy.frame and node.texturePath == IconArt.CIRCLE_TEX
  end)
  assert(face, "use a round background when the client cannot mask the guild texture")

  -- test_hover_identifies_guild_and_shows_the_full_count
  local oldTooltip = _G.GameTooltip
  local oldBindingKey, oldBindingText = _G.GetBindingKey, _G.GetBindingText
  local hints = {}
  rawset(_G, "GetBindingKey", function(action)
    if action == "WHISPERMESSENGER_TOGGLE_GUILD" then
      return "ALT-G"
    end
  end)
  rawset(_G, "GetBindingText", nil)
  local title = ""
  rawset(_G, "GameTooltip", {
    SetOwner = function() end,
    AddLine = function(_, line)
      hints[line] = true
    end,
    SetText = function(_, text)
      title = text
    end,
    Show = function() end,
    Hide = function() end,
  })
  widget.setUnreadCount(102)
  assert(FindUI.text(frame, "99+"), "large counts must fit on the badge")
  frame:GetScript("OnEnter")(frame)
  assert(title:find("Guild") and title:find("102"), "tooltip should identify Guild and show its exact count")
  assert(hints["Open/close: ALT-G"] and hints["Shift-click: mark guild chat as read"], "show the bound key and guild-only shortcut")
  rawset(_G, "GetBindingKey", oldBindingKey)
  rawset(_G, "GetBindingText", oldBindingText)
  widget.setUnreadCount(0)
  assert(frame:GetAlpha() == 1, "the widget stays opaque on hover")
  frame:GetScript("OnLeave")(frame)
  assert(frame:GetAlpha() == 0.5, "restore idle opacity on leave")
  -- test_partial_tooltip_support_does_not_break_hover
  rawset(_G, "GameTooltip", {})
  frame:GetScript("OnEnter")(frame)
  frame:GetScript("OnLeave")(frame)
  assert(frame:GetAlpha() == 0.5)
  rawset(_G, "GameTooltip", oldTooltip)
end
