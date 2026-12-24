"""No real account number in the repo: it is public, and a Steam number leads to its owner's profile.

Lines copied from a real log into a test brought one along (audit of 24.12.2026). Invented numbers are the ones below:
a Steam account number of 2,000,000,000 or more (Steam hasn't got that far), or one no player has.
"""
import re
import subprocess
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
FIRST = 76561197960265728  # what Steam adds to an account number for its 64-bit ID
INVENTED = {12345, 123456, 12345678}


def invented(account: int) -> bool:
    return account < 100 or account >= 2_000_000_000 or account in INVENTED


def accounts(text: str) -> list[int]:
    found = [int(number) - FIRST for number in re.findall(r"(?<!\d)7656119\d{10}(?!\d)", text)]
    found += [int(number) for number in re.findall(r"\[U:1:(\d+)\]", text)]
    found += [int(number) for number in re.findall(r"(?i)\buserdata[/\\]+(\d{4,})", text)]
    return found


class NoAccountNumbers(unittest.TestCase):
    def test_the_repo_names_only_invented_ones(self):
        files = subprocess.run(["git", "ls-files", "-z"], cwd=ROOT, capture_output=True, check=True).stdout.decode().split("\0")
        wrong = []
        for name in filter(None, files):
            try:
                text = (ROOT / name).read_text(encoding="utf-8")
            except (UnicodeDecodeError, OSError):
                continue
            # The number itself isn't printed: a CI log is public too.
            wrong += [name for account in accounts(text) if not invented(account)]
        self.assertEqual(sorted(set(wrong)), [], "a Steam account number that could be someone's")

    def test_a_real_one_would_be_found(self):
        for text in (f"SteamID {FIRST + 150_000_001}", "[U:1:150000001]", "Steam/userdata/150000001/7/remote", r"userdata\\150000001"):
            self.assertFalse(all(map(invented, accounts(text))) and accounts(text), text)


if __name__ == "__main__":
    unittest.main()
