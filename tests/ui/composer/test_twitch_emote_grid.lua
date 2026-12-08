-- tests/ui/composer/test_twitch_emote_grid.lua
local FakeUI = require("tests.helpers.fake_ui")
local FakeTwitchEmotes = require("tests.helpers.fake_twitch_emotes")
local ReactionAssets = require("WhisperMessenger.UI.ChatBubble.ReactionAssets")
local TwitchEmoteSource = require("WhisperMessenger.UI.TwitchEmotes.Source")
local TwitchEmoteMarkup = require("WhisperMessenger.UI.TwitchEmotes.Markup")
local TwitchEmoteGrid = require("WhisperMessenger.UI.Composer.TwitchEmoteGrid")

-- Registered the way TwitchEmotes:AddEmote does: name -> id, id -> "path:H:W".
local function addNames(count)
  local names = {}
  for i = 1, count do
    local name, id = string.format("Zz%02d", i), "zz" .. i
    _G.TwitchEmotes_emoticons[name] = id
    _G.TwitchEmotes_defaultpack[id] = "Interface\\AddOns\\Fake\\" .. id .. ".tga:28:28"
    names[i] = name
  end
  return names
end

local function fakeNav()
  local nav = { targets = { UP = {}, DOWN = {} }, jumps = { UP = {}, DOWN = {} }, refreshes = 0 }
  function nav.setJumpTarget(w, dir, t)
    nav.targets[dir][w] = t
  end
  function nav.onJump(w, dir, fn)
    nav.jumps[dir][w] = fn
  end
  function nav.refresh()
    nav.refreshes = nav.refreshes + 1
  end
  return nav
end

return function()
  local savedTip, tip = _G.GameTooltip, {}
  function tip:SetOwner(o)
    self.owner = o
  end
  function tip:SetText(t)
    self.text = t
  end
  function tip:Show()
    self.shown = true
  end
  function tip:Hide()
    self.shown = false
  end
  _G.GameTooltip = tip
  FakeTwitchEmotes.Install()
  TwitchEmoteSource.SetEnabled(true)
  local ROWS = 5
  local layout = ReactionAssets.GetPickerLayout()
  local cols, size = layout.columns, layout.buttonSize
  local names = addNames(cols * ROWS + 4) -- a partial row past the shown ones: one row to scroll
  local factory = FakeUI.NewFactory()
  local picked, enabled = {}, true
  local grid = TwitchEmoteGrid.Create(factory, factory.CreateFrame("Frame", nil, nil), {
    layout = layout,
    onSelect = function(name)
      picked[#picked + 1] = name
    end,
    isEnabled = function()
      return enabled
    end,
  })
  local function wheel(frame, delta)
    frame.scripts.OnMouseWheel(frame, delta)
  end

  -- test_cells_are_the_emoji_columns_by_five_rows
  assert(#grid.cells == cols * ROWS, "columns x 5 cells, got " .. #grid.cells)
  for i, cell in ipairs(grid.cells) do
    local col, row = (i - 1) % cols, math.floor((i - 1) / cols)
    assert(cell.width == size and cell.height == size, "emoji cell size")
    assert(cell.point[4] == col * size and cell.point[5] == -row * size, "row-major placement")
  end

  -- test_set_names_fills_cells_in_order
  assert(grid:setNames(names) == ROWS and grid.frame.height == ROWS * size, "six rows of names show five")
  assert(grid.frame.width == cols * size, "as wide as the emoji grid")
  for i = 1, cols * ROWS do
    assert(grid.cells[i].name == names[i] and grid.cells[i]:IsShown(), "cell " .. i)
  end

  -- test_animated_emote_shows_frame_zero_fitted_to_the_cell
  local mod = assert(TwitchEmoteSource.Lookup("modCheck"), "fixture modCheck")
  grid:setNames({ "modCheck" })
  local h, w = TwitchEmoteMarkup.Size(mod, layout.iconSize, layout.iconSize)
  assert(grid.cells[1].label:GetText() == TwitchEmoteMarkup.Build(mod, h, w, 0), "frame 0, fitted")

  -- test_wide_emote_shrinks_to_the_cell
  _G.TwitchEmotes_emoticons.ZzWide = "zzwide"
  _G.TwitchEmotes_defaultpack.zzwide = "Interface\\AddOns\\Fake\\zzwide.tga:28:112"
  local wide = assert(TwitchEmoteSource.Lookup("ZzWide"), "wide fixture")
  grid:setNames({ "ZzWide" })
  h, w = TwitchEmoteMarkup.Size(wide, layout.iconSize, layout.iconSize)
  assert(w <= layout.iconSize and grid.cells[1].label:GetText() == TwitchEmoteMarkup.Build(wide, h, w, 0), "no wider than an emoji")

  -- test_fewer_names_fewer_rows
  assert(grid:setNames({ names[1], names[2] }) == 1 and grid.frame.height == size, "min one row")
  assert(not grid.cells[3]:IsShown(), "cells past the names hide")
  assert(grid:setNames({}) == 0, "no names, no rows")

  -- test_wheel_scrolls_one_row_clamped_and_set_names_resets
  grid:setNames(names)
  wheel(grid.frame, -1)
  assert(grid.cells[1].name == names[cols + 1], "down one row")
  local last = cols * (ROWS - 1)
  assert(grid.cells[last + 4].name == names[#names] and not grid.cells[last + 5]:IsShown(), "partial last row")
  wheel(grid.frame, -1)
  assert(grid.cells[1].name == names[cols + 1], "clamped at the last row")
  wheel(grid.cells[5], 1)
  assert(grid.cells[1].name == names[1], "the wheel over a cell scrolls too")
  wheel(grid.frame, 1)
  assert(grid.cells[1].name == names[1], "clamped at the first row")
  wheel(grid.frame, -1)
  grid:setNames(names)
  assert(grid.cells[1].name == names[1], "setNames resets the scroll")

  -- test_hover_shows_the_name_and_click_selects_it
  local cell = grid.cells[3]
  cell.scripts.OnEnter(cell)
  assert(tip.owner == cell and tip.text == names[3] and tip.shown, "tooltip with the name")
  cell.scripts.OnLeave(cell)
  assert(not tip.shown, "leave hides it")
  cell.scripts.OnClick(cell)
  assert(#picked == 1 and picked[1] == names[3], "click selects the name")
  enabled = false
  cell.scripts.OnClick(cell)
  assert(#picked == 1, "a disabled picker selects nothing")
  enabled = true

  -- test_pad_scrolls_past_the_bottom_and_top_rows
  local nav = fakeNav()
  grid:attachNav(nav)
  local bottom, top = grid.cells[last + 1], grid.cells[1]
  assert(nav.targets.DOWN[bottom] == bottom, "rows below: DOWN stays on the cell")
  assert(nav.targets.UP[top] == nil, "first row: UP is the game's")
  local before = nav.refreshes
  nav.jumps.DOWN[bottom](bottom)
  assert(top.name == names[cols + 1], "DOWN past the last row scrolls one row")
  assert(nav.targets.DOWN[bottom] == nil and nav.targets.UP[top] == top, "targets follow the offset")
  assert(nav.refreshes == before + 1, "shown cells changed: one re-scan")
  nav.jumps.UP[top](top)
  assert(top.name == names[1], "UP past the first row scrolls back")

  -- test_pad_down_into_a_short_last_row_lands_on_a_shown_cell
  local seventh = grid.cells[last + 7]
  assert(nav.targets.DOWN[seventh] == grid.cells[last + 4], "the last 4 names fill 4 columns: DOWN goes to the 4th")
  nav.jumps.DOWN[seventh](grid.cells[last + 4])
  assert(grid.cells[last + 4].name == names[#names], "one row down, the landing cell holds the last name")
  assert(not grid.cells[last + 5]:IsShown(), "the cell after it is past the names")

  -- test_scroll_without_a_change_in_shown_cells_does_not_rescan
  local full = addNames(cols * (ROWS + 1))
  grid:setNames(full)
  local corner = grid.cells[cols * ROWS]
  assert(nav.targets.DOWN[corner] == corner, "a full next row: the last column stays on itself")
  local rescans = nav.refreshes
  grid:scrollBy(1)
  assert(nav.refreshes == rescans, "every cell still shown: no re-scan")

  -- test_without_twitch_emotes_no_error
  FakeTwitchEmotes.Uninstall()
  local ok, err = pcall(grid.setNames, grid, { "Kappa" })
  assert(ok and not grid.cells[1]:IsShown(), "unknown entry: hidden cell, no error " .. tostring(err))
  _G.GameTooltip = savedTip
end
