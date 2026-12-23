local NewFeatures = require("WhisperMessenger.Core.NewFeatures")
local Tracker = require("WhisperMessenger.Model.NewFeatureTracker")

local FEATURES = {
  { id = "a", page = "behavior" },
  { id = "b", page = "behavior" },
  { id = "c", page = "chats" },
}

return function()
  -- test_new_features_start_unseen
  do
    Tracker.Configure({}, false, FEATURES)
    assert(Tracker.IsUnseen("a"), "a listed feature starts unseen")
    assert(Tracker.PageHasUnseen("chats"), "its page has something unseen")
    assert(not Tracker.PageHasUnseen("general"), "a page without new features has nothing unseen")
    assert(not Tracker.PageHasUnseen(nil), "no page has nothing unseen")
  end

  -- test_an_unlisted_id_is_never_unseen
  do
    Tracker.Configure({}, false, FEATURES)
    assert(Tracker.IsListed("a") and not Tracker.IsListed("zzz"), "only listed ids are listed")
    assert(not Tracker.IsUnseen("zzz") and not Tracker.IsUnseen(nil), "an unlisted id is never unseen")
  end

  -- test_opening_a_page_marks_only_its_features_as_seen
  do
    local settings = {}
    Tracker.Configure(settings, false, FEATURES)
    assert(table.concat(Tracker.UnseenOnPage("behavior"), ",") == "a,b", "both features of the page, in list order")
    Tracker.MarkPageSeen("behavior")
    local seen = settings.seenNewFeatures
    assert(seen.a and seen.b and not seen.c, "one page at a time")
    assert(not Tracker.IsUnseen("a") and Tracker.IsUnseen("c"), "seen follows the save")
    assert(#Tracker.UnseenOnPage("behavior") == 0, "nothing left on the page")
  end

  -- test_seen_features_stay_seen_after_a_reload
  do
    local settings = {}
    Tracker.Configure(settings, false, FEATURES)
    Tracker.MarkPageSeen("behavior")
    Tracker.Configure(settings, false, FEATURES)
    assert(not Tracker.IsUnseen("a"), "seen is read back from the save")
  end

  -- test_retired_ids_are_dropped_from_the_save
  do
    local settings = { seenNewFeatures = { a = true, gone = true } }
    Tracker.Configure(settings, false, FEATURES)
    assert(settings.seenNewFeatures.gone == nil, "an id no longer listed is dropped")
    assert(settings.seenNewFeatures.a == true, "a listed id is kept")
  end

  -- test_a_fresh_install_has_nothing_new
  do
    Tracker.Configure({}, true, FEATURES)
    assert(not Tracker.PageHasUnseen("behavior") and not Tracker.PageHasUnseen("chats"), "everything is new to a new player")
  end

  -- test_a_broken_save_counts_as_empty
  do
    local settings = { seenNewFeatures = "broken" }
    Tracker.Configure(settings, false, FEATURES)
    assert(Tracker.IsUnseen("a"), "a save that is not a table counts as empty")
    Tracker.MarkPageSeen("behavior")
    assert(type(settings.seenNewFeatures) == "table" and not Tracker.IsUnseen("a"), "and is replaced")
  end

  -- test_something_is_unseen_until_every_page_was_opened
  do
    Tracker.Configure({}, false, FEATURES)
    assert(Tracker.HasUnseen(), "nothing was opened")
    Tracker.MarkPageSeen("behavior")
    assert(Tracker.HasUnseen(), "chats is left")
    Tracker.MarkPageSeen("chats")
    assert(not Tracker.HasUnseen(), "every page was opened")
  end

  -- test_unconfigured_nothing_is_unseen
  do
    Tracker.Configure(nil)
    assert(not Tracker.HasUnseen(), "nothing on any page")
    assert(not Tracker.IsUnseen("a") and not Tracker.PageHasUnseen("behavior"), "nothing is unseen")
    assert(#Tracker.UnseenOnPage("behavior") == 0, "no page has unseen features")
    Tracker.MarkPageSeen("behavior")
  end

  -- test_the_shipped_list_is_the_default
  do
    Tracker.Configure({}, false)
    for _, feature in ipairs(NewFeatures) do
      assert(Tracker.IsUnseen(feature.id), "shipped feature is listed: " .. feature.id)
    end
    Tracker.Configure(nil)
  end
end
