local addonName, ns = ...
if type(ns) ~= "table" then
  ns = {}
end

local TwitchEmoteSource = ns.TwitchEmoteSource or require("WhisperMessenger.UI.TwitchEmotes.Source")
local ComposerTwitchSuggest = ns.ComposerTwitchSuggest or require("WhisperMessenger.UI.Composer.ComposerTwitchSuggest")
local Popup = ns.ComposerTwitchSuggestPopup or require("WhisperMessenger.UI.Composer.ComposerTwitchSuggestPopup")

-- `:query` Twitch emote autocomplete in the message box. While the list is
-- open it takes Up/Down (no modifier), Tab, Enter and Escape; otherwise every
-- key goes to the handler that was there before.
-- parts.anchor: frame the list sits above.
-- parts.limit.messageMaxBytes(): byte cap of the text after a pick.
-- parts.history.putting(): true while sent-history recall writes the box.
-- parts.refresh(): the composer's text-changed steps, run after a pick.
local ComposerTwitchSuggestWiring = {}

local function modifierDown()
  local isModifierKeyDown = _G.IsModifierKeyDown
  return type(isModifierKeyDown) == "function" and isModifierKeyDown() and true or false
end

function ComposerTwitchSuggestWiring.Attach(factory, pane, input, parts)
  local suggest = {}
  local popup
  local open = false
  local names = {}
  local selected = 0
  local startPos, endPos
  -- True while a pick writes the box: SetText runs OnTextChanged at once.
  local picking = false

  function suggest.isOpen()
    return open
  end

  function suggest.list()
    return names
  end

  function suggest.selected()
    return selected
  end

  local function close()
    if not open then
      return
    end
    open = false
    popup.frame:SetScript("OnUpdate", nil)
    popup.hide()
  end
  suggest.close = close

  -- The query range is the one seen at the last text change.
  local function confirm(index)
    local name = names[index]
    local text = input:GetText() or ""
    local new = text:sub(1, startPos - 1) .. name .. " " .. text:sub(endPos + 1)
    local cursorAt = startPos + #name
    close()
    if #new > parts.limit.messageMaxBytes() then
      return
    end
    picking = true
    input:SetText(new)
    input:SetCursorPosition(cursorAt)
    parts.refresh()
    picking = false
  end

  -- grug: poll while shown; a SetEnabled listener if Source grows one.
  -- Also closes after focus loss once the mouse leaves the list: a click
  -- that missed every row never confirms.
  local function closeWhenOff()
    if not TwitchEmoteSource.IsActive() or not (input:HasFocus() or popup.frame:IsMouseOver()) then
      close()
    end
  end

  local function show(found, first, last)
    if popup == nil then
      popup = Popup.Create(factory, pane, parts.anchor, function(index)
        confirm(index)
        input:SetFocus()
      end)
      suggest.frame, suggest.rows = popup.frame, popup.rows
    end
    names, selected, startPos, endPos = found, 1, first, last
    open = true
    popup.show(names, selected)
    popup.frame:SetScript("OnUpdate", closeWhenOff)
  end

  local previousText = input:GetScript("OnTextChanged")
  input:SetScript("OnTextChanged", function(self, ...)
    if previousText then
      previousText(self, ...)
    end
    if picking or parts.history.putting() then
      return
    end
    -- A loaded draft is not the player typing.
    if not self:HasFocus() or not TwitchEmoteSource.IsActive() then
      close()
      return
    end
    local query, first, last = ComposerTwitchSuggest.Query(self:GetText() or "", self:GetCursorPosition())
    local found = query and ComposerTwitchSuggest.Match(query, TwitchEmoteSource.Names(), ComposerTwitchSuggest.LIMIT)
    if not found or #found == 0 then
      close()
      return
    end
    show(found, first, last)
  end)

  local previousKey = input:GetScript("OnKeyDown")
  input:SetScript("OnKeyDown", function(self, key, ...)
    if open and (key == "UP" or key == "DOWN") and not modifierDown() then
      if TwitchEmoteSource.IsActive() then
        local step = key == "UP" and -1 or 1
        selected = (selected - 1 + step) % #names + 1
        popup.select(selected)
        self:SetCursorPosition(endPos)
        return
      end
      close()
    end
    if previousKey then
      previousKey(self, key, ...)
    end
  end)

  local function wrapPick(scriptName)
    local previous = input:GetScript(scriptName)
    input:SetScript(scriptName, function(self, ...)
      if open then
        if TwitchEmoteSource.IsActive() then
          confirm(selected)
          return
        end
        close()
      end
      if previous then
        previous(self, ...)
      end
    end)
  end
  wrapPick("OnEnterPressed")
  wrapPick("OnTabPressed")

  local previousEscape = input:GetScript("OnEscapePressed")
  input:SetScript("OnEscapePressed", function(self, ...)
    if open then
      close()
      return
    end
    if previousEscape then
      previousEscape(self, ...)
    end
  end)

  -- A click on the list takes focus first; keep the list for that click.
  input:HookScript("OnEditFocusLost", function()
    if open and not popup.frame:IsMouseOver() then
      close()
    end
  end)
  -- Packs may register emotes late: names are rebuilt on the first query
  -- after the window opens again. (OnHide, not OnShow: the pane's OnShow
  -- hooks belong to send focus and relayout.)
  pane:HookScript("OnHide", function()
    close()
    TwitchEmoteSource.Invalidate()
  end)

  return suggest
end

ns.ComposerTwitchSuggestWiring = ComposerTwitchSuggestWiring
return ComposerTwitchSuggestWiring
