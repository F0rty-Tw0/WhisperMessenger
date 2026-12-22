local SettingsHandler = require("WhisperMessenger.Core.Bootstrap.WindowRuntime.SettingsHandler")
local PanelRegistry = require("WhisperMessenger.Core.Bootstrap.WindowRuntime.PanelRegistry")

local function recorder()
  local last = {}
  local surface = {
    setUnreadCount = function(count, pulseCount, groups)
      last.count = count
      last.pulseCount = pulseCount
      last.groups = groups
    end,
  }

  return last, surface
end

return function()
  -- test_badge_settings_resync_keeps_the_group_chats_and_panel_badges
  do
    local registry = PanelRegistry.New()
    registry.register("ca", {
      badge = function()
        return 2
      end,
    })
    local widget, icon = recorder()
    local map, minimap = recorder()
    local onChange = SettingsHandler.Create({
      runtime = { store = { config = {} }, panelRegistry = registry },
      accountSettings = {},
      getIcon = function()
        return icon
      end,
      getMinimapIcon = function()
        return minimap
      end,
      buildContacts = function()
        return {
          { unreadCount = 1, countsOnIcons = true },
          { channel = "GUILD", unreadCount = 3, countsOnIcons = true },
        }
      end,
    })
    for _, key in ipairs({ "showUnreadBadge", "badgePulse" }) do
      onChange(key, true)
      assert(widget.count == 6 and widget.pulseCount == 1, key .. ": widget count 6, pulse count 1; got " .. tostring(widget.count))
      assert(map.count == 6 and map.pulseCount == 1, key .. ": minimap count 6, pulse count 1; got " .. tostring(map.count))
      assert(widget.groups == 3 and map.groups == 3, key .. ": 3 group lines on both; got " .. tostring(widget.groups) .. "/" .. tostring(map.groups))
    end
  end
end
