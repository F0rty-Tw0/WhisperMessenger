local FakeUI = require("tests.helpers.fake_ui")
local FakeClock = require("tests.helpers.fake_clock")
local FakeTwitchEmotes = require("tests.helpers.fake_twitch_emotes")
local BubbleFrame = require("WhisperMessenger.UI.ChatBubble.BubbleFrame")
local ContextMenu = require("WhisperMessenger.UI.ChatBubble.ContextMenu")
local FramePool = require("WhisperMessenger.UI.ChatBubble.FramePool")
local TwitchEmoteAnimator = require("WhisperMessenger.UI.TwitchEmotes.Animator")
local TwitchEmoteSource = require("WhisperMessenger.UI.TwitchEmotes.Source")
local BubbleColors = require("WhisperMessenger.UI.Theme.BubbleColors")
local Fonts = require("WhisperMessenger.UI.Theme.Fonts")
local Theme = require("WhisperMessenger.UI.Theme")

local GAME_YELL = { r = 1, g = 0.2, b = 0.4 }
-- An exclamation mark in the color of the text, and a space.
local MARK = "! "
local KAPPA = "Interface\\AddOns\\TwitchEmotes\\Emotes\\TwitchTV\\Kappa.tga"

local function newSetup(factoryOptions)
  local factory = FakeUI.NewFactory(factoryOptions)
  local content = factory.CreateFrame("Frame", nil, nil)
  content:SetSize(400, 600)
  FramePool.initPool(content)
  return { content = content, pooled = FramePool.getFactory(factory, content), factory = factory }
end

local function draw(setup, message, copyText)
  message.text = message.text or "hello"
  message.kind = "user"
  message.direction = message.direction or "in"
  return BubbleFrame.CreateBubble(setup.pooled, setup.content, message, { persistentFactory = setup.factory, copyText = copyText })
end

local function assertText(bubble, expected, label)
  local shown = bubble.text:GetText()
  assert(shown == expected, label .. ": got " .. tostring(shown))
end

local function assertTextColor(bubble, color, label)
  local shown = bubble.text.textColor
  assert(
    shown[1] == color[1] and shown[2] == color[2] and shown[3] == color[3],
    label .. ": got " .. tostring(shown[1]) .. ", " .. tostring(shown[2]) .. ", " .. tostring(shown[3])
  )
end

local function assertYellColor(r, g, b, label)
  local color = BubbleColors.YellColor()
  assert(
    color[1] == r and color[2] == g and color[3] == b,
    label .. ": got " .. tostring(color[1]) .. ", " .. tostring(color[2]) .. ", " .. tostring(color[3])
  )
end

-- Runs body as the paladin Arthas, whose name a mention colours.
local function asArthas(body)
  local savedName, savedClass, savedColors = _G.UnitName, _G.UnitClass, _G.RAID_CLASS_COLORS
  rawset(_G, "UnitName", function()
    return "Arthas"
  end)
  rawset(_G, "UnitClass", function()
    return "Paladin", "PALADIN"
  end)
  _G.RAID_CLASS_COLORS = { PALADIN = { r = 244 / 255, g = 140 / 255, b = 186 / 255 } }
  local ok, err = pcall(body)
  rawset(_G, "UnitName", savedName)
  rawset(_G, "UnitClass", savedClass)
  _G.RAID_CLASS_COLORS = savedColors
  assert(ok, err)
end

local function withTwitchEmotes(body)
  FakeTwitchEmotes.Install()
  TwitchEmoteSource.SetEnabled(true)
  FakeClock.Install(0)
  local ok, err = pcall(body)
  FakeClock.Uninstall()
  FakeTwitchEmotes.Uninstall()
  assert(ok, err)
end

local function test_yell_starts_with_the_mark()
  assertText(draw(newSetup(), { speech = "YELL" }), MARK .. "hello", "incoming yell")
  assertText(draw(newSetup(), { speech = "YELL", direction = "out" }), MARK .. "hello", "outgoing yell")
end

local function test_yell_follows_a_game_color_change()
  local setup = newSetup()
  local message = { speech = "YELL" }
  draw(setup, message)
  FramePool.releaseAll(setup.content)
  rawset(_G, "ChatTypeInfo", { YELL = { r = 0, g = 0.4, b = 0.6 } })
  assertTextColor(draw(setup, message), { 0, 0.4, 0.6 }, "yell after a color change")
end

local function test_other_lines_have_no_mark()
  assertText(draw(newSetup(), { speech = "SAY" }), "hello", "incoming say")
  assertText(draw(newSetup(), { speech = "SAY", direction = "out" }), "hello", "outgoing say")
  assertText(draw(newSetup(), { channel = "CHANNEL" }), "hello", "Trade line")
  assertText(draw(newSetup(), { channel = "WOW" }), "hello", "whisper")
end

local function test_pooled_bubble_drops_the_mark()
  local setup = newSetup()
  local yellFrame = draw(setup, { speech = "YELL" }).frame
  FramePool.releaseAll(setup.content)
  local say = draw(setup, { speech = "SAY" })
  assert(say.frame == yellFrame, "the pooled bubble is reused")
  assertText(say, "hello", "reused bubble")
  assertTextColor(say, Theme.COLORS.text_received, "reused bubble")
end

local function test_yell_has_the_games_yell_color()
  assertTextColor(draw(newSetup(), { speech = "YELL" }), { 1, 0.2, 0.4 }, "incoming yell")
  assertTextColor(draw(newSetup(), { speech = "YELL", direction = "out" }), { 1, 0.2, 0.4 }, "outgoing yell")
end

local function test_say_has_the_normal_text_color()
  assertTextColor(draw(newSetup(), { speech = "SAY" }), Theme.COLORS.text_received, "incoming say")
  assertTextColor(draw(newSetup(), { speech = "SAY", direction = "out" }), Theme.COLORS.text_sent, "outgoing say")
end

local function test_yell_color_wins_over_the_font_color_setting()
  Fonts.SetFontColor("gold")
  local gold = { Fonts.GetFontColorRGBA()[1], Fonts.GetFontColorRGBA()[2], Fonts.GetFontColorRGBA()[3] }
  assertTextColor(draw(newSetup(), { speech = "YELL" }), { 1, 0.2, 0.4 }, "incoming yell with a font color")
  assertTextColor(draw(newSetup(), { speech = "YELL", direction = "out" }), { 1, 0.2, 0.4 }, "outgoing yell with a font color")
  assertTextColor(draw(newSetup(), { speech = "SAY" }), gold, "say in gold")
end

-- A line whose text already holds the mark measures the same as a yell.
local function test_bubble_size_counts_the_mark()
  local yell = draw(newSetup(), { speech = "YELL" })
  local same = draw(newSetup(), { text = MARK .. "hello" })
  local plain = draw(newSetup(), { speech = "SAY" })
  assert(yell.frame:GetWidth() == same.frame:GetWidth(), "width with the mark, got " .. tostring(yell.frame:GetWidth()))
  assert(yell.frame:GetWidth() > plain.frame:GetWidth(), "wider than the same words as a say")
end

local function test_long_yell_gets_the_lines_the_mark_adds()
  local function heightOf(message)
    return draw(newSetup({ wrap = true }), message).height
  end
  -- The longest text that still fits on one line, so any mark adds a line.
  local words = "a"
  local oneLine = heightOf({ speech = "SAY", text = words })
  while heightOf({ speech = "SAY", text = words .. "a" }) == oneLine do
    words = words .. "a"
  end
  local yell = heightOf({ speech = "YELL", text = words })
  assert(yell == heightOf({ text = MARK .. words }), "height with the mark, got " .. tostring(yell))
  assert(yell > oneLine, "the mark wraps this text onto one more line")
end

local function test_yell_with_mention_keeps_tint_and_name_color()
  asArthas(function()
    local yell = draw(newSetup(), { speech = "YELL", mention = true, text = "hi Arthas" })
    local mention = draw(newSetup(), { mention = true, text = "hi Arthas" })
    assertText(yell, MARK .. "hi |cfff48cbaArthas|r", "yell naming the player")
    local base = Theme.COLORS.bg_bubble_in
    local fill, expected = yell.bgFills[1].color, mention.bgFills[1].color
    for index = 1, 3 do
      assert(fill[index] == expected[index], "yell with a mention has the mention fill")
    end
    assert(fill[1] ~= base[1] or fill[2] ~= base[2] or fill[3] ~= base[3], "the mention fill differs from the plain one")
  end)
end

local function test_yell_formats_links_and_emotes_as_a_say_does()
  withTwitchEmotes(function()
    local text = "Kappa https://example.com |cff0070dd|Hitem:19019|h[Thunderfury]|h|r"
    local say = draw(newSetup(), { speech = "SAY", text = text }).text:GetText()
    assert(string.find(say, KAPPA, 1, true) and string.find(say, "|Hitem:19019|h", 1, true), "precondition: formatted, got " .. say)
    assertText(draw(newSetup(), { speech = "YELL", text = text }), MARK .. say, "yell with a link and an emote")
  end)
end

local function test_mark_stays_while_an_emote_plays()
  withTwitchEmotes(function()
    local setup = newSetup()
    local driver = TwitchEmoteAnimator.Attach(setup.content, setup.factory)
    setup.content:Show()
    local yell = draw(setup, { speech = "YELL", text = "modCheck" })
    yell.frame:Show()
    yell.text:Show()
    local first = yell.text:GetText()
    FakeClock.Set(3.5 / TwitchEmoteSource.Lookup("modCheck").anim.framerate)
    FakeClock.Tick(driver, 0.05)
    local later = yell.text:GetText()
    assert(later ~= first, "precondition: the emote moved to another frame")
    assert(string.sub(later, 1, #MARK) == MARK, "mark kept, got " .. later)
    FramePool.releaseAll(setup.content)
    FakeClock.Tick(driver, 0.05)
  end)
end

local function test_copy_reply_and_message_hold_the_plain_words()
  local copied
  local message = { speech = "YELL" }
  local yell = draw(newSetup(), message, function(text)
    copied = text
  end)
  local button = yell.frame._copyButton
  button:GetScript("OnClick")(button)
  assert(copied == "hello", "hover copy, got " .. tostring(copied))

  local savedOpen = ContextMenu.Open
  local menuText
  ContextMenu.Open = function(text)
    menuText = text
  end
  yell.frame:GetScript("OnMouseDown")(yell.frame, "RightButton")
  ContextMenu.Open = savedOpen
  assert(menuText == "hello", "menu copy, got " .. tostring(menuText))

  assert(message.text == "hello", "search, reply quote and list preview read message.text")
end

local function test_yell_color_is_the_games()
  assertYellColor(1, 0.2, 0.4, "ChatTypeInfo.YELL")
  rawset(_G, "ChatTypeInfo", { YELL = { r = 0.3, g = 0.4, b = 0.5 } })
  assertYellColor(0.3, 0.4, 0.5, "after a color change")
end

local function test_yell_color_falls_back_without_the_games()
  rawset(_G, "ChatTypeInfo", nil)
  assertYellColor(1, 0.25, 0.25, "no ChatTypeInfo")
  rawset(_G, "ChatTypeInfo", {})
  assertYellColor(1, 0.25, 0.25, "no ChatTypeInfo.YELL")
end

return function()
  local savedInfo = rawget(_G, "ChatTypeInfo")
  local tests = {
    test_yell_starts_with_the_mark,
    test_yell_follows_a_game_color_change,
    test_other_lines_have_no_mark,
    test_pooled_bubble_drops_the_mark,
    test_yell_has_the_games_yell_color,
    test_say_has_the_normal_text_color,
    test_yell_color_wins_over_the_font_color_setting,
    test_bubble_size_counts_the_mark,
    test_long_yell_gets_the_lines_the_mark_adds,
    test_yell_with_mention_keeps_tint_and_name_color,
    test_yell_formats_links_and_emotes_as_a_say_does,
    test_mark_stays_while_an_emote_plays,
    test_copy_reply_and_message_hold_the_plain_words,
    test_yell_color_is_the_games,
    test_yell_color_falls_back_without_the_games,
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
