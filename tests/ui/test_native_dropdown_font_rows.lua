local FakeUI = require("tests.helpers.fake_ui")
local Hud = require("WhisperMessenger.UI.Theme.Hud")
local NativeDropdown = require("WhisperMessenger.UI.MessengerWindow.AppearanceSettings.NativeDropdown")

local DROPDOWN_TEMPLATE = "WowStyle1DropdownTemplate"
local EXPRESSWAY = "Interface\\AddOns\\SharedMedia\\Expressway.ttf"
local MENU_FONT_SIZE = 12 -- GameFontHighlight fixture, tests/helpers/fake_ui/fontobjects.lua
local FONTS = {
  { key = "default", label = "Default" },
  { header = true, label = "SharedMedia" },
  { key = "Expressway", label = "Expressway", fontPath = EXPRESSWAY },
}

-- Just the DropdownButton methods production calls: SetupMenu, GenerateMenu.
local function dropdownFactory(withText)
  local base = FakeUI.NewFactory()
  return {
    CreateFrame = function(frameType, name, parent, template)
      local frame = base.CreateFrame(frameType, name, parent, template)
      if template == DROPDOWN_TEMPLATE then
        frame.generateCount = 0
        function frame:SetupMenu(generator)
          self.generator = generator
          self.generateCount = self.generateCount + 1
        end
        function frame:GenerateMenu()
          self.generateCount = self.generateCount + 1
        end
        -- CallbackRegistryMixin: the callback gets the owner first.
        function frame:RegisterCallback(event, callback, owner)
          self.callbacks = self.callbacks or {}
          self.callbacks[event] = function(...)
            return callback(owner, ...)
          end
        end
        if withText then
          frame.Text = frame:CreateFontString(nil, "OVERLAY")
        end
      end
      return frame
    end,
  }
end

-- Root description. withApi=false leaves out AddMenuReleasedCallback and the radio methods,
-- as an older client would.
local function fakeRoot(withApi)
  local root = { radios = {}, released = {} }
  function root:CreateRadio(text, _isSelected, _setSelected, data)
    local radio = { text = text, data = data, initializers = {} }
    if withApi then
      function radio:AddInitializer(fn)
        self.initializers[#self.initializers + 1] = fn
      end
      function radio:SetOnEnter(fn)
        self.onEnter = fn
      end
      function radio:SetOnLeave(fn)
        self.onLeave = fn
      end
    end
    self.radios[#self.radios + 1] = radio
    return radio
  end
  if withApi then
    function root:AddMenuReleasedCallback(fn)
      self.released[#self.released + 1] = fn
    end
  end
  return root
end

-- A radio frame as MenuVariants.CreateRadio leaves it: frame.fontString on the menu font,
-- behind the game's Compositor, which throws on any read of SetFont (Blizzard_Menu/Compositor.lua).
local function radioFrame(factory)
  local fs = factory.CreateFrame("Frame", nil, nil):CreateFontString(nil, "OVERLAY", "GameFontHighlight")
  function fs:SetTextToFit(text)
    self.fitText = text
  end
  local pooled = setmetatable({}, {
    __index = function(_, key)
      if key == "SetFont" then
        error("Use of function 'SetFont' is disallowed. (Index)")
      end
      local value = fs[key]
      if type(value) ~= "function" then
        return value
      end
      return function(_, ...)
        return value(fs, ...)
      end
    end,
  })
  return { fontString = pooled }, fs
end

local function build(onHover)
  local factory = dropdownFactory()
  Hud.Configure("classic")
  local handle = NativeDropdown.Create(factory, factory.CreateFrame("Frame", "UIParent", nil), {
    labelText = "Font Family",
    optionsList = FONTS,
    fallbackKey = "default",
    initial = "default",
    onHover = onHover,
  })
  Hud.Configure("off")
  return handle, factory
end

local function open(handle, withApi)
  local root = fakeRoot(withApi)
  handle.button.generator(handle.button, root)
  return root
end

local function recorder()
  local calls = {}
  return calls, function(key)
    calls[#calls + 1] = key == nil and "nil" or key
  end
end

return function()
  -- test_font_row_draws_in_its_face_at_the_menu_size
  do
    local handle, factory = build()
    local root = open(handle, true)
    local radio = root.radios[2]
    local frame, fs = radioFrame(factory)
    for _, init in ipairs(radio.initializers) do
      init(frame, radio, {})
    end
    local path, size = fs:GetFont()
    assert(path == EXPRESSWAY and size == MENU_FONT_SIZE, "font row draws in its face, got " .. tostring(path))
    assert(fs.fitText == "Expressway", "row re-fits its text")
    assert(#root.radios[1].initializers == 0, "Default row keeps the menu font")
  end

  -- test_initializer_skips_a_frame_without_a_font_string
  do
    local root = open(build(), true)
    local ok, err = pcall(root.radios[2].initializers[1], {}, root.radios[2], {})
    assert(ok, err)
  end

  -- test_rows_report_hover_and_leave
  do
    local calls, onHover = recorder()
    local radio = open(build(onHover), true).radios[2]
    radio.onEnter({}, radio)
    radio.onLeave({}, radio)
    assert(table.concat(calls, ",") == "Expressway,nil", "got " .. table.concat(calls, ","))
  end

  -- test_menu_release_clears_the_hover (pick, ESC or click outside)
  do
    local calls, onHover = recorder()
    local root = open(build(onHover), true)
    root.radios[2].onEnter({}, root.radios[2])
    assert(#root.released == 1, "one release callback per open")
    root.released[1]({}, "closed")
    assert(calls[#calls] == "nil", "release reports nil")
  end

  -- test_without_on_hover_nothing_is_wired
  do
    local root = open(build(), true)
    assert(root.radios[2].onEnter == nil and root.radios[2].onLeave == nil and #root.released == 0, "no hooks")
  end

  -- test_missing_menu_methods_are_skipped
  do
    local handle = build(function() end)
    local ok, err = pcall(open, handle, false)
    assert(ok, err)
    ok, err = pcall(handle.button.generator, handle.button, { CreateRadio = function() end })
    assert(ok, "a client whose CreateRadio returns nothing: " .. tostring(err))
  end
end
