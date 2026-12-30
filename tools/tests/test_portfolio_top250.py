import csv
import re
import unittest
from collections import Counter
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
TOP_250_CSV = ROOT / "docs" / "portfolio" / "top-250.csv"
TOP_250_MD = ROOT / "docs" / "portfolio" / "top-250.md"
SNAPSHOT_CSV = ROOT / "docs" / "portfolio" / "launch-snapshot-2026-12-23.csv"
IDEA_REGISTRY = ROOT / "docs" / "ideas" / "idea-registry.csv"


class PortfolioTop250Tests(unittest.TestCase):
    def _load_csv(self, path: Path) -> list[dict]:
        with path.open(encoding="utf-8", newline="") as fh:
            return list(csv.DictReader(fh))

    def test_top_250_ranks_families_and_formats(self):
        rows = self._load_csv(TOP_250_CSV)
        self.assertEqual(len(rows), 250)
        ranks = [int(r["rank"]) for r in rows]
        self.assertEqual(sorted(ranks), list(range(1, 251)))
        self.assertEqual(Counter(r["family"] for r in rows), {
            "Word / logic": 100,
            "Card / board / dice": 100,
            "Other": 50,
        })
        self.assertEqual(Counter(r["proposed_format"] for r in rows), {
            "New concept": 203,
            "Suite candidate": 27,
            "Existing game mode": 20,
        })
        # Required fields must never be blank
        for r in rows:
            for field in ("game", "family", "proposed_format", "source"):
                self.assertTrue(r[field].strip(), f"rank {r['rank']} missing {field}")
        game_counts = Counter(r["game"].strip().casefold() for r in rows)
        dups = {name: n for name, n in game_counts.items() if n > 1}
        self.assertEqual(dups, {}, f"duplicate game names in top-250.csv: {dups}")
        # Ensure markdown summary matches CSV format counts
        md = TOP_250_MD.read_text(encoding="utf-8")
        self.assertIn("203 new concepts", md)
        self.assertIn("27 possible suite activities", md)
        self.assertIn("20 proposed modes", md)

    def test_top_250_references_valid_games_snapshot_and_registry(self):
        rows = self._load_csv(TOP_250_CSV)
        snap_rows = self._load_csv(SNAPSHOT_CSV)
        gf_snap = [r for r in snap_rows if r["scope"] == "Game Foundry"]
        self.assertEqual(len(gf_snap), 14)
        self.assertEqual(sum(int(r["free_2w"]) for r in gf_snap), 93)
        snap_map = {r["project"]: int(r["free_2w"]) for r in gf_snap}

        reg_ids = {r.get("id", "").strip() for r in self._load_csv(IDEA_REGISTRY)}

        for r in rows:
            cp = r["compare_project"].strip()
            if cp:
                self.assertTrue((ROOT / "games" / cp).is_dir(), f"rank {r['rank']}: missing games/{cp}")
            dl = r["comparison_project_2w_downloads"].strip()
            if dl:
                self.assertIn(cp, snap_map, f"rank {r['rank']}: {cp} absent from launch snapshot")
                self.assertEqual(int(dl), snap_map[cp], f"rank {r['rank']}: download mismatch for {cp}")
            src = r["source"].strip()
            if re.fullmatch(r"IR-\d+", src):
                self.assertIn(src, reg_ids, f"rank {r['rank']}: unknown registry id {src}")

    def test_idea_registry_ids_unique_and_required_fields_present(self):
        rows = self._load_csv(IDEA_REGISTRY)
        self.assertGreaterEqual(len(rows), 610)
        id_counts = Counter(r["id"].strip() for r in rows)
        dup_ids = {rid: n for rid, n in id_counts.items() if n > 1}
        self.assertEqual(dup_ids, {}, f"duplicate IDs in idea-registry.csv: {dup_ids}")
        optional = {"related_existing_entries"}
        for idx, r in enumerate(rows, start=2):
            self.assertRegex(r["id"].strip(), r"^IR-\d+$", f"line {idx}: invalid id {r['id']!r}")
            for field, val in r.items():
                if field not in optional:
                    self.assertTrue((val or "").strip(), f"line {idx} ({r['id']}): blank {field}")

    def test_candidates_csv_ids_keywords_and_required_fields(self):
        rows = self._load_csv(ROOT / "docs/ideas/candidates.csv")
        self.assertGreaterEqual(len(rows), 113)
        id_counts = Counter(r["id"].strip() for r in rows)
        dup_ids = {rid: n for rid, n in id_counts.items() if n > 1}
        self.assertEqual(dup_ids, {}, f"duplicate IDs in candidates.csv: {dup_ids}")
        kw_counts = Counter(r["primary_search_keyword"].strip().casefold() for r in rows)
        dup_kws = {kw: n for kw, n in kw_counts.items() if n > 1}
        self.assertEqual(dup_kws, {}, f"duplicate primary keywords in candidates.csv: {dup_kws}")
        required = ("id", "family", "primary_search_keyword", "mechanic", "research_queue", "research_status")
        for idx, r in enumerate(rows, start=2):
            self.assertRegex(r["id"].strip(), r"^GF-\d+$", f"line {idx}: invalid id {r['id']!r}")
            for field in required:
                self.assertTrue((r[field] or "").strip(), f"line {idx} ({r['id']}): blank {field}")

    def test_launch_snapshot_csv_is_valid(self):
        rows = self._load_csv(ROOT / "docs/portfolio/launch-snapshot-2026-12-23.csv")
        self.assertGreaterEqual(len(rows), 16)
        projects = [r["project"].strip() for r in rows]
        self.assertEqual(len(projects), len(set(projects)), "duplicate project in launch snapshot")
        allowed_scopes = {"Game Foundry", "App Foundry", "Separate project"}
        for idx, r in enumerate(rows, start=2):
            proj = r["project"].strip()
            scope = r["scope"].strip()
            self.assertIn(scope, allowed_scopes, f"line {idx} ({proj}): unexpected scope {scope!r}")
            self.assertGreaterEqual(int(r["free_2w"]), 0, f"line {idx} ({proj}): negative free_2w")
            self.assertGreaterEqual(int(r["photo"]), 1, f"line {idx} ({proj}): invalid photo index")
            if scope == "Game Foundry":
                self.assertTrue((ROOT / "games" / proj).is_dir(), f"line {idx}: missing games/{proj}")


if __name__ == "__main__":
    unittest.main()
