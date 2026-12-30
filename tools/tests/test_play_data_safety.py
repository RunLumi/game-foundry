"""The Data safety file must say exactly what docs/TELEMETRY.md says, and nothing more."""
from __future__ import annotations

import csv
import io
import sys
import unittest
from pathlib import Path
from unittest import mock

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools" / "store_catalog"))

import play_data_safety as ds  # noqa: E402

COLLECTED = {"PSL_APPROX_LOCATION", "PSL_USER_INTERACTION", "PSL_DEVICE_ID"}


def answers() -> dict[tuple[str, str], str]:
    rows = list(csv.reader(io.StringIO(ds.build_csv())))
    return {(r[0], r[1]): r[2] for r in rows[1:] if r[2]}


class DataSafetyTest(unittest.TestCase):
    def test_only_the_three_policy_types_are_declared(self):
        declared = {r for (q, r), v in answers().items() if q.startswith("PSL_DATA_TYPES_") and v == "true"}
        self.assertEqual(declared, COLLECTED)
        used = {q.split(":")[1] for q, _ in answers() if q.startswith("PSL_DATA_USAGE_RESPONSES:")}
        self.assertEqual(used, COLLECTED)

    def test_each_type_is_collected_optional_kept_and_for_analytics_only(self):
        got = answers()
        for kind in COLLECTED:
            base = f"PSL_DATA_USAGE_RESPONSES:{kind}:"
            mine = {(q[len(base):], r): v for (q, r), v in got.items() if q.startswith(base)}
            self.assertEqual(mine, {
                ("PSL_DATA_USAGE_COLLECTION_AND_SHARING", "PSL_DATA_USAGE_ONLY_COLLECTED"): "true",
                ("PSL_DATA_USAGE_EPHEMERAL", ""): "false",
                ("DATA_USAGE_USER_CONTROL", "PSL_DATA_USAGE_USER_CONTROL_OPTIONAL"): "true",
                ("DATA_USAGE_COLLECTION_PURPOSE", "PSL_ANALYTICS"): "true",
            })

    def test_general_answers(self):
        general = {k: v for k, v in answers().items()
                   if not k[0].startswith(("PSL_DATA_USAGE_RESPONSES:", "PSL_DATA_TYPES_"))}
        self.assertEqual(general, {
            ("PSL_DATA_COLLECTION_COLLECTS_PERSONAL_DATA", ""): "true",
            ("PSL_DATA_COLLECTION_ENCRYPTED_IN_TRANSIT", ""): "true",
            ("PSL_SUPPORTED_ACCOUNT_CREATION_METHODS", "PSL_ACM_NONE"): "true",
            ("PSL_HAS_OUTSIDE_APP_ACCOUNTS", ""): "false",
            ("PSL_SUPPORT_DATA_DELETION_BY_USER", "DATA_DELETION_NO_AUTO_DELETED"): "true",
        })

    def test_unknown_question_is_refused(self):
        with mock.patch.dict(ds.GENERAL, {("PSL_NOT_A_QUESTION", ""): "true"}):
            with self.assertRaises(ValueError):
                ds.build_csv()

    def test_nothing_is_sent_without_the_flag(self):
        with mock.patch.object(ds, "send") as send:
            self.assertEqual(ds.main(["pyramid-table"]), 0)
            send.assert_not_called()

    def test_mosselora_is_refused(self):
        with mock.patch.object(ds, "send") as send:
            with self.assertRaises(SystemExit):
                ds.main(["--send", "evergrove"])
            send.assert_not_called()


if __name__ == "__main__":
    unittest.main()
