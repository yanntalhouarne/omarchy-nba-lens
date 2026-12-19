#!/usr/bin/env python3
"""Unit tests for NBALens helper (config safety, ESPN + NBA CDN deep-links, logo cache, HTTPS checks)."""

from __future__ import annotations

import gzip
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
import nba_helper  # noqa: E402


# Minimal valid 1x1 PNG (>100 bytes padded with tEXt chunk) for logo cache verification.
MINIMAL_PNG = (
    b"\x89PNG\r\n\x1a\n"
    b"\x00\x00\x00\rIHDR\x00\x00\x00\x01\x00\x00\x00\x01\x08\x06\x00\x00\x00\x1f\x15\xc4\x89"
    b"\x00\x00\x00\x0bIDATx\x9cc\x60\x00\x00\x00\x02\x00\x01\xe2!\xbc3"
    + b"\x00" * 96
    + b"\x00\x00\x00\x00IEND\xaeB`\x82"
)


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


class NbaHelperTests(unittest.TestCase):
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
        saved = nba_helper.save_config(
            ["lal", "SA", "INVALID", "gs", "NY", "bos", "den", "okc", "mia", "phi", "dal"],
            ["prime", "peacock", "bad_service", "youtube_tv"],
        )
        self.assertEqual(saved["teams"], ["LAL", "SAS", "GSW", "NYK", "BOS", "DEN", "OKC", "MIA"])
        self.assertEqual(saved["myServices"], ["prime", "peacock", "youtube_tv"])

        cfg_file = nba_helper._config_path()
        mode = stat.S_IMODE(os.stat(cfg_file).st_mode)
        self.assertEqual(mode, 0o600)

        loaded = nba_helper.load_config()
        self.assertEqual(loaded, saved)

    def test_refuses_non_https_and_untrusted_hosts(self) -> None:
        with self.assertRaises(ValueError):
            nba_helper.fetch_espn_json("http://site.api.espn.com/apis/site/v2/sports/basketball/nba/scoreboard")
        with self.assertRaises(ValueError):
            nba_helper.fetch_espn_json("https://evil.example.com/scoreboard")
        self.assertEqual(nba_helper._sanitize_deeplink("https://evil.example.com/watch"), "")
        self.assertEqual(nba_helper._sanitize_deeplink("javascript:alert(1)"), "")
        self.assertTrue(nba_helper._sanitize_deeplink("https://www.amazon.com/gp/video/detail/amzn1.dv.gti.123"))

    def test_snapshot_live_merge_nba_deeplinks_and_logo_cache(self) -> None:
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

        nba_cdn_payload = gzip.compress(json.dumps({
            "leagueSchedule": {
                "gameDates": [{
                    "gameDate": "12/19/2026 00:00:00",
                    "games": [
                        {
                            "gameId": "0022600399",
                            "gameDateTimeUTC": future_iso,
                            "awayTeam": {"teamTricode": "SAS"},
                            "homeTeam": {"teamTricode": "LAL"},
                            "broadcasters": {
                                "nationalOttBroadcasters": [
                                    {"broadcasterDisplay": "Prime Video", "broadcasterVideoLink": "https://www.amazon.com/gp/video/detail/amzn1.dv.gti.livegame"},
                                    {"broadcasterDisplay": "Untrusted", "broadcasterVideoLink": "https://evil.example.com/phish"},
                                ]
                            },
                        },
                        {
                            "gameId": "0022600405",
                            "gameDateTimeUTC": future_iso,
                            "awayTeam": {"teamTricode": "LAL"},
                            "homeTeam": {"teamTricode": "BOS"},
                            "broadcasters": {
                                "nationalOttBroadcasters": [
                                    {"broadcasterDisplay": "Peacock", "broadcasterVideoLink": "https://peacocktv.app.link/abc123"}
                                ]
                            },
                        },
                        {
                            "gameId": "0022600350",
                            "gameDateTimeUTC": past_iso,
                            "awayTeam": {"teamTricode": "GSW"},
                            "homeTeam": {"teamTricode": "LAL"},
                            "broadcasters": {},
                        },
                    ],
                }]
            }
        }).encode("utf-8"))

        class Handler(http.server.BaseHTTPRequestHandler):
            def do_GET(self) -> None:
                if self.path.endswith("/scoreboard"):
                    body = json.dumps(scoreboard_payload).encode("utf-8")
                    self.send_response(200)
                    self.send_header("Content-Type", "application/json")
                    self.send_header("Content-Length", str(len(body)))
                    self.end_headers()
                    self.wfile.write(body)
                elif self.path.endswith("/teams/13/schedule") or self.path.endswith("/teams/24/schedule"):
                    body = json.dumps(schedule_payload).encode("utf-8")
                    self.send_response(200)
                    self.send_header("Content-Type", "application/json")
                    self.send_header("Content-Length", str(len(body)))
                    self.end_headers()
                    self.wfile.write(body)
                elif self.path.endswith("/nba-schedule.json"):
                    self.send_response(200)
                    self.send_header("Content-Type", "application/json")
                    self.send_header("Content-Encoding", "gzip")
                    self.send_header("Content-Length", str(len(nba_cdn_payload)))
                    self.end_headers()
                    self.wfile.write(nba_cdn_payload)
                elif self.path.startswith("/logos/") and self.path.endswith(".png"):
                    self.send_response(200)
                    self.send_header("Content-Type", "image/png")
                    self.send_header("Content-Length", str(len(MINIMAL_PNG)))
                    self.end_headers()
                    self.wfile.write(MINIMAL_PNG)
                else:
                    self.send_response(404)
                    self.end_headers()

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
            snap = nba_helper.build_snapshot(
                {"teams": ["LAL", "SAS"], "myServices": ["prime", "peacock"]},
                force=True,
                base_url=f"https://127.0.0.1:{port}",
                nba_schedule_url=f"https://127.0.0.1:{port}/nba-schedule.json",
                logo_base_url=f"https://127.0.0.1:{port}/logos",
                allow_test_host="127.0.0.1",
                ssl_ctx=client_ctx,
            )
        finally:
            httpd.shutdown()
            httpd.server_close()

        self.assertTrue(snap["ok"])
        self.assertEqual(snap["logosReady"], 30)
        self.assertTrue(os.path.isfile(os.path.join(snap["logoDir"], "LAL.png")))
        self.assertTrue(os.path.isfile(os.path.join(snap["logoDir"], "MIA.png")))

        # Live game enriched with NBA gameId + verified Prime Video deep-link (untrusted URL stripped).
        self.assertEqual(len(snap["liveGames"]), 1)
        lg = snap["liveGames"][0]
        self.assertEqual(lg["home"]["score"], 88)
        self.assertEqual(lg["away"]["abbr"], "SAS")
        self.assertEqual(lg["nbaGameId"], "0022600399")
        self.assertEqual(lg["videoLinks"], {"prime": "https://www.amazon.com/gp/video/detail/amzn1.dv.gti.livegame"})

        # Upcoming game enriched with Peacock deep-link.
        self.assertEqual(len(snap["upcomingGames"]), 1)
        ug = snap["upcomingGames"][0]
        self.assertEqual(ug["nbaGameId"], "0022600405")
        self.assertEqual(ug["videoLinks"], {"peacock": "https://peacocktv.app.link/abc123"})

        # Past game enriched with NBA gameId for direct League Pass replay.
        self.assertEqual(len(snap["recentGames"]), 1)
        rg = snap["recentGames"][0]
        self.assertEqual(rg["away"]["abbr"], "GSW")
        self.assertEqual(rg["nbaGameId"], "0022600350")


if __name__ == "__main__":
    unittest.main()
