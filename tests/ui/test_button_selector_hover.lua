local FakeUI = require("tests.helpers.fake_ui")
local Hud = require("WhisperMessenger.UI.Theme.Hud")
local ButtonSelector = require("WhisperMessenger.UI.MessengerWindow.AppearanceSettings.ButtonSelector")

local OPTIONS = {
  { key = "a", label = "Alpha" },
  { key = "b", label = "Beta" },
  { key = "c", label = "Gamma", disabled = true, disabledReason = "Not here." },
}

local function build(hudStyle, withHook)
  Hud.Configure(hudStyle or "off")
  local factory = FakeUI.NewFactory()
  local parent = factory.CreateFrame("Frame", "UIParent", nil)
  local hovers, changes = {}, {}
  local spec = {
    labelText = "Mode",
    optionsList = OPTIONS,
    fallbackKey = "a",
    initial = "a",
    onChange = function(key)
      changes[#changes + 1] = key
    end,
  }
  if withHook ~= false then
    spec.onHover = function(key)
      hovers[#hovers + 1] = key == nil and "<nil>" or key
    end
  end
  local selector = ButtonSelector.Create(factory, parent, spec)
  Hud.Configure("off")
  return selector, hovers, changes
end

local function hover(btn)
  btn:GetScript("OnEnter")(btn)
  btn:GetScript("OnLeave")(btn)
end

return function()
  -- test_enter_reports_key_and_leave_reports_nil
  do
    local selector, hovers = build()
    hover(selector.buttons[2])
    local got = table.concat(hovers, ",")
    assert(got == "b,<nil>", "enter reports the key, leave reports nil, got " .. got)
  end

  -- test_hover_never_fires_on_change
  do
    local selector, _, changes = build()
    hover(selector.buttons[2])
    assert(#changes == 0, "hovering saves nothing")
    assert(selector.buttons[1]._selected == true, "hover keeps the selection")
  end

  -- test_disabled_option_does_not_report
  do
    local selector, hovers = build()
    hover(selector.buttons[3])
    assert(#hovers == 0, "disabled option stays silent, got " .. table.concat(hovers, ","))
  end

  -- test_hud_buttons_report_too
  do
    local selector, hovers = build("classic")
    assert(selector.buttons[2]._native == true, "fixture: HUD button")
    hover(selector.buttons[2])
    assert(table.concat(hovers, ",") == "b,<nil>", "HUD option reports hover")
  end

  -- test_without_hook_hover_still_paints
  do
    local selector = build("off", false)
    local beta = selector.buttons[2]
    beta:GetScript("OnEnter")(beta)
    assert(beta.hover.shown == true, "hover wash still shows without onHover")
    beta:GetScript("OnLeave")(beta)
  end
end
