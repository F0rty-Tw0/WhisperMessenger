local FakeUI = require("tests.helpers.fake_ui")
local FindUI = require("tests.helpers.find_ui")
local Hud = require("WhisperMessenger.UI.Theme.Hud")
local Shapes = require("WhisperMessenger.UI.Helpers.Shapes")
local Theme = require("WhisperMessenger.UI.Theme")
local UnreadCountTable = require("WhisperMessenger.UI.MessengerWindow.NotificationSettings.UnreadCountTable")

-- Layout and looks of the table. The fake UI draws every byte 7 px wide.
local MIN_ROW_HEIGHT = 28
local RADIO_SIZE = 16

local function tableTexts(overrides)
  local texts = {
    title = "Unread counts",
    columns = { "Hidden", "Chat list", "Everywhere" },
    rows = {
      { label = "Whispers", tooltips = { "a", "b", "c" } },
      { label = "Guild", tooltips = { "d", "e", "f" } },
    },
  }
  for key, value in pairs(overrides or {}) do
    texts[key] = value
  end
  return texts
end

local function build(width, overrides)
  local factory = FakeUI.NewFactory({ wrap = true })
  local clicks = {}
  local unreadTable = UnreadCountTable.Create(factory, factory.CreateFrame("Frame", nil, nil), {
    rowKeys = { "whispers", "guild" },
    choiceKeys = { "hidden", "list", "widget" },
    texts = tableTexts(overrides),
    selected = { whispers = "widget", guild = "list" },
    width = width,
    onChange = function(rowKey, value)
      clicks[#clicks + 1] = rowKey .. "=" .. value
    end,
  })
  return unreadTable, clicks
end

local function rowOf(unreadTable, label)
  return FindUI.byLabel(unreadTable.row, label)
end

local function radios(unreadTable, label)
  return FindUI.ofType(rowOf(unreadTable, label), Hud.IsOn() and "CheckButton" or "Button")
end

local function assertChosen(unreadTable, label, expected, case)
  for index, button in ipairs(radios(unreadTable, label)) do
    assert(button._selected == (index == expected), case .. ": button " .. index)
    if button._native then
      assert(button:GetChecked() == (index == expected), case .. ": check mark " .. index)
    end
  end
end

local function columnWidth(unreadTable)
  return FindUI.text(unreadTable.row, "Hidden").width
end

local function test_columns_fit_their_longest_word()
  local unreadTable = build(350)
  assert(columnWidth(unreadTable) == 76, "Everywhere is 70 wide plus 6, got " .. tostring(columnWidth(unreadTable)))
  unreadTable.setTexts(tableTexts({ columns = { "Hidden", "List", "All" } }))
  assert(columnWidth(unreadTable) == 70, "a fifth of the table when the words are short")
  unreadTable.setWidth(160)
  assert(columnWidth(unreadTable) == 40, "never over a quarter of the table")
end

local function test_a_long_column_name_makes_the_header_taller()
  local unreadTable = build(350)
  local header = rowOf(unreadTable, "Unread counts")
  assert(header.height == MIN_ROW_HEIGHT, "one line fits the smallest height")
  assert(unreadTable.row.height == 3 * MIN_ROW_HEIGHT, "header and two rows")
  unreadTable.setTexts(tableTexts({ columns = { "Hidden", "Liste des discussions ouvertes", "Partout" } }))
  assert(header.height > MIN_ROW_HEIGHT, "the header grows")
  assert(unreadTable.row.height == header.height + 2 * MIN_ROW_HEIGHT, "the table grows with it")
  local point, relative, relativePoint = unpack(rowOf(unreadTable, "Whispers").point)
  assert(point == "TOPLEFT" and relative == header and relativePoint == "BOTTOMLEFT", "rows hang below the header")
end

local function test_a_long_row_name_makes_its_row_taller()
  local long = "Gruppe, Schlachtzug, Instanz und noch viel mehr"
  local rows = { { label = long, tooltips = { "a", "b", "c" } }, { label = "Guild", tooltips = { "d", "e", "f" } } }
  local unreadTable = build(350, { rows = rows })
  local tall = rowOf(unreadTable, long)
  assert(tall.height > MIN_ROW_HEIGHT and rowOf(unreadTable, "Guild").height == MIN_ROW_HEIGHT, "only that row grows")
  assert(unreadTable.row.height == 2 * MIN_ROW_HEIGHT + tall.height, "the table grows with it")
  local insets = radios(unreadTable, long)[1].hitRectInsets
  assert(insets[3] == -(tall.height - RADIO_SIZE) / 2, "the clickable area is as tall as the row")
end

local function test_the_whole_cell_is_clickable()
  for _, button in ipairs(radios(build(350), "Guild")) do
    local left, right, top, bottom = unpack(button.hitRectInsets)
    assert(left == -30 and right == -30, "76 wide around a 16 px button")
    assert(top == -6 and bottom == -6, "28 high around a 16 px button")
  end
end

local function test_buttons_sit_under_their_column_name()
  local unreadTable = build(350)
  -- Middles of three 76 px columns, in from the right edge.
  local middles = { -190, -114, -38 }
  local function assertCentred(region, frame, index, case)
    local point, relative, relativePoint, x = unpack(region.point)
    assert(point == "CENTER" and relative == frame and relativePoint == "RIGHT", case .. ": anchor " .. index)
    assert(x == middles[index], case .. ": middle " .. index .. ", got " .. tostring(x))
  end
  for index, name in ipairs({ "Hidden", "Chat list", "Everywhere" }) do
    assertCentred(FindUI.text(unreadTable.row, name), rowOf(unreadTable, "Unread counts"), index, "name")
    for _, label in ipairs({ "Whispers", "Guild" }) do
      assertCentred(radios(unreadTable, label)[index], rowOf(unreadTable, label), index, label)
    end
  end
end

local function test_hover_lights_the_ring()
  local button = radios(build(350), "Guild")[1]
  local function assertRing(color, case)
    for i = 1, 3 do
      assert(button.ring.vertexColor[i] == color[i], case .. ": ring colour part " .. i)
    end
  end
  assertRing(Theme.COLORS.text_secondary, "at rest")
  button.scripts.OnEnter(button)
  assertRing(Theme.COLORS.text_primary, "hovered")
  button.scripts.OnLeave(button)
  assertRing(Theme.COLORS.text_secondary, "left")
end

local function test_a_click_moves_only_its_own_row(look)
  local unreadTable, clicks = build(350)
  local buttons = radios(unreadTable, "Guild")
  assert(#buttons == 3, look .. ": three buttons")
  buttons[1]:SetChecked(true)
  FindUI.click(buttons[1])
  assertChosen(unreadTable, "Guild", 1, look .. " clicked")
  assertChosen(unreadTable, "Whispers", 3, look .. " other row")
  assert(#clicks == 1 and clicks[1] == "guild=hidden", look .. ": one change")
end

local function test_a_click_on_the_chosen_button_keeps_it(look)
  local unreadTable, clicks = build(350)
  local chosen = radios(unreadTable, "Guild")[2]
  -- The game flips a CheckButton before its OnClick runs.
  chosen:SetChecked(false)
  FindUI.click(chosen)
  assertChosen(unreadTable, "Guild", 2, look .. " clicked again")
  assert(#clicks == 1 and clicks[1] == "guild=list", look .. ": same value")
end

local function test_column_names_are_gold_only_with_the_hud(expected, look)
  local unreadTable = build(350)
  unreadTable.applyTheme(Theme)
  local color = FindUI.text(unreadTable.row, "Hidden").textColor
  for i = 1, 4 do
    assert(color[i] == expected[i], look .. ": column name colour part " .. i)
  end
end

local function test_line_and_stripes_use_the_theme()
  local unreadTable = build(350)
  local function textures(label)
    return FindUI.ofType(rowOf(unreadTable, label), "Texture")
  end
  local divider, stripe = Theme.COLORS.divider, Theme.COLORS.bg_contact_hover
  local lines, plain, striped = textures("Unread counts"), textures("Whispers"), textures("Guild")
  assert(#lines == 1 and lines[1].color[4] == divider[4], "a line under the header")
  assert(lines[1].height == Shapes.hairlineThickness(lines[1], 1), "the line is a pixel hairline")
  assert(#plain == 0, "no stripe on the first row")
  assert(#striped == 1 and striped[1].color[4] == stripe[4], "a stripe on the second row")
end

local function test_hover_shows_the_choice_and_its_text()
  local shown = {}
  local savedTooltip = rawget(_G, "GameTooltip")
  rawset(_G, "GameTooltip", {
    SetOwner = function() end,
    SetText = function(_, text)
      shown.title = text
    end,
    AddLine = function(_, text)
      shown.line = text
    end,
    Show = function()
      shown.visible = true
    end,
    Hide = function()
      shown.visible = false
    end,
  })
  local button = radios(build(350), "Guild")[3]
  button.scripts.OnEnter(button)
  local title, line, visible = shown.title, shown.line, shown.visible
  button.scripts.OnLeave(button)
  rawset(_G, "GameTooltip", savedTooltip)
  assert(title == "Everywhere" and line == "f" and visible == true, "column name, then the row's text")
  assert(shown.visible == false, "gone when the mouse leaves")
end

local function test_a_bigger_font_lays_out_again()
  local unreadTable = build(350)
  -- The hidden text that measures words is the only one straight on the table.
  FindUI.ofType(unreadTable.row, "FontString")[1].GetStringWidth = function()
    return 80
  end
  unreadTable.applyTheme(Theme)
  assert(columnWidth(unreadTable) == 86, "measured again")
end

return function()
  Hud.Configure("off")
  test_columns_fit_their_longest_word()
  test_a_long_column_name_makes_the_header_taller()
  test_a_long_row_name_makes_its_row_taller()
  test_the_whole_cell_is_clickable()
  test_buttons_sit_under_their_column_name()
  test_hover_lights_the_ring()
  test_line_and_stripes_use_the_theme()
  test_hover_shows_the_choice_and_its_text()
  test_a_bigger_font_lays_out_again()
  test_column_names_are_gold_only_with_the_hud(Theme.COLORS.text_secondary, "modern")
  test_a_click_moves_only_its_own_row("modern")
  test_a_click_on_the_chosen_button_keeps_it("modern")

  Hud.Configure("classic")
  test_column_names_are_gold_only_with_the_hud(Theme.COLORS.text_title, "native")
  test_a_click_moves_only_its_own_row("native")
  test_a_click_on_the_chosen_button_keeps_it("native")
  Hud.Configure("off")
end
