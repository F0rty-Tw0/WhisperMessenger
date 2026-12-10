local FakeUI = require("tests.helpers.fake_ui")
local RetailHud = require("tests.helpers.retail_hud")
local Hud = require("WhisperMessenger.UI.Theme.Hud")
local ChromeBuilder = require("WhisperMessenger.UI.MessengerWindow.ChromeBuilder")
local ModernChrome = require("WhisperMessenger.UI.MessengerWindow.ChromeBuilder.ModernChrome")
local BlizzardChrome = require("WhisperMessenger.UI.MessengerWindow.ChromeBuilder.BlizzardChrome")
local RetailChrome = require("WhisperMessenger.UI.MessengerWindow.ChromeBuilder.RetailChrome")

local NAME = "WhisperMessengerTestWindow"

local function uiParent(factory)
  return factory.CreateFrame("Frame", "UIParent", nil)
end

return function()
  -- test_modern_look_builds_a_backdrop_frame_with_the_given_name
  do
    local factory = FakeUI.NewFactory()
    local frame, branch = ChromeBuilder.CreateWindowFrame(factory, uiParent(factory), false, NAME)
    assert(frame.name == NAME, "the frame takes the given name")
    assert(frame.template == "BackdropTemplate", "modern look: BackdropTemplate")
    assert(branch == ModernChrome, "modern look: ModernChrome builds the chrome")
  end

  -- test_classic_hud_builds_the_inset_template_with_the_given_name
  do
    Hud.Configure("classic")
    local factory = FakeUI.NewFactory()
    local ok, err = pcall(function()
      local frame, branch = ChromeBuilder.CreateWindowFrame(factory, uiParent(factory), true, NAME)
      assert(frame.name == NAME and frame.template == "BasicFrameTemplateWithInset", "classic HUD: inset template, given name")
      assert(branch == BlizzardChrome, "classic HUD: BlizzardChrome builds the chrome")
    end)
    Hud.Configure("off")
    assert(ok, err)
  end

  -- test_retail_hud_builds_the_button_frame_template_with_the_given_name
  RetailHud.With(function()
    local factory = FakeUI.NewFactory()
    local frame, branch = ChromeBuilder.CreateWindowFrame(factory, uiParent(factory), true, NAME)
    assert(frame.name == NAME and frame.template == "ButtonFrameTemplate", "retail HUD: ButtonFrameTemplate, given name")
    assert(branch == RetailChrome, "retail HUD: RetailChrome builds the chrome")
  end)

  -- test_retail_hud_without_the_template_falls_back_to_the_classic_hud
  RetailHud.With(function()
    local factory = RetailHud.Factory(FakeUI, { missing = { ButtonFrameTemplate = true } })
    local frame, branch = ChromeBuilder.CreateWindowFrame(factory, uiParent(factory), true, NAME)
    assert(frame.name == NAME and frame.template == "BasicFrameTemplateWithInset", "fallback keeps the given name")
    assert(branch == BlizzardChrome and Hud.Style() == "classic", "fallback drops the session to the classic HUD")
  end)

  -- test_messenger_window_keeps_its_name
  do
    local factory = FakeUI.NewFactory()
    local chrome = ChromeBuilder.Build(factory, uiParent(factory), { width = 900, height = 580 }, {})
    assert(chrome.frame.name == "WhisperMessengerWindow", "the messenger frame name must not change")
  end
end
