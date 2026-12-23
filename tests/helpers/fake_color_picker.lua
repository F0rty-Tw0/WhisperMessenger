-- Fake ColorPickerFrame, the game's one shared color picker. "retail" (also
-- WoW: Forever) reports Okay and Cancel before it hides, and a mouse press
-- outside it is a Cancel. "classic" hides first and calls back afterwards,
-- and a press outside does nothing. Both report once while opening.
-- With(kind, body) runs body(picker) with the fake installed and restores
-- the global. picker.info is the table of the last setup, picker.rgb the
-- color the wheel is on.

local FakeColorPicker = {}

local KINDS = { retail = true, classic = true }

local function call(callback, ...)
  if callback then
    callback(...)
  end
end

local function new(kind)
  local retail = kind == "retail"
  local picker = { shown = false, rgb = { 1, 1, 1 } }

  function picker:SetupColorPickerAndShow(info)
    self.info = info
    self.swatchFunc = info.swatchFunc
    self.cancelFunc = info.cancelFunc
    self.previousValues = { r = info.r, g = info.g, b = info.b, a = info.opacity }
    self:drag(info.r, info.g, info.b)
    self.shown = true
  end

  function picker:GetColorRGB()
    return self.rgb[1], self.rgb[2], self.rgb[3]
  end

  function picker:IsShown()
    return self.shown
  end

  function picker:Hide()
    self.shown = false
  end

  function picker:drag(r, g, b)
    self.rgb = { r, g, b }
    call(self.swatchFunc)
  end

  function picker:okay()
    if retail then
      call(self.swatchFunc)
      self:Hide()
    else
      self:Hide()
      call(self.swatchFunc)
    end
  end

  function picker:cancel()
    if retail then
      call(self.cancelFunc, self.previousValues)
      self:Hide()
    else
      self:Hide()
      call(self.cancelFunc, self.previousValues)
    end
  end

  function picker:pressOutside()
    if retail and self.shown then
      self:cancel()
    end
  end

  -- The game's close-all sweep: hides the picker and calls nothing.
  function picker:sweep()
    self:Hide()
  end

  return picker
end

function FakeColorPicker.With(kind, body)
  assert(KINDS[kind], "unknown picker kind: " .. tostring(kind))
  local saved = rawget(_G, "ColorPickerFrame")
  local picker = new(kind)
  rawset(_G, "ColorPickerFrame", picker)
  local ok, err = pcall(body, picker)
  rawset(_G, "ColorPickerFrame", saved)
  if not ok then
    error(err, 0)
  end
end

return FakeColorPicker
