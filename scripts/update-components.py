#!/usr/bin/env python3
"""Rebuilds components/manifest.json from the releases listed in components/sources.json.

Runs nightly in CI. A source with a "tag" is pinned to that release; one without follows the newest
stable release (Nightforge's own builds). A pinned source marked "propose" is a third party's whose
newer releases Nightforge looks at: with --propose its pin moves to the newest stable release (in
sources.json, and so in the manifest), and the workflow opens a pull request for a person to read –
nothing a stranger publishes reaches the app unseen. Uses the sha256 digest GitHub publishes for
release assets; files without one (e.g. a script taken from a tag) are downloaded once and hashed.
Set GITHUB_TOKEN to avoid rate limits.

A source that can't be looked at keeps its entry and its pin; the others are rebuilt and proposed as usual.
What needs someone here (FAILED: a release that isn't there any more, a file under another name) ends the run
with exit code 3. What doesn't is a line SKIPPED and no more than a warning: GitHub not answering, tried three
times, and a newer release whose file sources.json doesn't know, since the pinned one still holds. So that
neither goes unnoticed for good, both are FAILED on Mondays, and a new release's file on its first two days.

Usage: update-components.py [--propose]
"""

from __future__ import annotations

import argparse
import hashlib
import http.client
import json
import os
import re
import sys
import time
import urllib.error
import urllib.request
from datetime import datetime, timezone
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
SOURCES = ROOT / "components" / "sources.json"
MANIFEST = ROOT / "components" / "manifest.json"
SCHEMA_VERSION = 1
# The lists are written, but at least one source needs someone to look at it (.github/workflows/components.yml
# still proposes the rest then). 1 and 2 stay what Python and argparse end with when nothing was done.
INCOMPLETE = 3


class SourceError(Exception):
    """This one source can't be turned into a list entry; the others still can. `published`: when the release
    it's about came out, as GitHub writes it."""

    def __init__(self, message: str, published: str | None = None):
        super().__init__(message)
        self.published = published


# What one source may fail with: its release isn't what sources.json expects, or GitHub doesn't answer.
SOURCE_ERRORS = (SourceError, OSError, ValueError, http.client.HTTPException)


def now() -> datetime:
    return datetime.now(timezone.utc)


def unreachable(error: Exception) -> bool:
    """GitHub (or the way there) had a bad moment; nothing here needs changing."""
    if isinstance(error, urllib.error.HTTPError):
        return error.code in (403, 408, 429) or error.code >= 500
    return not isinstance(error, SourceError)


def needs_someone(error: Exception, proposed: bool) -> bool:
    """Whether the run turns red for it. `proposed`: it is about a newer release, the pinned one holds."""
    monday = now().weekday() == 0
    if unreachable(error):
        return monday
    if proposed and isinstance(error, SourceError):
        published = error.published and datetime.strptime(error.published, "%Y-%m-%dT%H:%M:%SZ").replace(tzinfo=timezone.utc)
        return monday or not published or (now() - published).days < 2
    return True


def answered(ask, waits=(5, 20)):
    """What `ask` returns; asked again after each of `waits` seconds while nothing can be reached."""
    for wait in waits:
        try:
            return ask()
        except (OSError, ValueError, http.client.HTTPException) as error:
            if not unreachable(error):
                raise
            time.sleep(wait)
    return ask()


def request(url: str) -> urllib.request.Request:
    headers = {"User-Agent": "nightforge-components", "Accept": "application/vnd.github+json"}
    token = os.environ.get("GITHUB_TOKEN")
    if token and url.startswith("https://api.github.com/"):
        headers["Authorization"] = f"Bearer {token}"
    return urllib.request.Request(url, headers=headers)


def get_json(url: str):
    def ask():
        with urllib.request.urlopen(request(url), timeout=30) as response:
            return json.load(response)
    return answered(ask)


def hash_url(url: str) -> tuple[str, int]:
    def ask():
        digest, size = hashlib.sha256(), 0
        with urllib.request.urlopen(request(url), timeout=120) as response:
            while chunk := response.read(1 << 20):
                digest.update(chunk)
                size += len(chunk)
        return digest.hexdigest(), size
    return answered(ask)


def latest_release(repo: str, tag_prefix: str = "") -> dict | None:
    releases = get_json(f"https://api.github.com/repos/{repo}/releases?per_page=30")
    # GitHub doesn't list releases newest first (a graphics package from the morning came before
    # the evening's), so order by when each was published.
    releases.sort(key=lambda release: release.get("published_at") or "", reverse=True)
    for release in releases:
        if not release["draft"] and not release["prerelease"] and release["tag_name"].startswith(tag_prefix):
            return release
    return None


def build(source: dict) -> dict | None:
    """The manifest entry for one source; None for an "optional" one whose release doesn't exist
    (yet): the entry stays out of the list, the app copes without it."""
    repo = source["repo"]
    try:
        if "tag" in source:
            release = get_json(f"https://api.github.com/repos/{repo}/releases/tags/{source['tag']}")
        else:
            release = latest_release(repo, source.get("tagPrefix", ""))
    except urllib.error.HTTPError as error:
        if source.get("optional") and error.code == 404:
            release = None
        else:
            raise
    if release is None:
        if source.get("optional"):
            return None
        raise SourceError("no stable release found")
    license_id = source.get("license") or (get_json(f"https://api.github.com/repos/{repo}").get("license") or {}).get("spdx_id") or "NOASSERTION"
    version = release["tag_name"].removeprefix(source.get("tagPrefix", "")).lstrip("v")

    if "file" in source:
        url = f"https://raw.githubusercontent.com/{repo}/{release['tag_name']}/{source['file']}"
        sha256, size = hash_url(url)
    else:
        pattern = re.compile(source["asset"])
        assets = [a for a in release["assets"] if pattern.search(a["name"])]
        if len(assets) != 1:
            raise SourceError(f"{release['tag_name']}: expected one asset matching {source['asset']}, found {len(assets)}",
                              release.get("published_at"))
        asset = assets[0]
        url, size = asset["browser_download_url"], asset["size"]
        digest = asset.get("digest") or ""
        sha256 = digest.removeprefix("sha256:") if digest.startswith("sha256:") else hash_url(url)[0]

    component = {
        "id": source["id"],
        "kind": source["kind"],
        "version": version,
        "url": url,
        "sha256": sha256,
        "size": size,
        "license": license_id,
        "source": f"https://github.com/{repo}",
    }
    if "arch" in source:
        component["arch"] = source["arch"]
    return component


def propose_newer(sources: list[dict], failed: list[tuple[bool, str]]) -> list[tuple[str, str, str]]:
    """Moves the pin of every source marked "propose" to the newest stable release of its repo, in
    place; returns (id, pinned tag, newest tag) for each that moved. Nothing is pinned by this alone:
    the result goes into a pull request. A source whose releases can't be listed keeps its pin and
    gets a line in `failed`, with whether it needs someone."""
    moves = []
    for source in sources:
        if not source.get("propose") or "tag" not in source:
            continue
        try:
            newest = latest_release(source["repo"], source.get("tagPrefix", ""))
        except SOURCE_ERRORS as error:
            failed.append((needs_someone(error, True), f"{source['id']} ({source['repo']}): newer releases not looked at: {error}"))
            continue
        if newest is not None and newest["tag_name"] != source["tag"]:
            moves.append((source["id"], source["tag"], newest["tag_name"]))
            source["tag"] = newest["tag_name"]
    return moves


def describe_changes(previous: list[dict], components: list[dict]) -> list[str]:
    """One line per component that is new, gone or at another version – the pull request's text. A
    file that changed under the same version is the one to look at hardest (a release replaced in place)."""
    before = {c["id"]: c["version"] for c in previous}
    after = {c["id"]: c["version"] for c in components}
    hashes = {c["id"]: c.get("sha256") for c in previous}
    lines = [f"{id}: {before[id]} -> {after[id]}" for id in after if id in before and before[id] != after[id]]
    lines += [f"{c['id']}: {c['version']} unchanged, but its file is a different one (sha256 changed) – a release replaced in place?"
              for c in components if c["id"] in before and before[c["id"]] == c["version"] and hashes[c["id"]] != c.get("sha256")]
    lines += [f"{id}: new, {after[id]}" for id in after if id not in before]
    lines += [f"{id}: gone (was {before[id]})" for id in before if id not in after]
    return lines


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--propose", action="store_true",
                        help="move the pin of sources marked \"propose\" to their newest stable release")
    options = parser.parse_args(argv)

    document = json.loads(SOURCES.read_text())
    sources = document["sources"]
    previous = json.loads(MANIFEST.read_text()) if MANIFEST.exists() else {}
    listed = {c["id"]: c for c in previous.get("components", [])}
    pins = {source["id"]: source.get("tag") for source in sources}
    failed: list[tuple[bool, str]] = []
    moves = propose_newer(sources, failed) if options.propose else []

    components = []
    for source in sources:
        try:
            component = build(source)
        except SOURCE_ERRORS as error:
            # The entry stays as the list has it, and so does the pin: a proposed release that can't be
            # listed isn't pinned.
            proposed = source.get("tag") != pins[source["id"]]
            failed.append((needs_someone(error, proposed), f"{source['id']} ({source['repo']}): {error}"))
            if "tag" in source:
                source["tag"] = pins[source["id"]]
            if source["id"] in listed:
                components.append(listed[source["id"]])
            continue
        if component is None:
            print(f"{source['id']}: no release yet, left out")
        else:
            components.append(component)

    tags = {source["id"]: source.get("tag") for source in sources}
    moves = [(id, old, new) for id, old, new in moves if tags[id] == new]
    for id, old, new in moves:
        print(f"proposed: {id} {old} -> {new}")
    if moves:
        SOURCES.write_text(json.dumps(document, indent=2) + "\n")

    if previous.get("components") == components and previous.get("schemaVersion") == SCHEMA_VERSION:
        print("manifest unchanged")
    else:
        # To the second, in UTC: the app takes no list older than the one it has (by this stamp), and two
        # lists of one day must be told apart.
        generated = now().strftime("%Y-%m-%dT%H:%M:%SZ")
        manifest = {"schemaVersion": SCHEMA_VERSION, "generated": generated, "components": components}
        MANIFEST.write_text(json.dumps(manifest, indent=2) + "\n")
        for line in describe_changes(previous.get("components", []), components):
            print(line)
        for c in components:
            print(f"{c['id']:<12} {c['version']:<28} {c['size'] / 1048576:7.1f} MB  {c['license']}")

    for red, line in failed:
        print(f"{'FAILED' if red else 'SKIPPED'} {line}")
    return INCOMPLETE if any(red for red, _ in failed) else 0


if __name__ == "__main__":
    sys.exit(main())
