local addonName, ns = ...
if type(ns) ~= "table" then
  ns = {}
end

local TwitchEmoteSource = ns.TwitchEmoteSource or require("WhisperMessenger.UI.TwitchEmotes.Source")

local WindowStyleSpecs = {}

function WindowStyleSpecs.Build(config, onChange, text, gap)
  local compactLayoutSpec = {
    key = "compactLayout",
    label = text("Compact window"),
    labelKey = "Compact window",
    initial = config.compactLayout ~= false,
    onChange = function(value)
      onChange("compactLayout", value)
    end,
    tooltipLines = {
      text("Compact window"),
      text("The floating button opens a narrow chat list attached to it. Click a chat to slide into it."),
    },
    anchorOffsetY = gap,
  }

  local edgeGlowSpec = {
    key = "edgeGlow",
    label = text("Edge glow"),
    labelKey = "Edge glow",
    initial = config.edgeGlow ~= false,
    onChange = function(value)
      onChange("edgeGlow", value)
    end,
    tooltipLines = {
      text("Edge glow"),
      text("While the window is closed, the screen edge glows softly when you have unread whispers. Only while Screen edge is on."),
    },
  }

  local windowAnimationSpec = {
    key = "windowAnimation",
    label = text("Window animation"),
    labelKey = "Window animation",
    initial = config.windowAnimation ~= false,
    onChange = function(value)
      onChange("windowAnimation", value)
    end,
    tooltipLines = {
      text("Window animation"),
      text(
        "The window grows out of its icon when it opens and shrinks back into it when it closes, and pages slide in. Turn it off to make everything appear at once."
      ),
    },
  }

  local iconDockSpec = {
    key = "iconDock",
    label = text("Dock button on the window"),
    labelKey = "Dock button on the window",
    initial = config.iconDock ~= false,
    onChange = function(value)
      onChange("iconDock", value)
    end,
    tooltipLines = {
      text("Dock button on the window"),
      text("While the window is open, the floating button sits in the window's top-left corner. Turn it off to leave the button where it is."),
    },
  }

  local openAtSavedSpotSpec = {
    key = "openAtSavedSpot",
    label = text("Open at saved spot"),
    labelKey = "Open at saved spot",
    initial = config.openAtSavedSpot == true,
    onChange = function(value)
      onChange("openAtSavedSpot", value)
    end,
    tooltipLines = {
      text("Open at saved spot"),
      text(
        "The window opens where you last moved it. Turn it off to open the window at the floating button, and move the button along when you move the window. Only while Dock button on the window is on."
      ),
    },
  }

  local showEmojiButtonSpec = {
    key = "showEmojiButton",
    label = text("Show emoji button"),
    labelKey = "Show emoji button",
    initial = config.showEmojiButton ~= false,
    onChange = function(value)
      onChange("showEmojiButton", value)
    end,
    tooltipLines = {
      text("Show emoji button"),
      text("Shows the emoji button next to the message box. Turn it off to give the message box more room. Typed emoji codes still work."),
    },
  }

  local specs = { compactLayoutSpec, edgeGlowSpec, windowAnimationSpec, iconDockSpec, openAtSavedSpotSpec, showEmojiButtonSpec }
  -- Only with the Twitch Emotes addon loaded; the page is built after login.
  if TwitchEmoteSource.IsAvailable() then
    specs[#specs + 1] = {
      key = "showTwitchEmotes",
      label = text("Show Twitch emotes"),
      labelKey = "Show Twitch emotes",
      initial = config.showTwitchEmotes ~= false,
      onChange = function(value)
        onChange("showTwitchEmotes", value)
      end,
      tooltipLines = {
        text("Show Twitch emotes"),
        text("Shows emotes from the Twitch Emotes addon in your chats."),
      },
    }
  end
  return specs
end

ns.AppearanceSettingsWindowStyleSpecs = WindowStyleSpecs

return WindowStyleSpecs
