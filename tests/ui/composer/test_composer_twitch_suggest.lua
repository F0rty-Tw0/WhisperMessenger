local Suggest = require("WhisperMessenger.UI.Composer.ComposerTwitchSuggest")

local function same(actual, expected)
  if type(actual) ~= "table" or #actual ~= #expected then
    return false
  end
  for i = 1, #expected do
    if actual[i] ~= expected[i] then
      return false
    end
  end
  return true
end

return function()
  -- test_query_after_punctuation
  do
    local query, startPos, endPos = Suggest.Query("hi,:ka", 6)
    assert(query == "ka" and startPos == 4 and endPos == 6, "hi,:ka gives ka at 4..6")
  end

  -- test_query_at_text_start
  do
    local query, startPos, endPos = Suggest.Query(":ka", 3)
    assert(query == "ka" and startPos == 1 and endPos == 3, ":ka gives ka at 1..3")
  end

  -- test_every_delimiter_starts_a_new_word
  for _, delimiter in ipairs({ " ", "\t", ",", "'", "<", ">", "?", "-", ".", "!" }) do
    local query, startPos = Suggest.Query("a" .. delimiter .. ":ka", 5)
    assert(query == "ka" and startPos == 3, "delimiter [" .. delimiter .. "] starts a new word")
  end

  -- test_colon_inside_a_word_is_no_query
  assert(Suggest.Query("a:ka", 4) == nil, "a:ka is no query")

  -- test_finished_code_is_no_query
  assert(Suggest.Query(":heart:", 7) == nil, ":heart: is a finished code")

  -- test_one_letter_is_no_query
  assert(Suggest.Query(":k", 2) == nil, "one letter after the colon is too short")

  -- test_bare_colon_is_no_query
  assert(Suggest.Query("hi :", 4) == nil, "a bare colon is no query")

  -- test_word_ending_at_the_cursor_counts
  do
    local query, startPos, endPos = Suggest.Query(":kap more", 4)
    assert(query == "kap" and startPos == 1 and endPos == 4, "text after the cursor is ignored")
  end

  -- test_cursor_inside_a_word_is_no_query
  assert(Suggest.Query(":kappa", 3) == nil, "the word must end at the cursor")

  -- test_cursor_at_start_is_no_query
  assert(Suggest.Query("x :ka", 0) == nil, "nothing before the cursor")

  -- test_non_string_text_is_no_query
  assert(Suggest.Query(nil, 0) == nil, "nil text is no query")

  -- test_prefix_matches_come_before_contains_matches
  assert(same(Suggest.Match("kap", { "BigKappa", "KappaPride", "Kappa" }, 8), { "Kappa", "KappaPride", "BigKappa" }), "prefix group first")

  -- test_match_ignores_case
  assert(same(Suggest.Match("KAP", { "BigKAPPA", "kappa" }, 8), { "kappa", "BigKAPPA" }), "case-insensitive")

  -- test_each_group_sorts_alphabetically_ignoring_case
  assert(same(Suggest.Match("kap", { "zKap", "AKap", "mkap" }, 8), { "AKap", "mkap", "zKap" }), "alphabetical, case ignored")

  -- test_colons_are_ignored_for_matching_and_sorting
  assert(same(Suggest.Match("heh", { "HeheBoy", ":hehe:" }, 8), { ":hehe:", "HeheBoy" }), ":hehe: matches as hehe, kept as registered")

  -- test_equal_keys_order_by_registered_name
  assert(same(Suggest.Match("kap", { "Kappa", ":kappa:" }, 8), { ":kappa:", "Kappa" }), "tie broken by raw name")

  -- test_limit_keeps_the_first_names
  do
    local names, expected = {}, {}
    for i = 10, 1, -1 do
      names[#names + 1] = "kap" .. string.char(64 + i)
    end
    for i = 1, 8 do
      expected[i] = "kap" .. string.char(64 + i)
    end
    assert(same(Suggest.Match("kap", names, 8), expected), "first 8 alphabetical")
  end

  -- test_query_is_plain_text_not_a_pattern
  do
    local ok, result = pcall(Suggest.Match, "a%", { "a%b", "ab" }, 8)
    assert(ok and same(result, { "a%b" }), "% is a literal")
    ok, result = pcall(Suggest.Match, "(x", { "(xy" }, 8)
    assert(ok and same(result, { "(xy" }), "( is a literal")
  end

  -- test_no_match_gives_empty_list
  assert(same(Suggest.Match("zz", { "Kappa" }, 8), {}), "no match → empty")

  -- test_no_names_gives_empty_list
  assert(same(Suggest.Match("kap", nil, 8), {}), "nil names → empty")

  -- test_names_list_is_not_changed
  do
    local names = { "zKap", "Kappa" }
    Suggest.Match("kap", names, 8)
    assert(names[1] == "zKap" and names[2] == "Kappa" and #names == 2, "Source's cached list stays intact")
  end
end
