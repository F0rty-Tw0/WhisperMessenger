local AnimatedFactory = require("tests.helpers.animated_factory")
local FakeUI = require("tests.helpers.fake_ui")
local FramePool = require("WhisperMessenger.UI.ChatBubble.FramePool")
local Fonts = require("WhisperMessenger.UI.Theme.Fonts")
local Hud = require("WhisperMessenger.UI.Theme.Hud")
local Theme = require("WhisperMessenger.UI.Theme")
local TypingBubble = require("WhisperMessenger.UI.ChatBubble.TypingBubble")

local MESSAGE = { kind = "typing", direction = "in", playerName = "Arthas", classTag = "MAGE" }

local function makeContent(factory)
  local content = factory.CreateFrame("Frame", nil, nil)
  FramePool.initPool(content)
  return content
end

local function create(factory, content, showIcon)
  return TypingBubble.Create(factory, content, MESSAGE, { showIcon = showIcon })
end

local function sameColor(a, b)
  return a[1] == b[1] and a[2] == b[2] and a[3] == b[3] and a[4] == b[4]
end

return function()
  local factory = FakeUI.NewFactory()

  -- test_modern_bubble_is_a_tinted_pill_with_three_dots
  do
    local bubble = create(factory, makeContent(factory))
    assert(bubble.silhouette:GetTexture() == Theme.TEXTURES.typing_bubble, "draws the bundled pill with its tail")
    assert(sameColor(bubble.silhouette.vertexColor, Theme.COLORS.bg_bubble_in), "filled like an incoming bubble")
    assert(#bubble.dots == 3, "three dots")
  end

  -- test_bubble_height_matches_reserved_row_height
  do
    local bubble = create(factory, makeContent(factory))
    assert(bubble.height == TypingBubble.Height(), "row estimate and built height agree")
  end

  -- test_icon_only_when_asked
  do
    local bubble = create(factory, makeContent(factory), true)
    assert(bubble.iconFrame ~= nil, "a bubble that opens a group shows the picture")
    assert(create(factory, makeContent(factory), false).iconFrame == nil, "a grouped bubble has none")
  end

  -- test_bubble_grows_one_for_one_with_larger_text_only
  do
    local original = Fonts.GetFontSize()
    local base = create(factory, makeContent(factory)).frame:GetHeight()
    Fonts.SetFontSize(Fonts.DEFAULT_BASE_SIZE + 6)
    assert(create(factory, makeContent(factory)).frame:GetHeight() == base + 6, "as tall as a one-line message")
    Fonts.SetFontSize(Fonts.DEFAULT_BASE_SIZE - 3)
    assert(create(factory, makeContent(factory)).frame:GetHeight() == base, "small text keeps the base size")
    Fonts.SetFontSize(original)
  end

  -- test_recycled_bubble_shows_its_parts_again
  do
    local content = makeContent(factory)
    local first = create(factory, content)
    FramePool.releaseAll(content)
    local again = create(factory, content)
    assert(again.frame == first.frame, "the frame is reused")
    assert(again.silhouette:IsShown() and again.dots[1]:IsShown() and again.dots[3]:IsShown(), "its regions are visible")
  end

  -- test_dots_pulse_in_turn_on_one_shared_period
  do
    local animated = AnimatedFactory.newAnimatedTextureFactory()
    create(animated, makeContent(animated))
    assert(#animated.groups == 3, "one animation per dot, got " .. #animated.groups)
    local period, previousDelay
    for _, group in ipairs(animated.groups) do
      assert(group.playing and group.looping == "REPEAT", "loops from the start")
      local total = 0
      for _, step in ipairs(group.animations) do
        total = total + step.startDelay + step.duration + step.endDelay
      end
      period = period or total
      assert(math.abs(total - period) < 0.001, "same period, so the wave never drifts")
      local delay = group.animations[1].startDelay
      assert(previousDelay == nil or delay > previousDelay, "each dot starts after the one before")
      previousDelay = delay
    end
  end

  -- test_dots_resume_when_the_window_is_reopened
  do
    local animated = AnimatedFactory.newAnimatedTextureFactory()
    local frame = create(animated, makeContent(animated)).frame
    -- WoW fires these on the bubble when an ancestor (the window) hides / shows.
    frame:GetScript("OnHide")(frame)
    assert(not animated.groups[1].playing, "stops while the window is closed")
    frame:GetScript("OnShow")(frame)
    for _, group in ipairs(animated.groups) do
      assert(group.playing, "every dot plays again")
    end
  end

  -- test_native_hud_uses_the_bordered_bubble_without_a_tail
  do
    Hud.Configure("classic")
    local bubble = create(factory, makeContent(factory))
    Hud.Configure("off")
    assert(bubble.silhouette == nil, "no pill in the native look")
    local backdrop = bubble.frame._nativeBackdrop
    assert(backdrop and backdrop.template == "TooltipBackdropTemplate", "same border as the other bubbles")
    assert(sameColor(backdrop.backdropColor, Theme.COLORS.bg_bubble_in), "filled like an incoming bubble")
  end
end
