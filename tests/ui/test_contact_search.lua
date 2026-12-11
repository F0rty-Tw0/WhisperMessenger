local DataBuilder = require("WhisperMessenger.UI.ContactsList.DataBuilder")
local ContactSearch = require("WhisperMessenger.UI.MessengerWindow.MessengerWindow.ContactSearch")
local Localization = require("WhisperMessenger.Locale.Localization")

return function()
  -- test_snapshot_and_empty_query_do_not_read_message_history
  do
    local reads = 0
    local message = setmetatable({}, {
      __index = function(_, key)
        reads = reads + 1
        if key == "text" then
          return "Old retained message"
        end
        if key == "playerName" then
          return "Khadgar"
        end
      end,
    })
    local conversation = {
      displayName = "Jaina-Proudmoore",
      messages = { message },
    }
    local items = DataBuilder.BuildItems({
      ["me::WOW::jaina-proudmoore"] = conversation,
    })

    assert(reads == 0, "building contacts must not read retained message fields; reads: " .. reads)
    assert(items[1].searchText == nil, "snapshot must not build a persisted-style full-history search string")
    assert(items[1].conversation == conversation, "snapshot should retain its transient conversation reference")

    local visible = ContactSearch.BuildVisibleContacts(items, "")
    assert(#visible == 1, "empty query should retain the contact")
    assert(reads == 0, "empty query must not scan message history")
  end

  -- test_search_matches_metadata_and_retained_history_after_live_changes
  do
    local conversation = {
      displayName = "Arthas-Area52",
      battleTag = "Jaina#1234",
      gameAccountName = "ArcaneAvatar",
      messages = {
        { text = "Meet in Stormwind", playerName = "Khadgar" },
        { text = "Old retained message", playerName = "Anduin" },
      },
    }
    local items = DataBuilder.BuildItems({
      ["me::WOW::arthas-area52"] = conversation,
    })

    local function visibleFor(query)
      return ContactSearch.BuildVisibleContacts(items, ContactSearch.NormalizeSearchQuery(query))
    end
    assert(#visibleFor("1234") == 1, "search should match battle tags")
    assert(#visibleFor("arcaneavatar") == 1, "search should match game account names")
    assert(#visibleFor("old retained") == 1, "search should match every retained message")
    assert(#visibleFor("JAINA stormwind") == 1, "multi-term case-insensitive search should combine metadata and message text")
    assert(#visibleFor("KHADGAR") == 1, "search should match retained message senders")

    table.insert(conversation.messages, { text = "Argent Tournament", playerName = "Tirion" })
    assert(#visibleFor("argent") == 1, "appended message text should become searchable immediately")

    table.remove(conversation.messages, 2)
    assert(#visibleFor("old retained") == 0, "trimmed message text should stop matching immediately")
  end

  -- test_repeated_sender_name_is_lowered_once_per_run
  do
    local messages = {}
    for index = 1, 5 do
      messages[index] = { text = "hello " .. index, playerName = "Khadgar" }
    end
    local items = { { displayName = "Arthas", conversation = { messages = messages } } }

    local originalLower = string.lower
    local senderLowers = 0
    rawset(string, "lower", function(value)
      if value == "Khadgar" then
        senderLowers = senderLowers + 1
      end
      return originalLower(value)
    end)
    local ok, err = pcall(ContactSearch.BuildVisibleContacts, items, "zzz")
    rawset(string, "lower", originalLower)
    if not ok then
      error(err, 0)
    end

    assert(senderLowers == 1, "a sender repeated across messages should be checked once; lowered " .. senderLowers .. " times")
  end

  -- test_multi_term_query_matches_terms_spread_across_fields
  do
    local items = {
      {
        conversationKey = "me::WOW::arthas",
        displayName = "Arthas-Area52",
        note = "Sells Flasks",
        conversation = { messages = { { text = "Meet in Stormwind", playerName = "Khadgar" } } },
      },
    }
    local function visibleFor(query)
      return #ContactSearch.BuildVisibleContacts(items, ContactSearch.NormalizeSearchQuery(query))
    end

    assert(visibleFor("arthas flasks stormwind khadgar") == 1, "each term may match a different field or message")
    assert(visibleFor("stormwind arthas") == 1, "term order must not matter")
    assert(visibleFor("arthas flasks orgrimmar") == 0, "every term must match somewhere in the contact")
    assert(visibleFor("arthas arthas") == 1, "a repeated term is satisfied by one match")
  end

  -- test_multi_term_query_lowers_each_value_once
  do
    local items = { { displayName = "Arthas", conversation = { messages = { { text = "Meet In Stormwind" } } } } }

    local originalLower = string.lower
    local textLowers = 0
    rawset(string, "lower", function(value)
      if value == "Meet In Stormwind" then
        textLowers = textLowers + 1
      end
      return originalLower(value)
    end)
    local ok, visible = pcall(ContactSearch.BuildVisibleContacts, items, "zzz qqq yyy")
    rawset(string, "lower", originalLower)
    if not ok then
      error(visible, 0)
    end

    assert(#visible == 0, "no term matches, so the contact stays hidden")
    assert(textLowers == 1, "a message text should be lowered once however many terms there are; lowered " .. textLowers .. " times")
  end

  -- test_search_matches_faction_in_the_players_language
  do
    local items = { { displayName = "Thrall", factionName = "Horde" } }
    local function visibleFor(query)
      return #ContactSearch.BuildVisibleContacts(items, ContactSearch.NormalizeSearchQuery(query))
    end

    Localization.Configure({ language = "ruRU" })
    local translated = visibleFor("Орда")
    local english = visibleFor("horde")
    Localization.Configure({ language = "enUS" })

    assert(translated == 1, "a ruRU player should find a Horde contact by the faction name they see")
    assert(english == 1, "the English faction name should still match")
  end
end
