local Fake = require("tests.helpers.fake_twitch_emotes")
local Source = require("WhisperMessenger.UI.TwitchEmotes.Source")
local P = Fake.PATHS

return function()
  do -- test_absent_twitch_emotes_reads_nothing_and_never_errors
    Fake.Uninstall()
    assert(Source.IsAvailable() == false, "absent: available")
    assert(Source.IsActive() == false, "absent: active")
    assert(Source.Lookup("Kappa") == nil, "absent: lookup")
    assert(#Source.Names() == 0, "absent: names")
    assert(Source.AnimationOn() == true, "absent: animation")
  end

  do -- test_available_needs_both_tables
    Fake.Install()
    rawset(_G, "TwitchEmotes_defaultpack", nil)
    assert(Source.IsAvailable() == false, "pack missing: available")
    Fake.Install()
    rawset(_G, "TwitchEmotes_emoticons", nil)
    assert(Source.IsAvailable() == false, "emoticons missing: available")
    Fake.Uninstall()
  end

  do -- test_enabled_flag_gates_active_not_available
    Fake.Install()
    Source.SetEnabled(false)
    assert(Source.IsAvailable() == true, "disabled: available")
    assert(Source.IsActive() == false, "disabled: active")
    Source.SetEnabled(true)
    assert(Source.IsActive() == true, "enabled: active")
    Fake.Uninstall()
  end

  do -- test_static_lookup_reads_path_and_aspect
    Fake.Install()
    local kappa = Source.Lookup("Kappa")
    assert(kappa.name == "Kappa", "kappa name")
    assert(kappa.path == P.Kappa, "kappa path")
    assert(kappa.aspect == 1 and kappa.anim == nil, "kappa aspect/anim")
    assert(Source.Lookup("widestpeepoHappy").aspect == 8, "28:224 is W/H")
    assert(Source.Lookup("NickyQW").aspect == 1, ":LARGE is square")
    local plain = Source.Lookup("peepoMphjens")
    assert(plain.aspect == 1 and plain.path == P.peepoMphjens, "no size suffix")
    Fake.Uninstall()
  end

  do -- test_lookup_is_case_sensitive_exact
    Fake.Install()
    assert(Source.Lookup("kappa") == nil, "lowercase")
    assert(Source.Lookup("Kappa,") == nil, "trailing comma")
    Fake.Uninstall()
  end

  do -- test_core_schema_animation
    Fake.Install()
    local entry = Source.Lookup("modCheck")
    local a = entry.anim
    assert(a.nFrames == 28 and a.framerate == 9, "core frames/rate")
    assert(a.frameH == 32 and a.right == 32, "core frameH/right")
    assert(a.texW == 32 and a.texH == 1024, "core tex size")
    assert(entry.aspect == 1, "core aspect")
    Fake.Uninstall()
  end

  do -- test_pack_schema_animation_uses_image_frame_height
    Fake.Install()
    local g = Source.Lookup("Aldentge")
    assert(g.aspect == 2, "pack aspect")
    assert(g.anim.frameH == 64 and g.anim.right == 124, "pack frameH/right")
    assert(g.anim.texW == 124 and g.anim.texH == 6592, "pack tex size")
    Fake.Uninstall()
  end

  do -- test_odd_data_stays_plain
    Fake.Install()
    assert(Source.Lookup("Broken") == nil, "missing pack entry")
    assert(Source.Lookup(42) == nil, "non-string word")
    _G.TwitchEmotes_defaultpack.Kappa = 42
    assert(Source.Lookup("Kappa") == nil, "non-string pack value")
    _G.TwitchEmotes_defaultpack.Kappa = P.Kappa .. ":0:28"
    assert(Source.Lookup("Kappa") == nil, "zero size")
    _G.TwitchEmotes_animation_metadata[P.modCheck].nFrames = "x"
    assert(Source.Lookup("modCheck") == nil, "bad metadata")
    _G.TwitchEmotes_animation_metadata[P.Aldentge].imageFrameHeight = 0
    assert(Source.Lookup("Aldentge") == nil, "zero image frame height")
    Fake.Uninstall()
  end

  do -- test_names_differing_only_by_colons_sort_byte_order
    Fake.Install({ extraEmotes = { hehe = "hehe.tga:28:28" } })
    local names = Source.Names()
    assert(names[2] == ":hehe:" and names[3] == "hehe", "tie-break: " .. tostring(names[2]) .. ", " .. tostring(names[3]))
    Fake.Uninstall()
  end

  do -- test_names_sorted_without_colons_excluded_and_our_codes_removed
    Fake.Install()
    local expected = { "Aldentge", ":hehe:", "Kappa", "KappaPride", "modCheck", "peepoMphjens", "widestpeepoHappy" }
    local names = Source.Names()
    assert(#names == #expected, "names count " .. #names)
    for i, name in ipairs(expected) do
      assert(names[i] == name, "names[" .. i .. "] = " .. tostring(names[i]))
    end
    Fake.Uninstall()
  end

  do -- test_names_are_cached_until_invalidate
    Fake.Install()
    local first = Source.Names()
    _G.TwitchEmotes_emoticons.Zed = "Kappa"
    assert(Source.Names() == first and #Source.Names() == 7, "cached")
    Source.Invalidate()
    assert(Source.Names()[8] == "Zed", "rebuilt after invalidate")
    Fake.Uninstall()
  end

  do -- test_animation_setting
    Fake.Install()
    assert(Source.AnimationOn() == true, "default animate")
    Fake.Install({ animate = false })
    assert(Source.AnimationOn() == false, "animate off")
    rawset(_G, "Emoticons_Settings", nil)
    assert(Source.AnimationOn() == true, "no settings")
    Fake.Uninstall()
  end
end
