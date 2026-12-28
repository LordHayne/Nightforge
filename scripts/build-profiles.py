#!/usr/bin/env python3
"""Builds profiles/profiles.json: per-game fixes Nightforge applies when it starts a game.

Sources, merged per Steam app ID:
  * umu-protonfixes (BSD-2-Clause, https://github.com/Open-Wine-Components/umu-protonfixes):
    the game fixes behind Proton-GE and umu. They're small Python scripts; this reads them as
    syntax trees and never runs them. Only plain, unconditional calls with literal arguments
    are translated; anything else is left out and the game is marked "partial".
  * AreWeAntiCheatYet (MIT, https://github.com/AreWeAntiCheatYet/AreWeAntiCheatYet), optional:
    games whose anti-cheat stops them even under Proton. On a Mac they don't start at all, so
    Nightforge says so before a download ("antiCheat"). Games it runs under Proton only through
    the anti-cheat's own Linux build (Easy Anti-Cheat, BattlEye) lose their online play on a Mac
    ("antiCheatOnline"); the app blocks those that have nothing else (no single player on Steam).
    Entries without a Steam app ID get one by their exact name from profiles/geforce-now.json, or
    from STEAM_IDS_BY_SLUG.
  * profiles/geforce-now.json: which blocked games can be streamed instead ("geforceNow", the game id
    GeForce Now's deep links take), and Steam app IDs by name, as GeForce Now's catalog had them on
    15.11.2026. Kept by hand: Nightforge doesn't ask NVIDIA for the catalog any more (closed to such
    requests since 20.11.2026, and the maintainer's decision of 22.11.2026).
  * profiles/mac.json: Nightforge's own profiles, tested on Macs. They win over upstream, and
    reach the GOG versions they name ("gog"). "notYet" is the reason a game doesn't start on a Mac
    yet (Nightforge is working on it): it gets a GeForce Now id like the anti-cheat games.
  * profiles/way-rules.json: Nightforge's way rules (what a game's files show → the way its first start
    takes), kept by hand and measured by tests/StartGuessTest. They go into the list as "wayRules", checked
    the way the app reads them (way_rules_problems), so a rule change reaches players with the signed list.
  * profiles/file-detection.json: anti-cheat and launchers by file name (SteamDB's FileDetectionRuleSets, MIT), built by
    scripts/build-file-detection.py. They go into the list as "fileDetection", checked by that script's
    file_detection_problems (the app's bounds), with the licence text as "fileDetectionLicense".

Usage: build-profiles.py <umu-protonfixes checkout> [--anticheat games.json] [--geforcenow profiles/geforce-now.json]
                         [--way-rules profiles/way-rules.json] [--file-detection profiles/file-detection.json] [--out profiles/profiles.json]
"""

import argparse
import ast
import datetime
import importlib.util
import json
import pathlib
import re
import subprocess
import sys
import unicodedata

ROOT = pathlib.Path(__file__).resolve().parent.parent
FORMAT_VERSION = 1

# Override orders in protonfixes' util.OverrideOrder, as Wine writes them in DllOverrides.
OVERRIDE_ORDERS = {
    "DISABLED": "",
    "NATIVE": "native",
    "BUILTIN": "builtin",
    "NATIVE_BUILTIN": "native,builtin",
    "BUILTIN_NATIVE": "builtin,native",
}

# winetricks verbs that set the Windows version. Nightforge runs every game in one prefix, so
# these become a per-program setting instead of changing it for Steam and all other games.
WINDOWS_VERSIONS = {"win2k", "winxp", "win2k3", "vista", "win7", "win8", "win81", "win10", "win11"}

# Calls that only matter on Linux / Proton (sync primitives, Steam Deck, CPU pinning, …).
IGNORED_CALLS = {
    "disable_esync", "disable_fsync", "disable_ntsync", "set_cpu_topology_limit",
    "set_cpu_topology_nosmt", "get_game_install_path", "protonprefix", "protondir",
    "get_resolution", "get_steam_account_id",
}

# Arguments that switch on anti-cheat runtimes Proton ships and macOS can't run.
IGNORED_ARGUMENTS = {"-battleye", "-eac_launcher"}

# AreWeAntiCheatYet statuses for games that don't run even under Proton ("Planned": the developer
# means to allow it, but hasn't yet).
BLOCKING_STATUSES = {"Broken", "Denied", "Planned"}
# "Supported" (the developer allows Proton) and "Running" (it works anyway). With Easy Anti-Cheat
# and BattlEye both only work because Proton loads the anti-cheat's Linux module in its place
# (Steam's "Proton EasyAntiCheat Runtime" and "Proton BattlEye Runtime"; ARC Raiders' players even
# force it with PROTON_USE_EAC_LINUX=1). A Mac has no such module, so online play is gone, single
# player often still works. Every other anti-cheat (Warden, PunkBuster, Treyarch Anti-Cheat,
# nProtect GameGuard, XIGNCODE3, …) runs inside Wine itself, on a Mac as under Proton: no block.
# FairFight only checks on the server and never blocks anything.
ONLINE_BLOCKING_STATUSES = {"Supported", "Running"}
LINUX_MODULE_ANTICHEATS = {"Easy Anti-Cheat", "BattlEye"}
# Arguments that start a game without its anti-cheat (Darktide's untrusted mode, Bandai Namco's
# -eac-nop-loaded). A game whose profile passes one starts on a Mac as under Proton: one that runs
# there loses nothing, one whose anti-cheat doesn't at most its online play.
ANTICHEAT_OFF_ARGUMENTS = {"-eac-untrusted", "-eac-nop-loaded", "-noeac", "-nobattleye", "-noanticheat", "-no-anticheat"}

# AreWeAntiCheatYet games without a Steam app ID that profiles/geforce-now.json doesn't name either,
# by slug. Each checked against Steam's store page of that app: the same name, and for Delta Force,
# which AreWeAntiCheatYet still lists by its test name "Delta Force: Hawk Ops", the same website
# (playdeltaforce.com). Escape from Tarkov's Steam version is also the one umu-protonfixes installs
# the BattlEye runtime for.
STEAM_IDS_BY_SLUG = {
    "delta-force-hawk-ops": "2507950",  # Delta Force
    "ea-sports-fc26": "3405690",  # EA SPORTS FC™ 26
    "escape-from-tarkov": "3932890",  # Escape from Tarkov
    "formula1-25": "3059520",  # F1® 25
    "skate.": "3354750",  # skate.
}

# Games whose maker lets the player switch the anti-cheat off for the single player: Rockstar's own
# BattlEye option for GTA V's story. Only online play is lost, so it's no block. Nightforge passes no
# such switch for them (no "-nobattleye" in a profile): the player sets it.
# Epic games (by catalog namespace) that only exist online, so an "online only" anti-cheat entry is a full block for
# them. Nightforge from 0.3.8 asks Epic's own "CanRunOffline" for this, older versions ignore online-only entries on
# Epic altogether: the list keeps them from offering the download. Fortnite: AreWeAntiCheatYet has it as Supported.
EPIC_ONLINE_ONLY_GAMES = {"fn"}
PLAYER_SWITCHES_ANTICHEAT_OFF = {"271590"}  # Grand Theft Auto V Legacy

# Highball's curated list (gethighball.com/data/games.json, CC0-1.0): the graphics layer people ran a
# game with on a Mac. A report, not a test of Nightforge's own: it goes beside the profiles and only orders
# the ways a game is started. Its notes, arguments and recipes stay out.
HIGHBALL_LAYERS = {"dxmt", "d3dmetal", "dxvk"}
HIGHBALL_STATUSES = {"verified-local", "reported-upstream", "community"}
# Highball's players' reports (db/reports, CC0) from an engine built on CrossOver 26 – the tree Nightforge's
# own engine comes from – say more for Nightforge than a summary over other engines.
SAME_STACK = re.compile(r"^x64-crossover26\.")

# Anti-cheat that runs fine under Wine; it doesn't block a game.
HARMLESS_ANTICHEATS = {"VAC"}
# Steam apps where VAC counts anyway, by app ID: Counter-Strike 2 starts under Wine, but players can't join
# a server (decision 12.12.: marked like the other blocked games). Every other VAC game stays harmless.
BLOCKED_DESPITE_VAC = {"730"}
# Anti-cheat that only a multiplayer server asks for (PunkBuster) or that only checks on the server
# (FairFight): it never stops a game from starting. Where it's all a game has, a "Broken" or
# "Denied" costs at most online play (Crysis, F.E.A.R. and their single player are fine).
SERVER_ANTICHEATS = {"PunkBuster", "FairFight"}

# Registry keys for Wine's Linux controller driver; under one shared prefix they'd change
# controllers for every game.
IGNORED_REGISTRY_PREFIXES = ("hklm\\system\\currentcontrolset\\services\\winebus",)

# Where a profile may write at all: a game's own settings under Software, and drive letters. Never
# autostart entries, file associations, policies or Wine's own settings (Engine.isAllowedRegistryKey).
# Wine's and CrossOver's own switches a profile's "environment" may set, with plain short values: the
# same list as GameEnvironment.allowed in the app (Sources/Nightforge/GameEnvironment.swift), which
# drops anything else. Never DYLD_* or paths: an environment variable can load code into a program.
ENVIRONMENT_NAMES = {"WINE_SIMULATE_WRITECOPY", "CX_HACK_FILESYSTEM_TYPE", "CX_ACTIVE_GRAPHICS_BACKEND",
                     "CX_GRAPHICS_BACKEND", "WINE_LARGE_ADDRESS_AWARE", "D3DM_VENDOR_ID", "D3DM_DEVICE_ID",
                     "D3DM_SUPPORT_DXR", "D3DM_MTL4"}
ENVIRONMENT_VALUE = re.compile(r"[A-Za-z0-9._-]{1,32}")


def environment_allowed(environment) -> bool:
    return isinstance(environment, dict) and all(
        name in ENVIRONMENT_NAMES and isinstance(value, str) and ENVIRONMENT_VALUE.fullmatch(value)
        for name, value in environment.items())


REGISTRY_ROOTS = {"hkcu": "hkey_current_user", "hklm": "hkey_local_machine"}
REGISTRY_BLOCKED_VENDORS = {"microsoft", "classes", "policies", "wine", "wow6432node"}


def registry_key_allowed(key) -> bool:
    if not isinstance(key, str) or any(ord(c) < 0x20 or c in "[]" for c in key):
        return False
    lower = key.lower()
    short, _, rest = lower.partition("\\")
    lower = REGISTRY_ROOTS.get(short, short) + "\\" + rest
    drives = "hkey_local_machine\\system\\mounteddevices"
    if lower == drives or lower.startswith(drives + "\\"):
        return True
    for root in ("hkey_current_user\\software\\", "hkey_local_machine\\software\\"):
        if lower.startswith(root):
            rest = lower[len(root):]
            if rest.startswith("wow6432node\\"):
                rest = rest[len("wow6432node\\"):]
            vendor = rest.split("\\", 1)[0]
            return vendor != "" and vendor not in REGISTRY_BLOCKED_VENDORS
    return False

# Settings-style winetricks arguments ("sound=alsa", "hidewineexports=enable") are Linux/Proton
# knobs; Steam runtime verbs that make no sense outside Proton are dropped as well.
IGNORED_VERBS = {"ubisoftconnect"}
# Only plain install verbs reach the app, never an option or a winetricks command
# (`annihilate` deletes the whole prefix). Engine.isSafeWinetricksVerb checks the same.
WINETRICKS_COMMANDS = {"annihilate", "apps", "benchmarks", "dlls", "fonts", "games", "settings", "list", "help", "version"}
SAFE_VERB = re.compile(r"[a-z0-9_]{1,64}")
# winetricks verbs that would change every game in the one prefix Nightforge shares, not just the one
# that asks – the same lists as Engine.windowsVersionVerbs and Engine.sharedPrefixUnsafeVerbs in the app,
# which never runs them (test_build_profiles compares them with Engine.swift). The Windows versions
# first: a profile says windowsVersion instead, which the app applies to the game's programs only.
WINDOWS_VERSION_VERBS = {"nt351", "nt40", "vista", "win20", "win2k", "win2k3", "win2k8", "win2k8r2", "win30", "win31",
                         "win7", "win8", "win81", "win10", "win11", "win95", "win98", "winme", "winxp"}
SHARED_PREFIX_UNSAFE_VERBS = WINDOWS_VERSION_VERBS | {
    "dsound", "bad", "good", "fontfix", "forcemono", "heapcheck", "hosts", "isolate_home", "native_mdac",
    "native_oleaut32", "nocrashdialog", "remove_mono", "sandbox", "set_mididevice", "set_userpath",
}


def safe_verb(verb) -> bool:
    """A plain install verb the app runs (Engine.isSafeWinetricksVerb): no command, nothing that
    changes the shared prefix for every game. A profile with another would be signed and then
    quietly do nothing."""
    return isinstance(verb, str) and SAFE_VERB.fullmatch(verb) is not None and verb not in WINETRICKS_COMMANDS \
        and verb not in SHARED_PREFIX_UNSAFE_VERBS


# DLL overrides and arguments go from a stranger's repository to every player's game start, so only
# plain ones pass (Audit M1): a DLL by its bare name ("*" in front: wherever it loads from, as Wine
# writes it) with one of the orders above, never Wine's own core; arguments without paths that leave
# the game, spaces, quotes or control characters. The workflow checks the finished list the same way.
SAFE_DLL = re.compile(r"\*?[a-z0-9_][a-z0-9_.-]{0,63}")
CORE_DLLS = {"ntdll", "kernel32", "kernelbase", "user32", "gdi32", "win32u", "advapi32", "sechost", "ucrtbase",
             "msvcrt", "ole32", "combase", "rpcrt4", "winemac.drv", "wow64", "wow64win", "wow64cpu"}
MAX_DLL_OVERRIDES = 32
SAFE_ARGUMENT = re.compile(r"[A-Za-z0-9_.=+/-]{1,64}")
MAX_ARGUMENTS = 16


def dll_override_allowed(name, order) -> bool:
    if not (isinstance(name, str) and SAFE_DLL.fullmatch(name) and isinstance(order, str)):
        return False
    return ".." not in name and name.lstrip("*").removesuffix(".dll") not in CORE_DLLS \
        and order in OVERRIDE_ORDERS.values()


def argument_allowed(argument) -> bool:
    """An option ("-dx11", "+r_renderAPI", "/dx11", "-vomstyle=layer") or its value ("1", "glide_fix.conf").
    No drive (no ":"), no home, no path from the root, also behind an "=". A relative path may go one
    folder up, where a game in a bin folder keeps its data (Darktide's "--bundle-dir ../bundle")."""
    if not (isinstance(argument, str) and SAFE_ARGUMENT.fullmatch(argument)):
        return False
    for value in argument.split("="):
        parts = value.split("/")
        if value.startswith("//") or value.startswith("/") and len(parts) > 2 or ".." in parts[1:]:
            return False
    return True


def overrides_allowed(overrides) -> bool:
    return isinstance(overrides, dict) and len(overrides) <= MAX_DLL_OVERRIDES \
        and all(dll_override_allowed(name, order) for name, order in overrides.items())


def arguments_allowed(arguments) -> bool:
    return isinstance(arguments, list) and len(arguments) <= MAX_ARGUMENTS and all(map(argument_allowed, arguments))


# Where a profile's file rules start: the roots SaveTransfer knows in the app (windowsRoot, macRoot),
# case aside. Anything else the app skips; here it fails the build instead of shipping silently.
WINDOWS_ROOTS = {"gameinstall", "winappdataroaming", "winappdatalocal", "winappdatalocallow", "winmydocuments", "winsavedgames"}
MAC_ROOTS = {"gameinstall", "macappsupport", "maccaches"}
MAX_FILE_RULES = 32


def plain_text(text, length=4096, newlines=True) -> bool:
    """A string without control characters (tabs, and line breaks where `newlines`, aside)."""
    allowed = "\t\n\r" if newlines else "\t"
    return isinstance(text, str) and len(text) <= length and not any(
        (ord(c) < 0x20 and c not in allowed) or ord(c) == 0x7f for c in text)


def relative_path_allowed(path, empty=False) -> bool:
    """A path under one of the roots: no drive, no path from the root or the home, no "..", no
    control characters. `empty`: the root itself may be meant."""
    if not plain_text(path, 260, newlines=False):
        return False
    if not path:
        return empty
    if path.startswith(("/", "\\", "~")) or re.match(r"[A-Za-z]:", path):
        return False
    return ".." not in re.split(r"[\\/]", path)


def ini_name_allowed(name) -> bool:
    """An .ini section or key: what stays one name in the file, so no [, ], = or line break."""
    return plain_text(name, 128, newlines=False) and name != "" and not any(c in "[]=" for c in name)


def root_allowed(root, roots, optional=False) -> bool:
    return optional if root is None else isinstance(root, str) and root.lower() in roots


def file_edits_allowed(edits) -> bool:
    """fileEdits: a root of WINDOWS_ROOTS (or none: the game folder), a path under it, `find` and
    `replace` as text. Applied before every start, a `replace` that holds `find` would grow the file
    at each one."""
    if not isinstance(edits, list) or len(edits) > MAX_FILE_RULES:
        return False
    for edit in edits:
        if not isinstance(edit, dict) or not root_allowed(edit.get("root"), WINDOWS_ROOTS, optional=True) \
                or not relative_path_allowed(edit.get("path")) or edit.get("once") not in (None, True, False):
            return False
        find, replace = edit.get("find"), edit.get("replace")
        if not plain_text(find) or not find or not plain_text(replace) or find in replace:
            return False
    return True


# What the app fills into a starting value at the start (StartingValues.filled in the app). A name in braces it
# doesn't know keeps the whole entry from being written, so a typo here would switch the entry off for everyone.
INI_PLACEHOLDERS = {"{frameLimit}"}
INI_PLACEHOLDER = re.compile(r"\{[A-Za-z]*\}")
# The Mac and the screen starting values are meant for (GameProfile.IniSetting.MacNeeds in the app): whole numbers
# within what a Mac has.
INI_MAC_NEEDS = {"chip": (1, 99), "gpuCores": (1, 1024), "memoryGB": (1, 4096), "maxScreenPixels": (1, 100_000_000)}


def ini_values_allowed(values) -> bool:
    return isinstance(values, dict) and len(values) <= 64 \
        and all(ini_name_allowed(key) and plain_text(value, 256, newlines=False) for key, value in values.items())


def ini_step_unreachable(settings) -> bool:
    """Whether a step of starting values is never reached. Several "once" entries for one file and section are steps for
    Macs of several sizes, and the app takes the first that fits (StartingValues.step in the app): one that is only for
    Macs an earlier step fits, too, would never go in. So the largest Mac comes first – which is also the only step
    Nightforge 0.4.0 looks at."""
    def covers(earlier, later) -> bool:
        return all(need in later and (later[need] <= number if need == "maxScreenPixels" else later[need] >= number)
                   for need, number in earlier.items())
    steps = {}
    for setting in settings:
        if setting.get("once") is not True or setting.get("whenSlow") is True:
            continue
        place = (setting["root"].lower(), setting["path"], setting["section"])
        mac = setting.get("mac") or {}
        if any(covers(earlier, mac) for earlier in steps.get(place, [])):
            return True
        steps.setdefault(place, []).append(mac)
    return False


def ini_settings_allowed(settings) -> bool:
    """iniSettings: a root of WINDOWS_ROOTS, a path under it, a section and its values as one line each.

    "once": true makes them starting values, written a single time before the game's first start. Nightforge up to
    0.3.7 doesn't know "once" and would set such an entry at every start, over whatever the player chose – except
    under the root GameInstall, which those versions pass over. So "once" goes with GameInstall only. "untouched"
    (what the game itself writes), "mac" (the Mac the values are meant for) and a value filled in at the start
    ("{frameLimit}") belong to starting values and to nothing else, and so does "estimated": true (values nobody has
    measured on such a Mac). Several for one file are steps, the largest Mac first (ini_step_unreachable)."""
    if not isinstance(settings, list) or len(settings) > MAX_FILE_RULES:
        return False
    for setting in settings:
        values = setting.get("values") if isinstance(setting, dict) else None
        if not ini_values_allowed(values) or not values \
                or not root_allowed(setting.get("root"), WINDOWS_ROOTS) or not relative_path_allowed(setting.get("path")) \
                or not ini_name_allowed(setting.get("section")):
            return False
        once = setting.get("once")
        if once not in (None, True, False):
            return False
        if once is True and setting["root"].lower() != "gameinstall":
            return False
        placeholders = [value for value in values.values() if INI_PLACEHOLDER.fullmatch(value)]
        if any(value not in INI_PLACEHOLDERS for value in placeholders) or (placeholders and once is not True):
            return False
        untouched, mac = setting.get("untouched"), setting.get("mac")
        if (untouched is not None or mac is not None) and once is not True:
            return False
        # After a slow session instead of before the first start (SlowPlay in the app): only over what the game wrote itself.
        slow = setting.get("whenSlow")
        if not isinstance(slow, (bool, type(None))) or (slow is True and (once is not True or untouched is None)):
            return False
        estimated = setting.get("estimated")
        if not isinstance(estimated, (bool, type(None))) or (estimated is True and (once is not True or mac is None)):
            return False
        if untouched is not None and (not ini_values_allowed(untouched) or not untouched):
            return False
        if mac is not None:
            if not isinstance(mac, dict) or not mac or not set(mac) <= set(INI_MAC_NEEDS):
                return False
            for need, number in mac.items():
                low, high = INI_MAC_NEEDS[need]
                if isinstance(number, bool) or not isinstance(number, int) or not low <= number <= high:
                    return False
    return not ini_step_unreachable(settings)


def resolution_allowed(resolution) -> bool:
    """resolution: a root (or none: the game folder) and a path, then either `fields` (positions in a
    line of values) or `section` and `keys` in an .ini file."""
    if not isinstance(resolution, dict) or not root_allowed(resolution.get("root"), WINDOWS_ROOTS, optional=True) \
            or not relative_path_allowed(resolution.get("path")):
        return False
    fields, section, keys = resolution.get("fields"), resolution.get("section"), resolution.get("keys")
    if (fields is None) == (keys is None):
        return False
    if fields is not None:
        wanted = {"width", "height", "fullscreen"}
        if not isinstance(fields, dict) or not {"width", "height"} <= set(fields) <= wanted \
                or not all(isinstance(v, int) and not isinstance(v, bool) and 0 <= v < 64 for v in fields.values()):
            return False
    else:
        if not ini_name_allowed(section) or not isinstance(keys, dict) or not {"width", "height"} <= set(keys) <= {"width", "height", "fullscreen"} \
                or not all(ini_name_allowed(v) for v in keys.values()):
            return False
    on = resolution.get("fullscreenOn")
    return on is None or isinstance(on, list) and len(on) <= 8 and all(plain_text(v, 32, newlines=False) and v for v in on)


def saves_allowed(saves) -> bool:
    """saves: a Windows root and a path under it, a Mac root and a path under that. Not every file of a
    whole AppData or Documents folder ("*", with subfolders, and no path): that would carry every other
    program's files between the game's Windows and Mac version."""
    if not isinstance(saves, list) or len(saves) > 16:
        return False
    for save in saves:
        if not isinstance(save, dict) or not root_allowed(save.get("root"), WINDOWS_ROOTS) \
                or not root_allowed(save.get("mac"), MAC_ROOTS):
            return False
        path, pattern, recursive = save.get("path"), save.get("pattern"), save.get("recursive")
        if not relative_path_allowed(path, empty=True) or not relative_path_allowed(save.get("macPath", ""), empty=True):
            return False
        if pattern is not None and (not plain_text(pattern, 64, newlines=False) or not pattern or re.search(r"[\\/]", pattern)):
            return False
        if recursive not in (None, True, False):
            return False
        whole = not path.strip("/\\") and save["root"].lower() != "gameinstall"
        if whole and pattern in (None, "*") and recursive is not False:
            return False
    return True


def mac_problems(mac_games) -> list:
    """What's wrong with profiles/mac.json's entries, as "<key>: <field>" – the builder's and the
    workflow's rules, which merge_mac would otherwise pass straight into the signed list."""
    problems = []
    checks = {
        "arguments": arguments_allowed, "dllOverrides": overrides_allowed, "environment": environment_allowed,
        "fileEdits": file_edits_allowed, "iniSettings": ini_settings_allowed, "resolution": resolution_allowed,
        "saves": saves_allowed,
    }
    for key, profile in mac_games.items():
        if not isinstance(profile, dict):
            problems.append(f"{key}: not a profile")
            continue
        for field, allowed in checks.items():
            if field in profile and not allowed(profile[field]):
                problems.append(f"{key}: {field}")
        for verb in profile.get("winetricks") or []:
            if not safe_verb(verb):
                why = " (say windowsVersion)" if verb in WINDOWS_VERSION_VERBS else \
                    " (changes every game in the shared prefix)" if verb in SHARED_PREFIX_UNSAFE_VERBS else ""
                problems.append(f"{key}: winetricks {verb!r}{why}")
        for entry in profile.get("registry") or []:
            if not isinstance(entry, dict) or not registry_key_allowed(entry.get("key")) \
                    or any("\n" in str(v) or "\r" in str(v) for v in entry.values()):
                problems.append(f"{key}: registry")
        if profile.get("windowsVersion") not in (None, *WINDOWS_VERSIONS):
            problems.append(f"{key}: windowsVersion")
        # The app reads anything but true as "not said" and would take its sample: a typo mustn't get there.
        if "ownAntiCheat" in profile and not isinstance(profile["ownAntiCheat"], bool):
            problems.append(f"{key}: ownAntiCheat")
        # Said on the curtain as it stands: words by language, the English one always there, one line each.
        hint = profile.get("fullscreenHint")
        if hint is not None and (not isinstance(hint, dict) or not isinstance(hint.get("en"), str)
                                 or any(not isinstance(v, str) or not v.strip() or "\n" in v or len(v) > 80 for v in hint.values())):
            problems.append(f"{key}: fullscreenHint")
    return problems


def literal(node):
    """The Python value of a literal argument, or raises ValueError."""
    if isinstance(node, ast.Attribute) and isinstance(node.value, ast.Attribute) \
            and getattr(node.value, "attr", "") == "OverrideOrder":
        return ("order", node.attr)
    return ast.literal_eval(node)


def translate(path: pathlib.Path):
    """Returns (profile, partial) for one gamefix file, or (None, False) if it has no main()."""
    tree = ast.parse(path.read_text(encoding="utf-8"), filename=str(path))
    name = (ast.get_docstring(tree) or "").removeprefix("Game fix for").strip() or None
    main = next((n for n in tree.body if isinstance(n, ast.FunctionDef) and n.name == "main"), None)
    if main is None:
        return None, False

    profile = {"name": name} if name else {}
    partial = False
    body = main.body
    if body and isinstance(body[0], ast.Expr) and isinstance(getattr(body[0], "value", None), ast.Constant):
        body = body[1:]  # docstring

    for statement in body:
        call = statement.value if isinstance(statement, ast.Expr) else None
        if not (isinstance(call, ast.Call) and isinstance(call.func, ast.Attribute)
                and isinstance(call.func.value, ast.Name) and call.func.value.id == "util"):
            if not isinstance(statement, ast.Pass):
                partial = True  # conditions, loops, file edits: can't be translated safely
            continue
        function = call.func.attr
        if function in IGNORED_CALLS:
            continue
        try:
            args = [literal(a) for a in call.args]
            kwargs = {k.arg: literal(k.value) for k in call.keywords}
        except (ValueError, SyntaxError, TypeError):
            partial = True
            continue

        if function == "protontricks" and args:
            verb = args[0]
            if verb in WINDOWS_VERSIONS:
                profile["windowsVersion"] = verb
            elif verb in IGNORED_VERBS or not safe_verb(verb):
                continue
            else:
                profile.setdefault("winetricks", [])
                if verb not in profile["winetricks"]:
                    profile["winetricks"].append(verb)
        elif function == "winedll_override" and len(args) == 2 and isinstance(args[1], tuple):
            order = OVERRIDE_ORDERS.get(args[1][1])
            dll = str(args[0]).lower()
            overrides = profile.get("dllOverrides", {})
            if order is None or not overrides_allowed(overrides | {dll: order}):
                partial = True
                continue
            profile.setdefault("dllOverrides", {})[dll] = order
        elif function == "disable_nvapi":
            for dll in ("nvapi", "nvapi64", "nvcuda", "nvcuvid"):
                profile.setdefault("dllOverrides", {})[dll] = ""
        elif function == "append_argument" and args:
            kept = [a for a in str(args[0]).split() if a.lower() not in IGNORED_ARGUMENTS]
            # All of a call or none: an option without its value would start the game wrongly.
            if not arguments_allowed(profile.get("arguments", []) + kept):
                partial = True
                continue
            if kept:
                profile.setdefault("arguments", []).extend(kept)
        elif function == "regedit_add":
            # regedit_add(folder, name=None, typ=None, value=None, arch=False)
            bound = dict(zip(["folder", "name", "typ", "value", "arch"], args)) | kwargs
            if "folder" not in bound:
                partial = True
                continue
            if str(bound["folder"]).lower().startswith(IGNORED_REGISTRY_PREFIXES):
                continue
            if not registry_key_allowed(bound["folder"]):
                continue
            entry = {"key": str(bound["folder"])}
            for source, target in (("name", "name"), ("typ", "type"), ("value", "value")):
                if bound.get(source) is not None:
                    entry[target] = str(bound[source])
            profile.setdefault("registry", []).append(entry)
        else:
            partial = True  # replace_command, set_ini_options, environment, …

    if partial:
        profile["partial"] = True
    return profile, partial


def highball_reports(document):
    """Steam app ID → {"graphics", "status", "date"} for the games Highball names a usable layer for."""
    reports = {}
    for game in document.get("games") or []:
        app_id, layer = game.get("steam_appid"), game.get("renderer")
        if isinstance(app_id, int) and layer in HIGHBALL_LAYERS and game.get("status") in HIGHBALL_STATUSES:
            reports[str(app_id)] = {"graphics": layer, "status": game["status"]}
            if game.get("lastVerified"):
                reports[str(app_id)]["date"] = game["lastVerified"]
    return dict(sorted(reports.items(), key=lambda item: int(item[0])))


def same_stack_reports(lines):
    """Steam app ID → {"graphics", "status": "same-stack", "reports"} from Highball's reports on an engine like
    Nightforge's: the layer the good ones (4 or 5 of 5) name most, where one does. A layer a bad one (1 or 2)
    names as often is no answer."""
    good, bad = {}, {}
    for report in lines:
        app, layer = str(report.get("steam_appid") or ""), report.get("renderer")
        if not app.isdigit() or layer not in HIGHBALL_LAYERS or not SAME_STACK.match(str(report.get("engine") or "")):
            continue
        rating = str(report.get("rating"))
        if rating in ("4", "5"):
            good.setdefault(app, []).append(layer)
        elif rating in ("1", "2"):
            bad.setdefault(app, []).append(layer)
    reports = {}
    for app, layers in good.items():
        ranked = sorted({layer: layers.count(layer) for layer in layers}.items(), key=lambda item: -item[1])
        if len(ranked) > 1 and ranked[0][1] == ranked[1][1]:
            continue
        layer, count = ranked[0]
        if bad.get(app, []).count(layer) >= count:
            continue
        reports[app] = {"graphics": layer, "status": "same-stack", "reports": count}
    return reports


def report_lines(folder: pathlib.Path):
    """Every report in Highball's db/reports, one JSON object a line."""
    for path in sorted(folder.rglob("*")):
        if path.is_file():
            for line in path.read_text(encoding="utf-8", errors="replace").splitlines():
                if line.strip().startswith("{"):
                    try:
                        yield json.loads(line)
                    except json.JSONDecodeError:
                        continue


def anticheat_block(game):
    """{"name", and "antiCheat" or "antiCheatOnline": anti-cheat names} for an AreWeAntiCheatYet
    game that can't run on a Mac, or not online; None for one that runs."""
    names = [n for n in game.get("anticheats") or [] if n not in HARMLESS_ANTICHEATS]
    if not names:
        return None
    if game.get("status") in BLOCKING_STATUSES:
        return {"name": game.get("name"), "antiCheatOnline" if set(names) <= SERVER_ANTICHEATS else "antiCheat": names}
    if game.get("status") in ONLINE_BLOCKING_STATUSES and LINUX_MODULE_ANTICHEATS.intersection(names):
        return {"name": game.get("name"), "antiCheatOnline": names}
    return None


def anticheat_blocks(games, titles=None):
    """Steam app ID → `anticheat_block`, for the AreWeAntiCheatYet games that can't run on a Mac,
    or not online. An entry without a Steam app ID takes `steam_app_id`'s, unless another entry
    has that ID as its own: that one says how the game runs."""
    own = {str((game.get("storeIds") or {}).get("steam") or "") for game in games}
    blocks = {}
    for game in games:
        app_id = steam_app_id(game, titles)
        if not (game.get("storeIds") or {}).get("steam") and app_id in own:
            continue
        block = anticheat_block(game)
        if not block and app_id in BLOCKED_DESPITE_VAC and "VAC" in (game.get("anticheats") or []):
            block = {"name": game.get("name"), "antiCheat": ["VAC"]}
        if block and app_id in PLAYER_SWITCHES_ANTICHEAT_OFF and "antiCheat" in block:
            block = {"name": block["name"], "antiCheatOnline": block["antiCheat"]}
        # Two entries for one app (a renamed game): the other's full block doesn't shrink to online.
        if app_id.isdigit() and block and not ("antiCheat" in blocks.get(app_id, {}) and "antiCheatOnline" in block):
            blocks[app_id] = block
    return blocks


def epic_anticheat_blocks(games, titles=None):
    """"epic.<namespace>" → the same as `anticheat_blocks`, for the games AreWeAntiCheatYet knows
    from the Epic Games Store (Nightforge's Epic games carry their catalog namespace). "steam" is
    the game's Steam app ID when it has one, so it can share that profile's GeForce Now id."""
    blocks = {}
    for game in games:
        store_ids = game.get("storeIds") or {}
        namespace = str((store_ids.get("epic") or {}).get("namespace") or "")
        block = anticheat_block(game)
        if not (namespace.isalnum() and block):
            continue
        if namespace in EPIC_ONLINE_ONLY_GAMES and "antiCheatOnline" in block:
            block = {"name": block["name"], "antiCheat": block["antiCheatOnline"]}
        steam = steam_app_id(game, titles)
        if steam.isdigit():
            block["steam"] = steam
        blocks["epic." + namespace] = block
    return blocks


def anticheat_listed(games, titles=None):
    """Every game AreWeAntiCheatYet lists, whatever its status: Steam app IDs (`steam_app_id`) and "epic.<namespace>", sorted
    like the list's games. The app's index (ProfileStore.antiCheatListed): what a game's own files show
    (Sources/Nightforge/FileDetection.swift) blocks it only when the lists don't know it – and a game AreWeAntiCheatYet has
    as running gets no profile, so without this the app couldn't tell it from one nobody looked at."""
    keys = set()
    for game in games:
        app_id = steam_app_id(game, titles)
        if app_id.isdigit():
            keys.add(app_id)
        namespace = str(((game.get("storeIds") or {}).get("epic") or {}).get("namespace") or "")
        if namespace.isalnum():
            keys.add("epic." + namespace)
    return sorted(keys, key=lambda key: (0, int(key), "") if key.isdigit() else (1, 0, key))


def steam_app_id(game, titles=None) -> str:
    """An AreWeAntiCheatYet game's Steam app ID: its own, else STEAM_IDS_BY_SLUG's, else the one
    `titles` (`steam_titles`) has for exactly its name; "" when none."""
    own = str((game.get("storeIds") or {}).get("steam") or "")
    return own or STEAM_IDS_BY_SLUG.get(game.get("slug"), "") or (titles or {}).get(title_key(game.get("name")), "")


def title_key(name) -> str:
    """A game's name for comparing: without ™, ® and ©, case, punctuation and extra spaces."""
    name = re.sub(r"[™®©]", "", str(name or ""))
    return " ".join(re.sub(r"[\W_]+", " ", unicodedata.normalize("NFKC", name).casefold()).split())


GEFORCE_NOW_ID = re.compile(r"[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}")


def read_geforce_now(path: pathlib.Path):
    """profiles/geforce-now.json: key (Steam app ID, "epic.…", "gog.…") → GeForce Now id, `title_key` →
    Steam app ID, and the date they're from. None when the file can't be read or breaks its shape."""
    try:
        document = json.loads(path.read_text(encoding="utf-8"))
    except (OSError, ValueError):
        return None
    if not isinstance(document, dict):
        return None
    ids, titles, since = document.get("ids"), document.get("titles"), document.get("from")
    if not (isinstance(ids, dict) and isinstance(titles, dict) and isinstance(since, str)):
        return None
    key = re.compile(r"[0-9]{1,10}|epic\.[A-Za-z0-9_-]{1,64}|gog\.[0-9]{1,20}")
    if not all(key.fullmatch(k) and isinstance(v, str) and GEFORCE_NOW_ID.fullmatch(v) for k, v in ids.items()):
        return None
    if not all(isinstance(t, str) and t == title_key(t) and isinstance(a, str) and a.isdigit() for t, a in titles.items()):
        return None
    return ids, titles, since


def starts_without_anticheat(profile) -> bool:
    """Whether a profile's own arguments start its game without the anti-cheat."""
    return any(a.lower() in ANTICHEAT_OFF_ARGUMENTS for a in (profile or {}).get("arguments") or [])


def link_geforce_now(games, cloud):
    """Gives every Steam game something blocks (AreWeAntiCheatYet or profiles/mac.json, "notYet"
    too) its GeForce Now id, in place, when GeForce Now streams it and the profile doesn't name
    one itself."""
    for key, profile in games.items():
        if key in cloud and (profile.get("antiCheat") or profile.get("antiCheatOnline") or profile.get("notYet")):
            profile.setdefault("geforceNow", cloud[key])


def merge_mac(games, mac_games):
    """Nightforge's own profiles over upstream's, in place. A profile's "gog" list names the same
    game's GOG product IDs: each gets the merged profile as "gog.<id>" (Nightforge's GOG games
    carry their product ID), so a fix tested on one version reaches the other."""
    for app_id, own in mac_games.items():
        base = {} if own.get("ignoreUpstream") else games.get(app_id, {})
        merged = {**base, **{k: v for k, v in own.items() if k not in ("ignoreUpstream", "gog")}}
        merged["source"] = "mac" if not base else base["source"] + "+mac"
        games[app_id] = merged
        for product_id in own.get("gog", []):
            if str(product_id).isdigit():
                games["gog." + str(product_id)] = merged


# profiles/way-rules.json as the app reads it (WayRule.parse, WayRules.document in Sources/Nightforge/WayRules.swift; the
# lists are compared by tests/test_build_profiles.py). The app leaves out a rule it can't read whole; here it fails the build.
WAY_RULES_FORMAT = 1
WAY_RULE_CONDITIONS = ["engine", "engineFrom", "engineBelow", "apisAll", "apisAny", "apisNone", "bits", "middleware",
                       "launcher", "d3d12Program", "pcgwDirectX", "pcgwDirectXNot", "files"]
WAY_RULE_ACTIONS = ["first", "add", "dllsOff", "on", "avx"]
# The only DLLs a rule may keep unloaded (WayRule.remedyDlls): never a Direct3D, DXGI or system file.
WAY_RULE_REMEDY_DLLS = ["nvapi", "nvapi64", "nvngx", "physxupdateloader", "physxupdateloader64"]
WAY_RULE_MAX_FILES = 8
WAY_RULE_LAYERS = {"dxmt", "dxvk", "d3dmetal", "wined3d"}
WAY_RULE_ENGINES = {"unreal", "unity", "other"}
WAY_RULE_APIS = {"legacy", "d3d9", "d3d10", "d3d11", "d3d12", "vulkan", "openGL"}
WAY_RULE_ID = re.compile(r"[A-Za-z0-9._-]{1,32}")
WAY_RULE_VERSION = re.compile(r"[0-9]{1,5}(\.[0-9]{1,5})?")
STAMP = re.compile(r"[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}:[0-9]{2}Z")
MAX_WAY_RULES = 64


def file_detection_problems(document):
    """profiles/file-detection.json as the app reads it (FileDetection.parse): scripts/build-file-detection.py checks it."""
    path = pathlib.Path(__file__).resolve().parent / "build-file-detection.py"
    spec = importlib.util.spec_from_file_location("build_file_detection", path)
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module.file_detection_problems(document)


def way_rule_text(value) -> bool:
    return isinstance(value, str) and value != "" and len(value) <= 64 and plain_text(value, 64, newlines=False)


def way_rule_texts(value, allowed=None) -> bool:
    return isinstance(value, list) and len(value) > 0 and all(way_rule_text(v) and (allowed is None or v in allowed) for v in value)


def way_rule_condition_problem(key, value):
    """What's wrong with one condition of a rule, or None."""
    if key == "engine":
        ok = value in WAY_RULE_ENGINES
    elif key in ("engineFrom", "engineBelow"):
        ok = isinstance(value, str) and WAY_RULE_VERSION.fullmatch(value) is not None
    elif key in ("apisAll", "apisAny", "apisNone"):
        ok = way_rule_texts(value, WAY_RULE_APIS)
    elif key == "bits":
        ok = type(value) is int and value in (32, 64)
    elif key in ("middleware", "pcgwDirectX", "pcgwDirectXNot"):
        ok = way_rule_texts(value)
    elif key == "launcher":
        ok = way_rule_text(value)
    elif key == "files":
        # Exact file names: no folder, no pattern (WayRule.Read.fileNames).
        ok = way_rule_texts(value) and len(value) <= WAY_RULE_MAX_FILES and not any(c in v for v in value for c in "/\\*?[]")
    elif key == "d3d12Program":
        ok = type(value) is bool
    else:
        return f"a condition the app doesn't know ({key})"
    return None if ok else f"{key} isn't what the app reads ({value!r})"


def way_rules_problems(document):
    """Why profiles/way-rules.json can't go out as it is: every rule must be one the app reads whole, with a condition and a
    way; the format one the app reads; `changed` a stamp as `date -u` writes it. Empty when it can."""
    if not isinstance(document, dict):
        return ["not a JSON object"]
    problems = []
    version = document.get("formatVersion")
    if type(version) is not int or version != WAY_RULES_FORMAT:
        problems.append(f"formatVersion must be {WAY_RULES_FORMAT} ({version!r})")
    if not (isinstance(document.get("changed"), str) and STAMP.fullmatch(document["changed"])):
        problems.append("changed must be a stamp from date -u +%Y-%m-%dT%H:%M:%SZ")
    if "about" in document and not plain_text(document["about"]):
        problems.append("about must be text")
    unknown = set(document) - {"about", "formatVersion", "changed", "rules"}
    if unknown:
        problems.append(f"fields the app doesn't read: {', '.join(sorted(unknown))}")
    rules = document.get("rules")
    if not isinstance(rules, list) or len(rules) > MAX_WAY_RULES:
        return problems + [f"rules must be a list of at most {MAX_WAY_RULES}"]
    seen = set()
    for number, rule in enumerate(rules, 1):
        name = f"rule {number}"
        if not isinstance(rule, dict):
            problems.append(f"{name}: not an object")
            continue
        rule_id = rule.get("id")
        if not (isinstance(rule_id, str) and WAY_RULE_ID.fullmatch(rule_id)):
            problems.append(f"{name}: id must be 1–32 letters, digits, '.', '_' or '-'")
        else:
            name = rule_id
            if rule_id in seen:
                problems.append(f"{name}: id twice")
            seen.add(rule_id)
        extra = set(rule) - {"id", "about", "when", "then", "measured"}
        if extra:
            problems.append(f"{name}: fields the app doesn't read: {', '.join(sorted(extra))}")
        if "about" in rule and not plain_text(rule["about"]):
            problems.append(f"{name}: about must be text")
        when, then = rule.get("when"), rule.get("then")
        if not isinstance(when, dict) or not when:
            problems.append(f"{name}: no condition (when), it would hold for every game")
        else:
            problems += [f"{name}: {p}" for p in (way_rule_condition_problem(k, v) for k, v in when.items()) if p]
            if "engineFrom" in when and "engineBelow" in when and all(isinstance(when[k], str) and WAY_RULE_VERSION.fullmatch(when[k])
                                                                      for k in ("engineFrom", "engineBelow")):
                bound = [tuple(int(p) for p in (when[k] + ".0").split(".")[:2]) for k in ("engineFrom", "engineBelow")]
                if bound[0] >= bound[1]:
                    problems.append(f"{name}: engineFrom isn't below engineBelow, it can never hold")
        if not isinstance(then, dict) or not then:
            problems.append(f"{name}: no way (then)")
        else:
            for key, value in then.items():
                if key == "first":
                    if value not in WAY_RULE_LAYERS:
                        problems.append(f"{name}: first must be one of {', '.join(sorted(WAY_RULE_LAYERS))} ({value!r})")
                elif key == "add":
                    if not (isinstance(value, list) and value and all(v in WAY_RULE_LAYERS for v in value)):
                        problems.append(f"{name}: add must list ways of {', '.join(sorted(WAY_RULE_LAYERS))} ({value!r})")
                elif key == "dllsOff":
                    if not (way_rule_texts(value, WAY_RULE_REMEDY_DLLS)):
                        problems.append(f"{name}: dllsOff must list DLLs of {', '.join(WAY_RULE_REMEDY_DLLS)} ({value!r})")
                    if not way_rule_texts(then.get("on"), WAY_RULE_LAYERS):
                        problems.append(f"{name}: dllsOff needs on, the layers it is for ({then.get('on')!r})")
                elif key == "on":
                    if "dllsOff" not in then:
                        problems.append(f"{name}: on belongs to dllsOff")
                elif key == "avx":
                    if value is not False:
                        problems.append(f"{name}: avx can only be false ({value!r})")
                else:
                    problems.append(f"{name}: a way the app doesn't know ({key})")
            if not any(k in then for k in ("first", "add", "dllsOff", "avx")):
                problems.append(f"{name}: no way and no remedy (then)")
    return problems


def git_commit(path: pathlib.Path) -> str:
    try:
        return subprocess.run(["git", "-C", str(path), "rev-parse", "HEAD"],
                              capture_output=True, text=True, check=True).stdout.strip()
    except (OSError, subprocess.CalledProcessError):
        return "unknown"


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("protonfixes", type=pathlib.Path)
    parser.add_argument("--anticheat", type=pathlib.Path, help="AreWeAntiCheatYet games.json")
    parser.add_argument("--geforcenow", type=pathlib.Path, default=ROOT / "profiles" / "geforce-now.json",
                        help="GeForce Now ids, kept by hand")
    parser.add_argument("--highball", type=pathlib.Path, help="Highball's curated games.json (CC0-1.0)")
    parser.add_argument("--highball-reports", type=pathlib.Path, help="db/reports of Highball's database (CC0-1.0)")
    parser.add_argument("--mac", type=pathlib.Path, default=ROOT / "profiles" / "mac.json")
    parser.add_argument("--way-rules", type=pathlib.Path, default=ROOT / "profiles" / "way-rules.json",
                        help="Nightforge's way rules, kept by hand")
    parser.add_argument("--file-detection", type=pathlib.Path, default=ROOT / "profiles" / "file-detection.json",
                        help="anti-cheat and launchers by file name, from scripts/build-file-detection.py")
    parser.add_argument("--file-detection-license", type=pathlib.Path, default=ROOT / "profiles" / "LICENSE-filedetectionrulesets")
    parser.add_argument("--out", type=pathlib.Path, default=ROOT / "profiles" / "profiles.json")
    options = parser.parse_args()

    games = {}
    stats = {"files": 0, "translated": 0, "partial": 0, "empty": 0}
    for path in sorted((options.protonfixes / "gamefixes-steam").glob("*.py")):
        if not path.stem.isdigit():
            continue
        stats["files"] += 1
        profile, partial = translate(path)
        if profile is None:
            continue
        useful = {k: v for k, v in profile.items() if k not in ("name", "partial")}
        if not useful:
            stats["empty"] += 1
            continue
        stats["partial" if partial else "translated"] += 1
        profile["source"] = "umu"
        games[path.stem] = profile

    sources = {
        "umu-protonfixes": {
            "url": "https://github.com/Open-Wine-Components/umu-protonfixes",
            "commit": git_commit(options.protonfixes),
            "license": "BSD-2-Clause",
        },
    }
    previous = None
    if options.out.exists():
        previous = json.loads(options.out.read_text(encoding="utf-8"))
    blocked = 0
    cloud, titles = {}, {}
    listed = None
    if options.anticheat:
        geforce_now = read_geforce_now(options.geforcenow)
        if geforce_now is None:
            print(f"{options.geforcenow} can't be read, or breaks its shape (read_geforce_now).", file=sys.stderr)
            return 1
        cloud, titles, since = geforce_now
        sources["geforce-now"] = {"url": "https://play.geforcenow.com", "from": since}
        anticheat = json.loads(options.anticheat.read_text(encoding="utf-8"))
        for app_id, block in anticheat_blocks(anticheat, titles).items():
            if starts_without_anticheat(games.get(app_id)):
                if "antiCheatOnline" in block:
                    continue
                block = {"name": block["name"], "antiCheatOnline": block["antiCheat"]}
            profile = games.setdefault(app_id, {"name": block["name"], "source": "anticheat"})
            for field in ("antiCheat", "antiCheatOnline"):
                if field in block:
                    profile[field] = block[field]
            blocked += 1
        # Epic games by catalog namespace; older Nightforge versions skip keys that aren't numbers.
        for key, block in epic_anticheat_blocks(anticheat, titles).items():
            profile = {"name": block["name"], "source": "anticheat"}
            for field in ("antiCheat", "antiCheatOnline"):
                if field in block:
                    profile[field] = block[field]
            if block.get("steam") in cloud:
                profile["geforceNow"] = cloud[block["steam"]]
            elif key in cloud:  # profiles/geforce-now.json names Epic games by their key
                profile["geforceNow"] = cloud[key]
            games[key] = profile
            blocked += 1
        sources["areweanticheatyet"] = {"url": "https://areweanticheatyet.com", "license": "MIT"}
        listed = anticheat_listed(anticheat, titles)

    mac = json.loads(options.mac.read_text(encoding="utf-8"))
    # Nightforge's own profiles go into the signed list as they are: the same rules first.
    problems = mac_problems(mac.get("games", {}))
    if problems:
        print(f"{options.mac.name} breaks the rules for profiles:\n  " + "\n  ".join(problems), file=sys.stderr)
        return 1
    merge_mac(games, mac.get("games", {}))
    link_geforce_now(games, cloud)
    try:
        way_rules = json.loads(options.way_rules.read_text(encoding="utf-8"))
    except (OSError, ValueError) as error:
        print(f"{options.way_rules} can't be read: {error}", file=sys.stderr)
        return 1
    problems = way_rules_problems(way_rules)
    if problems:
        print(f"{options.way_rules.name} breaks the rules for way rules:\n  " + "\n  ".join(problems), file=sys.stderr)
        return 1

    try:
        file_detection = json.loads(options.file_detection.read_text(encoding="utf-8"))
        file_detection_license = options.file_detection_license.read_text(encoding="utf-8")
    except (OSError, ValueError) as error:
        print(f"{options.file_detection} or its licence can't be read: {error}", file=sys.stderr)
        return 1
    problems = file_detection_problems(file_detection)
    if not file_detection_license.strip():
        problems.append("the licence file is empty")
    if problems:
        print(f"{options.file_detection.name} breaks the rules for file detection:\n  " + "\n  ".join(problems), file=sys.stderr)
        return 1

    document = {
        "formatVersion": FORMAT_VERSION,
        "sources": sources | {
            "file-detection": {"url": "https://github.com/SteamDatabase/FileDetectionRuleSets", "license": "MIT"},
            "mac": {"url": "https://github.com/LordHayne/Nightforge/blob/main/profiles/mac.json"},
        },
        # Steam app IDs by number, then the other stores' keys ("epic.<namespace>", "gog.<product ID>").
        "games": dict(sorted(games.items(), key=lambda item: (0, int(item[0]), "") if item[0].isdigit() else (1, 0, item[0]))),
        # Read by Nightforge from 0.4 on (WayRules.inProfileList); older versions skip the key.
        "wayRules": way_rules,
        # Read by Nightforge from 0.4 on (FileDetection.inProfileList); older versions skip the key. The MIT licence of
        # the rules goes with them: a copy of the list carries its notice.
        "fileDetection": file_detection,
        "fileDetectionLicense": file_detection_license,
    }
    if listed is not None:
        # Every game AreWeAntiCheatYet knows, so a game's files don't block one it has as running (read from 0.4 on).
        document["antiCheatListed"] = listed
    if options.highball:
        document["reported"] = highball_reports(json.loads(options.highball.read_text(encoding="utf-8")))
        if options.highball_reports:
            document["reported"].update(same_stack_reports(report_lines(options.highball_reports)))
            document["reported"] = dict(sorted(document["reported"].items(), key=lambda item: int(item[0])))
        document["sources"]["highball"] = {"url": "https://gethighball.com/database", "license": "CC0-1.0"}
    # Only touch the date when something changed, so the nightly run doesn't commit noise.
    unchanged = previous and {k: v for k, v in previous.items() if k != "generated"} == document
    document["generated"] = previous["generated"] if unchanged else \
        datetime.datetime.now(datetime.timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ")

    options.out.parent.mkdir(parents=True, exist_ok=True)
    options.out.write_text(json.dumps(document, indent=1, ensure_ascii=False) + "\n", encoding="utf-8")
    print(f"{len(games)} games ({stats['translated']} fully, {stats['partial']} partly translated, "
          f"{stats['empty']} Linux-only skipped, {blocked} blocked by anti-cheat, {len(mac.get('games', {}))} Mac profiles) → {options.out}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
