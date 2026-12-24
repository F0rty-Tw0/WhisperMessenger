import os
import shutil
import subprocess
import tempfile
import unittest
from unittest.mock import patch

PROJECT_ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))

TOC = "WhisperMessenger.toc"
JOINED = "WhisperMessenger.lua"
HEADER = "## Title: Demo\n## Version: v1\n\n"
# One in each place that holds shipped Lua files.
FOLDERS = ("Core", "Locale", "Model", "Persistence", "Transport", "UI", "Util")
MODULES = [folder + "/A.lua" for folder in FOLDERS] + ["Bootstrap.lua"]
LOAD_TEST = "tests/integration/test_toc_load_order.lua"
LUASRCDIET_REV = "e9ceefdd1b3a03bc6c444e8fbb41c506adbbf25f"

# Stands in for the minifier and for the Lua tests: both start as "lua5.1 <script> ...".
# It insists on the minifier options: without --noopt-emptylines, "bundle.py where" names wrong lines.
FAKE_LUA = """#!/usr/bin/env bash
if [ "$1" != tests/run.lua ]; then
  options="--basic --noopt-emptylines --opt-locals --quiet"
  [ "$#" = 8 ] && [ "${*:2:4}" = "$options" ] || { echo "wrong minifier options: $*" >&2; exit 9; }
  { cat "${@: -3:1}"; echo "-- minified"; } > "${@: -1}"
  exit
fi
[ -z "${LUA_PATH-}" ] || { echo "LUA_PATH reached the tests" >&2; exit 9; }
[ -f WhisperMessenger.lua ] && stage=joined || stage=sources
echo "$stage $2" >> "$LUA_CALLS"
[ "$stage" != "${FAIL_STAGE-}" ]
"""
# Nothing is downloaded: "git clone" and "git -C <minifier>" are only written down.
FAKE_GIT = """#!/usr/bin/env bash
case "$1" in clone | -C) echo "$*" >> "$GIT_CALLS"; exit ;; esac
exec "$REAL_GIT" "$@"
"""
EMPTY_BUNDLER = 'import sys\nif sys.argv[1] == "write":\n    open("WhisperMessenger.lua", "w").close()\n'


def read(path, root=PROJECT_ROOT):
    with open(os.path.join(root, path), encoding="utf-8") as handle:
        return handle.read()


def write(root, path, text):
    target = os.path.join(root, path)
    os.makedirs(os.path.dirname(target), exist_ok=True)
    with open(target, "w", encoding="utf-8", newline="\n") as handle:
        handle.write(text)
    return target


def toc(modules):
    return HEADER + "".join(module + "\n" for module in modules)


def snapshot(root):
    found = {}
    for folder, _folders, names in os.walk(root):
        for name in names:
            path = os.path.join(folder, name)
            with open(path, "rb") as handle:
                found[os.path.relpath(path, root)] = handle.read()
    return found


class BuildScriptTests(unittest.TestCase):
    def setUp(self):
        # Inside a git hook these would point the git calls below at the real repository.
        clean = {name: value for name, value in os.environ.items() if not name.startswith("GIT_")}
        environment = patch.dict(os.environ, clean, clear=True)
        environment.start()
        self.addCleanup(environment.stop)
        holder = tempfile.TemporaryDirectory()
        self.addCleanup(holder.cleanup)
        self.root = os.path.join(holder.name, "addon")
        self.tools = os.path.join(holder.name, "tools")
        self.calls = os.path.join(holder.name, "calls.txt")
        self.git_calls = os.path.join(holder.name, "git_calls.txt")
        for script in ("scripts/build_release.sh", "scripts/bundle.py"):
            write(self.root, script, read(script))
        for module in MODULES:
            write(self.root, module, "return 1\n")
        write(self.root, LOAD_TEST, "")
        write(self.root, "tests/test_other.lua", "")
        write(self.root, TOC, toc(MODULES))

    def commit(self):
        identity = ["-c", "user.name=t", "-c", "user.email=t@t", "-c", "commit.gpgsign=false"]
        for command in (["init", "-q"], ["add", "."], ["commit", "-q", "-m", "x"]):
            subprocess.run(["git", *identity, *command], cwd=self.root, check=True, capture_output=True)

    def build(self, args=("--delete-sources",), **extra):
        for name, text in (("lua5.1", FAKE_LUA), ("git", FAKE_GIT)):
            os.chmod(write(self.tools, name, text), 0o755)
        env = dict(os.environ, REAL_GIT=shutil.which("git"), LUA_CALLS=self.calls, GIT_CALLS=self.git_calls, **extra)
        env["PATH"] = self.tools + os.pathsep + env["PATH"]
        env.pop("LUA_PATH", None)
        # On Windows, start these tests from Git Bash: elsewhere the first "bash" is WSL.
        command = [shutil.which("bash"), "scripts/build_release.sh", *args]
        return subprocess.run(command, cwd=self.root, env=env, capture_output=True, text=True)

    def exists(self, path):
        return os.path.exists(os.path.join(self.root, path))

    def test_refuses_without_the_flag(self):
        self.commit()
        before = snapshot(self.root)
        for args in ([], ["--delete"], ["--delete-sources", "now"]):
            with self.subTest(args=args):
                result = self.build(args)

                self.assertEqual(result.returncode, 1)
                self.assertIn("throwaway clone", result.stderr)
                self.assertEqual(snapshot(self.root), before)

    def test_refuses_uncommitted_work(self):
        for path in ("Bootstrap.lua", "Core/New.lua"):
            with self.subTest(path=path):
                self.commit()
                write(self.root, path, "return 2\n")

                result = self.build()

                self.assertEqual(result.returncode, 1)
                self.assertIn("uncommitted changes", result.stderr)
                self.assertEqual(read(path, self.root), "return 2\n")
                self.assertFalse(os.path.exists(self.git_calls))

    def test_refuses_a_folder_without_git(self):
        self.assertNotEqual(self.build().returncode, 0)
        self.assertEqual(read("Bootstrap.lua", self.root), "return 1\n")

    def test_leaves_one_minified_joined_file_tracked_by_git(self):
        self.commit()

        result = self.build()

        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(read(JOINED, self.root).count("-- minified"), len(MODULES))
        self.assertEqual([module for module in MODULES if self.exists(module)], [])
        tracked = subprocess.run(["git", "ls-files", JOINED], cwd=self.root, capture_output=True, text=True).stdout
        self.assertEqual(tracked.strip(), JOINED)

    def test_checks_out_the_pinned_minifier(self):
        self.commit()

        self.build()

        clone, checkout = read(self.git_calls).splitlines()
        self.assertRegex(clone, r"^clone .*/luasrcdiet\.git ")
        self.assertRegex(checkout, r"^-C .* checkout --quiet --detach %s$" % LUASRCDIET_REV)

    def test_runs_every_test_on_the_sources_and_the_load_test_on_the_joined_file(self):
        self.commit()

        self.build()

        self.assertEqual(
            read(self.calls).splitlines(),
            ["sources " + LOAD_TEST, "sources tests/test_other.lua", "joined " + LOAD_TEST],
        )

    def test_a_failing_lua_test_stops_the_build(self):
        for stage, joined in (("sources", False), ("joined", True)):
            with self.subTest(stage=stage):
                self.commit()
                self.assertNotEqual(self.build(FAIL_STAGE=stage).returncode, 0)
                self.assertEqual(self.exists(JOINED), joined)
                self.assertTrue(self.exists("Bootstrap.lua"))

    def test_a_lost_module_stops_the_build(self):
        bundler = read("scripts/bundle.py")
        self.assertIn("join(modules))", bundler)
        write(self.root, "scripts/bundle.py", bundler.replace("join(modules))", "join(modules[:-1]))"))
        self.commit()

        result = self.build()

        self.assertNotEqual(result.returncode, 0)
        self.assertIn("< Bootstrap.lua", result.stdout)
        self.assertTrue(self.exists("Bootstrap.lua"))

    def test_two_empty_module_lists_stop_the_build(self):
        write(self.root, TOC, HEADER)
        write(self.root, "scripts/bundle.py", EMPTY_BUNDLER)
        self.commit()

        self.assertNotEqual(self.build().returncode, 0)


class WorkflowTests(unittest.TestCase):
    # Whole lines, so that nothing on the line can hide a failure.
    BUILD = "\n        run: bash scripts/build_release.sh --delete-sources\n"
    CHECK = "\n        run: python scripts/bundle.py check-package .release/WhisperMessenger\n"

    def assert_no_step_is_optional(self, steps):
        self.assertNotIn("continue-on-error", steps)
        self.assertNotRegex(steps, r"\n      (- |  )if:")

    def assert_in_order(self, text, parts):
        for part in parts:
            self.assertIn(part, text)
        positions = [text.index(part) for part in parts]
        self.assertEqual(positions, sorted(positions))

    def test_release_checks_the_package_before_uploading(self):
        text = read(".github/workflows/release.yml")

        self.assert_in_order(text, (self.BUILD, "args: -u -d\n", self.CHECK, "args: -u\n"))
        self.assert_no_step_is_optional(text[text.index("\n      - name: Build the one-file release\n") :])

    def test_pull_requests_build_the_same_package_and_never_upload(self):
        jobs = read(".github/workflows/ci.yml").split("\n  package:\n", 1)

        self.assertEqual(len(jobs), 2, "ci.yml has no package job")
        self.assertIn("if: github.event_name == 'pull_request'\n", jobs[1])
        self.assert_in_order(
            jobs[1],
            (
                "fetch-depth: 0\n",
                self.BUILD,
                "args: -u -d\n",
                self.CHECK,
                "uses: actions/upload-artifact@v4",
            ),
        )
        self.assert_no_step_is_optional(jobs[1])
        self.assertNotIn("args: -u\n", jobs[1])
        self.assertNotIn("secrets.", jobs[1])

    def test_the_pull_request_package_job_can_only_read_the_repository(self):
        job = read(".github/workflows/ci.yml").split("\n  package:\n", 1)[1]

        self.assertIn("\n    permissions:\n      contents: read\n    runs-on:", job)

    def test_script_tests_run_after_lua_is_installed(self):
        job = read(".github/workflows/ci.yml").split("\n  test:\n", 1)[1].split("\n  package:\n", 1)[0]

        self.assert_in_order(
            job,
            (
                "name: Install Lua\n",
                "name: Run release script tests\n",
                " tests.scripts.test_bundle ",
                " tests.scripts.test_build_release\n",
            ),
        )


if __name__ == "__main__":
    unittest.main()
