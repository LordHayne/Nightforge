#!/usr/bin/env python3
"""Builds profiles/file-detection.json: anti-cheat and other stores' launchers by the paths of a game's files.

Source: SteamDB's FileDetectionRuleSets (MIT, https://github.com/SteamDatabase/FileDetectionRuleSets), its rules.ini.
Only the sections [AntiCheat] and [Launcher] are taken, as they are; engines, SDKs and the rest stay out. Their rules are
regular expressions over a file's path inside a game folder ("/" between folders, case ignored). The file is read as text,
nothing of the repository is run. The licence goes beside the result as profiles/LICENSE-filedetectionrulesets.

Every rule must keep to the part of the syntax the app accepts (Sources/Nightforge/FileDetection.swift, `check`): literal
text, a backslash before a punctuation mark, "^", "$", groups "(?:…)" with "|", and "?" after a character or a group. No
"*", "+", "{n}", ".", classes, look-around or back-references, at most MAX_BRANCHES ways through a rule, at most
MAX_PATTERN_LENGTH characters: no rule can then backtrack for long. A rule beyond that stops the build, so a new upstream
rule is looked at before it reaches players.

Usage (in an empty folder of its own, the repository's files only read):
  git clone --depth 1 https://github.com/SteamDatabase/FileDetectionRuleSets.git <dir>
  scripts/build-file-detection.py <dir>/rules.ini --commit "$(git -C <dir> rev-parse HEAD)" \
      --commit-date "$(git -C <dir> log -1 --format=%cI)" --fetched "$(date -u +%Y-%m-%dT%H:%M:%SZ)"
  cp <dir>/LICENSE: see LICENSE_HEAD for the line above it.
"""

import argparse
import json
import pathlib
import re
import string
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
FORMAT_VERSION = 1
REPOSITORY = "https://github.com/SteamDatabase/FileDetectionRuleSets"
# rules.ini's sections → the keys of the result.
SECTIONS = {"AntiCheat": "antiCheat", "Launcher": "launcher"}
# The same bounds as the app's (FileDetection).
MAX_PATTERN_LENGTH = 200
MAX_BRANCHES = 64
MAX_DEPTH = 4
MAX_RULES = 200
MAX_PATTERNS_PER_NAME = 16
NAME = re.compile(r"[A-Za-z0-9_]{1,40}")
LITERAL = set(string.ascii_letters + string.digits + " _-/!#%&',=@~\"<>:")
ESCAPABLE = set(".\\/-_()[]{}?*+|^$#&~!%,'=@:<>\"")
LICENSE_HEAD = ("profiles/file-detection.json holds the [AntiCheat] and [Launcher] sections of rules.ini from SteamDB's "
                "FileDetectionRuleSets ({repository}, commit {commit}), which is distributed under the following licence:")
ABOUT = ("Anti-cheat and other stores' launchers by the paths of a game's files: the sections [AntiCheat] and [Launcher] of "
         "rules.ini from SteamDB's FileDetectionRuleSets (MIT, LICENSE-filedetectionrulesets beside this file), unchanged, as "
         "they were at the commit in 'source'. Each pattern is a regular expression over a file's path inside the game folder, "
         "'/' between folders, case ignored; a folder's path ends in '/'. Built by scripts/build-file-detection.py, never by "
         "hand. Bundled with the app (Contents/Resources/file-detection.json); what a found anti-cheat means for a game is "
         "Nightforge's own table (AntiCheatSystem in Sources/Nightforge/FileDetection.swift), and the profile lists go first.")


class _Parser:
    """The accepted part of the syntax, by recursive descent: ways through the pattern, and the literal runs every match holds."""

    def __init__(self, text):
        self.text, self.at, self.depth = text, 0, 0

    def peek(self):
        return self.text[self.at] if self.at < len(self.text) else None

    def alternation(self):
        sequences = [self.sequence()]
        while self.peek() == "|":
            self.at += 1
            sequences.append(self.sequence())
        branches = sum(branches for branches, _ in sequences)
        if branches > MAX_BRANCHES:
            raise ValueError("too many ways")
        return branches, sequences[0][1] if len(sequences) == 1 else []

    def sequence(self):
        branches, runs, run = 1, [], ""
        while self.peek() not in (None, "|", ")"):
            char = self.peek()
            if char == "(":
                if self.text[self.at:self.at + 3] != "(?:" or self.depth >= MAX_DEPTH:
                    raise ValueError("only non-capturing groups, not too deep")
                self.at += 3
                self.depth += 1
                inner, inner_runs = self.alternation()
                if self.peek() != ")":
                    raise ValueError("group not closed")
                self.at += 1
                self.depth -= 1
                optional = self.optional()
                runs.append(run)
                run = ""
                if not optional:
                    runs += inner_runs
                branches *= inner + (1 if optional else 0)
            elif char in "^$":
                self.at += 1
                runs.append(run)
                run = ""
            else:
                if char == "\\":
                    following = self.text[self.at + 1] if self.at + 1 < len(self.text) else None
                    if following is None or following not in ESCAPABLE:
                        raise ValueError("only punctuation after a backslash")
                    literal = following
                    self.at += 2
                elif char in LITERAL:
                    literal = char
                    self.at += 1
                else:
                    raise ValueError(f"not accepted: {char!r}")
                if self.optional():
                    runs.append(run)
                    run = ""
                    branches *= 2
                else:
                    run += literal
            if branches > MAX_BRANCHES:
                raise ValueError("too many ways")
        runs.append(run)
        return branches, [r for r in runs if r]

    def optional(self):
        if self.peek() != "?":
            return False
        self.at += 1
        return True


def check_pattern(pattern):
    """(ways through it, the longest text every match holds, lower-cased) for a pattern the app accepts; None for another."""
    if not isinstance(pattern, str) or not pattern or len(pattern) > MAX_PATTERN_LENGTH or not pattern.isascii():
        return None
    parser = _Parser(pattern)
    try:
        branches, runs = parser.alternation()
    except ValueError:
        return None
    if parser.at != len(pattern):
        return None  # a ")" without its "("
    return branches, max(runs, key=len, default="").lower()


def read_rules(text):
    """{"antiCheat": {name: [patterns]}, "launcher": {…}} from rules.ini's text, names in the file's order. ValueError for a
    line in those sections that isn't a rule, a name twice without "[]", or a pattern the app wouldn't accept."""
    found = {key: {} for key in SECTIONS.values()}
    section = None
    for number, raw in enumerate(text.splitlines(), 1):
        line = raw.strip()
        if not line or line.startswith(";"):
            continue
        header = re.fullmatch(r"\[(\w+)\]", line)
        if header:
            section = SECTIONS.get(header.group(1))
            continue
        if section is None:
            continue
        rule = re.fullmatch(r"([A-Za-z0-9_]+)(\[\])?\s*=\s*(.*?)(?:\s+;.*)?", line)
        if not rule or not NAME.fullmatch(rule.group(1)):
            raise ValueError(f"line {number}: not a rule: {raw}")
        name, many, pattern = rule.groups()
        if check_pattern(pattern) is None:
            raise ValueError(f"line {number}: {name}'s pattern goes beyond what the app accepts: {pattern}")
        patterns = found[section].setdefault(name, [])
        if patterns and not many:
            raise ValueError(f"line {number}: {name} twice without []")
        if len(patterns) >= MAX_PATTERNS_PER_NAME:
            raise ValueError(f"line {number}: too many patterns for {name}")
        patterns.append(pattern)
    if sum(len(p) for rules in found.values() for p in rules.values()) > MAX_RULES:
        raise ValueError("too many rules")
    if not all(found.values()):
        raise ValueError("a section is missing or empty: " + ", ".join(k for k, v in found.items() if not v))
    return found


MAX_FILE_SIZE = 256 << 10  # FileDetection.maxFileSize


def file_detection_problems(document):
    """Why profiles/file-detection.json can't go out as it is (build-profiles.py puts it into the signed list as
    "fileDetection"): the checks of FileDetection.parse – format, size, names, number of patterns, every pattern in the accepted
    part of the syntax, the rule count. Empty when the app takes it whole."""
    if not isinstance(document, dict):
        return ["not an object"]
    problems = []
    version = document.get("formatVersion")
    if type(version) is not int or version != FORMAT_VERSION:
        problems.append(f"formatVersion must be {FORMAT_VERSION} ({version!r})")
    if len(json.dumps(document, ensure_ascii=False).encode("utf-8")) > MAX_FILE_SIZE:
        problems.append(f"more than {MAX_FILE_SIZE} bytes")
    source = document.get("source")
    if not isinstance(source, dict) or not re.fullmatch(r"[0-9a-f]{40}", str(source.get("commit", ""))):
        problems.append("source.commit: 40 hex digits")
    total = 0
    for key in SECTIONS.values():
        entries = document.get(key)
        if not isinstance(entries, list) or not entries:
            problems.append(f"{key}: a list with at least one name")
            continue
        names = set()
        for entry in entries:
            name = entry.get("name") if isinstance(entry, dict) else None
            patterns = entry.get("patterns") if isinstance(entry, dict) else None
            if not isinstance(name, str) or not NAME.fullmatch(name):
                problems.append(f"{key}: a name that isn't one: {name!r}")
                continue
            if name in names:
                problems.append(f"{key}: {name} twice")
            names.add(name)
            if not isinstance(patterns, list) or not 1 <= len(patterns) <= MAX_PATTERNS_PER_NAME:
                problems.append(f"{key}/{name}: 1 to {MAX_PATTERNS_PER_NAME} patterns")
                continue
            total += len(patterns)
            problems += [f"{key}/{name}: pattern beyond what the app accepts: {pattern!r}"
                         for pattern in patterns if check_pattern(pattern) is None]
    if total > MAX_RULES:
        problems.append(f"more than {MAX_RULES} rules ({total})")
    return problems


def document(rules, commit, commit_date, fetched):
    """The file as the app reads it (FileDetection.parse)."""
    return {
        "formatVersion": FORMAT_VERSION,
        "about": ABOUT,
        "source": {"repository": REPOSITORY, "file": "rules.ini", "commit": commit, "commitDate": commit_date,
                   "fetched": fetched, "license": "MIT", "licenseFile": "LICENSE-filedetectionrulesets"},
        **{key: [{"name": name, "patterns": patterns} for name, patterns in rules[key].items()] for key in SECTIONS.values()},
    }


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("rules", type=pathlib.Path, help="rules.ini of a FileDetectionRuleSets checkout")
    parser.add_argument("--commit", required=True, help="the checkout's commit (40 hex digits)")
    parser.add_argument("--commit-date", required=True, help="its date, as git log -1 --format=%%cI gives it")
    parser.add_argument("--fetched", required=True, help="when it was fetched, from date -u +%%Y-%%m-%%dT%%H:%%M:%%SZ")
    parser.add_argument("--out", type=pathlib.Path, default=ROOT / "profiles" / "file-detection.json")
    options = parser.parse_args()
    if not re.fullmatch(r"[0-9a-f]{40}", options.commit):
        print("--commit: 40 hex digits", file=sys.stderr)
        return 1
    if not re.fullmatch(r"\d{4}-\d\d-\d\dT\d\d:\d\d:\d\dZ", options.fetched):
        print("--fetched: as date -u +%Y-%m-%dT%H:%M:%SZ prints it", file=sys.stderr)
        return 1
    try:
        rules = read_rules(options.rules.read_text(encoding="utf-8"))
    except (OSError, ValueError) as error:
        print(f"{options.rules}: {error}", file=sys.stderr)
        return 1
    result = document(rules, options.commit, options.commit_date, options.fetched)
    options.out.write_text(json.dumps(result, indent=1, ensure_ascii=False) + "\n", encoding="utf-8")
    counts = {key: (len(rules[key]), sum(map(len, rules[key].values()))) for key in SECTIONS.values()}
    print(", ".join(f"{key}: {names} names, {patterns} rules" for key, (names, patterns) in counts.items()) + f" → {options.out}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
