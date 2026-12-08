"""scripts/messlauf-vergleich.py puts two groups of measuring runs side by side and names a difference only where
it is larger than the spread inside the groups. Fixed lines in the shape Nightforge writes them
(Sources/Nightforge/PlayMeasure.swift); nothing here reads this Mac's folders."""
import contextlib
import importlib.util
import io
import pathlib
import tempfile
import unittest

ROOT = pathlib.Path(__file__).resolve().parent.parent
spec = importlib.util.spec_from_file_location("messlauf_vergleich", ROOT / "scripts/messlauf-vergleich.py")
vergleich = importlib.util.module_from_spec(spec)
spec.loader.exec_module(vergleich)

GAME = "Example: Game"
SWIFT_LINE = ("Play measure of Example: Game: 2026-12-08T20:10:29Z, way dxmt, nightforge 0.3.5, engine winecx@4.7.3+graphics@11.18-dxmt0.80-17, "
              "limit 60 FPS, refresh 120 Hz, MetalFX off, frames 2401 over 40 s after 60 s lead-in, avg 60.0, low1 60.0, target 16.67 ms, late 0.0 %, "
              "longest 16.7 ms, gpu 6.5 ms, gfx 1474 MB, proc 5219 MB, thermal nominal/fair, lowpower off/off, power mains/mains, adapter 96 W/96 W, "
              "mode automatic, pressure normal/normal")


def line(avg=60.0, low1=48.0, late=1.0, longest=80.0, gpu=6.5, gfx=1474, proc=5219, way="dxmt", frames=2400, game=GAME,
         thermal="nominal/nominal", power="mains/mains", lowpower="off/off", pressure="normal/normal", limit="60 FPS", mode="automatic", prefix=""):
    return (f"{prefix}Play measure of {game}: 2026-12-08T20:10:29Z, way {way}, nightforge 0.3.5, engine winecx@4.7.3, limit {limit}, refresh 120 Hz, "
            f"MetalFX off, frames {frames} over 40 s after 60 s lead-in, avg {avg:.1f}, low1 {low1:.1f}, target 16.67 ms, late {late:.1f} %, "
            f"longest {longest:.1f} ms, gpu {gpu:.1f} ms, gfx {gfx} MB, proc {proc} MB, thermal {thermal}, lowpower {lowpower}, power {power}, "
            f"adapter 96 W/96 W, mode {mode}, pressure {pressure}")


def runs(*lines):
    return [vergleich.parse_run(text) for text in lines]


def row(result, key):
    return next(item for item in result["rows"] if item["key"] == key)


class ParseTests(unittest.TestCase):
    def test_the_line_the_app_writes_is_read_whole(self):
        run = vergleich.parse_run(SWIFT_LINE)
        self.assertEqual((run["game"], run["at"], run["way"], run["nightforge"]), (GAME, "2026-12-08T20:10:29Z", "dxmt", "0.3.5"))
        self.assertEqual((run["limit"], run["refresh"], run["metalfx"], run["frames"], run["seconds"]), ("60 FPS", "120 Hz", "off", 2401, 40))
        self.assertEqual((run["avg"], run["low1"], run["target"], run["late"], run["longest"], run["gpu"], run["gfx"], run["proc"]),
                         (60.0, 60.0, 16.67, 0.0, 16.7, 6.5, 1474, 5219))
        self.assertEqual((run["thermal"], run["lowpower"], run["power"], run["adapter"], run["mode"], run["pressure"]),
                         (("nominal", "fair"), ("off", "off"), ("mains", "mains"), ("96 W", "96 W"), "automatic", ("normal", "normal")))
        self.assertEqual(run["engine"], "winecx@4.7.3+graphics@11.18-dxmt0.80-17")

    def test_a_line_in_the_log_with_its_prefix_and_other_lines_around_it(self):
        with tempfile.TemporaryDirectory() as folder:
            log = pathlib.Path(folder) / "wine.log"
            log.write_text("info:  [nightforge] Start of X: dxmt on winecx@4.7.3\n" + line(prefix="info:  [nightforge] ") + "\nwine[1:2] metal-HUD: 1,2,3\n"
                           + SWIFT_LINE + "\nPlay measure of broken\n", encoding="utf-8")
            found = vergleich.read_runs([log])
        self.assertEqual([run["avg"] for run in found], [60.0, 60.0])

    def test_unknown_states_and_missing_fields(self):
        run = vergleich.parse_run("Play measure of G: 2026-12-08T20:10:29Z, nightforge 0.3.5, no frames, thermal ?/fair")
        self.assertTrue(run["noFrames"])
        self.assertEqual(run["thermal"], (None, "fair"))
        self.assertNotIn("avg", run)
        self.assertIsNone(vergleich.parse_run("Play measure of G: no time"))

    def test_a_game_with_a_cheat_protection_has_what_ps_says(self):
        run = vergleich.parse_run("Play measure of G: 2026-12-08T20:10:29Z, way dxmt, nightforge 0.3.5, outside only, ps samples 40, cpu avg 310 %, "
                                  "cpu peak 480 %, rss peak 6800 MB, thermal nominal/nominal")
        self.assertTrue(run["outside"])
        self.assertEqual((run["ps_samples"], run["cpu_avg"], run["cpu_peak"], run["rss_peak"]), (40, 310, 480, 6800))
        self.assertNotIn("avg", run)


class VerdictTests(unittest.TestCase):
    def test_a_difference_larger_than_the_spread_is_named(self):
        a = runs(line(avg=60.0), line(avg=59.8), line(avg=60.1))
        b = runs(line(avg=45.0), line(avg=44.5), line(avg=45.6))
        result = vergleich.compare(a, b)
        fps = row(result, "avg")
        self.assertEqual((fps["a"]["median"], fps["b"]["median"], fps["kind"]), (60.0, 45.0, "real"))
        self.assertEqual(fps["text"], "B schlechter (niedriger)")
        self.assertEqual(row(result, "late")["text"], "innerhalb der Streuung")

    def test_better_and_worse_follow_the_figure(self):
        a = runs(line(late=4.0, gpu=9.0), line(late=4.2, gpu=9.2), line(late=3.9, gpu=9.1))
        b = runs(line(late=1.0, gpu=6.0), line(late=1.1, gpu=6.1), line(late=0.9, gpu=6.2))
        result = vergleich.compare(a, b)
        self.assertEqual(row(result, "late")["text"], "B besser (niedriger)")
        self.assertEqual(row(result, "gpu")["text"], "B besser (niedriger)")

    def test_a_difference_inside_the_spread_is_not_named(self):
        a = runs(line(avg=58.0), line(avg=60.0), line(avg=62.0))
        b = runs(line(avg=61.0), line(avg=63.0), line(avg=59.5))
        fps = row(vergleich.compare(a, b), "avg")
        self.assertEqual((fps["kind"], fps["text"]), ("within", "innerhalb der Streuung"))

    def test_the_middle_run_counts_not_the_mean(self):
        a = runs(line(avg=50.0), line(avg=60.0), line(avg=61.0))
        b = runs(line(avg=60.0), line(avg=60.5), line(avg=75.0))
        fps = row(vergleich.compare(a, b), "avg")
        self.assertEqual((fps["a"]["median"], fps["b"]["median"]), (60.0, 60.5))
        self.assertEqual(fps["kind"], "within")

    def test_the_rounding_of_the_last_digit_is_no_difference(self):
        a = runs(line(avg=60.0), line(avg=60.0), line(avg=60.0))
        b = runs(line(avg=60.1), line(avg=60.1), line(avg=60.1))
        self.assertEqual(row(vergleich.compare(a, b), "avg")["kind"], "within")
        c = runs(line(avg=60.3), line(avg=60.3), line(avg=60.3))
        self.assertEqual(row(vergleich.compare(a, c), "avg")["kind"], "real")

    def test_fewer_than_three_runs_get_no_verdict(self):
        result = vergleich.compare(runs(line(avg=60.0), line(avg=60.0)), runs(line(avg=30.0), line(avg=30.0), line(avg=30.0)))
        fps = row(result, "avg")
        self.assertEqual(fps["kind"], "none")
        self.assertIn("weniger als 3 Läufe", fps["text"])
        self.assertTrue(any("nur 2 Lauf" in note for note in result["notes"]))

    def test_a_figure_one_group_lacks_is_not_compared(self):
        a = runs(*[SWIFT_LINE] * 3)
        b = runs(*[vergleich_line for vergleich_line in [
            "Play measure of Example: Game: 2026-12-08T20:10:29Z, way dxmt, nightforge 0.3.5, frames 2400 over 40 s after 60 s lead-in, avg 50.0, low1 40.0, longest 60.0 ms"] * 3])
        gpu = row(vergleich.compare(a, b), "gpu")
        self.assertEqual((gpu["kind"], gpu["text"]), ("none", "nicht in beiden Gruppen gemessen"))


class ConditionTests(unittest.TestCase):
    def test_exactly_one_difference_is_named(self):
        a = runs(*[line(way="dxmt")] * 3)
        b = runs(*[line(way="d3dmetal")] * 3)
        result = vergleich.compare(a, b)
        self.assertEqual(result["between"], [("Weg", "dxmt", "d3dmetal")])
        self.assertFalse(any("Mehr als eine" in note for note in result["notes"]))

    def test_two_differences_are_a_warning(self):
        result = vergleich.compare(runs(*[line(way="dxmt", limit="60 FPS")] * 3), runs(*[line(way="d3dmetal", limit="none")] * 3))
        self.assertEqual(len(result["between"]), 2)
        self.assertTrue(any("Mehr als eine Bedingung" in note for note in result["notes"]))

    def test_the_energy_mode_is_named_in_the_apps_words(self):
        result = vergleich.compare(runs(*[line(mode="automatic")] * 3), runs(*[line(mode="high-power")] * 3))
        self.assertEqual(result["between"], [("Energiemodus", "Automatisch", "Hohe Leistung")])

    def test_a_group_with_mixed_conditions(self):
        result = vergleich.compare(runs(line(way="dxmt"), line(way="d3dmetal"), line(way="dxmt")), runs(*[line()] * 3))
        self.assertTrue(any("Gruppe A: Weg uneinheitlich" in note for note in result["notes"]))

    def test_nothing_differs(self):
        result = vergleich.compare(runs(*[line()] * 3), runs(*[line()] * 3))
        self.assertEqual(result["between"], [])
        self.assertTrue(any("Keine Bedingung unterscheidet sich" in note for note in result["notes"]))

    def test_what_spoils_a_run(self):
        a = runs(line(power="battery/battery"), line(lowpower="on/on"), line(thermal="fair/serious"))
        notes = vergleich.compare(a, runs(*[line(pressure="normal/warning", frames=1500)] * 2 + [line(frames=2400)]))["notes"]
        text = "\n".join(notes)
        for expected in ("Gruppe A: ein Lauf auf Akku", "Gruppe A: ein Lauf im Stromsparmodus", "Wärmezustand „serious“",
                         "begannen auf einem schon warmen Mac", "Speicherdruck über „normal“", "unterschiedlich lang (1500 bis 2400 Frames)"):
            self.assertIn(expected, text)

    def test_the_states_at_start_and_end(self):
        result = vergleich.compare(runs(line(thermal="nominal/fair"), line(thermal="nominal/fair"), line(thermal="nominal/nominal")), runs(*[line()] * 3))
        self.assertEqual(dict((label, a) for label, a, _ in result["states"])["Wärmezustand Anfang → Ende"], "nominal → fair ×2, nominal → nominal")


class OutputTests(unittest.TestCase):
    def setUp(self):
        self.a = runs(line(avg=60.0), line(avg=59.8), line(avg=60.1))
        self.b = runs(line(avg=45.0, way="d3dmetal"), line(avg=44.5, way="d3dmetal"), line(avg=45.6, way="d3dmetal"))
        self.result = vergleich.compare(self.a, self.b)

    def test_the_terminal_table(self):
        text = vergleich.terminal(self.result, GAME, "DXMT", "D3DMetal")
        self.assertIn("Example: Game: DXMT (3 Läufe) gegen D3DMetal (3 Läufe)", text)
        self.assertRegex(text, r"Ø FPS +60,0 +0,3 +45,0 +1,1 +-15,0 +B schlechter \(niedriger\)")
        self.assertIn("Bedingungen, die sich unterscheiden: Weg: dxmt → d3dmetal", text)
        self.assertIn("Wärmezustand Anfang → Ende: nominal → nominal ×3 | nominal → nominal ×3", text)

    def test_the_markdown(self):
        text = vergleich.markdown(self.result, GAME, "DXMT", "D3DMetal")
        self.assertIn("| Messwert | DXMT: Median | Streuung | D3DMetal: Median | Streuung | Unterschied | Urteil |", text)
        self.assertIn("| Ø FPS | 60,0 | 0,3 | 45,0 | 1,1 | -15,0 | B schlechter (niedriger) |", text)
        self.assertIn("**Bedingungen, die sich unterscheiden:** Weg: dxmt → d3dmetal", text)

    def test_nothing_in_it_names_a_path_or_an_account(self):
        text = vergleich.terminal(self.result, GAME, "A", "B") + vergleich.markdown(self.result, GAME, "A", "B")
        self.assertNotIn("/Users", text)
        self.assertNotIn(str(ROOT), text)


class CommandTests(unittest.TestCase):
    def run_main(self, argv):
        out, err = io.StringIO(), io.StringIO()
        with contextlib.redirect_stdout(out), contextlib.redirect_stderr(err):
            code = vergleich.main(argv)
        return code, out.getvalue(), err.getvalue()

    def files(self, folder, a, b):
        first, second = pathlib.Path(folder) / "a.log", pathlib.Path(folder) / "b.log"
        first.write_text("\n".join(a) + "\n", encoding="utf-8")
        second.write_text("\n".join(b) + "\n", encoding="utf-8")
        return str(first), str(second)

    def test_two_files_a_table_and_a_markdown_file(self):
        with tempfile.TemporaryDirectory() as folder:
            first, second = self.files(folder, [line(avg=60.0), line(avg=59.9), line(avg=60.1)], [line(avg=50.0), line(avg=50.2), line(avg=49.9)])
            target = pathlib.Path(folder) / "vergleich.md"
            code, out, err = self.run_main(["--a", first, "--b", second, "--label-a", "frei", "--label-b", "Limit 60", "--markdown", str(target)])
            self.assertEqual((code, err), (0, ""))
            self.assertIn("frei (3 Läufe) gegen Limit 60 (3 Läufe)", out)
            self.assertIn("| Ø FPS | 60,0 |", target.read_text(encoding="utf-8"))
            self.assertNotIn(folder, out + target.read_text(encoding="utf-8"))

    def test_markdown_to_the_screen(self):
        with tempfile.TemporaryDirectory() as folder:
            first, second = self.files(folder, [line()] * 3, [line()] * 3)
            code, out, _ = self.run_main(["--a", first, "--b", second, "--markdown", "-"])
            self.assertEqual(code, 0)
            self.assertTrue(out.startswith("## Messlauf-Vergleich: Example: Game"))

    def test_several_games_need_a_choice(self):
        with tempfile.TemporaryDirectory() as folder:
            first, second = self.files(folder, [line(), line(game="Other")], [line()] * 3)
            code, _, err = self.run_main(["--a", first, "--b", second])
            self.assertEqual(code, 2)
            self.assertIn("--game", err)
            code, out, _ = self.run_main(["--a", first, "--b", second, "--game", GAME])
            self.assertEqual(code, 0)
            self.assertIn("(1 Läufe) gegen B (3 Läufe)", out)

    def test_no_runs_is_an_error_and_a_missing_file_too(self):
        with tempfile.TemporaryDirectory() as folder:
            first, second = self.files(folder, ["nothing"], [line()])
            code, _, err = self.run_main(["--a", first, "--b", second])
            self.assertEqual(code, 2)
            self.assertIn("Keine Läufe gefunden", err)
            code, _, err = self.run_main(["--a", str(pathlib.Path(folder) / "none.log"), "--b", second])
            self.assertEqual(code, 2)
            self.assertNotIn(folder, err)


if __name__ == "__main__":
    unittest.main()
