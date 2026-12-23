local IconSurfaces = require("WhisperMessenger.Core.Bootstrap.WindowCoordinator.IconSurfaces")
local ToggleIcon = require("WhisperMessenger.UI.ToggleIcon")
local AnimatedFactory = require("tests.helpers.animated_factory")

local function recorder()
  local calls = {}
  local surface = {}
  function surface.setUnreadCount(count, pulseCount, groups)
    calls[#calls + 1] = { count = count, pulseCount = pulseCount, groups = groups }
  end
  return calls, surface
end

-- unread whispers, a panel badge sum (nil leaves the field out) and unread
-- guild lines (optional).
local function run(unread, badgeSum, guildUnread)
  local widgetCalls, widget = recorder()
  local minimapCalls, minimap = recorder()
  local compartmentCalls, compartment = recorder()
  local edgeCalls, edge = recorder()
  local ldb = {}
  local surfaces = {
    getWindow = function()
      return nil
    end,
    isWindowVisible = function()
      return false
    end,
    buildMessagePreview = function()
      return nil
    end,
    getIcon = function()
      return widget
    end,
    getMinimapIcon = function()
      return minimap
    end,
    getLdbObject = function()
      return ldb
    end,
    getCompartment = function()
      return compartment
    end,
    getEdgeSurface = function()
      return edge
    end,
  }
  if badgeSum ~= nil then
    surfaces.getPanelRegistry = function()
      return {
        badgeSum = function()
          return badgeSum
        end,
      }
    end
  end
  local contacts = {}
  if unread > 0 then
    contacts[1] = { channel = "WOW", unreadCount = unread, countsOnIcons = true }
  end
  if guildUnread then
    contacts[#contacts + 1] = { channel = "GUILD", unreadCount = guildUnread, countsOnIcons = true }
  end
  IconSurfaces.Update(contacts, surfaces)
  return {
    widget = widgetCalls[#widgetCalls],
    minimap = minimapCalls[#minimapCalls],
    compartment = compartmentCalls[#compartmentCalls],
    edge = edgeCalls[#edgeCalls],
    ldb = ldb,
  }
end

return function()
  -- test_icon_count_is_whispers_plus_panel_badges
  do
    local out = run(1, 2)
    assert(out.widget.count == 3, "widget shows 3, got " .. tostring(out.widget.count))
    assert(out.minimap.count == 3, "minimap shows 3, got " .. tostring(out.minimap.count))
    assert(out.ldb.unread == 3, "LDB count is 3, got " .. tostring(out.ldb.unread))
    assert(out.ldb.text == "1 unread, 2 in addon pages", "LDB text splits, got " .. tostring(out.ldb.text))
  end

  -- test_addon_compartment_gets_the_icon_count_and_its_whispers
  do
    local out = run(1, 2)
    assert(out.compartment ~= nil, "compartment entry updated")
    assert(out.compartment.count == 3 and out.compartment.pulseCount == 1, "compartment 3 with 1 whisper")
  end

  -- test_icons_pulse_on_whispers_only
  do
    local out = run(1, 2)
    assert(out.widget.pulseCount == 1, "widget pulses on the whisper count, got " .. tostring(out.widget.pulseCount))
    assert(out.minimap.pulseCount == 1, "minimap pulses on the whisper count, got " .. tostring(out.minimap.pulseCount))
  end

  -- test_panel_badges_alone_give_no_pulse_count
  do
    local out = run(0, 2)
    assert(out.widget.count == 2 and out.widget.pulseCount == 0, "widget: count 2, pulse count 0")
    assert(out.minimap.count == 2 and out.minimap.pulseCount == 0, "minimap: count 2, pulse count 0")
  end

  -- test_ldb_text_panel_items_alone
  do
    local out = run(0, 2)
    assert(out.ldb.text == "2 in addon pages", "got " .. tostring(out.ldb.text))
    assert(out.ldb.whispers == 0, "LDB keeps the whisper count for its tooltip")
  end

  -- test_surfaces_without_panel_badges_count_whispers
  do
    local out = run(2, nil)
    assert(out.widget.count == 2 and out.minimap.count == 2 and out.ldb.unread == 2, "whispers only")
    assert(out.ldb.text == "2 unread", "LDB text is today's, got " .. tostring(out.ldb.text))
  end

  -- test_groups_raise_the_total_not_the_whispers
  do
    local contacts = {
      { channel = "WOW", unreadCount = 2, countsOnIcons = true },
      { channel = "GUILD", unreadCount = 3, countsOnIcons = true },
      { channel = "PARTY", unreadCount = 9 },
    }
    local registry = {
      badgeSum = function()
        return 1
      end,
    }
    local total, whispers, groups = IconSurfaces.Counts(contacts, registry)
    assert(total == 6 and whispers == 2 and groups == 3, "2 + 3 + 1, got " .. tostring(total) .. "/" .. tostring(whispers) .. "/" .. tostring(groups))
  end

  -- test_every_surface_gets_all_three
  do
    local out = run(2, 1, 3)
    for _, name in ipairs({ "widget", "minimap", "compartment", "edge" }) do
      local got = out[name]
      assert(got.count == 6 and got.pulseCount == 2 and got.groups == 3, name .. " gets (6, 2, 3), got groups " .. tostring(got.groups))
    end
    assert(out.ldb.unread == 6 and out.ldb.whispers == 2 and out.ldb.groups == 3, "LDB keeps all three")
    assert(out.ldb.text == "2 unread, 3 in group chats, 1 in addon pages", "LDB text splits, got " .. tostring(out.ldb.text))
  end

  -- test_a_group_line_alone_starts_no_glow
  do
    local factory = AnimatedFactory.newAnimatedFactory()
    local parent = factory.CreateFrame("Frame", "UIParent", nil)
    parent:Show()
    local icon = ToggleIcon.Create(factory, { parent = parent })
    icon.frame:Show()
    icon.setUnreadCount(3, 0, 3)
    assert(icon.badgeLabel:GetText() == "3", "badge shows the group lines, got " .. tostring(icon.badgeLabel:GetText()))
    for _, group in ipairs(factory.groups) do
      assert(not group.playing, "group lines alone do not glow")
    end
  end

  -- test_update_hands_the_contacts_to_the_unread_observer
  do
    local seen = {}
    local surfaces = {
      getWindow = function() end,
      isWindowVisible = function()
        return false
      end,
      buildMessagePreview = function() end,
      getIcon = function() end,
      getMinimapIcon = function() end,
      getLdbObject = function() end,
      getPanelRegistry = function()
        return {
          badgeSum = function()
            return 0
          end,
          observeUnread = function(contacts)
            seen[#seen + 1] = contacts
          end,
        }
      end,
    }
    local contacts = { { channel = "WOW", unreadCount = 1, countsOnIcons = true } }
    IconSurfaces.Update(contacts, surfaces)
    assert(#seen == 1 and seen[1] == contacts, "observer got the same contacts once, got " .. #seen)
  end
end
