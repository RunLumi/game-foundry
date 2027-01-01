"""Store API clients must close credential files deterministically with UTF-8 encoding."""
from __future__ import annotations

import json
import os
import sys
import types
import unittest
from pathlib import Path
from unittest import mock

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools" / "store_catalog"))

try:
    import jwt  # noqa: F401
except ImportError:
    sys.modules["jwt"] = types.ModuleType("jwt")

import asc_client  # noqa: E402
import play_client  # noqa: E402


class _FakeResponse:
    def __init__(self, payload: bytes) -> None:
        self._payload = payload

    def read(self) -> bytes:
        return self._payload

    def __enter__(self):
        return self

    def __exit__(self, *_args) -> bool:
        return False


class StoreClientCredentialFileTests(unittest.TestCase):
    def test_play_client_token_closes_service_account_file(self) -> None:
        sa_json = json.dumps({"client_email": "bot@example.invalid", "private_key": "fake-key"})
        m_open = mock.mock_open(read_data=sa_json)
        orig_token = dict(play_client._token)
        play_client._token.clear()
        try:
            with mock.patch.dict(os.environ, {"GOOGLE_PLAY_SA": "/tmp/sa.json"}), \
                    mock.patch("builtins.open", m_open), \
                    mock.patch.object(play_client.jwt, "encode", create=True, return_value="jwt-tok"), \
                    mock.patch.object(
                        play_client.urllib.request,
                        "urlopen",
                        return_value=_FakeResponse(json.dumps({"access_token": "tok", "expires_in": 3600}).encode()),
                    ):
                self.assertEqual(play_client.token(), "tok")
        finally:
            play_client._token.clear()
            play_client._token.update(orig_token)
        m_open.assert_called_once_with("/tmp/sa.json", encoding="utf-8")
        m_open().__exit__.assert_called_once()

    def test_asc_client_token_closes_key_file(self) -> None:
        m_open = mock.mock_open(read_data="FAKE-KEY")
        env = {"ASC_KEY_PATH": "/tmp/key.p8", "ASC_ISSUER_ID": "issuer", "ASC_KEY_ID": "kid"}
        with mock.patch.dict(os.environ, env), \
                mock.patch("builtins.open", m_open), \
                mock.patch.object(asc_client.jwt, "encode", create=True, return_value="asc-tok"):
            self.assertEqual(asc_client._token(), "asc-tok")
        m_open.assert_called_once_with("/tmp/key.p8", encoding="utf-8")
        m_open().__exit__.assert_called_once()


if __name__ == "__main__":
    unittest.main()
