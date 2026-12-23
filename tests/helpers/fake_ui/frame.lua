-- Core createFrame factory.  Returns a function createFrame(frameType, name,
-- parent, template) that builds a fully-stubbed fake WoW frame.
-- Depends on Texture and Templates sub-modules.

table.unpack = table.unpack or unpack
-- Kept here: a test may drop table.unpack to mimic Lua 5.1, and the stubbed
-- widget methods (C code in game) must keep working.
local unpackValues = table.unpack

local Texture = require("tests.helpers.fake_ui.texture")
local Templates = require("tests.helpers.fake_ui.templates")
local Mask = require("tests.helpers.fake_ui.mask")
local Wrap = require("tests.helpers.fake_ui.wrap")

-- options (optional): { masks = true } adds the mask stubs (mask.lua);
-- { fontColors = true } makes SetFontObject reset the text colour to the
-- font's, as the game does; { wrap = true } makes word-wrapped FontStrings
-- count wrapped lines (wrap.lua).
local function makeCreateFrame(options)
  local masks = options ~= nil and options.masks == true
  local fontColors = options ~= nil and options.fontColors == true
  local wrap = options ~= nil and options.wrap == true
  local function createFrame(frameType, name, parent, template)
    local frame = {
      frameType = frameType,
      name = name,
      parent = parent,
      template = template,
      children = {},
      shown = false,
      alpha = 1,
      mouseOver = false,
      _hasFocus = false,
    }
    local resizeMinWidth = nil
    local resizeMinHeight = nil
    local resizeMaxWidth = nil
    local resizeMaxHeight = nil

    if parent then
      -- parent may be a hand-rolled table from run_test.py's _G.UIParent
      -- fallback which lacks a `children` table; create one on demand.
      parent.children = parent.children or {}
      table.insert(parent.children, frame)
    end

    function frame:SetSize(width, height)
      local sizeChanged = self.width ~= width or self.height ~= height
      self.width = width
      self.height = height
      if sizeChanged and self.frameType == "Slider" and self.scripts and self.scripts.OnValueChanged then
        self.scripts.OnValueChanged(self, self:GetValue(), false)
      end
    end

    function frame:SetScale(scale)
      self.scale = scale
    end

    function frame:GetScale()
      return self.scale or 1
    end

    function frame:GetEffectiveScale()
      local parentScale = 1
      if self.parent and type(self.parent.GetEffectiveScale) == "function" then
        parentScale = self.parent:GetEffectiveScale()
      end
      return self:GetScale() * parentScale
    end

    function frame:GetSize()
      return self.width or 0, self.height or 0
    end

    function frame:SetWidth(width)
      self.width = width
    end

    function frame:SetHeight(height)
      self.height = height
    end

    function frame:SetPoint(...)
      -- Track explicit arity via select("#") so middle nils (common when
      -- relativeFrame is nil, e.g. SetPoint("TOPLEFT", nil, "TOPLEFT", x, y))
      -- survive through GetPoint() unpack. LuaJIT + lupa may otherwise lose
      -- positions past the first nil.
      local pt = { ... }
      pt.n = select("#", ...)
      self.point = pt
      self.points = self.points or {}
      self.points[#self.points + 1] = pt
    end

    -- GetPoint(i) reads the i-th point set; with no index, the last one.
    function frame:GetPoint(index)
      local pt = self.point
      if index ~= nil then
        pt = self.points and self.points[index]
      end
      if pt == nil then
        return nil
      end

      return unpackValues(pt, 1, pt.n or #pt)
    end

    function frame:GetNumPoints()
      return self.points and #self.points or 0
    end

    function frame:ClearAllPoints()
      self.point = nil
      self.points = nil
      self.allPoints = nil
    end

    function frame:SetAllPoints(target)
      self.allPoints = target
    end

    -- New text drops the selection, as in the game.
    function frame:SetText(text)
      self.text = text
      self.highlight = nil
    end

    function frame:GetText()
      return self.text
    end

    function frame:SetCursorPosition(position)
      local textLength = #(self.text or "")
      self.cursorPosition = math.max(0, math.min(tonumber(position) or textLength, textLength))
    end

    function frame:GetCursorPosition()
      return self.cursorPosition or #(self.text or "")
    end

    function frame:SetMultiLine(value)
      self.multiline = value
    end

    function frame:SetAutoFocus(value)
      self.autoFocus = value
    end

    function frame:SetHyperlinksEnabled(value)
      self.hyperlinksEnabled = value
    end

    function frame:SetFontObject(value)
      self.fontObject = value
      self.font = nil
      -- The game's SetFontObject also takes the font's colour over the text's.
      if fontColors then
        local font = type(value) == "string" and _G[value] or value
        self.textColor = type(font) == "table" and font.GetTextColor and { font:GetTextColor() } or nil
      end
    end

    -- A FontString made from a font template starts on that font object.
    function frame:GetFontObject()
      if self.fontObject ~= nil then
        return type(self.fontObject) == "string" and _G[self.fontObject] or self.fontObject
      end
      if frameType == "FontString" and type(self.template) == "string" then
        return _G[self.template]
      end
      return nil
    end

    -- Text widgets: GetFont answers what SetFont set last, else the font
    -- object's (SetFontObject drops the SetFont record, as in the game).
    if frameType == "EditBox" or frameType == "FontString" then
      function frame:SetFont(path, size, flags)
        self.font = { path, size, flags }
      end

      function frame:GetFont()
        if self.font then
          return self.font[1], self.font[2], self.font[3]
        end
        local font = self:GetFontObject()
        -- A widget whose font object is itself would recurse forever (test_bubble_manual_copy).
        if font ~= self and type(font) == "table" and type(font.GetFont) == "function" then
          return font:GetFont()
        end

        return nil
      end
    end

    function frame:GetStringHeight()
      local text = tostring(self.text or "")
      local _, lineCount = string.gsub(text, "\n", "\n")
      local effectiveLines = math.max(1, lineCount + 1)
      local lineHeight = self.lineHeight or 16

      return effectiveLines * lineHeight
    end

    if frameType == "FontString" then
      -- Lines the text breaks into; wrap.lua adds word wrapping on top.
      function frame:GetNumLines()
        local _, breaks = string.gsub(tostring(self.text or ""), "\n", "\n")
        return breaks + 1
      end
    end

    -- Like WoW: Show on an already-shown frame fires no OnShow.
    function frame:Show()
      local wasShown = self.shown == true
      self.shown = true
      if wasShown then
        return
      end
      if self.scripts and self.scripts.OnShow then
        self.scripts.OnShow(self)
      end
      if self._hookScripts and self._hookScripts.OnShow then
        for _, fn in ipairs(self._hookScripts.OnShow) do
          fn(self)
        end
      end
    end

    function frame:Hide()
      self.shown = false
      if self.scripts and self.scripts.OnHide then
        self.scripts.OnHide(self)
      end
      if self._hookScripts and self._hookScripts.OnHide then
        for _, fn in ipairs(self._hookScripts.OnHide) do
          fn(self)
        end
      end
    end

    function frame:IsShown()
      return self.shown == true
    end

    function frame:IsVisible()
      if not self.shown then
        return false
      end
      if self.parent and type(self.parent.IsVisible) == "function" then
        return self.parent:IsVisible()
      end
      return true
    end

    function frame:SetShown(value)
      if value then
        self:Show()
      else
        self:Hide()
      end
    end

    -- Like WoW: SetScript replaces the script and drops every hook on it.
    function frame:SetScript(eventName, handler)
      self.scripts = self.scripts or {}
      self.scripts[eventName] = handler
      if self._hookScripts then
        self._hookScripts[eventName] = nil
      end
    end

    function frame:GetScript(eventName)
      if self.scripts == nil then
        return nil
      end

      return self.scripts[eventName]
    end

    function frame:HookScript(eventName, handler)
      self._hookScripts = self._hookScripts or {}
      self._hookScripts[eventName] = self._hookScripts[eventName] or {}
      table.insert(self._hookScripts[eventName], handler)
    end

    function frame:SetAlpha(value)
      self.alpha = value
    end

    function frame:GetAlpha()
      return self.alpha
    end

    function frame:IsMouseOver()
      return self.mouseOver == true
    end

    function frame:HasFocus()
      return self._hasFocus == true
    end

    local function fireScripts(self, eventName)
      if self.scripts and self.scripts[eventName] then
        self.scripts[eventName](self)
      end
      if self._hookScripts and self._hookScripts[eventName] then
        for _, fn in ipairs(self._hookScripts[eventName]) do
          fn(self)
        end
      end
    end

    function frame:SetFocus()
      self._hasFocus = true
      fireScripts(self, "OnEditFocusGained")
    end

    function frame:ClearFocus()
      self._hasFocus = false
      fireScripts(self, "OnEditFocusLost")
    end

    function frame:SetScrollChild(child)
      self.scrollChild = child
    end

    function frame:UpdateScrollChildRect()
      self.scrollChildRectUpdated = true
    end

    function frame:GetVerticalScrollRange()
      local child = self.scrollChild
      local childHeight = 0
      local selfHeight = self.height or 0

      if child ~= nil then
        if type(child.GetHeight) == "function" then
          childHeight = child:GetHeight() or 0
        elseif type(child.height) == "number" then
          childHeight = child.height
        end
      end

      local range = childHeight - selfHeight
      if range < 0 then
        return 0
      end

      return range
    end

    function frame:SetVerticalScroll(offset)
      local range = self:GetVerticalScrollRange()
      local clamped = offset or 0

      if clamped < 0 then
        clamped = 0
      elseif clamped > range then
        clamped = range
      end

      self.verticalScroll = clamped
      if self.scripts and self.scripts.OnVerticalScroll then
        self.scripts.OnVerticalScroll(self, clamped)
      end
    end

    function frame:GetVerticalScroll()
      return self.verticalScroll or 0
    end

    function frame:EnableMouseWheel(value)
      self.mouseWheelEnabled = value
    end

    function frame:SetMinMaxValues(minimum, maximum)
      self.minValue = minimum
      self.maxValue = maximum
    end

    function frame:GetMinMaxValues()
      return self.minValue or 0, self.maxValue or 0
    end

    function frame:SetValueStep(step)
      self.valueStep = step
    end

    function frame:SetOrientation(value)
      self.orientation = value
    end

    function frame:SetThumbTexture(texture)
      self.thumbTexture = texture
    end

    function frame:SetObeyStepOnDrag(value)
      self.obeyStepOnDrag = value
    end

    function frame:SetValue(value, userInput)
      self.value = value
      if self.scripts and self.scripts.OnValueChanged then
        self.scripts.OnValueChanged(self, value, userInput)
      end
    end

    function frame:GetValue()
      return self.value or 0
    end

    function frame:SetJustifyH(value)
      self.justifyH = value
    end

    function frame:SetJustifyV(value)
      self.justifyV = value
    end

    function frame:SetShadowOffset(x, y)
      self.shadowOffset = { x, y }
    end

    function frame:SetSnapToPixelGrid(value)
      self.snapToPixelGrid = value
    end

    function frame:SetTexelSnappingBias(value)
      self.texelSnappingBias = value
    end

    function frame:SetWordWrap(value)
      self.wordWrap = value
    end

    function frame:SetMaxLines(value)
      self.maxLines = value
    end

    function frame:SetMaxBytes(value)
      self.maxBytes = math.max(0, tonumber(value) or 0)
    end

    function frame:GetMaxBytes()
      return self.maxBytes or 0
    end

    function frame:SetMaxLetters(value)
      self.maxLetters = math.max(0, tonumber(value) or 0)
    end

    -- Records the selection a player would see; no arguments selects all.
    function frame:HighlightText(startIndex, endIndex)
      self.highlight = { startIndex or 0, endIndex or -1 }
    end

    function frame:CreateFontString(childName, layer, inheritedTemplate)
      local fontString = createFrame("FontString", childName or (self.name or "frame") .. "Text", self, inheritedTemplate)
      if wrap then
        Wrap.AugmentFontString(fontString)
      end
      return fontString
    end

    function frame:SetTextColor(...)
      self.textColor = { ... }
    end

    function frame:GetTextColor()
      local c = self.textColor or { 1, 1, 1, 1 }
      return c[1] or 1, c[2] or 1, c[3] or 1, c[4] or 1
    end

    function frame:SetTextInsets(left, right, top, bottom)
      self.textInsets = { left, right, top, bottom }
    end

    function frame:Insert(text)
      local value = self.text or ""
      local cursorPosition = self:GetCursorPosition()
      local inserted = text or ""
      local result = string.sub(value, 1, cursorPosition) .. inserted .. string.sub(value, cursorPosition + 1)
      if self.maxBytes ~= nil then
        -- Like the real EditBox, the byte cap counts the null terminator.
        result = string.sub(result, 1, self.maxBytes - 1)
      end
      self.text = result
      self.cursorPosition = math.min(cursorPosition + #inserted, #result)
    end

    function frame:GetName()
      return self.name
    end

    function frame:GetWidth()
      return self.width or 0
    end

    function frame:GetHeight()
      return self.height or 0
    end

    function frame:CreateTexture(childName, layer, inheritedTemplate, sublevel)
      local texture = createFrame("Texture", childName or (self.name or "frame") .. "Texture", self, inheritedTemplate)
      Texture.Augment(texture)
      if masks then
        Mask.AugmentTexture(texture)
      end
      texture.drawLayer = layer
      texture.drawSublevel = sublevel
      return texture
    end

    function frame:SetMovable(value)
      self.movable = value
    end

    function frame:IsMovable()
      return self.movable == true
    end

    function frame:StartMoving()
      self.startedMoving = true
      self.moving = true
    end

    function frame:StopMovingOrSizing()
      self.stoppedMoving = true
      self.moving = false
      self.sizing = false
    end

    function frame:StartSizing(anchor)
      self.sizingAnchor = anchor
      self.sizing = true
    end

    function frame:SetFrameStrata(strata)
      self.frameStrata = strata
    end

    function frame:GetFrameStrata()
      return self.frameStrata or "MEDIUM"
    end

    function frame:SetFixedFrameStrata(fixed)
      self.fixedFrameStrata = fixed
    end

    function frame:GetFrameLevel()
      return self.frameLevel or 1
    end

    function frame:SetFrameLevel(level)
      self.frameLevel = level
    end

    function frame:Raise()
      self.raisedCount = (self.raisedCount or 0) + 1
    end

    function frame:GetParent()
      return self.parent
    end

    function frame:SetParent(newParent)
      if self.parent and self.parent.children then
        for i = #self.parent.children, 1, -1 do
          if self.parent.children[i] == self then
            table.remove(self.parent.children, i)
            break
          end
        end
      end
      self.parent = newParent
      if newParent then
        newParent.children = newParent.children or {}
        table.insert(newParent.children, self)
      end
    end

    function frame:EnableMouse(value)
      self.mouseEnabled = value
    end

    function frame:SetMouseClickEnabled(value)
      self.mouseClickEnabled = value
    end

    function frame:SetMouseMotionEnabled(value)
      self.mouseMotionEnabled = value
    end

    function frame:RegisterForDrag(...)
      -- WoW semantics: no arguments unregisters drag entirely.
      if select("#", ...) == 0 then
        self.dragButtons = nil
      else
        self.dragButtons = { ... }
      end
    end

    function frame:SetResizable(value)
      self.resizable = value
    end

    function frame:SetMinResize(width, height)
      self.minResize = { width, height }
    end

    function frame:SetResizeBounds(minWidth, minHeight, maxWidth, maxHeight)
      resizeMinWidth = minWidth
      resizeMinHeight = minHeight
      resizeMaxWidth = maxWidth
      resizeMaxHeight = maxHeight
    end

    function frame:GetResizeBounds()
      return resizeMinWidth, resizeMinHeight, resizeMaxWidth, resizeMaxHeight
    end

    function frame:GetObjectType()
      return self.frameType
    end

    function frame:GetRegions()
      local regions = {}
      for _, child in ipairs(self.children) do
        if child.frameType == "Texture" or child.frameType == "FontString" then
          table.insert(regions, child)
        end
      end
      return unpackValues(regions)
    end

    function frame:GetChildren()
      local frames = {}
      for _, child in ipairs(self.children) do
        if child.frameType ~= "Texture" and child.frameType ~= "FontString" then
          table.insert(frames, child)
        end
      end
      return unpackValues(frames)
    end

    -- 7 px per byte, ignoring any SetWidth bound (several suites rely on that).
    function frame:GetStringWidth()
      local text = tostring(self.text or "")
      return #text * 7
    end

    -- The text's own width even when a bound truncates it.
    function frame:GetUnboundedStringWidth()
      local text = tostring(self.text or "")
      return #text * 7
    end

    -- Button:GetTextWidth (width of the button's label); same metric.
    function frame:GetTextWidth()
      return self:GetStringWidth()
    end

    function frame:SetClipsChildren(value)
      self.clipsChildren = value
    end

    function frame:SetClampedToScreen(value)
      self.clamped = value
    end

    function frame:SetClampRectInsets(left, right, top, bottom)
      self.clampRectInsets = { left, right, top, bottom }
    end

    function frame:GetClampRectInsets()
      local insets = self.clampRectInsets or { 0, 0, 0, 0 }
      return insets[1], insets[2], insets[3], insets[4]
    end

    function frame:SetHitRectInsets(left, right, top, bottom)
      self.hitRectInsets = { left, right, top, bottom }
    end

    function frame:SetEnabled(value)
      self.enabled = value
    end

    -- CheckButton API.
    function frame:SetChecked(value)
      self.checked = value == true
    end

    function frame:GetChecked()
      return self.checked == true
    end

    function frame:SetNormalTexture(value)
      self.normalTexture = value
    end

    function frame:GetNormalTexture()
      return self.normalTexture
    end

    function frame:SetPushedTexture(value)
      self.pushedTexture = value
    end

    function frame:SetHighlightTexture(value)
      self.highlightTexture = value
    end

    function frame:SetDisabledTexture(value)
      self.disabledTexture = value
    end

    function frame:SetBackdrop(spec)
      self.backdrop = spec
    end

    function frame:SetBackdropColor(...)
      self.backdropColor = { ... }
    end

    function frame:SetBackdropBorderColor(...)
      self.backdropBorderColor = { ... }
    end

    function frame:RegisterEvent(eventName)
      self.events = self.events or {}
      self.events[eventName] = true
    end

    function frame:UnregisterEvent(eventName)
      if self.events then
        self.events[eventName] = nil
      end
    end

    function frame:UnregisterAllEvents()
      self.events = nil
    end

    function frame:IsEventRegistered(eventName)
      return self.events ~= nil and self.events[eventName] ~= nil
    end

    -- Apply template wiring (e.g. BasicFrameTemplateWithInset).
    Templates.Apply(frame, template, createFrame)

    if masks and frameType ~= "Texture" and frameType ~= "FontString" and frameType ~= "MaskTexture" then
      Mask.AugmentFrame(frame, createFrame)
    end

    return frame
  end

  return createFrame
end

return { makeCreateFrame = makeCreateFrame }
