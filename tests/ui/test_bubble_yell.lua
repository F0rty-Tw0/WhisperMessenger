local FakeUI = require("tests.helpers.fake_ui")
local BubbleFrame = require("WhisperMessenger.UI.ChatBubble.BubbleFrame")
local FramePool = require("WhisperMessenger.UI.ChatBubble.FramePool")
local Fonts = require("WhisperMessenger.UI.Theme.Fonts")
local Theme = require("WhisperMessenger.UI.Theme")

local GAME_YELL = { r = 0.9, g = 0.1, b = 0.2 }

local function newSetup()
  local factory = FakeUI.NewFactory()
  local content = factory.CreateFrame("Frame", nil, nil)
  content:SetSize(400, 600)
  FramePool.initPool(content)
  return { content = content, pooled = FramePool.getFactory(factory, content), factory = factory }
end

local function draw(setup, message)
  message.text = message.text or "hello"
  message.kind = "user"
  message.direction = message.direction or "in"
  return BubbleFrame.CreateBubble(setup.pooled, setup.content, message, { persistentFactory = setup.factory })
end

local function assertTextColor(bubble, r, g, b, label)
  local color = bubble.text.textColor
  assert(
    color[1] == r and color[2] == g and color[3] == b,
    label .. ": got " .. tostring(color[1]) .. ", " .. tostring(color[2]) .. ", " .. tostring(color[3])
  )
end

local function test_incoming_yell_uses_game_yell_color()
  assertTextColor(draw(newSetup(), { speech = "YELL" }), 0.9, 0.1, 0.2, "incoming yell")
end

local function test_outgoing_yell_uses_game_yell_color()
  assertTextColor(draw(newSetup(), { speech = "YELL", direction = "out" }), 0.9, 0.1, 0.2, "outgoing yell")
end

local function test_yell_color_wins_over_font_color_setting()
  Fonts.SetFontColor("gold")
  assertTextColor(draw(newSetup(), { speech = "YELL" }), 0.9, 0.1, 0.2, "incoming yell with a font color")
  assertTextColor(draw(newSetup(), { speech = "YELL", direction = "out" }), 0.9, 0.1, 0.2, "outgoing yell with a font color")
end

local function test_yell_falls_back_without_chat_type_info()
  rawset(_G, "ChatTypeInfo", nil)
  assertTextColor(draw(newSetup(), { speech = "YELL" }), 1, 0.25, 0.25, "no ChatTypeInfo")
end

local function test_yell_falls_back_without_yell_entry()
  rawset(_G, "ChatTypeInfo", {})
  assertTextColor(draw(newSetup(), { speech = "YELL" }), 1, 0.25, 0.25, "no ChatTypeInfo.YELL")
end

local function test_redrawn_yell_follows_a_game_color_change()
  local setup = newSetup()
  local message = { speech = "YELL" }
  draw(setup, message)
  FramePool.releaseAll(setup.content)
  rawset(_G, "ChatTypeInfo", { YELL = { r = 0.3, g = 0.4, b = 0.5 } })
  assertTextColor(draw(setup, message), 0.3, 0.4, 0.5, "yell after a color change")
end

local function test_say_keeps_the_normal_text_color()
  local received, sent = Theme.COLORS.text_received, Theme.COLORS.text_sent
  assertTextColor(draw(newSetup(), { speech = "SAY" }), received[1], received[2], received[3], "incoming say")
  assertTextColor(draw(newSetup(), { speech = "SAY", direction = "out" }), sent[1], sent[2], sent[3], "outgoing say")
end

local function test_yell_with_mention_keeps_the_mention_fill()
  local yell = draw(newSetup(), { speech = "YELL", mention = true })
  local mention = draw(newSetup(), { mention = true })
  assertTextColor(yell, 0.9, 0.1, 0.2, "yell with a mention")
  local base = Theme.COLORS.bg_bubble_in
  local fill, expected = yell.bgFills[1].color, mention.bgFills[1].color
  for index = 1, 3 do
    assert(fill[index] == expected[index], "yell with a mention has the mention fill")
  end
  assert(fill[1] ~= base[1] or fill[2] ~= base[2] or fill[3] ~= base[3], "the mention fill differs from the plain one")
end

local function test_pooled_bubble_drops_the_yell_color()
  local setup = newSetup()
  local yell = draw(setup, { speech = "YELL" })
  local yellFrame = yell.frame
  FramePool.releaseAll(setup.content)
  local say = draw(setup, { speech = "SAY" })
  assert(say.frame == yellFrame, "the pooled bubble is reused")
  local received = Theme.COLORS.text_received
  assertTextColor(say, received[1], received[2], received[3], "reused bubble")
end

return function()
  local savedInfo = rawget(_G, "ChatTypeInfo")
  local tests = {
    test_incoming_yell_uses_game_yell_color,
    test_outgoing_yell_uses_game_yell_color,
    test_yell_color_wins_over_font_color_setting,
    test_yell_falls_back_without_chat_type_info,
    test_yell_falls_back_without_yell_entry,
    test_redrawn_yell_follows_a_game_color_change,
    test_say_keeps_the_normal_text_color,
    test_yell_with_mention_keeps_the_mention_fill,
    test_pooled_bubble_drops_the_yell_color,
  }
  for _, test in ipairs(tests) do
    rawset(_G, "ChatTypeInfo", { YELL = GAME_YELL })
    local ok, err = pcall(test)
    Fonts.SetFontColor("default")
    rawset(_G, "ChatTypeInfo", savedInfo)
    if not ok then
      error(err, 0)
    end
  end
end
