local IconRuntime = require("WhisperMessenger.Core.Bootstrap.WindowRuntime.IconRuntime")
local MinimapIconRuntime = require("WhisperMessenger.Core.Bootstrap.WindowRuntime.MinimapIconRuntime")
local PanelRegistry = require("WhisperMessenger.Core.Bootstrap.WindowRuntime.PanelRegistry")

-- A surface created after a panel registered a badge: one unread whisper
-- plus a badge of 2 must show 3 at once, with 1 whisper inside it.
local function runtimeWithBadge()
  local registry = PanelRegistry.New()
  registry.register("ca", {
    badge = function()
      return 2
    end,
  })
  return { panelRegistry = registry }
end

local function oneWhisper()
  return { { conversationKey = "wow::WOW::jaina", unreadCount = 1, channel = "WOW", countsOnIcons = true } }
end

local function whisperAndGuild()
  local contacts = oneWhisper()
  contacts[2] = { conversationKey = "guild::x", unreadCount = 3, channel = "GUILD", countsOnIcons = true }
  return contacts
end

local function recorder()
  local last = {}
  local surface = {
    setUnreadCount = function(count, whispers, groups)
      last.count = count
      last.whispers = whispers
      last.groups = groups
    end,
  }

  return last, surface
end

local function createMinimap(ldbObject, buildContacts)
  local map, minimap = recorder()
  MinimapIconRuntime.Create({
    runtime = runtimeWithBadge(),
    accountState = {},
    characterState = {},
    buildContacts = buildContacts or oneWhisper,
    minimapIcon = {
      Create = function()
        return minimap
      end,
    },
    dataBroker = {
      Register = function(options)
        options.onRegistered(ldbObject)
      end,
    },
  })
  return map
end

local function createWidget(buildContacts)
  local widget, icon = recorder()
  IconRuntime.Create({
    runtime = runtimeWithBadge(),
    accountState = {},
    characterState = { icon = {} },
    buildContacts = buildContacts,
    toggleIcon = {
      Create = function()
        return icon
      end,
    },
  })
  return widget
end

return function()
  -- test_new_widget_counts_whispers_and_panel_badges
  do
    local widget = createWidget(oneWhisper)
    assert(widget.count == 3 and widget.whispers == 1, "widget 3 with 1 whisper, got " .. tostring(widget.count) .. "/" .. tostring(widget.whispers))
  end

  -- test_new_minimap_counts_whispers_and_panel_badges
  do
    local map = createMinimap({})
    assert(map.count == 3 and map.whispers == 1, "minimap 3 with 1 whisper, got " .. tostring(map.count) .. "/" .. tostring(map.whispers))
  end

  -- test_new_ldb_object_counts_whispers_and_panel_badges
  do
    local ldb = {}
    createMinimap(ldb)
    assert(ldb.unread == 3 and ldb.whispers == 1, "ldb 3 with 1 whisper, got " .. tostring(ldb.unread) .. "/" .. tostring(ldb.whispers))
  end

  -- test_new_compartment_entry_counts_whispers_and_panel_badges
  do
    local entry, compartment = recorder()
    local registerOptions
    local created = MinimapIconRuntime.CreateCompartment({
      runtime = runtimeWithBadge(),
      buildContacts = oneWhisper,
      addonCompartment = {
        Register = function(options)
          registerOptions = options
          return compartment
        end,
      },
    })
    assert(created == compartment, "returns the entry")
    assert(entry.count == 3 and entry.whispers == 1, "compartment 3 with 1 whisper, got " .. tostring(entry.count) .. "/" .. tostring(entry.whispers))
    assert(type(registerOptions.onToggle) == "function", "entry gets the toggle")
  end

  -- test_no_compartment_entry_without_the_compartment
  do
    local created = MinimapIconRuntime.CreateCompartment({
      buildContacts = function()
        error("no contacts walk without an entry")
      end,
      addonCompartment = {
        Register = function()
          return nil
        end,
      },
    })
    assert(created == nil, "nil without a compartment")
  end

  -- test_new_ldb_text_splits_whispers_and_panel_items
  do
    local ldb = {}
    createMinimap(ldb)
    assert(ldb.text == "1 unread, 2 in addon pages", "got " .. tostring(ldb.text))
  end

  -- test_new_widget_counts_group_chats
  do
    local widget = createWidget(whisperAndGuild)
    assert(widget.count == 6 and widget.groups == 3, "widget 6 with 3 group lines, got " .. tostring(widget.count) .. "/" .. tostring(widget.groups))
  end

  -- test_new_minimap_and_ldb_object_count_group_chats
  do
    local ldb = {}
    local map = createMinimap(ldb, whisperAndGuild)
    assert(map.count == 6 and map.whispers == 1, "minimap 6 with 1 whisper, got " .. tostring(map.count) .. "/" .. tostring(map.whispers))
    assert(map.groups == 3, "minimap with 3 group lines, got " .. tostring(map.groups))
    assert(ldb.unread == 6 and ldb.groups == 3, "ldb 6 with 3 group lines, got " .. tostring(ldb.unread) .. "/" .. tostring(ldb.groups))
  end
end
