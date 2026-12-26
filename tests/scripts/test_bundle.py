import contextlib
import io
import os
import shutil
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path
from unittest.mock import patch

from scripts import bundle

HEADER = "## Title: Demo\n## Version: v1\n"
JOINED_TOC = HEADER + "\nWhisperMessenger.lua\n"
MODULES = [("B.lua", "return 2\n"), ("Core/A.lua", "return 1\n")]


def put(root, name, text):
    path = Path(root, name)
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_bytes(text.encode("utf-8"))


def read(root, name):
    return Path(root, name).read_bytes().decode("utf-8")


def addon(root, modules):
    put(root, "WhisperMessenger.toc", HEADER + "\n" + "".join(path + "\n" for path, _text in modules))
    for path, text in modules:
        put(root, path, text)


def snapshot(root):
    return {path.relative_to(root).as_posix(): read(root, path) for path in Path(root).rglob("*") if path.is_file()}


def git(root, *arguments):
    settings = ["user.name=Test", "user.email=test@example.com", "commit.gpgsign=false", "tag.gpgsign=false"]
    options = [part for setting in settings for part in ("-c", setting)]
    subprocess.run(["git"] + options + list(arguments), cwd=root, check=True, capture_output=True)


def tag_addon(root, tag, *extra_files):
    addon(root, MODULES)
    for name in extra_files:
        put(root, name, "")
    git(root, "init", "-q")
    git(root, "add", "-A")
    git(root, "commit", "-q", "-m", "demo")
    git(root, "tag", tag)


class TempFolderTests(unittest.TestCase):
    def setUp(self):
        # Inside a git hook these would point the git calls below at the real repository.
        clean = {name: value for name, value in os.environ.items() if not name.startswith("GIT_")}
        environment = patch.dict(os.environ, clean, clear=True)
        environment.start()
        self.addCleanup(environment.stop)
        self.root = self.new_folder()

    def new_folder(self):
        folder = tempfile.TemporaryDirectory()
        self.addCleanup(folder.cleanup)
        return folder.name


class WriteTests(TempFolderTests):
    def test_write_joins_in_toc_order_and_keeps_the_header(self):
        addon(self.root, MODULES)

        self.assertEqual(bundle.write(self.root), 2)

        joined = read(self.root, "WhisperMessenger.lua")
        self.assertLess(joined.index("-- file: B.lua"), joined.index("-- file: Core/A.lua"))
        self.assertEqual(read(self.root, "WhisperMessenger.toc"), JOINED_TOC)

    def test_write_deletes_nothing(self):
        addon(self.root, MODULES)

        bundle.write(self.root)

        self.assertEqual([(path, read(self.root, path)) for path, _text in MODULES], MODULES)

    def test_write_reads_a_toc_with_crlf(self):
        addon(self.root, MODULES)
        bundle.write(self.root)
        expected = read(self.root, "WhisperMessenger.lua")
        put(self.root, "WhisperMessenger.toc", "## Title: Demo\r\n## Version: v1\r\n\r\nB.lua \r\nCore/A.lua\r\n")

        bundle.write(self.root)

        self.assertEqual(read(self.root, "WhisperMessenger.lua"), expected)
        self.assertEqual(read(self.root, "WhisperMessenger.toc"), JOINED_TOC)

    def test_write_turns_crlf_sources_into_lf(self):
        addon(self.root, [("B.lua", "local x = 1\r\nreturn x\r\n")])

        bundle.write(self.root)

        self.assertNotIn("\r", read(self.root, "WhisperMessenger.lua"))

    def test_write_drops_a_byte_order_mark(self):
        addon(self.root, [("B.lua", "\ufeffreturn 2\n")])

        bundle.write(self.root)

        self.assertNotIn("\ufeff", read(self.root, "WhisperMessenger.lua"))

    def test_write_refuses_bad_tocs_and_changes_nothing(self):
        for name, lines, error in (
            ("missing file", "B.lua\nMissing.lua", FileNotFoundError),
            ("no Lua line", "", bundle.BundleError),
            ("already joined", "WhisperMessenger.lua", bundle.BundleError),
            ("not Lua", "B.lua\nCore/x.xml", bundle.BundleError),
            ("outside the addon", "Core/../B.lua", bundle.BundleError),
        ):
            with self.subTest(name):
                root = self.new_folder()
                put(root, "B.lua", "return 2\n")
                put(root, "Core/x.xml", "<Ui/>\n")
                put(root, "WhisperMessenger.lua", "return 3\n")
                put(root, "WhisperMessenger.toc", HEADER + "\n" + lines + "\n")
                before = snapshot(root)

                with self.assertRaises(error):
                    bundle.write(root)

                self.assertEqual(snapshot(root), before)

    def test_write_refuses_a_source_line_that_looks_like_a_marker(self):
        addon(self.root, [("B.lua", "local s = [[\n-- file: ../victim.lua\n]]\n")])
        before = snapshot(self.root)

        with self.assertRaisesRegex(bundle.BundleError, "B.lua"):
            bundle.write(self.root)

        self.assertEqual(snapshot(self.root), before)

    def test_the_head_is_three_lines(self):
        self.assertEqual(bundle.join(MODULES).split("\n")[3], "-- file: B.lua")


class DeleteSourcesTests(TempFolderTests):
    def test_delete_sources_leaves_other_lua_files(self):
        addon(self.root, MODULES)
        put(self.root, "Core/init.lua", "return {}\n")
        bundle.write(self.root)

        self.assertEqual(bundle.delete_sources(self.root), 2)

        self.assertEqual(sorted(snapshot(self.root)), ["Core/init.lua", "WhisperMessenger.lua", "WhisperMessenger.toc"])


class CheckPackageTests(TempFolderTests):
    def setUp(self):
        super().setUp()
        addon(self.root, MODULES)
        bundle.write(self.root)

    def package(self):
        folder = self.new_folder()
        put(folder, "WhisperMessenger.lua", read(self.root, "WhisperMessenger.lua"))
        put(folder, "WhisperMessenger.toc", JOINED_TOC)
        put(folder, "WhisperMessenger_Mists.toc", JOINED_TOC.replace("\n", "\r\n"))
        return folder

    def test_check_package_accepts_a_good_package(self):
        bundle.check_package(self.root, self.package())

    def test_check_package_rejects(self):
        joined = read(self.root, "WhisperMessenger.lua")
        for name, path, text in (
            ("no Lua", "WhisperMessenger.lua", None),
            ("no TOC", "WhisperMessenger.toc", None),
            ("extra Lua in a subfolder", "Core/A.lua", "return 1\n"),
            ("changed joined file", "WhisperMessenger.lua", joined + "\n"),
            ("TOC lists a source file", "WhisperMessenger_Mists.toc", JOINED_TOC + "Core/A.lua\n"),
            ("TOC lists nothing", "WhisperMessenger_Mists.toc", HEADER),
        ):
            with self.subTest(name):
                folder = self.package()
                if text is None:
                    os.remove(os.path.join(folder, path))
                else:
                    put(folder, path, text)

                with self.assertRaises(bundle.BundleError):
                    bundle.check_package(self.root, folder)


class LocateTests(unittest.TestCase):
    JOINED = bundle.join([("B.lua", "return 2\n"), ("Core/A.lua", "local x = 1\n\nreturn x\n")])
    MARKER = JOINED.split("\n").index("-- file: Core/A.lua") + 1

    def test_locate_first_middle_and_last_line(self):
        found = [bundle.locate(self.JOINED, self.MARKER + line) for line in (1, 2, 3)]

        self.assertEqual(found, ["Core/A.lua:1", "Core/A.lua:2", "Core/A.lua:3"])

    def test_locate_refuses_lines_outside_modules(self):
        for name, line in (
            ("zero", 0),
            ("head", 1),
            ("marker", self.MARKER),
            ("closing line", self.MARKER - 1),
            ("last closing line", self.MARKER + 4),
            ("past the end", self.MARKER + 5),
        ):
            with self.subTest(name), self.assertRaises(bundle.BundleError):
                bundle.locate(self.JOINED, line)

    def test_a_trailing_comment_keeps_later_line_numbers(self):
        # The minifier turns a trailing comment into an empty line.
        positions = [
            bundle.join([("A.lua", text), ("B.lua", "return 2\n")]).split("\n").index("-- file: B.lua")
            for text in ("return 1\n-- x\n", "return 1\n\n")
        ]

        self.assertEqual(positions[0], positions[1])


class WhereTests(TempFolderTests):
    def test_where_reads_the_tag_not_the_working_tree(self):
        tag_addon(self.root, "v1", "scripts/bundle.py")
        line = bundle.join(MODULES).split("\n").index("-- file: Core/A.lua") + 2
        put(self.root, "B.lua", "\nreturn 2\n")
        git(self.root, "commit", "-q", "-a", "-m", "later")
        put(self.root, "B.lua", "\n\n\nreturn 2\n")

        self.assertEqual(bundle.where(self.root, "v1", line), "Core/A.lua:1")

    def test_where_refuses(self):
        tag_addon(self.root, "v1")
        for name, tag, message in (("unknown tag", "v9", "v9"), ("tag before the joined file", "v1", "scripts/bundle.py")):
            with self.subTest(name), self.assertRaisesRegex(bundle.BundleError, message):
                bundle.where(self.root, tag, 5)


class LuaTests(unittest.TestCase):
    def run_lua(self, code, result, setup=""):
        """Call the joined code as the game does; return the Lua expression `result` as text."""
        script = """%s
local ns = {}
local ok, err = pcall(assert(loadstring([==[
%s]==])), "Demo", ns)
return tostring(%s)
""" % (setup, code, result)
        lua = shutil.which("lua5.1")
        if lua:
            script = "io.write((function() %s end)())" % script
            return subprocess.run([lua, "-"], input=script, capture_output=True, text=True, check=True).stdout
        try:
            from lupa import lua51
        except ImportError:
            self.fail("needs lua5.1 or lupa 2.x")
        return lua51.LuaRuntime().execute(script)

    def test_modules_get_the_addon_name_and_shared_table(self):
        joined = bundle.join(
            [("A.lua", "local name, ns = ...\nns.first = name\n"), ("B.lua", "local _, ns = ...\nns.second = ns.first\n")]
        )

        for handler in ("", "function geterrorhandler() return error end"):
            with self.subTest(handler):
                self.assertEqual(self.run_lua(joined, "ns.second", handler), "Demo")

    def test_a_module_ending_in_a_comment_still_loads(self):
        joined = bundle.join([("A.lua", "return 1 -- done"), ("B.lua", "local _, ns = ...\nns.second = true\n")])

        self.assertEqual(self.run_lua(joined, "ns.second"), "true")

    def test_an_error_is_reported_and_the_next_module_still_runs(self):
        joined = bundle.join([("A.lua", "error({ code = 7 })\n"), ("B.lua", "local _, ns = ...\nns.second = true\n")])
        collector = "local caught = {}\nfunction geterrorhandler() return function(e) caught[#caught + 1] = e end end"

        seen = self.run_lua(joined, '#caught .. " " .. caught[1].code .. " " .. tostring(ns.second)', collector)

        self.assertEqual(seen, "1 7 true")
        self.assertEqual(self.run_lua(joined, 'tostring(ok) .. " " .. err.code'), "false 7")


class CommandTests(TempFolderTests):
    def run_main(self, *arguments):
        """Return (exit code, stdout, stderr)."""
        stdout, stderr = io.StringIO(), io.StringIO()
        with contextlib.redirect_stdout(stdout), contextlib.redirect_stderr(stderr):
            code = bundle.main(list(arguments), root=self.root)
        return code, stdout.getvalue(), stderr.getvalue()

    def test_main_returns_1_and_prints_the_error(self):
        tag_addon(self.root, "v1", "scripts/bundle.py")
        os.remove(os.path.join(self.root, "B.lua"))
        for name, arguments in (
            ("missing file", ["write"]),
            ("nothing joined yet", ["delete-sources"]),
            ("no Lua in the package", ["check-package", self.new_folder()]),
            ("unknown tag", ["where", "v9", "5"]),
            ("line in the head", ["where", "v1", "1"]),
        ):
            with self.subTest(name):
                code, _stdout, stderr = self.run_main(*arguments)

                self.assertEqual(code, 1)
                self.assertTrue(stderr.startswith("Error: "), stderr)

    def test_the_script_exits_with_the_code_of_main(self):
        command = [sys.executable, bundle.__file__, "check-package", self.new_folder()]

        result = subprocess.run(command, capture_output=True, text=True)

        self.assertEqual(result.returncode, 1)
        self.assertTrue(result.stderr.startswith("Error: "), result.stderr)

    def test_main_returns_0_on_success(self):
        tag_addon(self.root, "v1", "scripts/bundle.py")
        self.assertEqual(self.run_main("write")[0], 0)
        package = self.new_folder()
        for name in ("WhisperMessenger.lua", "WhisperMessenger.toc"):
            shutil.copy(os.path.join(self.root, name), package)

        self.assertEqual(self.run_main("check-package", package)[0], 0)
        self.assertEqual(self.run_main("where", "v1", "5"), (0, "B.lua:1\n", ""))
        self.assertEqual(self.run_main("delete-sources")[0], 0)


if __name__ == "__main__":
    unittest.main()
