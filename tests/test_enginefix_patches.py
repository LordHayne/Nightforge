#!/usr/bin/env python3
"""scripts/build-enginefix.sh applies its patches by name, in an order that matters: a patch lying in
engine/patches/ that the script doesn't name would be missing from the build without a word, and the
workflow would still put it into the source asset as if it were in."""
import pathlib
import re
import unittest

ROOT = pathlib.Path(__file__).resolve().parent.parent
SCRIPT = (ROOT / "scripts/build-enginefix.sh").read_text()


def applied():
    loop = re.search(r"^for name in (.*?); do$", SCRIPT, re.M | re.S).group(1)
    return loop.replace("\\\n", " ").split()


class EnginefixPatches(unittest.TestCase):
    def test_every_patch_is_applied(self):
        present = {p.stem for module in ("ntdll", "winecoreaudio")
                   for p in (ROOT / "engine/patches").glob(f"winecx-{module}-*.patch")}
        self.assertEqual(set(applied()), present)

    def test_follow_default_sits_on_the_spatialmixer(self):
        names = applied()
        self.assertLess(names.index("winecx-winecoreaudio-spatialmixer"),
                        names.index("winecx-winecoreaudio-follow-default"))

    def test_home_theater_sits_on_both(self):
        names = applied()
        self.assertLess(names.index("winecx-winecoreaudio-follow-default"),
                        names.index("winecx-winecoreaudio-home-theater-71"))


if __name__ == "__main__":
    unittest.main()
