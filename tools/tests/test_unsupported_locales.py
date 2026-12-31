"""The store tools remove Vietnamese listings and touch nothing else."""
import sys
import unittest
from pathlib import Path
from unittest import mock

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "store_catalog"))
import asc_client  # noqa: E402
import play_client  # noqa: E402
import unsupported_locales as ul  # noqa: E402


def loc(id_, locale):
    return {"id": id_, "attributes": {"locale": locale}}


APPLE = {
    "/v1/apps/1/appStoreVersions": [{"id": "live", "attributes": {"appStoreState": "READY_FOR_SALE"}},
                                    {"id": "wait", "attributes": {"appStoreState": "WAITING_FOR_REVIEW"}},
                                    {"id": "new", "attributes": {"appStoreState": "PREPARE_FOR_SUBMISSION"}}],
    "/v1/apps/1/appInfos": [{"id": "ilive", "attributes": {"state": "READY_FOR_DISTRIBUTION"}},
                            {"id": "inew", "attributes": {"state": "PREPARE_FOR_SUBMISSION"}}],
    "/v1/appStoreVersions/new/appStoreVersionLocalizations?limit=200": [loc("a", "vi"), loc("b", "en-US")],
    "/v1/appInfos/inew/appInfoLocalizations?limit=200": [loc("c", "vi"), loc("d", "fr-FR")],
}


class UnsupportedLocalesTests(unittest.TestCase):
    def run_apple(self, apply):
        with mock.patch.object(asc_client, "get", lambda path: {"data": APPLE[path]}), \
                mock.patch.object(asc_client, "request") as request:
            found = ul.apple("1", apply)
        return found, [c.args for c in request.call_args_list]

    def test_apple_removes_only_vietnamese_from_editable_records(self):
        found, calls = self.run_apple(True)
        self.assertEqual(len(found), 2)
        self.assertEqual(calls, [("DELETE", "/v1/appStoreVersionLocalizations/a"),
                                 ("DELETE", "/v1/appInfoLocalizations/c")])

    def test_apple_dry_run_deletes_nothing(self):
        found, calls = self.run_apple(False)
        self.assertEqual((len(found), calls), (2, []))

    def run_play(self, languages, apply=True):
        def call(method, url, body=None, **_):
            if url.endswith("/edits"):
                return {"id": "E"}
            return {"listings": [{"language": l} for l in languages]} if method == "GET" else {}
        with mock.patch.object(play_client, "call", side_effect=call) as fake:
            found = ul.play("com.x", apply)
        return found, [(c.args[0], c.args[1].split("/edits/")[1]) for c in fake.call_args_list[1:]]

    def test_play_removes_vietnamese_and_commits(self):
        found, calls = self.run_play(["en-US", "vi", "fr-FR"])
        self.assertEqual(found, ["vi"])
        self.assertEqual(calls, [("GET", "E/listings"), ("DELETE", "E/listings/vi"), ("POST", "E:commit")])

    def test_play_discards_the_edit_when_there_is_nothing_to_do_or_on_a_dry_run(self):
        for languages, apply in ((["en-US"], True), (["en-US", "vi"], False)):
            _, calls = self.run_play(languages, apply)
            self.assertEqual(calls, [("GET", "E/listings"), ("DELETE", "E")])


if __name__ == "__main__":
    unittest.main()
