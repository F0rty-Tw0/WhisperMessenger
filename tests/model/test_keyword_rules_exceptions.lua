local KeywordRules = require("WhisperMessenger.Model.Filters.KeywordRules")

-- A word written with a leading "-" is an exception: the rule leaves a line
-- alone when that word (or any of its alternatives) appears.
local function newRule(words)
  local filters = { ignored = {}, rules = {} }
  return filters, KeywordRules.Add(filters, words)
end

return function()
  -- test_exception_keeps_a_matching_line_visible
  do
    local filters, rule = newRule('mats -"lf"')
    assert(KeywordRules.Match(filters, "enchanting, your mats") == rule, "an ad matches")
    assert(KeywordRules.Match(filters, "lf enchanter, have mats") == nil, "the exception keeps it visible")
    assert(KeywordRules.Match(filters, "half price, your mats") == rule, "a quoted exception is a whole word")
  end

  -- test_any_alternative_of_an_exception_counts
  do
    local filters, rule = newRule('mats -"lf"/wtb/"looking for"')
    assert(KeywordRules.Match(filters, "wtb enchant, have mats") == nil, "second alternative")
    assert(KeywordRules.Match(filters, "looking for a tailor, have mats") == nil, "a quoted phrase")
    assert(KeywordRules.Match(filters, "tailor here, your mats") == rule, "none of them")
  end

  -- test_exception_round_trips_through_format
  do
    local _, rule = newRule('mats -"looking for"/wtb')
    assert(KeywordRules.Format(rule) == 'mats + -"looking for"/wtb', "shown as typed, got " .. KeywordRules.Format(rule))
    local filters, again = newRule(KeywordRules.Format(rule))
    assert(#again.words == 2 and again.words[2] == rule.words[2], "parses back unchanged")
    assert(KeywordRules.Match(filters, "wtb mats") == nil, "still an exception")
  end

  -- test_a_rule_of_exceptions_only_is_refused
  do
    local filters, rule = newRule('-"lf" -wtb')
    assert(rule == nil and #filters.rules == 0, "it would hide everything else")
    filters.rules[1] = { enabled = true, blocked = 0, words = { "-50%" } }
    assert(KeywordRules.Match(filters, "hello") == nil, "a saved one hides nothing")
  end

  -- test_a_lone_dash_is_a_plain_word
  do
    local filters, rule = newRule("gold -")
    assert(KeywordRules.Match(filters, "gold - cheap") == rule, "the dash must appear")
    assert(KeywordRules.Match(filters, "gold cheap") == nil, "as any other word")
  end
end
