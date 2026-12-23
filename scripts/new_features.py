#!/usr/bin/env python3
"""Maintain the settings that carry the game's "New" label at release time.

Usage:
    python scripts/new_features.py
    python scripts/new_features.py --date 2026-12-30
    python scripts/new_features.py --check

- Entries in Core/NewFeatures.lua without a date get this release's date, and
  their ids join tests/helpers/unlabeled_settings.lua, so the forgotten-label
  test still passes once the entry is gone.
- Entries released more than 30 days before this release are removed.
- --check only reads both files and fails on a line it does not understand.
"""

import argparse
import datetime
import os
import re
import sys

PROJECT_ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
FEATURES_PATH = os.path.join(PROJECT_ROOT, "Core", "NewFeatures.lua")
UNLABELED_PATH = os.path.join(PROJECT_ROOT, "tests", "helpers", "unlabeled_settings.lua")

# Days, not "until the next release": hotfixes can follow within days, before
# most players have seen the label.
LABEL_DAYS = 30

FEATURES_OPEN = "local NewFeatures = {"
UNLABELED_OPEN = "return {"
ENTRY = re.compile(r'^  \{ id = "(\w+)", page = "(\w+)"(?:, released = "(\d{4}-\d{2}-\d{2})")? \},$')
KEY = re.compile(r'^  "(\w+)",$')


def split_list(text, opening, name):
    """Return (lines before the list, lines inside it, lines after it)."""
    lines = text.split("\n")
    if opening + "}" in lines:
        start = lines.index(opening + "}")
        return lines[:start], [], lines[start + 1 :]
    if opening not in lines:
        raise ValueError("%s has no '%s' line" % (name, opening))
    start = lines.index(opening)
    if "}" not in lines[start:]:
        raise ValueError("%s: the list has no closing '}' line" % name)
    end = lines.index("}", start)
    return lines[:start], lines[start + 1 : end], lines[end + 1 :]


def join_list(before, opening, inside, after):
    body = [opening] + inside + ["}"] if inside else [opening + "}"]
    return "\n".join(before + body + after)


def match_lines(pattern, before, inside, name):
    matches = []
    for number, line in enumerate(inside, start=len(before) + 2):
        match = pattern.match(line)
        if not match:
            raise ValueError("%s line %d is not in the expected form: %s" % (name, number, line))
        matches.append(match)
    return matches


def parse_released(match):
    released = match.group(3)
    if released is None:
        return None
    try:
        return datetime.date.fromisoformat(released)
    except ValueError:
        raise ValueError("Core/NewFeatures.lua has a date that does not exist: %s" % match.group(0)) from None


def release_features(list_text, unlabeled_text, date):
    """Pure core: return (new list text, new unlabeled text)."""
    # Stricter than fromisoformat, which also reads 20261230 since Python 3.11.
    release_date = datetime.datetime.strptime(date, "%Y-%m-%d").date()
    if release_date.isoformat() != date:
        raise ValueError("the release date is not in the form 2026-12-30: %s" % date)
    before, inside, after = split_list(list_text, FEATURES_OPEN, "Core/NewFeatures.lua")
    keys_before, keys_inside, keys_after = split_list(unlabeled_text, UNLABELED_OPEN, "unlabeled_settings.lua")
    entries = match_lines(ENTRY, before, inside, "Core/NewFeatures.lua")
    keys = {match.group(1) for match in match_lines(KEY, keys_before, keys_inside, "unlabeled_settings.lua")}

    kept = []
    for entry in entries:
        feature_id, page = entry.group(1, 2)
        released = parse_released(entry)
        if released is None:
            kept.append('  { id = "%s", page = "%s", released = "%s" },' % (feature_id, page, date))
            keys.add(feature_id)
        elif (release_date - released).days <= LABEL_DAYS:
            kept.append(entry.group(0))

    key_lines = ['  "%s",' % key for key in sorted(keys)]
    return join_list(before, FEATURES_OPEN, kept, after), join_list(keys_before, UNLABELED_OPEN, key_lines, keys_after)


def read(path):
    with open(path, "r", encoding="utf-8") as handle:
        return handle.read()


def write(path, text):
    with open(path, "w", encoding="utf-8", newline="\n") as handle:
        handle.write(text)


def main(argv=None):
    parser = argparse.ArgumentParser(description='Date and retire the settings that carry a "New" label')
    parser.add_argument("--date", default=datetime.date.today().isoformat(), help="Release date (default: today)")
    parser.add_argument("--check", action="store_true", help="Only check that both files can be read")
    args = parser.parse_args(argv)

    try:
        features, unlabeled = release_features(read(FEATURES_PATH), read(UNLABELED_PATH), args.date)
    except (OSError, ValueError) as error:
        print("Error: %s" % error, file=sys.stderr)
        return 1

    if args.check:
        print("New feature labels: both lists can be read")
        return 0

    write(FEATURES_PATH, features)
    write(UNLABELED_PATH, unlabeled)
    print("Updated the New feature labels for %s" % args.date)
    return 0


if __name__ == "__main__":
    sys.exit(main())
