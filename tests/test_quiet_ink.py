"""Theme.muted is a style that asks where it is drawn, lighter in a dialog. A text inside another one takes a plain colour
(Theme.mutedColor, Theme.dialogMuted or Theme.muted.color(dialog:)). A field on glass draws its prompt with `quietPrompt`:
macOS gives its own the colour of what's typed. And `.secondary` stays macOS's: on 24.12.2026 a dialog with one of its own had
nearly white dividers."""
import pathlib
import unittest

ROOT = pathlib.Path(__file__).resolve().parent.parent
SOURCES = sorted((ROOT / "Sources/Nightforge").glob("*.swift"))
STYLE = r"foreground(?:Style|Color)\(Theme\.muted(?!Color)(?!\.color\()"


class QuietInkTests(unittest.TestCase):
    def lines(self):
        for source in SOURCES:
            for number, line in enumerate(source.read_text().splitlines(), 1):
                yield f"{source.name}:{number}", line.split(" //", 1)[0]

    def test_glass_fields_draw_their_prompt_themselves(self):
        for name in ("Glass.swift", "LibraryGrid.swift"):
            source = (ROOT / "Sources/Nightforge" / name).read_text()
            for field in source.split('TextField("", text:')[1:]:
                self.assertIn(".quietPrompt(", field[:260], name)
                self.assertNotIn("prompt: Text(", field[:260], name)

    def test_no_text_inside_another_draws_with_it(self):
        for place, line in self.lines():
            self.assertNotRegex(line, r"\\\(Text\(.*" + STYLE, place)
            self.assertNotRegex(line, STYLE + r"[^+]*\+ *Text\(|\+ *Text\(.*" + STYLE, place)

    def test_quiet_words_in_dialogs_use_it(self):
        for place, line in self.lines():
            self.assertNotRegex(line, r"foregroundStyle\([^)]*\.secondary\)", place)

    def test_a_dialog_gives_secondary_no_colour_of_its_own(self):
        glass = (ROOT / "Sources/Nightforge/Glass.swift").read_text()
        body = glass[glass.index("func glassDialogBackground()"):]
        self.assertRegex(body[:600], r"\n        foregroundStyle\(Theme\.ink\)\n")


if __name__ == "__main__":
    unittest.main()
