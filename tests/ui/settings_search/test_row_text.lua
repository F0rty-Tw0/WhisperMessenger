local FakeUI = require("tests.helpers.fake_ui")
local RowText = require("WhisperMessenger.UI.MessengerWindow.SettingsSearch.RowText")

local function shownFrame(factory, parent)
  local frame = factory.CreateFrame("Frame", nil, parent)
  frame:Show()

  return frame
end

local function shownText(parent, text)
  local fontString = parent:CreateFontString(nil, "OVERLAY")
  fontString:SetText(text)
  fontString:Show()

  return fontString
end

return function()
  -- test_terms_trim_lowercase_and_split
  do
    local t = RowText.Terms("  Window   OPACITY ")
    assert(#t == 2 and t[1] == "window" and t[2] == "opacity")
    assert(RowText.Terms("   ") == nil and RowText.Terms("") == nil and RowText.Terms(nil) == nil)
  end

  -- test_collect_reads_a_fontstring_row
  do
    local factory = FakeUI.NewFactory()
    local page = shownFrame(factory, nil)
    local fs = shownText(page, "Window Scale")
    assert(RowText.Collect(fs) == "window scale")
  end

  -- test_collect_reads_shown_descendant_labels
  do
    local factory = FakeUI.NewFactory()
    local row = shownFrame(factory, nil)
    local child = shownFrame(factory, row)
    shownText(child, "Show Timestamps")
    assert(string.find(RowText.Collect(row), "show timestamps", 1, true))
  end

  -- test_collect_skips_hidden_descendants
  do
    local factory = FakeUI.NewFactory()
    local row = shownFrame(factory, nil)
    shownText(row, "Font Family")
    local child = factory.CreateFrame("Frame", nil, row)
    shownText(child, "Dropdown Option")
    local text = RowText.Collect(row)
    assert(string.find(text, "font family", 1, true))
    assert(not string.find(text, "dropdown option", 1, true))
  end

  -- test_collect_reads_search_text_and_tooltip_fields
  do
    local factory = FakeUI.NewFactory()
    local row = shownFrame(factory, nil)
    local button = shownFrame(factory, row)
    row._wmSearchText = "Hides the window"
    button._tooltipTitle = "Modern"
    button._tooltipText = "Flat look"
    local text = RowText.Collect(row)
    assert(string.find(text, "hides the window", 1, true))
    assert(string.find(text, "modern", 1, true))
    assert(string.find(text, "flat look", 1, true))
  end

  -- test_collect_follows_a_section_label_link
  do
    local factory = FakeUI.NewFactory()
    local page = shownFrame(factory, nil)
    local texture = page:CreateTexture(nil, "ARTWORK")
    texture:Show()
    texture._wmSearchLabel = shownText(page, "Privacy")
    assert(string.find(RowText.Collect(texture), "privacy", 1, true))
  end

  -- test_collect_skips_secret_text
  do
    local factory = FakeUI.NewFactory()
    local row = shownFrame(factory, nil)
    shownText(row, "Plain Label")
    local secret = shownText(row, "Secret Name")
    local savedIsSecret = rawget(_G, "issecretvalue")
    rawset(_G, "issecretvalue", function(value)
      return value == secret:GetText()
    end)
    local ok, result = pcall(RowText.Collect, row)
    rawset(_G, "issecretvalue", savedIsSecret)
    assert(ok, result)
    assert(string.find(result, "plain label", 1, true))
    assert(not string.find(result, "secret name", 1, true))
  end

  -- test_matches_needs_every_term
  do
    assert(RowText.Matches("window opacity (inactive)", RowText.Terms("OPACITY window")))
    assert(not RowText.Matches("window opacity (inactive)", RowText.Terms("opacity scale")))
  end
end
