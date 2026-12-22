local BadgeColors = require("WhisperMessenger.UI.Theme.BadgeColors")

local PALETTE = { unread_badge = { 0.1, 0.2, 0.3, 1 }, unread_badge_text = { 0.4, 0.5, 0.6, 1 } }

return function()
  -- test_parse_reads_six_hex_digits_in_any_case
  local c = BadgeColors.Parse("FF8000")
  assert(c[1] == 1 and math.abs(c[2] - 128 / 255) < 1e-9 and c[3] == 0 and c[4] == 1, "FF8000")
  assert(BadgeColors.Parse("ff8000")[1] == 1, "lower case")

  -- test_parse_rejects_everything_else
  for _, bad in ipairs({ "default", "", "fff", "ff80001", "gg8000", "#ff800", 123456, true, {} }) do
    assert(BadgeColors.Parse(bad) == nil, "not a color: " .. tostring(bad))
  end
  assert(BadgeColors.Parse(nil) == nil, "unset")

  -- test_hex_round_trips_and_rounds
  for _, hex in ipairs({ "000000", "ffffff", "db1f1f", "0a80fe" }) do
    local p = BadgeColors.Parse(hex)
    assert(BadgeColors.Hex(p[1], p[2], p[3]) == hex, hex)
  end
  assert(BadgeColors.Hex(0.5004, 0, 1) == "8000ff", "rounds to the nearest step")

  -- test_resolve_mixes_custom_and_palette
  local bg, text = BadgeColors.Resolve("ff0000", "default", PALETTE)
  assert(bg[1] == 1 and bg[2] == 0 and text == PALETTE.unread_badge_text, "only the circle is custom")
  bg, text = BadgeColors.Resolve(nil, "00ff00", PALETTE)
  assert(bg == PALETTE.unread_badge and text[2] == 1 and text[1] == 0, "only the number is custom")
end
