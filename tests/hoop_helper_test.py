#!/usr/bin/env python3
"""Unit tests for HoopLens helper (config safety, ESPN parsing, live merge, HTTPS checks)."""

from __future__ import annotations

import http.server
import json
import os
import socketserver
import ssl
import stat
import subprocess
import sys
import tempfile
import threading
import unittest

HELPER_DIR = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "helpers"))
sys.path.insert(0, HELPER_DIR)
import hoop_helper  # noqa: E402


def _make_self_signed_cert(tmp_dir: str) -> tuple[str, str]:
    cert = os.path.join(tmp_dir, "cert.pem")
    key = os.path.join(tmp_dir, "key.pem")
    subprocess.check_call(
        [
            "openssl", "req", "-x509", "-newkey", "rsa:2048",
            "-keyout", key, "-out", cert,
            "-days", "1", "-nodes",
            "-subj", "/CN=127.0.0.1",
            "-addext", "subjectAltName=IP:127.0.0.1",
        ],
        stdout=subprocess.DEVNULL,
        stderr=subprocess.DEVNULL,
    )
    return cert, key


class HoopHelperTests(unittest.TestCase):
    def setUp(self) -> None:
        self._tmp = tempfile.TemporaryDirectory()
        self._orig_cfg = os.environ.get("XDG_CONFIG_HOME")
        self._orig_cache = os.environ.get("XDG_CACHE_HOME")
        os.environ["XDG_CONFIG_HOME"] = os.path.join(self._tmp.name, "cfg")
        os.environ["XDG_CACHE_HOME"] = os.path.join(self._tmp.name, "cache")

    def tearDown(self) -> None:
        if self._orig_cfg is None:
            os.environ.pop("XDG_CONFIG_HOME", None)
        else:
            os.environ["XDG_CONFIG_HOME"] = self._orig_cfg
        if self._orig_cache is None:
            os.environ.pop("XDG_CACHE_HOME", None)
        else:
            os.environ["XDG_CACHE_HOME"] = self._orig_cache
        self._tmp.cleanup()

    def test_config_validation_permissions_and_bounds(self) -> None:
        saved = hoop_helper.save_config(
            ["lal", "SA", "INVALID", "gs", "NY", "bos", "den", "okc", "mia", "phi", "dal"],
            ["prime", "peacock", "bad_service", "youtube_tv"],
        )
        # Max 8 valid teams, normalized canonical codes, invalid dropped.
        self.assertEqual(saved["teams"], ["LAL", "SAS", "GSW", "NYK", "BOS", "DEN", "OKC", "MIA"])
        self.assertEqual(saved["myServices"], ["prime", "peacock", "youtube_tv"])

        cfg_file = hoop_helper._config_path()
        mode = stat.S_IMODE(os.stat(cfg_file).st_mode)
        self.assertEqual(mode, 0o600)

        loaded = hoop_helper.load_config()
        self.assertEqual(loaded, saved)

    def test_refuses_non_https_and_untrusted_hosts(self) -> None:
        with self.assertRaises(ValueError):
            hoop_helper.fetch_espn_json("http://site.api.espn.com/apis/site/v2/sports/basketball/nba/scoreboard")
        with self.assertRaises(ValueError):
            hoop_helper.fetch_espn_json("https://evil.example.com/scoreboard")

    def test_snapshot_live_merge_dedup_and_broadcasts(self) -> None:
        cert, key = _make_self_signed_cert(self._tmp.name)

        now = int(__import__("time").time())
        future_iso = __import__("datetime").datetime.fromtimestamp(
            now + 7200, tz=__import__("datetime").timezone.utc
        ).strftime("%Y-%m-%dT%H:%MZ")
        past_iso = __import__("datetime").datetime.fromtimestamp(
            now - 86400, tz=__import__("datetime").timezone.utc
        ).strftime("%Y-%m-%dT%H:%MZ")

        scoreboard_payload = {
            "events": [
                {
                    "id": "401800001",
                    "date": future_iso,
                    "competitions": [{
                        "id": "401800001",
                        "date": future_iso,
                        "venue": {"fullName": "Crypto.com Arena"},
                        "status": {"period": 3, "displayClock": "5:12", "type": {"state": "in", "shortDetail": "Q3 · 5:12"}},
                        "competitors": [
                            {"homeAway": "home", "score": "88", "team": {"abbreviation": "LAL", "shortDisplayName": "Lakers"}},
                            {"homeAway": "away", "score": "84", "team": {"abbreviation": "SA", "shortDisplayName": "Spurs"}},
                        ],
                        "broadcasts": [{"market": "national", "names": ["Prime Video"]}],
                    }],
                }
            ]
        }

        schedule_payload = {
            "events": [
                {
                    "id": "401800001",
                    "date": future_iso,
                    "competitions": [{
                        "id": "401800001",
                        "date": future_iso,
                        "status": {"type": {"state": "pre", "shortDetail": "7:30 PM"}},
                        "competitors": [
                            {"homeAway": "home", "score": {"value": 0}, "team": {"abbreviation": "LAL", "shortDisplayName": "Lakers"}},
                            {"homeAway": "away", "score": {"value": 0}, "team": {"abbreviation": "SA", "shortDisplayName": "Spurs"}},
                        ],
                        "broadcasts": [
                            {"type": {"shortName": "Streaming"}, "market": {"type": "National"}, "media": {"shortName": "Prime Video"}},
                            {"type": {"shortName": "Radio"}, "market": {"type": "National"}, "media": {"shortName": "ERADM"}},
                        ],
                    }],
                },
                {
                    "id": "401800002",
                    "date": future_iso,
                    "competitions": [{
                        "id": "401800002",
                        "date": future_iso,
                        "status": {"type": {"state": "pre", "shortDetail": "8:00 PM"}},
                        "competitors": [
                            {"homeAway": "home", "score": {"value": 0}, "team": {"abbreviation": "BOS", "shortDisplayName": "Celtics"}},
                            {"homeAway": "away", "score": {"value": 0}, "team": {"abbreviation": "LAL", "shortDisplayName": "Lakers"}},
                        ],
                        "broadcasts": [
                            {"type": {"shortName": "TV"}, "market": {"type": "National"}, "media": {"shortName": "NBC"}},
                            {"type": {"shortName": "Streaming"}, "market": {"type": "National"}, "media": {"shortName": "Peacock"}},
                        ],
                    }],
                },
                {
                    "id": "401800000",
                    "date": past_iso,
                    "competitions": [{
                        "id": "401800000",
                        "date": past_iso,
                        "status": {"type": {"state": "post", "shortDetail": "Final"}},
                        "competitors": [
                            {"homeAway": "home", "winner": True, "score": {"value": 115}, "team": {"abbreviation": "LAL", "shortDisplayName": "Lakers"}},
                            {"homeAway": "away", "winner": False, "score": {"value": 107}, "team": {"abbreviation": "GS", "shortDisplayName": "Warriors"}},
                        ],
                        "broadcasts": [
                            {"type": {"shortName": "TV"}, "market": {"type": "National"}, "media": {"shortName": "ESPN"}},
                        ],
                    }],
                },
            ]
        }

        class Handler(http.server.BaseHTTPRequestHandler):
            def do_GET(self) -> None:
                if self.path.endswith("/scoreboard"):
                    body = json.dumps(scoreboard_payload).encode("utf-8")
                elif self.path.endswith("/teams/13/schedule") or self.path.endswith("/teams/24/schedule"):
                    body = json.dumps(schedule_payload).encode("utf-8")
                else:
                    self.send_response(404)
                    self.end_headers()
                    return
                self.send_response(200)
                self.send_header("Content-Type", "application/json")
                self.send_header("Content-Length", str(len(body)))
                self.end_headers()
                self.wfile.write(body)

            def log_message(self, fmt: str, *args) -> None:
                pass

        server_ctx = ssl.SSLContext(ssl.PROTOCOL_TLS_SERVER)
        server_ctx.load_cert_chain(cert, key)
        client_ctx = ssl.create_default_context(cafile=cert)

        httpd = socketserver.TCPServer(("127.0.0.1", 0), Handler)
        httpd.socket = server_ctx.wrap_socket(httpd.socket, server_side=True)
        port = httpd.server_address[1]
        t = threading.Thread(target=httpd.serve_forever, daemon=True)
        t.start()
        try:
            snap = hoop_helper.build_snapshot(
                {"teams": ["LAL", "SAS"], "myServices": ["prime", "peacock"]},
                force=True,
                base_url=f"https://127.0.0.1:{port}",
                allow_test_host="127.0.0.1",
                ssl_ctx=client_ctx,
            )
        finally:
            httpd.shutdown()
            httpd.server_close()

        self.assertTrue(snap["ok"])
        # Shared LAL vs SAS game is deduplicated into 1 live game with live scoreboard score merged!
        self.assertEqual(len(snap["liveGames"]), 1)
        self.assertEqual(snap["liveGames"][0]["home"]["score"], 88)
        self.assertEqual(snap["liveGames"][0]["away"]["abbr"], "SAS")
        # Radio filtered out, Prime Video preserved.
        bnames = [b["name"] for b in snap["liveGames"][0]["broadcasts"]]
        self.assertEqual(bnames, ["Prime Video"])

        self.assertEqual(len(snap["upcomingGames"]), 1)
        self.assertEqual([b["name"] for b in snap["upcomingGames"][0]["broadcasts"]], ["NBC", "Peacock"])

        self.assertEqual(len(snap["recentGames"]), 1)
        self.assertEqual(snap["recentGames"][0]["away"]["abbr"], "GSW")


if __name__ == "__main__":
    unittest.main()
