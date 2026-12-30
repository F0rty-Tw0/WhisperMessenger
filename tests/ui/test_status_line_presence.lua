local StatusLine = require("WhisperMessenger.UI.ConversationPane.StatusLine")

return function()
  -- test_typing_stays_out_of_status_line
  do
    -- The typing bubble in the transcript shows it; the header keeps the availability.
    local line1, line2, color = StatusLine.Build({ displayName = "Arthas", isTyping = true, className = "Mage" }, { status = "CanWhisper" })
    assert(not string.find(line2, "typing", 1, true), "no typing label on line2: " .. line2)
    assert(not string.find(line1, "typing", 1, true), "no typing label on line1: " .. line1)
    assert(string.find(line2, "Online", 1, true) == 1, "availability label still leads line2: " .. line2)
    assert(color == "online", "dot follows availability, got " .. tostring(color))
  end

  -- test_typing_promotes_offline_fallback_to_online
  do
    local contact = { displayName = "Arthas", isTyping = true, conversation = { lastIncomingAt = 100 } }
    local _, line2, color = StatusLine.Build(contact, { status = "Offline" })
    assert(not string.find(line2, "Offline", 1, true), "typing suppresses Offline label: " .. line2)
    assert(not string.find(line2, "Last seen", 1, true), "typing suppresses Last seen: " .. line2)
    assert(string.find(line2, "Online", 1, true) == 1, "typing promotes Offline to Online: " .. line2)
    assert(color == "online", "dot is online while typing, got " .. tostring(color))
  end

  -- test_typing_promotes_nil_status_to_online
  do
    local _, line2, color = StatusLine.Build({ displayName = "Arthas", isTyping = true }, nil)
    assert(string.find(line2, "Online", 1, true) == 1, "typing promotes nil status to Online: " .. line2)
    assert(color == "online", "dot is online when status is nil while typing, got " .. tostring(color))
  end

  -- test_typing_preserves_away_and_zone
  do
    local contact = { displayName = "Arthas", isTyping = true, areaName = "Stormwind" }
    local _, line2, color = StatusLine.Build(contact, { status = "Away" })
    assert(string.find(line2, "Away", 1, true) == 1, "Away preserved while typing: " .. line2)
    assert(string.find(line2, "Stormwind", 1, true) ~= nil, "zone preserved while typing: " .. line2)
    assert(color == "away", "Away dot preserved while typing, got " .. tostring(color))
  end

  -- test_peer_badge_not_in_status_line
  do
    local line1, line2 = StatusLine.Build({ displayName = "Arthas", peerHasAddon = true }, { status = "CanWhisper" })
    assert(not string.find(line1, "WhisperMessenger", 1, true), "no addon badge text on line1: " .. line1)
    assert(not string.find(line1, "WM", 1, true), "no 'WM' text on line1: " .. line1)
    assert(not string.find(line2, "WhisperMessenger", 1, true), "no addon badge text on line2: " .. line2)
    assert(not string.find(line2, "WM", 1, true), "no 'WM' text on line2: " .. line2)
  end
end
