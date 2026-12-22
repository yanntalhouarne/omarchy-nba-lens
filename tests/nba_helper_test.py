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

    def test_game_stats_parsing_and_event_id_validation(self) -> None:
        # Reject invalid / injection event IDs before any network or disk access.
        for bad in ("", "abc", "../etc/passwd", "401910134&foo=1", "123"):
            with self.assertRaises(ValueError):
                nba_helper.fetch_game_stats(bad)

        # Completed game summary: starters sorted first, DNP separated, linescores & teamStats parsed.
        past_summary = {
            "header": {
                "competitions": [{
                    "status": {"type": {"state": "post", "shortDetail": "Final"}},
                    "competitors": [
                        {
                            "homeAway": "home",
                            "score": "117",
                            "team": {"abbreviation": "MIA", "shortDisplayName": "Heat"},
                            "linescores": [{"displayValue": "30"}, {"displayValue": "28"}, {"displayValue": "36"}, {"displayValue": "23"}],
                        },
                        {
                            "homeAway": "away",
                            "score": "106",
                            "team": {"abbreviation": "LAC", "shortDisplayName": "Clippers"},
                            "linescores": [{"displayValue": "33"}, {"displayValue": "20"}, {"displayValue": "23"}, {"displayValue": "30"}],
                        },
                    ],
                }]
            },
            "boxscore": {
                "players": [
                    {
                        "team": {"abbreviation": "MIA"},
                        "statistics": [{
                            "labels": ["MIN", "PTS", "FG", "3PT", "FT", "REB", "AST", "TO", "STL", "BLK", "+/-"],
                            "athletes": [
                                {"starter": False, "didNotPlay": False, "athlete": {"shortName": "J. Jaquez Jr.", "position": {"abbreviation": "F"}}, "stats": ["24", "14", "6-10", "1-2", "1-1", "5", "3", "1", "1", "0", "+8"]},
                                {"starter": True, "didNotPlay": False, "athlete": {"shortName": "B. Adebayo", "position": {"abbreviation": "C"}}, "stats": ["36", "24", "9-15", "1-3", "5-6", "12", "4", "2", "1", "2", "+15"]},
                                {"starter": False, "didNotPlay": True, "athlete": {"shortName": "K. Ware", "position": {"abbreviation": "C"}}, "stats": []},
                            ],
                        }],
                    }
                ],
                "teams": [
                    {
                        "team": {"abbreviation": "LAC"},
                        "statistics": [
                            {"name": "fieldGoalsMade-fieldGoalsAttempted", "displayValue": "39-87"},
                            {"name": "fieldGoalPct", "displayValue": "45"},
                            {"name": "totalRebounds", "displayValue": "35"},
                            {"name": "offensiveRebounds", "displayValue": "5"},
                            {"name": "totalTurnovers", "displayValue": "19"},
                        ],
                    },
                    {
                        "team": {"abbreviation": "MIA"},
                        "statistics": [
                            {"name": "fieldGoalsMade-fieldGoalsAttempted", "displayValue": "42-89"},
                            {"name": "fieldGoalPct", "displayValue": "47"},
                            {"name": "totalRebounds", "displayValue": "49"},
                            {"name": "offensiveRebounds", "displayValue": "11"},
                            {"name": "totalTurnovers", "displayValue": "14"},
                        ],
                    },
                ],
            },
        }
        parsed = nba_helper.parse_game_summary("401910134", past_summary)
        self.assertTrue(parsed["ok"])
        self.assertTrue(parsed["hasBoxscore"])
        self.assertEqual(parsed["home"]["linescores"], ["30", "28", "36", "23"])
        self.assertEqual(parsed["home"]["players"][0]["name"], "B. Adebayo")
        self.assertTrue(parsed["home"]["players"][0]["starter"])
        self.assertEqual(parsed["home"]["dnpNames"], ["K. Ware"])
        by_key = {s["key"]: s for s in parsed["teamStats"]}
        self.assertEqual(by_key["fg"]["homeDisplay"], "42-89 (47%)")
        self.assertEqual(by_key["reb"]["homeDisplay"], "49 (11 off)")
        self.assertTrue(by_key["to"]["lowerBetter"])

        # Pre-game summary: falls back cleanly to season team averages & leaders.
        pre_summary = {
            "header": {
                "competitions": [{
                    "status": {"type": {"state": "pre", "shortDetail": "7:30 PM"}},
                    "competitors": [
                        {"homeAway": "home", "score": "0", "team": {"abbreviation": "MIA", "shortDisplayName": "Heat"}},
                        {"homeAway": "away", "score": "0", "team": {"abbreviation": "SAC", "shortDisplayName": "Kings"}},
                    ],
                }]
            },
            "boxscore": {
                "teams": [
                    {"team": {"abbreviation": "SAC"}, "statistics": [{"name": "avgPoints", "displayValue": "106.1"}, {"name": "avgPointsAgainst", "displayValue": "118.1"}]},
                    {"team": {"abbreviation": "MIA"}, "statistics": [{"name": "avgPoints", "displayValue": "118.5"}, {"name": "avgPointsAgainst", "displayValue": "116.0"}]},
                ]
            },
            "leaders": [
                {"team": {"abbreviation": "MIA"}, "leaders": [{"name": "pointsPerGame", "leaders": [{"displayValue": "27.2", "athlete": {"shortName": "B. Adebayo", "position": {"abbreviation": "C"}}}]}]}
            ],
        }
        pre_parsed = nba_helper.parse_game_summary("401910153", pre_summary)
        self.assertFalse(pre_parsed["hasBoxscore"])
        self.assertEqual(pre_parsed["home"]["leaders"][0]["category"], "PPG")
        pre_keys = {s["key"]: s for s in pre_parsed["teamStats"]}
        self.assertEqual(pre_keys["ppg"]["homeDisplay"], "118.5")
        self.assertTrue(pre_keys["oppg"]["lowerBetter"])

    def test_standings_parsing_and_seed_sorting(self) -> None:
        raw = {
            "season": {"displayName": "2026-27"},
            "children": [
                {
                    "name": "Eastern Conference",
                    "standings": {
                        "entries": [
                            {
                                "team": {"abbreviation": "NY", "shortDisplayName": "Knicks"},
                                "stats": [
                                    {"name": "playoffSeed", "value": 3, "displayValue": "3"},
                                    {"name": "wins", "value": 18, "displayValue": "18"},
                                    {"name": "losses", "value": 10, "displayValue": "10"},
                                    {"name": "winPercent", "value": 0.643, "displayValue": ".643"},
                                    {"name": "gamesBehind", "displayValue": "2.5"},
                                    {"name": "Last Ten Games", "displayValue": "6-4"},
                                    {"name": "streak", "displayValue": "L1"},
                                    {"name": "differential", "displayValue": "+3.2"},
                                ],
                            },
                            {
                                "team": {"abbreviation": "MIA", "shortDisplayName": "Heat"},
                                "stats": [
                                    {"name": "playoffSeed", "value": 1, "displayValue": "1"},
                                    {"name": "wins", "value": 21, "displayValue": "21"},
                                    {"name": "losses", "value": 8, "displayValue": "8"},
                                    {"name": "winPercent", "value": 0.724, "displayValue": ".724"},
                                    {"name": "gamesBehind", "displayValue": "0"},
                                    {"name": "Last Ten Games", "displayValue": "8-2"},
                                    {"name": "streak", "displayValue": "W4"},
                                    {"name": "differential", "displayValue": "6.5"},
                                ],
                            },
                        ]
                    },
                },
                {
                    "name": "Western Conference",
                    "standings": {
                        "entries": [
                            {
                                "team": {"abbreviation": "GS", "shortDisplayName": "Warriors"},
                                "stats": [
                                    {"name": "playoffSeed", "value": 2, "displayValue": "2"},
                                    {"name": "wins", "value": 19, "displayValue": "19"},
                                    {"name": "losses", "value": 9, "displayValue": "9"},
                                    {"name": "winPercent", "value": 0.679, "displayValue": ".679"},
                                    {"name": "gamesBehind", "displayValue": "1.0"},
                                    {"name": "Last Ten Games", "displayValue": "7-3"},
                                    {"name": "streak", "displayValue": "W2"},
                                    {"name": "differential", "displayValue": "+5.1"},
                                ],
                            }
                        ]
                    },
                },
            ],
        }
        parsed = nba_helper.parse_standings(raw)
        self.assertTrue(parsed["ok"])
        self.assertEqual(parsed["season"], "2026-27")
        self.assertEqual([t["abbr"] for t in parsed["east"]], ["MIA", "NYK"])
        self.assertEqual(parsed["east"][0]["gb"], "-")
        self.assertEqual(parsed["east"][0]["diff"], "+6.5")
        self.assertEqual(parsed["west"][0]["abbr"], "GSW")

    def test_png_dimension_bounds_and_header_wall_deadline(self) -> None:
        # Valid 1x1 PNG passes
        self.assertTrue(nba_helper._is_valid_bounded_png(MINIMAL_PNG))
        # Decompression bomb PNG (10000x10000 in IHDR) must be rejected before saving
        bomb_png = (
            b"\x89PNG\r\n\x1a\n"
            b"\x00\x00\x00\rIHDR"
            + (10000).to_bytes(4, "big")
            + (10000).to_bytes(4, "big")
            + b"\x08\x06\x00\x00\x00\x00\x00\x00\x00"
            + b"\x00" * 120
        )
        self.assertFalse(nba_helper._is_valid_bounded_png(bomb_png))
        self.assertFalse(nba_helper._is_valid_bounded_png(b"\x89PNG\r\n\x1a\nshort"))

        # Slow-drip response headers must be interrupted by wall_deadline
        cert, key = _make_self_signed_cert(self._tmp.name)
        stop_evt = threading.Event()

        class SlowHeaderHandler(http.server.BaseHTTPRequestHandler):
            def do_GET(self) -> None:
                try:
                    self.wfile.write(b"HTTP/1.1 200 OK\r\n")
                    self.wfile.flush()
                    for i in range(40):
                        if stop_evt.wait(0.15):
                            return
                        self.wfile.write(f"X-Drip-{i}: slow\r\n".encode("ascii"))
                        self.wfile.flush()
                except OSError:
                    pass

            def log_message(self, fmt: str, *args) -> None:
                pass

        server_ctx = ssl.SSLContext(ssl.PROTOCOL_TLS_SERVER)
        server_ctx.load_cert_chain(cert, key)
        client_ctx = ssl.create_default_context(cafile=cert)

        httpd = socketserver.TCPServer(("127.0.0.1", 0), SlowHeaderHandler)
        httpd.socket = server_ctx.wrap_socket(httpd.socket, server_side=True)
        port = httpd.server_address[1]
        t = threading.Thread(target=httpd.serve_forever, daemon=True)
        t.start()
        t0 = __import__("time").monotonic()
        try:
            with self.assertRaises(TimeoutError):
                nba_helper._fetch_https_bytes(
                    f"https://127.0.0.1:{port}/slow",
                    "127.0.0.1",
                    ssl_ctx=client_ctx,
                    wall_deadline=t0 + 0.6,
                )
            elapsed = __import__("time").monotonic() - t0
            self.assertLess(elapsed, 2.0)
        finally:
            stop_evt.set()
            httpd.shutdown()
            httpd.server_close()

    def test_player_search_season_stats_and_bref_resolution(self) -> None:
        # Reject invalid athlete IDs before any network/disk call
        for bad in ("", "abc", "../etc/passwd", "1234567890123"):
            with self.assertRaises(ValueError):
                nba_helper.fetch_player_stats(bad)

        csv_sample = "\n".join([
            "davisan01,Antonio Davis,1994-2006,0,,,,,1000",
            "davisan02,Anthony Davis,2013-2027,1,,,,,20000",
            "butleji01,Jimmy Butler,2012-2026,1,,,,,15000",
            "doncilu01,Luka Dončić,2019-2027,1,,,,,12000",
            "willija06,Jalen Williams,2023-2027,1,,,,,5000",
        ])
        bref_idx = nba_helper.parse_bref_csv(csv_sample)
        self.assertEqual(
            nba_helper.resolve_bref_url("Anthony Davis", bref_idx),
            "https://www.basketball-reference.com/players/d/davisan02.html",
        )
        self.assertEqual(
            nba_helper.resolve_bref_url("Jimmy Butler III", bref_idx),
            "https://www.basketball-reference.com/players/b/butleji01.html",
        )
        self.assertEqual(
            nba_helper.resolve_bref_url("Luka Doncic", bref_idx),
            "https://www.basketball-reference.com/players/d/doncilu01.html",
        )
        self.assertTrue(
            nba_helper.resolve_bref_url("Unknown Rookie", bref_idx).startswith(
                "https://www.basketball-reference.com/search/search.fcgi?search="
            )
        )

        search_res = nba_helper.parse_player_search({
            "items": [
                {
                    "id": "3945274",
                    "displayName": "Luka Doncic",
                    "jersey": "77",
                    "position": {"abbreviation": "G"},
                    "teamRelationships": [{"core": {"abbreviation": "LAL"}}],
                }
            ]
        }, bref_idx)
        self.assertEqual(len(search_res), 1)
        self.assertEqual(search_res[0]["team"], "LAL")
        self.assertEqual(search_res[0]["brefUrl"], "https://www.basketball-reference.com/players/d/doncilu01.html")

        prof = nba_helper.parse_player_profile(
            "3945274",
            {
                "athlete": {
                    "displayName": "Luka Doncic",
                    "jersey": "77",
                    "position": {"abbreviation": "G"},
                    "displayHeight": "6' 8\"",
                    "displayWeight": "230 lbs",
                    "age": 27,
                    "active": True,
                    "team": {"abbreviation": "LAL", "shortDisplayName": "Lakers"},
                }
            },
            {
                "statistics": {
                    "labels": ["GP", "MIN", "FG%", "3P%", "FT%", "REB", "AST", "BLK", "STL", "PF", "TO", "PTS"],
                    "splits": [
                        {"displayName": "Regular Season", "stats": ["23", "36.4", "45.7", "36.1", "85.7", "6.7", "7.8", "0.5", "1.8", "3.1", "5.0", "36.4"]},
                        {"displayName": "Career", "stats": ["537", "35.1", "46.8", "35.3", "76.0", "8.4", "8.2", "0.5", "1.3", "2.3", "4.0", "29.5"]},
                    ],
                }
            },
            bref_idx,
        )
        self.assertEqual(prof["season"]["min"], "36.4")
        self.assertEqual(prof["season"]["pts"], "36.4")
        self.assertEqual(prof["career"]["min"], "35.1")
        self.assertEqual(prof["brefUrl"], "https://www.basketball-reference.com/players/d/doncilu01.html")


if __name__ == "__main__":
    unittest.main()
