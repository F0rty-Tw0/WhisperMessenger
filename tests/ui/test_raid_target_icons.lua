require("tests.helpers.fake_ui")
local Hyperlinks = require("WhisperMessenger.UI.Hyperlinks")
local ReactionAssets = require("WhisperMessenger.UI.ChatBubble.ReactionAssets")

local SKULL = "|TInterface\\TargetingFrame\\UI-RaidTargetingIcon_8:0|t"
local STAR = "|TInterface\\TargetingFrame\\UI-RaidTargetingIcon_1:0|t"
local ICONS = { skull = SKULL, rt8 = SKULL, star = STAR, rt1 = STAR }

-- Stands in for the client's own function: {tag} becomes an icon, {g1} the
-- members of raid group 1, and each only while its "no" flag is not set.
local function replaceIconAndGroupExpressions(text, noIcons, noGroups)
  return (text:gsub("{(%w+)}", function(tag)
    if tag == "g1" and not noGroups then
      return "[Ann Bob]"
    end
    return not noIcons and ICONS[tag:lower()] or nil
  end))
end

return function()
  local savedChatInfo = _G.C_ChatInfo
  _G.C_ChatInfo = { ReplaceIconAndGroupExpressions = replaceIconAndGroupExpressions }

  -- test_raid_target_tags_become_icons
  do
    local text = ReactionAssets.FormatTextForDisplay("{skull} first, {rt1} next")
    assert(text == SKULL .. " first, " .. STAR .. " next", "tags show as icons, got: " .. text)
  end

  -- test_raid_target_tags_become_icons_in_a_bubble
  do
    local text = Hyperlinks.FormatTextForDisplay("{skull}{star}")
    assert(text == SKULL .. STAR, "a bubble shows icons, got: " .. text)
  end

  -- test_emoji_next_to_a_raid_target_icon_still_shows
  do
    local key = ReactionAssets.KEYS[1]
    local text = ReactionAssets.FormatTextForDisplay(":" .. key .. ": {skull}")
    assert(text == ReactionAssets.GetInlineTextureMarkup(key) .. " " .. SKULL, "emoji and icon both show, got: " .. text)
  end

  -- test_raid_group_tags_stay_text
  do
    local text = ReactionAssets.FormatTextForDisplay("{g1} go left")
    assert(text == "{g1} go left", "a whisper never lists a raid group, got: " .. text)
  end

  -- test_link_names_keep_their_text
  do
    local link = "|cffffffff|Hitem:1::::|h[A {skull} item]|h|r"
    local text = Hyperlinks.FormatTextForDisplay(link)
    assert(text == link, "the inside of a link is left alone, got: " .. text)
  end

  -- test_client_without_the_function_keeps_the_text
  do
    _G.C_ChatInfo = {}
    assert(ReactionAssets.FormatTextForDisplay("{skull}") == "{skull}", "text stays readable without the API")
    _G.C_ChatInfo = nil
    assert(ReactionAssets.FormatTextForDisplay("{skull}") == "{skull}", "text stays readable without C_ChatInfo")
  end

  _G.C_ChatInfo = savedChatInfo
end
