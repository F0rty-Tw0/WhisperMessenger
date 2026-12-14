local FakeUI = require("tests.helpers.fake_ui")
local PageRows = require("WhisperMessenger.UI.MessengerWindow.SettingsSearch.PageRows")

local function placeAt(frame, top)
  rawset(frame, "GetTop", function()
    return top
  end)

  return frame
end

local function shownFrame(factory, parent, top)
  local frame = factory.CreateFrame("Frame", nil, parent)
  frame:Show()

  return placeAt(frame, top)
end

local function shownText(parent, text, top)
  local fontString = parent:CreateFontString(nil, "OVERLAY")
  fontString:SetText(text)
  fontString:Show()

  return placeAt(fontString, top)
end

-- Children are built out of screen order on purpose.
local function buildPage()
  local factory = FakeUI.NewFactory()
  local page = factory.CreateFrame("Frame", nil, nil)
  page:Show()
  local parts = {}
  parts.rowB = shownFrame(factory, page, 300)
  parts.header = shownText(page, "Appearance", 500)
  parts.header._wmSearchKeep = true
  parts.section = shownText(page, "Privacy", 400)
  parts.section._wmSearchSection = true
  parts.rowA = shownFrame(factory, page, 350)
  parts.preview = shownFrame(factory, page, 450)
  parts.preview._wmSearchIgnore = true
  parts.hiddenRow = placeAt(factory.CreateFrame("Frame", nil, page), 320)

  return page, parts
end

return function()
  local page, parts = buildPage()
  local entries, ordered = PageRows.List(page)

  -- test_list_sorts_top_down_when_every_top_is_known
  assert(ordered == true)
  assert(entries[1].frame == parts.header)
  assert(entries[2].frame == parts.section)
  assert(entries[3].frame == parts.rowA)
  assert(entries[4].frame == parts.rowB)

  -- test_list_kinds
  assert(entries[1].kind == "keep" and entries[2].kind == "section" and entries[3].kind == "row")
  assert(entries[4].kind == "row")

  -- test_list_skips_ignored_and_hidden
  assert(#entries == 4)

  -- test_list_is_unordered_when_a_top_is_missing
  do
    local factory = FakeUI.NewFactory()
    local pageWithoutGeometry = factory.CreateFrame("Frame", nil, nil)
    pageWithoutGeometry:Show()
    shownFrame(factory, pageWithoutGeometry, 300)
    local loose = factory.CreateFrame("Frame", nil, pageWithoutGeometry)
    loose:Show()
    local looseEntries, unordered = PageRows.List(pageWithoutGeometry)
    assert(unordered == false)
    assert(#looseEntries == 2)
  end
end
