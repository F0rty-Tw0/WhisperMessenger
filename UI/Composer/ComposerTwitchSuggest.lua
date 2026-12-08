local addonName, ns = ...
if type(ns) ~= "table" then
  ns = {}
end

-- Pure helpers for the `:query` Twitch emote autocomplete: find the query
-- word that ends at the cursor, and rank emote names against it.
local ComposerTwitchSuggest = {}

ComposerTwitchSuggest.LIMIT = 8

local find, lower, sub, match = string.find, string.lower, string.sub, string.match
local sort = table.sort

local WORD_CHAR = "[^%s,'<>?%-%.!]"
local WORD_BEFORE_END = WORD_CHAR .. "*$"
local MIN_QUERY_BYTES = 2

-- name -> lowercased key without one leading and one trailing colon,
-- cached per names table (Source hands out a new table after Invalidate).
local keyCache = setmetatable({}, { __mode = "k" })

local function keyOf(name)
  local key = name
  if sub(key, 1, 1) == ":" then
    key = sub(key, 2)
  end
  if sub(key, -1) == ":" then
    key = sub(key, 1, -2)
  end
  return lower(key)
end

local function keysFor(names)
  local keys = keyCache[names]
  if keys then
    return keys
  end
  keys = {}
  for i, name in ipairs(names) do
    keys[i] = type(name) == "string" and keyOf(name) or ""
  end
  keyCache[names] = keys
  return keys
end

function ComposerTwitchSuggest.Query(text, cursor)
  if type(text) ~= "string" or cursor < 1 then
    return nil
  end
  if find(sub(text, cursor + 1, cursor + 1), WORD_CHAR) then
    return nil
  end
  local word = match(sub(text, 1, cursor), WORD_BEFORE_END)
  if sub(word, 1, 1) ~= ":" or sub(word, -1) == ":" or #word < MIN_QUERY_BYTES + 1 then
    return nil
  end
  return sub(word, 2), cursor - #word + 1, cursor
end

local function byKeyThenName(a, b)
  if a.key ~= b.key then
    return a.key < b.key
  end
  return a.name < b.name
end

local function appendNames(result, group, limit)
  sort(group, byKeyThenName)
  for _, item in ipairs(group) do
    if #result >= limit then
      return
    end
    result[#result + 1] = item.name
  end
end

function ComposerTwitchSuggest.Match(query, names, limit)
  local result = {}
  if type(names) ~= "table" then
    return result
  end
  local q = lower(query)
  local keys = keysFor(names)
  local prefix, contains = {}, {}
  for i, name in ipairs(names) do
    local at = find(keys[i], q, 1, true)
    if at == 1 then
      prefix[#prefix + 1] = { key = keys[i], name = name }
    elseif at then
      contains[#contains + 1] = { key = keys[i], name = name }
    end
  end
  appendNames(result, prefix, limit)
  appendNames(result, contains, limit)
  return result
end

ns.ComposerTwitchSuggest = ComposerTwitchSuggest
return ComposerTwitchSuggest
