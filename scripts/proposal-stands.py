#!/usr/bin/env python3
"""Whether a bot's branch already proposes the lists of this working tree (components.yml, profiles.yml).

    proposal-stands.py <ref> <list>...

Exit 0: `ref` holds the same lists, apart from when they were made and which commit of a source they were read
at, and they can still be merged: a list that differs from HEAD's needs a newer "generated" stamp than HEAD's,
or the app would turn it away. Exit 1: propose anew.
"""

from __future__ import annotations

import json
import subprocess
import sys
from pathlib import Path


def content(document):
    """The list without its stamps."""
    if not isinstance(document, dict):
        return document
    bare = {key: value for key, value in document.items() if key != "generated"}
    if isinstance(bare.get("sources"), dict):
        bare["sources"] = {name: {key: value for key, value in source.items() if key != "commit"} if isinstance(source, dict) else source
                           for name, source in bare["sources"].items()}
    return bare


def stands(proposed, wanted, current) -> bool:
    if content(proposed) != content(wanted):
        return False
    if content(proposed) == content(current) or not isinstance(proposed, dict) or "generated" not in proposed:
        return True
    return proposed["generated"] > ((current or {}).get("generated") or "")


def at(ref: str, path: str):
    """The list as `ref` has it; None when it isn't there."""
    shown = subprocess.run(["git", "show", f"{ref}:{path}"], capture_output=True)
    return json.loads(shown.stdout) if shown.returncode == 0 else None


def main(ref: str, paths: list[str]) -> int:
    return 0 if all(stands(at(ref, path), json.loads(Path(path).read_text()), at("HEAD", path)) for path in paths) else 1


if __name__ == "__main__":
    if len(sys.argv) < 3:
        sys.exit(__doc__)
    sys.exit(main(sys.argv[1], sys.argv[2:]))
