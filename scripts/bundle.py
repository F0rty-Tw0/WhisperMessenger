#!/usr/bin/env python3
"""Ship the addon's Lua code as one file: join, check the package, map error lines back.

Usage:
    python scripts/bundle.py write
    python scripts/bundle.py delete-sources
    python scripts/bundle.py check-package .release/WhisperMessenger
    python scripts/bundle.py where v2.3.0 1234

- write joins the Lua files the TOC lists into WhisperMessenger.lua and makes
  the TOC list only that file. Run it in a throwaway clone.
- delete-sources deletes the files that were joined, and no others.
- check-package fails unless the folder holds the joined file as its only Lua.
- where prints the source file and line behind a line number from a player's
  error in WhisperMessenger.lua.
"""

import argparse
import io
import os
import re
import subprocess
import sys
import tarfile

PROJECT_ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))

TOC = "WhisperMessenger.toc"
JOINED = "WhisperMessenger.lua"
MARKER = "-- file: "  # not "--@", which the packager treats as a keyword

# Keep it at 3 lines: `where` maps the lines of already released versions with it.
# The closure is there because xpcall in Lua 5.1 drops extra arguments.
HEAD = """local A, N = ...
local function H(e) return geterrorhandler()(e) end
local function R(f) if geterrorhandler then xpcall(function() f(A, N) end, H) else f(A, N) end end
"""

MODULE_PATH = re.compile(r"(?:\w[\w.-]*/)*\w[\w.-]*\.lua")


class BundleError(Exception):
    pass


def decode(data):
    return data.decode("utf-8-sig").replace("\r\n", "\n")


def read(path):
    with open(path, "rb") as handle:
        return decode(handle.read())


def write_text(path, text):
    with open(path, "w", encoding="utf-8", newline="\n") as handle:
        handle.write(text)


def toc_entries(toc_text):
    lines = [line.strip() for line in toc_text.split("\n")]
    return [line for line in lines if line and not line.startswith("#")]


def toc_modules(toc_text):
    modules = toc_entries(toc_text)
    if not modules:
        raise BundleError("%s lists no Lua file" % TOC)
    for path in modules:
        if path == JOINED:
            raise BundleError("%s already lists %s" % (TOC, JOINED))
        if not MODULE_PATH.fullmatch(path):
            raise BundleError("%s has a line that is not a plain .lua path: %s" % (TOC, path))
    return modules


def join(modules):
    parts = [HEAD]
    for path, text in modules:
        # Only one newline: the minifier leaves an empty line where a trailing
        # comment was, and the line count must not depend on that.
        body = text[:-1] if text.endswith("\n") else text
        if any(line.startswith(MARKER) for line in body.split("\n")):
            raise BundleError('%s has a line that starts with "%s", which marks a joined file' % (path, MARKER))
        parts.append("%s%s\nR(function(...) %s\nend)\n" % (MARKER, path, body))
    return "".join(parts)


def locate(joined, line):
    lines = joined.split("\n")[:-1]
    in_module = 1 <= line < len(lines) and not any(text.startswith(MARKER) for text in lines[line - 1 : line + 1])
    if in_module:
        for marker in range(line - 1, 0, -1):
            if lines[marker - 1].startswith(MARKER):
                return "%s:%d" % (lines[marker - 1][len(MARKER) :], line - marker)
    raise BundleError("line %d of %s belongs to no source file" % (line, JOINED))


def write(root):
    toc_path = os.path.join(root, TOC)
    toc_text = read(toc_path)
    modules = [(path, read(os.path.join(root, path))) for path in toc_modules(toc_text)]
    header = [line.strip() for line in toc_text.split("\n") if line.lstrip().startswith("#")]
    write_text(os.path.join(root, JOINED), join(modules))
    write_text(toc_path, "\n".join(header + ["", JOINED]) + "\n")
    return len(modules)


def delete_sources(root):
    lines = read(os.path.join(root, JOINED)).split("\n")
    paths = [line[len(MARKER) :] for line in lines if line.startswith(MARKER)]
    for path in paths:
        os.remove(os.path.join(root, path))
    return len(paths)


def check_package(root, folder):
    files = []
    for parent, _folders, names in os.walk(folder):
        files += [os.path.relpath(os.path.join(parent, name), folder).replace(os.sep, "/") for name in names]

    lua_files = sorted(path for path in files if path.lower().endswith(".lua"))
    if lua_files != [JOINED]:
        found = ", ".join(lua_files[:5]) or "none"
        raise BundleError("%s must hold %s as its only Lua file, found %d: %s" % (folder, JOINED, len(lua_files), found))
    with open(os.path.join(root, JOINED), "rb") as built, open(os.path.join(folder, JOINED), "rb") as packaged:
        if built.read() != packaged.read():
            raise BundleError("%s in %s differs from the one that was built" % (JOINED, folder))

    if TOC not in files:
        raise BundleError("%s has no %s" % (folder, TOC))
    for path in files:
        if path.lower().endswith(".toc") and toc_entries(read(os.path.join(folder, path))) != [JOINED]:
            raise BundleError("%s in %s must list %s and nothing else" % (path, folder, JOINED))


def run_git(root, *arguments):
    result = subprocess.run(["git"] + list(arguments), cwd=root, capture_output=True)
    if result.returncode != 0:
        raise BundleError("git %s failed: %s" % (" ".join(arguments), result.stderr.decode("utf-8", "replace").strip()))
    return result.stdout


def where(root, tag, line):
    ref = "refs/tags/" + tag
    run_git(root, "rev-parse", "--verify", ref)
    with tarfile.open(fileobj=io.BytesIO(run_git(root, "archive", "--format=tar", ref))) as archive:
        names = set(archive.getnames())

        def read_member(path):
            if path not in names:
                raise BundleError("%s has no %s" % (tag, path))
            return decode(archive.extractfile(path).read())

        if "scripts/bundle.py" not in names:
            raise BundleError("%s was not released as one file: it has no scripts/bundle.py" % tag)
        modules = [(path, read_member(path)) for path in toc_modules(read_member(TOC))]
    return locate(join(modules), line)


def main(argv=None, root=PROJECT_ROOT):
    parser = argparse.ArgumentParser(description="Ship the addon's Lua code as one file")
    commands = parser.add_subparsers(dest="command", required=True)
    commands.add_parser("write", help="Join the TOC's Lua files and rewrite the TOC")
    commands.add_parser("delete-sources", help="Delete the files that were joined")
    package = commands.add_parser("check-package", help="Check a built package")
    package.add_argument("folder")
    lookup = commands.add_parser("where", help="Find the source line behind a line of a released version")
    lookup.add_argument("tag")
    lookup.add_argument("line", type=int)
    args = parser.parse_args(argv)

    try:
        if args.command == "write":
            print("Joined %d files into %s" % (write(root), JOINED))
        elif args.command == "delete-sources":
            print("Deleted %d source files" % delete_sources(root))
        elif args.command == "check-package":
            check_package(root, args.folder)
            print("%s holds the joined file as its only Lua file" % args.folder)
        else:
            print(where(root, args.tag, args.line))
    except (BundleError, OSError) as error:
        print("Error: %s" % error, file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
