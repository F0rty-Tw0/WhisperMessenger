import contextlib
import io
import os
import tempfile
import unittest
from unittest import mock

from scripts import new_features

PROJECT_ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))

DATE = "2026-12-30"

UNLABELED = '-- Keys without a label.\nreturn {\n  "alpha",\n  "zulu",\n}\n'


def feature_list(*entries):
    if not entries:
        body = "local NewFeatures = {}\n"
    else:
        body = "local NewFeatures = {\n%s}\n" % "".join("  %s\n" % entry for entry in entries)
    return "-- Features with a label.\n" + body + "\nreturn NewFeatures\n"


UNDATED = '{ id = "mike", page = "behavior" },'
DATED = '{ id = "mike", page = "behavior", released = "%s" },'


class ReleaseFeaturesTests(unittest.TestCase):
    def test_an_undated_entry_gets_the_release_date(self):
        features, _unlabeled = new_features.release_features(feature_list(UNDATED), UNLABELED, DATE)

        self.assertEqual(features, feature_list(DATED % DATE))

    def test_a_dated_id_joins_the_unlabeled_list_in_sorted_place(self):
        _features, unlabeled = new_features.release_features(feature_list(UNDATED), UNLABELED, DATE)

        self.assertEqual(unlabeled, UNLABELED.replace('  "zulu",', '  "mike",\n  "zulu",'))

    def test_an_id_already_unlabeled_is_not_added_twice(self):
        already = UNLABELED.replace("alpha", "mike")

        _features, unlabeled = new_features.release_features(feature_list(UNDATED), already, DATE)

        self.assertEqual(unlabeled, already)

    def test_an_entry_released_30_days_ago_is_kept(self):
        kept = feature_list(DATED % "2026-11-30")

        self.assertEqual(new_features.release_features(kept, UNLABELED, DATE), (kept, UNLABELED))

    def test_an_entry_released_31_days_ago_is_removed(self):
        features, _unlabeled = new_features.release_features(
            feature_list(DATED % "2026-11-29", '{ id = "november", page = "chats", released = "2026-12-15" },'), UNLABELED, DATE
        )

        self.assertEqual(features, feature_list('{ id = "november", page = "chats", released = "2026-12-15" },'))

    def test_the_same_date_twice_changes_nothing_the_second_time(self):
        first = new_features.release_features(feature_list(UNDATED, DATED % "2026-11-29"), UNLABELED, DATE)

        self.assertEqual(new_features.release_features(*first, DATE), first)

    def test_removing_the_last_entry_leaves_an_empty_list(self):
        features, _unlabeled = new_features.release_features(feature_list(DATED % "2026-01-01"), UNLABELED, DATE)

        self.assertEqual(features, feature_list())

    def test_an_empty_list_is_read(self):
        self.assertEqual(new_features.release_features(feature_list(), UNLABELED, DATE), (feature_list(), UNLABELED))


class BadLineTests(unittest.TestCase):
    def assert_names_line(self, bad_line, features, unlabeled=UNLABELED):
        with self.assertRaises(ValueError) as caught:
            new_features.release_features(features, unlabeled, DATE)
        self.assertIn(bad_line, str(caught.exception))

    def test_an_entry_in_another_form_is_named(self):
        self.assert_names_line('{ page = "chats", id = "mike" },', feature_list(UNDATED, '{ page = "chats", id = "mike" },'))

    def test_a_comment_or_a_blank_line_inside_the_list_is_an_error(self):
        self.assert_names_line("-- soon", feature_list("-- soon", UNDATED))
        self.assert_names_line("line 3", feature_list("", UNDATED))

    def test_a_date_that_does_not_exist_is_named(self):
        self.assert_names_line("2026-02-31", feature_list(DATED % "2026-02-31"))

    def test_an_unlabeled_key_in_another_form_is_named(self):
        self.assert_names_line("  'mike',", feature_list(UNDATED), UNLABELED.replace('  "zulu",', "  'mike',"))

    def test_a_missing_list_is_an_error(self):
        self.assert_names_line("local NewFeatures = {", "return {}\n")
        self.assert_names_line("return {", feature_list(UNDATED), "local keys = {}\n")

    def test_a_list_that_never_closes_is_an_error(self):
        self.assert_names_line("}", "local NewFeatures = {\n  " + UNDATED + "\n")


class CommandTests(unittest.TestCase):
    def run_main(self, features, *arguments):
        """Run on temp copies; return (exit code, stderr, features bytes, unlabeled bytes)."""
        with tempfile.TemporaryDirectory() as folder:
            paths = [os.path.join(folder, name) for name in ("NewFeatures.lua", "unlabeled_settings.lua")]
            for path, text in zip(paths, (features, UNLABELED)):
                with open(path, "wb") as handle:
                    handle.write(text.encode("utf-8"))
            stderr = io.StringIO()
            with mock.patch.object(new_features, "FEATURES_PATH", paths[0]), mock.patch.object(
                new_features, "UNLABELED_PATH", paths[1]
            ), contextlib.redirect_stderr(stderr), contextlib.redirect_stdout(io.StringIO()):
                code = new_features.main(list(arguments))
            contents = []
            for path in paths:
                with open(path, "rb") as handle:
                    contents.append(handle.read().decode("utf-8"))
        return code, stderr.getvalue(), contents[0], contents[1]

    def test_a_release_writes_both_files_with_unix_line_ends(self):
        code, _stderr, features, unlabeled = self.run_main(feature_list(UNDATED), "--date", DATE)

        self.assertEqual(code, 0)
        self.assertEqual(features, feature_list(DATED % DATE))
        self.assertIn('  "mike",\n', unlabeled)

    def test_a_date_in_another_form_never_reaches_the_list(self):
        # Newer Pythons also read 20261230, which --check would then refuse.
        for date in ("20261230", "30.12.2026", "2026-1-5"):
            code, _stderr, features, _unlabeled = self.run_main(feature_list(UNDATED), "--date", date)
            self.assertEqual((code, features), (1, feature_list(UNDATED)))

    def test_check_writes_nothing(self):
        result = self.run_main(feature_list(UNDATED), "--check")

        self.assertEqual(result, (0, "", feature_list(UNDATED), UNLABELED))

    def test_a_bad_line_fails_the_check_and_the_release(self):
        bad = feature_list(UNDATED, "oops")

        for arguments in (["--check"], ["--date", DATE]):
            code, stderr, features, unlabeled = self.run_main(bad, *arguments)
            self.assertEqual((code, features, unlabeled), (1, bad, UNLABELED))
            self.assertIn("oops", stderr)


class RepositoryTests(unittest.TestCase):
    def test_the_shipped_files_pass_the_check(self):
        with contextlib.redirect_stdout(io.StringIO()):
            self.assertEqual(new_features.main(["--check"]), 0)

    def test_release_checks_before_the_first_edit_and_stages_both_files(self):
        with open(os.path.join(PROJECT_ROOT, "scripts", "release.sh"), encoding="utf-8") as handle:
            script = handle.read()

        check = script.index("python scripts/new_features.py --check")
        promote = script.index("python scripts/promote_changelog.py")
        run = script.index("python scripts/new_features.py\n")
        stage = script.index("git add WhisperMessenger.toc")
        self.assertTrue(check < promote < run < stage)
        staged = script[stage : script.index("\n", stage)]
        self.assertIn("Core/NewFeatures.lua", staged)
        self.assertIn("tests/helpers/unlabeled_settings.lua", staged)


if __name__ == "__main__":
    unittest.main()
