#!/usr/bin/env python3
"""NBALens hardened NBA schedule, live score, direct deep-link, and logo helper.

Fetches public read-only NBA JSON strictly over HTTPS from fixed origins:
  - https://site.api.espn.com (live scoreboard & team schedules)
  - https://cdn.nba.com       (official NBA gameIds & per-game broadcast deep-links)
  - https://a.espncdn.com     (hardcoded 30-team transparent PNG logos cached locally)

All network reads enforce TLS verification, refuse redirects, bound response
sizes and wall-clock deadlines, and store config atomically with 0600 perms.
"""

from __future__ import annotations

import argparse
import concurrent.futures
import csv
import datetime
import http.client
import io
import json
import os
import re
import socket
import ssl
import stat
import struct
import sys
import tempfile
import threading
import time
import unicodedata
import urllib.error
import urllib.parse
import urllib.request
import zlib
from typing import Any

ESPN_HOST = "site.api.espn.com"
ESPN_WEB_HOST = "site.web.api.espn.com"
ESPN_BASE = f"https://{ESPN_HOST}/apis/site/v2/sports/basketball/nba"
ESPN_STANDINGS_URL = f"https://{ESPN_HOST}/apis/v2/sports/basketball/nba/standings"
ESPN_PLAYER_SEARCH_URL = f"https://{ESPN_WEB_HOST}/apis/common/v3/search"
ESPN_ATHLETE_BASE = f"https://{ESPN_WEB_HOST}/apis/common/v3/sports/basketball/nba/athletes"
ESPN_TOP_SCORERS_URL = (
    f"https://{ESPN_WEB_HOST}/apis/common/v3/sports/basketball/nba/statistics/byathlete"
    "?region=us&lang=en&contentorigin=espn&isqualified=true&page=1&limit=20&sort=offensive.avgPoints:desc"
)
YAHOO_FANTASY_HOST = "pub-api-ro.fantasysports.yahoo.com"
YAHOO_TOP_PLAYERS_URL = (
    f"https://{YAHOO_FANTASY_HOST}/fantasy/v2/game/nba/"
    "players;sort=AR;sort_type=average_season;count=20/stats;type=average_season?format=json"
)
NBA_CDN_HOST = "cdn.nba.com"
NBA_SCHEDULE_URL = f"https://{NBA_CDN_HOST}/static/json/staticData/scheduleLeagueV2_1.json"
LOGO_CDN_HOST = "a.espncdn.com"
BREF_HOST = "www.basketball-reference.com"
BREF_INDEX_URL = f"https://{BREF_HOST}/short/inc/players_search_list.csv"

MAX_RESPONSE_BYTES = 2 * 1024 * 1024
MAX_DECOMPRESSED_BYTES = 12 * 1024 * 1024
MAX_LOGO_BYTES = 256 * 1024
MAX_LOGO_DIMENSION = 1024
MAX_LOGO_PIXELS = 1024 * 1024
MAX_CONFIG_BYTES = 16 * 1024
MAX_FOLLOWED_TEAMS = 8
SCHEDULE_CACHE_TTL_SEC = 120
NBA_INDEX_CACHE_TTL_SEC = 600
STATS_LIVE_CACHE_TTL_SEC = 25
STATS_POST_CACHE_TTL_SEC = 3600
STANDINGS_CACHE_TTL_SEC = 300
BREF_CACHE_TTL_SEC = 7 * 86400
PLAYER_STATS_CACHE_TTL_SEC = 1800
TOP_PLAYERS_CACHE_TTL_SEC = 1800
REQUEST_TIMEOUT_SEC = 8.0
WALL_DEADLINE_SEC = 12.0
LOGO_BATCH_DEADLINE_SEC = 18.0

_ATHLETE_ID_RE = re.compile(r"^[0-9]{1,10}$")
_BREF_ID_RE = re.compile(r"^[a-z]{2,10}[0-9]{2}$")

TEAM_ESPN_IDS: dict[str, int] = {
    "ATL": 1,  "BOS": 2,  "BKN": 17, "CHA": 30, "CHI": 4,
    "CLE": 5,  "DAL": 6,  "DEN": 7,  "DET": 8,  "GSW": 9,
    "HOU": 10, "IND": 11, "LAC": 12, "LAL": 13, "MEM": 29,
    "MIA": 14, "MIL": 15, "MIN": 16, "NOP": 3,  "NYK": 18,
    "OKC": 25, "ORL": 19, "PHI": 20, "PHX": 21, "POR": 22,
    "SAC": 23, "SAS": 24, "TOR": 28, "UTA": 26, "WAS": 27,
}

TEAM_LOGO_SLUGS: dict[str, str] = {
    "ATL": "atl", "BOS": "bos", "BKN": "bkn", "CHA": "cha", "CHI": "chi",
    "CLE": "cle", "DAL": "dal", "DEN": "den", "DET": "det", "GSW": "gs",
    "HOU": "hou", "IND": "ind", "LAC": "lac", "LAL": "lal", "MEM": "mem",
    "MIA": "mia", "MIL": "mil", "MIN": "min", "NOP": "no",  "NYK": "ny",
    "OKC": "okc", "ORL": "orl", "PHI": "phi", "PHX": "phx", "POR": "por",
    "SAC": "sac", "SAS": "sa",  "TOR": "tor", "UTA": "utah", "WAS": "wsh",
}

ESPN_ABBR_TO_CODE: dict[str, str] = {
    "GS": "GSW",
    "NO": "NOP",
    "NOR": "NOP",
    "NOH": "NOP",
    "NOK": "NOP",
    "NY": "NYK",
    "SA": "SAS",
    "UTAH": "UTA",
    "UTH": "UTA",
    "WSH": "WAS",
    "PHO": "PHX",
    "NJN": "BKN",
}

ALLOWED_SERVICES: set[str] = {
    "league_pass",
    "youtube_tv",
    "peacock",
    "prime",
    "espn",
    "hulu",
    "fubo",
    "sling",
    "dazn",
}

DEFAULT_SERVICES: list[str] = ["league_pass", "youtube_tv", "peacock", "prime"]

ALLOWED_DEEPLINK_HOSTS: set[str] = {
    "www.nba.com",
    "nba.com",
    "tv.youtube.com",
    "www.peacocktv.com",
    "peacocktv.com",
    "peacocktv.app.link",
    "www.amazon.com",
    "amazon.com",
    "www.espn.com",
    "espn.com",
    "espn.smart.link",
    "abc.com",
    "www.abc.com",
    "www.nbc.com",
    "www.nbcsports.com",
    "nbcsports.com",
    "www.hulu.com",
    "hulu.com",
    "www.fubo.tv",
    "fubo.tv",
    "watch.sling.com",
    "www.dazn.com",
    "dazn.com",
    "spectrumsportsnet.com",
    "www.spectrumsportsnet.com",
    "fanduelsportsnetwork.com",
    "www.fanduelsportsnetwork.com",
    "www.gothamsports.com",
    "gothamsports.com",
    "www.monumentalsportsnetwork.com",
    "www.mavs.com",
    "www.chsn.com",
    "www.altitudeplus.com",
    "www.azfamilysports.com",
    "www.schnplus.com",
}

_UNSAFE_URL_RE = re.compile(r"[\x00-\x1f\x7f\s\"'<>`\\;|$]")
_GAME_ID_RE = re.compile(r"^[0-9]{8,12}$")
_ESPN_EVENT_ID_RE = re.compile(r"^[0-9]{6,14}$")


def _trunc(val: Any, limit: int = 80) -> str:
    s = " ".join(str(val if val is not None else "").split())
    if len(s) > limit:
        return s[: limit - 1] + "…"
    return s


def _norm_code(raw: Any) -> str:
    s = str(raw or "").strip().upper()
    s = ESPN_ABBR_TO_CODE.get(s, s)
    return s if s in TEAM_ESPN_IDS else ""


def _sanitize_deeplink(raw_url: Any) -> str:
    s = str(raw_url or "").strip()
    if not s or len(s) > 420 or _UNSAFE_URL_RE.search(s):
        return ""
    parsed = urllib.parse.urlparse(s)
    if parsed.scheme != "https" or parsed.username or parsed.password:
        return ""
    host = (parsed.hostname or "").lower()
    if host not in ALLOWED_DEEPLINK_HOSTS:
        return ""
    return s


def _config_dir() -> str:
    base = os.environ.get("XDG_CONFIG_HOME") or os.path.join(os.path.expanduser("~"), ".config")
    return os.path.join(base, "omarchy", "nba-lens")


def _config_path() -> str:
    return os.path.join(_config_dir(), "config.json")


def _cache_dir() -> str:
    base = os.environ.get("XDG_CACHE_HOME") or os.path.join(os.path.expanduser("~"), ".cache")
    return os.path.join(base, "omarchy", "nba-lens")


def _logos_dir() -> str:
    return os.path.join(_cache_dir(), "logos")


def _open_private_read(
    path: str,
    max_bytes: int,
    *,
    min_bytes: int = 0,
    read_limit: int | None = None,
) -> bytes | None:
    flags = os.O_RDONLY | getattr(os, "O_NOFOLLOW", 0) | getattr(os, "O_NONBLOCK", 0)
    try:
        fd = os.open(path, flags)
    except OSError:
        return None
    try:
        st = os.fstat(fd)
        if not stat.S_ISREG(st.st_mode):
            return None
        if st.st_uid != os.getuid():
            return None
        if st.st_size < min_bytes or st.st_size > max_bytes:
            return None
        to_read = max_bytes if read_limit is None else max(0, min(max_bytes, int(read_limit)))
        with os.fdopen(fd, "rb") as f:
            fd = -1
            return f.read(to_read)
    finally:
        if fd >= 0:
            try:
                os.close(fd)
            except OSError:
                pass


def _write_private_atomic(path: str, data: bytes) -> None:
    parent = os.path.dirname(path)
    os.makedirs(parent, mode=0o700, exist_ok=True)
    try:
        os.chmod(parent, 0o700)
    except OSError:
        pass
    fd, tmp_path = tempfile.mkstemp(prefix=".nba-", suffix=".tmp", dir=parent)
    try:
        os.fchmod(fd, 0o600)
        with os.fdopen(fd, "wb") as f:
            fd = -1
            f.write(data)
            f.flush()
            os.fsync(f.fileno())
        os.replace(tmp_path, path)
    except Exception:
        if fd >= 0:
            try:
                os.close(fd)
            except OSError:
                pass
        try:
            os.unlink(tmp_path)
        except OSError:
            pass
        raise


def load_config() -> dict[str, Any]:
    raw = _open_private_read(_config_path(), MAX_CONFIG_BYTES)
    if not raw:
        return {"teams": [], "myServices": list(DEFAULT_SERVICES)}
    try:
        obj = json.loads(raw.decode("utf-8"))
    except Exception:
        return {"teams": [], "myServices": list(DEFAULT_SERVICES)}
    if not isinstance(obj, dict):
        return {"teams": [], "myServices": list(DEFAULT_SERVICES)}

    teams: list[str] = []
    for item in obj.get("teams") or []:
        c = _norm_code(item)
        if c and c not in teams:
            teams.append(c)
        if len(teams) >= MAX_FOLLOWED_TEAMS:
            break

    raw_svcs = obj.get("myServices")
    if isinstance(raw_svcs, list):
        svcs: list[str] = []
        for s in raw_svcs:
            sid = str(s or "").strip().lower()
            if sid in ALLOWED_SERVICES and sid not in svcs:
                svcs.append(sid)
    else:
        svcs = list(DEFAULT_SERVICES)
    return {"teams": teams, "myServices": svcs}


def save_config(teams_in: list[Any], services_in: list[Any] | None) -> dict[str, Any]:
    teams: list[str] = []
    for item in teams_in or []:
        c = _norm_code(item)
        if c and c not in teams:
            teams.append(c)
        if len(teams) >= MAX_FOLLOWED_TEAMS:
            break

    if services_in is None:
        svcs = load_config().get("myServices", list(DEFAULT_SERVICES))
    else:
        svcs = []
        for s in services_in:
            sid = str(s or "").strip().lower()
            if sid in ALLOWED_SERVICES and sid not in svcs:
                svcs.append(sid)

    cfg = {"teams": teams, "myServices": svcs}
    _write_private_atomic(_config_path(), (json.dumps(cfg, indent=2) + "\n").encode("utf-8"))
    return cfg


class _NoRedirectHandler(urllib.request.HTTPRedirectHandler):
    def redirect_request(self, req, fp, code, msg, headers, newurl):
        raise urllib.error.HTTPError(req.full_url, code, "Redirects refused", headers, fp)


class _DeadlineHTTPSConnection(http.client.HTTPSConnection):
    """HTTPSConnection that enforces a true wall-clock deadline across connect, headers, and body."""

    def __init__(self, host, port=None, *, deadline: float, timeout=REQUEST_TIMEOUT_SEC, context=None, **kwargs):
        remaining = max(0.05, deadline - time.monotonic())
        super().__init__(host, port=port, timeout=min(timeout, remaining), context=context, **kwargs)
        self._deadline = deadline
        self._timed_out = False
        self._abort_timer: threading.Timer | None = None

    def _start_deadline_timer(self) -> None:
        self._cancel_deadline_timer()
        remaining = self._deadline - time.monotonic()
        if remaining <= 0:
            self._timed_out = True
            self._abort_socket()
            raise TimeoutError("Request exceeded wall-clock deadline")
        timer = threading.Timer(remaining, self._on_deadline)
        timer.daemon = True
        self._abort_timer = timer
        timer.start()

    def _cancel_deadline_timer(self) -> None:
        timer = self._abort_timer
        self._abort_timer = None
        if timer is not None:
            timer.cancel()

    def _abort_socket(self) -> None:
        sock = self.sock
        if sock is not None:
            try:
                sock.shutdown(socket.SHUT_RDWR)
            except OSError:
                pass
            try:
                sock.close()
            except OSError:
                pass

    def _on_deadline(self) -> None:
        self._timed_out = True
        self._abort_socket()

    def connect(self) -> None:
        self._start_deadline_timer()
        super().connect()
        if self.sock is not None:
            rem = self._deadline - time.monotonic()
            if rem <= 0:
                self._timed_out = True
                self._abort_socket()
                raise TimeoutError("Request exceeded wall-clock deadline")
            self.sock.settimeout(min(REQUEST_TIMEOUT_SEC, rem))

    def getresponse(self):
        if self._timed_out or time.monotonic() > self._deadline:
            self._timed_out = True
            self._abort_socket()
            raise TimeoutError("Response headers exceeded wall-clock deadline")
        if self.sock is not None:
            rem = max(0.05, self._deadline - time.monotonic())
            self.sock.settimeout(min(REQUEST_TIMEOUT_SEC, rem))
        return super().getresponse()

    def close(self) -> None:
        self._cancel_deadline_timer()
        super().close()


class _DeadlineHTTPSHandler(urllib.request.HTTPSHandler):
    def __init__(self, *, context: ssl.SSLContext, deadline: float):
        super().__init__(context=context)
        self._deadline = deadline
        self.last_conn: _DeadlineHTTPSConnection | None = None

    def https_open(self, req):
        def _factory(host, **kwargs):
            conn = _DeadlineHTTPSConnection(host, deadline=self._deadline, context=self._context, **kwargs)
            self.last_conn = conn
            return conn
        return self.do_open(_factory, req)


def _fetch_https_bytes(
    url: str,
    allowed_host: str,
    *,
    max_bytes: int = MAX_RESPONSE_BYTES,
    extra_headers: dict[str, str] | None = None,
    ssl_ctx: ssl.SSLContext | None = None,
    wall_deadline: float | None = None,
) -> tuple[bytes, dict[str, str]]:
    parsed = urllib.parse.urlparse(url)
    if (
        parsed.scheme != "https"
        or parsed.username
        or parsed.password
        or (parsed.hostname or "").lower() != allowed_host.lower()
    ):
        raise ValueError(f"Refused URL outside fixed HTTPS origin: {url}")

    deadline = wall_deadline if wall_deadline is not None else (time.monotonic() + WALL_DEADLINE_SEC)
    remaining_total = deadline - time.monotonic()
    if remaining_total <= 0:
        raise TimeoutError("Response exceeded wall-clock deadline")

    ctx = ssl_ctx if ssl_ctx is not None else ssl.create_default_context()
    https_handler = _DeadlineHTTPSHandler(context=ctx, deadline=deadline)
    opener = urllib.request.build_opener(
        https_handler,
        _NoRedirectHandler(),
    )
    headers = {"User-Agent": "NBALens/1.3 (+https://github.com/yanntalhouarne/omarchy-nba-lens)"}
    if extra_headers:
        headers.update(extra_headers)
    req = urllib.request.Request(url, headers=headers, method="GET")

    buf = bytearray()
    try:
        with opener.open(req, timeout=min(REQUEST_TIMEOUT_SEC, max(0.05, remaining_total))) as resp:
            resp_headers = {k.lower(): v for k, v in resp.headers.items()}
            while True:
                rem_sec = deadline - time.monotonic()
                if rem_sec <= 0:
                    raise TimeoutError("Response exceeded wall-clock deadline")
                remaining = max_bytes - len(buf)
                if remaining <= 0:
                    raise ValueError("Response exceeded size cap")
                chunk = resp.read1(min(65536, remaining + 1)) if hasattr(resp, "read1") else resp.read(min(65536, remaining + 1))
                if not chunk:
                    break
                buf.extend(chunk)
                if len(buf) > max_bytes:
                    raise ValueError("Response exceeded size cap")
    except Exception:
        if https_handler.last_conn is not None and https_handler.last_conn._timed_out:
            raise TimeoutError("Response exceeded wall-clock deadline") from None
        raise
    finally:
        if https_handler.last_conn is not None:
            https_handler.last_conn._cancel_deadline_timer()
    return bytes(buf), resp_headers


def _safe_decompress_gzip(raw: bytes, max_out: int = MAX_DECOMPRESSED_BYTES) -> bytes:
    decomp = zlib.decompressobj(16 + zlib.MAX_WBITS)
    out = decomp.decompress(raw, max_out + 1)
    if len(out) > max_out or decomp.unconsumed_tail:
        raise ValueError("Decompressed response exceeded size cap")
    tail = decomp.flush(max_out - len(out) + 1)
    if len(out) + len(tail) > max_out:
        raise ValueError("Decompressed response exceeded size cap")
    return out + tail


def fetch_espn_json(url: str, *, allow_test_host: str | None = None, ssl_ctx: ssl.SSLContext | None = None) -> dict[str, Any]:
    raw, _ = _fetch_https_bytes(
        url,
        allow_test_host or ESPN_HOST,
        max_bytes=MAX_RESPONSE_BYTES,
        extra_headers={"Accept": "application/json"},
        ssl_ctx=ssl_ctx,
    )
    obj = json.loads(raw.decode("utf-8"))
    if not isinstance(obj, dict):
        raise ValueError("Expected JSON object from ESPN API")
    return obj


def _classify_broadcaster_key(display: str) -> str:
    low = display.lower()
    if "prime" in low or "amazon" in low:
        return "prime"
    if "peacock" in low or "pck-" in low:
        return "peacock"
    if "espn" in low:
        return "espn"
    if low == "abc" or "abc" in low.split():
        return "abc"
    if "nbc" in low:
        return "nbc"
    if "nba tv" in low or "nbatv" in low:
        return "nbatv"
    if "dazn" in low:
        return "dazn"
    if "spectrum" in low:
        return "spectrum"
    if "fanduel" in low or "bally" in low:
        return "fanduel"
    if "msg" in low or "yes" in low or "gotham" in low:
        return "gotham"
    if "mnmt" in low or "monumental" in low:
        return "mnmt"
    if "suns" in low or "azfs" in low:
        return "suns"
    if "jazz" in low:
        return "jazz"
    if "mavs" in low:
        return "mavs"
    if "blazer" in low:
        return "blazers"
    if "clipper" in low:
        return "clippers"
    return "regional"


def build_nba_deeplink_index(raw_sched: dict[str, Any]) -> dict[str, dict[str, Any]]:
    index: dict[str, dict[str, Any]] = {}
    dates = (raw_sched.get("leagueSchedule") or {}).get("gameDates") or []
    for gd in dates:
        if not isinstance(gd, dict):
            continue
        for g in gd.get("games") or []:
            if not isinstance(g, dict):
                continue
            gid = str(g.get("gameId") or "").strip()
            if not _GAME_ID_RE.match(gid):
                continue
            away = _norm_code((g.get("awayTeam") or {}).get("teamTricode"))
            home = _norm_code((g.get("homeTeam") or {}).get("teamTricode"))
            if not away or not home:
                continue
            ep = _parse_iso_epoch(g.get("gameDateTimeUTC") or g.get("gameTimeUTC"))
            if ep <= 0:
                continue
            day_idx = ep // 86400

            vlinks: dict[str, str] = {}
            bc = g.get("broadcasters") if isinstance(g.get("broadcasters"), dict) else {}
            for grp in (
                "nationalOttBroadcasters",
                "nationalTvBroadcasters",
                "homeOttBroadcasters",
                "awayOttBroadcasters",
                "homeTvBroadcasters",
                "awayTvBroadcasters",
            ):
                for b in bc.get(grp) or []:
                    if not isinstance(b, dict):
                        continue
                    disp = str(b.get("broadcasterDisplay") or "")
                    safe = _sanitize_deeplink(b.get("broadcasterVideoLink"))
                    if not safe:
                        continue
                    key = _classify_broadcaster_key(disp)
                    if key not in vlinks:
                        vlinks[key] = safe

            entry = {"nbaGameId": gid, "videoLinks": vlinks}
            index[f"{away}:{home}:{day_idx}"] = entry
    return index


def _load_nba_deeplink_index(
    force: bool,
    *,
    nba_schedule_url: str | None = None,
    allow_test_host: str | None = None,
    ssl_ctx: ssl.SSLContext | None = None,
) -> dict[str, dict[str, Any]]:
    cache_path = os.path.join(_cache_dir(), "nba_index.json")
    if not force:
        try:
            st = os.lstat(cache_path)
            if stat.S_ISREG(st.st_mode) and st.st_uid == os.getuid() and (time.time() - st.st_mtime) < NBA_INDEX_CACHE_TTL_SEC:
                raw = _open_private_read(cache_path, MAX_RESPONSE_BYTES)
                if raw:
                    obj = json.loads(raw.decode("utf-8"))
                    if isinstance(obj, dict):
                        return obj
        except Exception:
            pass

    target_url = nba_schedule_url or NBA_SCHEDULE_URL
    host = allow_test_host or NBA_CDN_HOST
    try:
        raw, resp_headers = _fetch_https_bytes(
            target_url,
            host,
            max_bytes=MAX_RESPONSE_BYTES,
            extra_headers={
                "User-Agent": "Mozilla/5.0 (X11; Linux x86_64) AppleWebKit/537.36",
                "Referer": "https://www.nba.com/",
                "Accept": "application/json",
                "Accept-Encoding": "gzip",
            },
            ssl_ctx=ssl_ctx,
        )
        if resp_headers.get("content-encoding", "").lower() == "gzip" or raw[:2] == b"\x1f\x8b":
            raw = _safe_decompress_gzip(raw)
        sched = json.loads(raw.decode("utf-8"))
        if not isinstance(sched, dict):
            return {}
        idx = build_nba_deeplink_index(sched)
        try:
            _write_private_atomic(cache_path, json.dumps(idx).encode("utf-8"))
        except OSError:
            pass
        return idx
    except Exception:
        # Best-effort fallback to any stale cached index if NBA CDN is momentarily unreachable.
        raw = _open_private_read(cache_path, MAX_RESPONSE_BYTES)
        if raw:
            try:
                obj = json.loads(raw.decode("utf-8"))
                if isinstance(obj, dict):
                    return obj
            except Exception:
                pass
        return {}


def _is_valid_bounded_png(raw: bytes) -> bool:
    """Validate PNG signature and IHDR pixel dimensions to prevent decoded memory bombs."""
    if len(raw) < 24:
        return False
    if not raw.startswith(b"\x89PNG\r\n\x1a\n"):
        return False
    if raw[12:16] != b"IHDR":
        return False
    width, height = struct.unpack(">II", raw[16:24])
    if width < 1 or height < 1:
        return False
    if width > MAX_LOGO_DIMENSION or height > MAX_LOGO_DIMENSION:
        return False
    if width * height > MAX_LOGO_PIXELS:
        return False
    return True


def _is_valid_cached_logo(path: str) -> bool:
    head = _open_private_read(path, MAX_LOGO_BYTES, min_bytes=101, read_limit=32)
    return bool(head and _is_valid_bounded_png(head))


def _scan_cached_logos(*, prune_invalid: bool = True) -> tuple[str, list[str]]:
    ldir = _logos_dir()
    verified: list[str] = []
    for code in sorted(TEAM_ESPN_IDS):
        path = os.path.join(ldir, f"{code}.png")
        if _is_valid_cached_logo(path):
            verified.append(code)
        elif prune_invalid and os.path.lexists(path):
            try:
                os.unlink(path)
            except OSError:
                pass
    return ldir, verified


def _count_cached_logos() -> tuple[str, int]:
    ldir, verified = _scan_cached_logos(prune_invalid=True)
    return ldir, len(verified)


def ensure_team_logos(
    team_codes: list[str],
    *,
    logo_base_url: str | None = None,
    allow_test_host: str | None = None,
    ssl_ctx: ssl.SSLContext | None = None,
    batch_deadline_sec: float = LOGO_BATCH_DEADLINE_SEC,
) -> tuple[str, int]:
    ldir = _logos_dir()
    os.makedirs(ldir, mode=0o700, exist_ok=True)
    missing: list[str] = []
    ready = 0
    unique_codes: list[str] = []
    for raw in team_codes:
        c = _norm_code(raw)
        if c and c not in unique_codes:
            unique_codes.append(c)

    for c in unique_codes:
        path = os.path.join(ldir, f"{c}.png")
        if _is_valid_cached_logo(path):
            ready += 1
            continue
        if os.path.lexists(path):
            try:
                os.unlink(path)
            except OSError:
                pass
        missing.append(c)

    if not missing:
        return ldir, ready

    base = (logo_base_url or f"https://{LOGO_CDN_HOST}/i/teamlogos/nba/500").rstrip("/")
    host = allow_test_host or LOGO_CDN_HOST
    batch_deadline = time.monotonic() + max(0.5, float(batch_deadline_sec))

    def _download_one(code: str) -> bool:
        if time.monotonic() >= batch_deadline:
            return False
        slug = TEAM_LOGO_SLUGS.get(code)
        if not slug:
            return False
        url = f"{base}/{slug}.png"
        try:
            raw, _ = _fetch_https_bytes(
                url,
                host,
                max_bytes=MAX_LOGO_BYTES,
                extra_headers={"Accept": "image/png"},
                ssl_ctx=ssl_ctx,
                wall_deadline=min(batch_deadline, time.monotonic() + WALL_DEADLINE_SEC),
            )
            if not _is_valid_bounded_png(raw):
                return False
            _write_private_atomic(os.path.join(ldir, f"{code}.png"), raw)
            return True
        except Exception:
            return False

    with concurrent.futures.ThreadPoolExecutor(max_workers=6) as pool:
        futs = [pool.submit(_download_one, code) for code in missing]
        for fut in futs:
            rem = max(0.0, batch_deadline - time.monotonic())
            try:
                if fut.result(timeout=rem + 0.25):
                    ready += 1
            except Exception:
                fut.cancel()
    return ldir, ready


def _parse_iso_epoch(raw: Any) -> int:
    s = str(raw or "").strip()
    if not s:
        return 0
    try:
        if s.endswith("Z"):
            s = s[:-1] + "+00:00"
        dt = datetime.datetime.fromisoformat(s)
        if dt.tzinfo is None:
            dt = dt.replace(tzinfo=datetime.timezone.utc)
        return int(dt.timestamp())
    except Exception:
        return 0


def _extract_score(comp_entry: dict[str, Any]) -> int:
    raw = comp_entry.get("score")
    if isinstance(raw, dict):
        raw = raw.get("value", raw.get("displayValue", 0))
    try:
        return max(0, int(round(float(raw))))
    except Exception:
        return 0


def _extract_record(comp_entry: dict[str, Any]) -> str:
    recs = comp_entry.get("records") or comp_entry.get("record") or []
    if not isinstance(recs, list) or not recs:
        return ""
    fallback = ""
    for item in recs:
        if not isinstance(item, dict):
            continue
        val = _trunc(item.get("summary") or item.get("displayValue") or "", 16)
        if not val:
            continue
        rtype = str(item.get("type") or "").strip().lower()
        rname = str(item.get("name") or "").strip().lower()
        if rtype == "total" or rname == "overall":
            return val
        if not fallback:
            fallback = val
    return fallback


def _extract_broadcasts(comp: dict[str, Any]) -> list[dict[str, str]]:
    out: list[dict[str, str]] = []
    seen: set[str] = set()

    def add(name: str, market: str, btype: str) -> None:
        clean_name = _trunc(name, 48)
        clean_type = _trunc(btype, 24)
        clean_market = _trunc(market, 16)
        if not clean_name:
            return
        if "radio" in clean_type.lower():
            return
        key = clean_name.lower()
        if key in seen:
            return
        seen.add(key)
        out.append({"name": clean_name, "market": clean_market, "type": clean_type})

    for g in comp.get("geoBroadcasts") or []:
        if not isinstance(g, dict):
            continue
        media = g.get("media") if isinstance(g.get("media"), dict) else {}
        market = g.get("market") if isinstance(g.get("market"), dict) else {}
        btype = g.get("type") if isinstance(g.get("type"), dict) else {}
        add(media.get("shortName") or "", market.get("type") or "", btype.get("shortName") or "")

    for b in comp.get("broadcasts") or []:
        if not isinstance(b, dict):
            continue
        if isinstance(b.get("media"), dict):
            market = b.get("market") if isinstance(b.get("market"), dict) else {}
            btype = b.get("type") if isinstance(b.get("type"), dict) else {}
            add(b["media"].get("shortName") or "", market.get("type") or "", btype.get("shortName") or "")
        elif isinstance(b.get("names"), list):
            mkt = str(b.get("market") or "")
            for n in b["names"]:
                add(str(n or ""), mkt, "")

    return out[:10]


def parse_event(ev: dict[str, Any]) -> dict[str, Any] | None:
    if not isinstance(ev, dict):
        return None
    comps = ev.get("competitions")
    if not isinstance(comps, list) or not comps or not isinstance(comps[0], dict):
        return None
    comp = comps[0]
    competitors = comp.get("competitors")
    if not isinstance(competitors, list) or len(competitors) < 2:
        return None

    home_raw = None
    away_raw = None
    for c in competitors:
        if not isinstance(c, dict):
            continue
        ha = str(c.get("homeAway") or "").lower()
        if ha == "home":
            home_raw = c
        elif ha == "away":
            away_raw = c
    if not home_raw or not away_raw:
        home_raw, away_raw = competitors[0], competitors[1]

    def side(c: dict[str, Any]) -> dict[str, Any]:
        team = c.get("team") if isinstance(c.get("team"), dict) else {}
        raw_abbr = str(team.get("abbreviation") or "").upper()
        code = _norm_code(raw_abbr) or _trunc(raw_abbr, 6)
        return {
            "abbr": code,
            "name": _trunc(team.get("shortDisplayName") or team.get("name") or team.get("displayName") or code, 28),
            "score": _extract_score(c),
            "winner": bool(c.get("winner", False)),
            "record": _extract_record(c),
        }

    st_obj = comp.get("status") if isinstance(comp.get("status"), dict) else {}
    st_type = st_obj.get("type") if isinstance(st_obj.get("type"), dict) else {}
    state = str(st_type.get("state") or "pre").lower()
    if state not in ("pre", "in", "post"):
        state = "pre"

    if state == "in":
        period = int(st_obj.get("period") or 0)
        clock = _trunc(st_obj.get("displayClock") or "", 12)
        short_detail = _trunc(st_type.get("shortDetail") or "", 28)
        if short_detail:
            status_text = short_detail
        elif period > 0 and clock:
            q = f"OT{period - 4}" if period > 4 else f"Q{period}"
            status_text = f"{q} · {clock}"
        else:
            status_text = "LIVE"
    elif state == "post":
        status_text = _trunc(st_type.get("shortDetail") or "Final", 24)
    else:
        status_text = _trunc(st_type.get("shortDetail") or "", 28)

    venue_obj = comp.get("venue") if isinstance(comp.get("venue"), dict) else {}
    venue = _trunc(venue_obj.get("fullName") or "", 48)
    gid = _trunc(ev.get("id") or comp.get("id") or "", 32)
    epoch = _parse_iso_epoch(comp.get("date") or ev.get("date"))

    return {
        "id": gid,
        "espnId": gid,
        "nbaGameId": "",
        "videoLinks": {},
        "epochSec": epoch,
        "state": state,
        "statusText": status_text,
        "venue": venue,
        "home": side(home_raw),
        "away": side(away_raw),
        "broadcasts": _extract_broadcasts(comp),
    }


def _enrich_game(g: dict[str, Any], nba_index: dict[str, dict[str, Any]]) -> None:
    if not nba_index:
        return
    away = _norm_code((g.get("away") or {}).get("abbr"))
    home = _norm_code((g.get("home") or {}).get("abbr"))
    ep = int(g.get("epochSec") or 0)
    if not away or not home or ep <= 0:
        return
    day_idx = ep // 86400
    hit = (
        nba_index.get(f"{away}:{home}:{day_idx}")
        or nba_index.get(f"{away}:{home}:{day_idx - 1}")
        or nba_index.get(f"{away}:{home}:{day_idx + 1}")
    )
    if hit:
        g["nbaGameId"] = str(hit.get("nbaGameId") or "")
        vlinks = hit.get("videoLinks")
        if isinstance(vlinks, dict):
            g["videoLinks"] = vlinks


def _load_team_schedule_cached(team_code: str, force: bool, base_url: str, *, allow_test_host: str | None = None, ssl_ctx: ssl.SSLContext | None = None) -> dict[str, Any]:
    tid = TEAM_ESPN_IDS[team_code]
    cache_path = os.path.join(_cache_dir(), f"sched_{tid}.json")
    if not force:
        try:
            st = os.lstat(cache_path)
            if stat.S_ISREG(st.st_mode) and st.st_uid == os.getuid() and (time.time() - st.st_mtime) < SCHEDULE_CACHE_TTL_SEC:
                raw = _open_private_read(cache_path, MAX_RESPONSE_BYTES)
                if raw:
                    return json.loads(raw.decode("utf-8"))
        except OSError:
            pass
    data = fetch_espn_json(f"{base_url}/teams/{tid}/schedule", allow_test_host=allow_test_host, ssl_ctx=ssl_ctx)
    try:
        _write_private_atomic(cache_path, json.dumps(data).encode("utf-8"))
    except OSError:
        pass
    return data


def _merge_broadcasts(primary: list[dict[str, str]], secondary: list[dict[str, str]]) -> list[dict[str, str]]:
    out: list[dict[str, str]] = []
    seen: set[str] = set()
    for src in (primary, secondary):
        for b in src or []:
            key = str(b.get("name") or "").lower()
            if key and key not in seen:
                seen.add(key)
                out.append(b)
    return out[:10]


def build_snapshot(
    cfg: dict[str, Any],
    *,
    force: bool = False,
    base_url: str = ESPN_BASE,
    nba_schedule_url: str | None = None,
    standings_url: str | None = None,
    logo_base_url: str | None = None,
    allow_test_host: str | None = None,
    ssl_ctx: ssl.SSLContext | None = None,
    fetch_logos: bool = True,
) -> dict[str, Any]:
    now_epoch = int(time.time())
    teams: list[str] = list(cfg.get("teams") or [])
    my_services: list[str] = list(cfg.get("myServices") or [])

    sb_data = fetch_espn_json(f"{base_url}/scoreboard", allow_test_host=allow_test_host, ssl_ctx=ssl_ctx)
    nba_index = _load_nba_deeplink_index(
        force=force,
        nba_schedule_url=nba_schedule_url,
        allow_test_host=allow_test_host,
        ssl_ctx=ssl_ctx,
    )

    league_games: list[dict[str, Any]] = []
    live_by_id: dict[str, dict[str, Any]] = {}
    for ev in sb_data.get("events") or []:
        g = parse_event(ev)
        if g:
            _enrich_game(g, nba_index)
            league_games.append(g)
            if g["id"]:
                live_by_id[g["id"]] = g

    state_rank = {"in": 0, "pre": 1, "post": 2}
    league_games.sort(key=lambda g: (state_rank.get(g["state"], 1), g["epochSec"]))

    team_games_by_id: dict[str, dict[str, Any]] = {}
    for code in teams:
        if code not in TEAM_ESPN_IDS:
            continue
        sch = _load_team_schedule_cached(code, force=force, base_url=base_url, allow_test_host=allow_test_host, ssl_ctx=ssl_ctx)
        for ev in sch.get("events") or []:
            g = parse_event(ev)
            if not g or not g["id"]:
                continue
            gid = g["id"]
            if gid in live_by_id:
                lg = live_by_id[gid]
                merged = dict(lg)
                merged["broadcasts"] = _merge_broadcasts(lg.get("broadcasts") or [], g.get("broadcasts") or [])
                if not merged.get("venue") and g.get("venue"):
                    merged["venue"] = g["venue"]
                team_games_by_id[gid] = merged
            elif gid in team_games_by_id:
                team_games_by_id[gid]["broadcasts"] = _merge_broadcasts(
                    team_games_by_id[gid].get("broadcasts") or [], g.get("broadcasts") or []
                )
            else:
                _enrich_game(g, nba_index)
                team_games_by_id[gid] = g

    live_games: list[dict[str, Any]] = []
    upcoming_games: list[dict[str, Any]] = []
    recent_games: list[dict[str, Any]] = []

    for g in team_games_by_id.values():
        if g["state"] == "in":
            live_games.append(g)
        elif g["state"] == "pre":
            if g["epochSec"] == 0 or g["epochSec"] >= now_epoch - 10800:
                upcoming_games.append(g)
        elif g["state"] == "post":
            recent_games.append(g)

    live_games.sort(key=lambda g: g["epochSec"])
    upcoming_games.sort(key=lambda g: g["epochSec"])
    recent_games.sort(key=lambda g: g["epochSec"], reverse=True)

    live_slice = live_games[:12]
    upcoming_slice = upcoming_games[:20]
    recent_slice = recent_games[:16]
    league_slice = league_games[:20]

    # Collect current W-L records from today's scoreboard, then backfill any
    # missing pre/live game records (e.g. future games from team schedules)
    # via cached conference standings.
    team_records: dict[str, str] = {}
    for g in league_games:
        for side_key in ("away", "home"):
            side_obj = g.get(side_key) or {}
            abbr = _norm_code(side_obj.get("abbr"))
            rec = str(side_obj.get("record") or "").strip()
            if abbr and rec:
                team_records[abbr] = rec

    def _missing_current_record() -> bool:
        for g in (*live_slice, *upcoming_slice, *league_slice):
            if g.get("state") not in ("pre", "in"):
                continue
            for side_key in ("away", "home"):
                side_obj = g.get(side_key) or {}
                if not str(side_obj.get("record") or "").strip():
                    abbr = _norm_code(side_obj.get("abbr"))
                    if abbr and abbr not in team_records:
                        return True
        return False

    if _missing_current_record() and (standings_url is not None or allow_test_host is None):
        try:
            st_data = fetch_standings(
                force=force,
                standings_url=standings_url or ESPN_STANDINGS_URL,
                allow_test_host=allow_test_host,
                ssl_ctx=ssl_ctx,
            )
            for conf_key in ("east", "west"):
                for row in st_data.get(conf_key) or []:
                    if not isinstance(row, dict):
                        continue
                    abbr = _norm_code(row.get("abbr"))
                    if abbr and abbr not in team_records and "w" in row and "l" in row:
                        w = max(0, int(row.get("w") or 0))
                        l = max(0, int(row.get("l") or 0))
                        team_records[abbr] = f"{w}-{l}"
        except Exception:
            pass

    if team_records:
        for g in (*live_slice, *upcoming_slice, *league_slice):
            if g.get("state") not in ("pre", "in"):
                continue
            for side_key in ("away", "home"):
                side_obj = g.get(side_key)
                if not isinstance(side_obj, dict):
                    continue
                if not str(side_obj.get("record") or "").strip():
                    abbr = _norm_code(side_obj.get("abbr"))
                    if abbr and abbr in team_records:
                        side_obj["record"] = team_records[abbr]

    # Cache all 30 team logos lazily on first snapshot (takes ~0.3s once, then 0ms forever).
    logo_dir = _logos_dir()
    verified_logos: list[str] = []
    if fetch_logos:
        logo_dir, _ = ensure_team_logos(
            list(TEAM_ESPN_IDS.keys()),
            logo_base_url=logo_base_url,
            allow_test_host=allow_test_host,
            ssl_ctx=ssl_ctx,
        )
        logo_dir, verified_logos = _scan_cached_logos(prune_invalid=True)
    else:
        logo_dir, verified_logos = _scan_cached_logos(prune_invalid=True)

    return {
        "ok": True,
        "configured": len(teams) > 0,
        "teams": teams,
        "myServices": my_services,
        "nowEpochSec": now_epoch,
        "logoDir": logo_dir,
        "logosReady": len(verified_logos),
        "verifiedLogos": verified_logos,
        "liveGames": live_slice,
        "upcomingGames": upcoming_slice,
        "recentGames": recent_slice,
        "leagueGames": league_slice,
    }


def _parse_float(val: Any) -> float:
    s = str(val or "").strip().replace("%", "")
    if not s:
        return 0.0
    if "-" in s and not s.startswith("-"):
        s = s.split("-", 1)[0]
    try:
        return float(s)
    except ValueError:
        return 0.0


def _parse_int_safe(val: Any) -> int:
    try:
        return int(round(float(str(val or "0").strip())))
    except ValueError:
        return 0


def parse_game_summary(event_id: str, raw: dict[str, Any], bref_index: dict[str, Any] | None = None) -> dict[str, Any]:
    header = raw.get("header") if isinstance(raw.get("header"), dict) else {}
    comps = header.get("competitions") or []
    comp = comps[0] if comps and isinstance(comps[0], dict) else {}

    st_type = ((comp.get("status") or {}).get("type") or {})
    state = str(st_type.get("state") or "pre").lower()
    if state not in ("pre", "in", "post"):
        state = "pre"
    status_text = _trunc(st_type.get("shortDetail") or st_type.get("description") or "", 28)

    def make_side(c: dict[str, Any] | None) -> dict[str, Any]:
        c = c if isinstance(c, dict) else {}
        tm = c.get("team") if isinstance(c.get("team"), dict) else {}
        abbr = _norm_code(tm.get("abbreviation")) or _trunc(tm.get("abbreviation") or "", 6).upper()
        name = _trunc(tm.get("shortDisplayName") or tm.get("name") or abbr, 24)
        lscores: list[str] = []
        for ls in c.get("linescores") or []:
            if isinstance(ls, dict):
                dv = _trunc(ls.get("displayValue") or ls.get("value") or "", 6)
                if dv:
                    lscores.append(dv)
        rec = _extract_record(c)
        return {
            "abbr": abbr,
            "name": name,
            "score": _extract_score(c),
            "record": rec,
            "linescores": lscores[:8],
            "players": [],
            "dnpNames": [],
            "leaders": [],
        }

    home_raw = None
    away_raw = None
    for c in comp.get("competitors") or []:
        if not isinstance(c, dict):
            continue
        ha = str(c.get("homeAway") or "").lower()
        if ha == "home":
            home_raw = c
        elif ha == "away":
            away_raw = c
    away_side = make_side(away_raw)
    home_side = make_side(home_raw)

    by_code: dict[str, dict[str, Any]] = {}
    if away_side["abbr"]:
        by_code[away_side["abbr"]] = away_side
    if home_side["abbr"]:
        by_code[home_side["abbr"]] = home_side

    boxscore = raw.get("boxscore") if isinstance(raw.get("boxscore"), dict) else {}

    # 1. Player box scores
    for p_team in boxscore.get("players") or []:
        if not isinstance(p_team, dict):
            continue
        t_code = _norm_code((p_team.get("team") or {}).get("abbreviation"))
        target = by_code.get(t_code)
        if not target:
            continue
        stat_groups = p_team.get("statistics") or []
        if not stat_groups or not isinstance(stat_groups[0], dict):
            continue
        grp = stat_groups[0]
        labels = [str(lb or "").strip().upper() for lb in (grp.get("labels") or [])]
        idx_map = {lb: i for i, lb in enumerate(labels)}

        def col(arr: list[Any], key: str, default: str = "-") -> str:
            i = idx_map.get(key)
            if i is None or i >= len(arr):
                return default
            v = _trunc(arr[i], 10)
            return v if v else default

        active_players: list[dict[str, Any]] = []
        dnp_names: list[str] = []
        for ath in grp.get("athletes") or []:
            if not isinstance(ath, dict):
                continue
            info = ath.get("athlete") if isinstance(ath.get("athlete"), dict) else {}
            full_name = _trunc(info.get("displayName") or info.get("shortName") or "", 40)
            name = _trunc(info.get("shortName") or full_name, 24)
            if not name:
                continue
            aid_str = str(info.get("id") or "").strip()
            aid_clean = aid_str if _ATHLETE_ID_RE.fullmatch(aid_str) else ""
            pos = _trunc((info.get("position") or {}).get("abbreviation") or "", 4)
            jersey = _trunc(info.get("jersey") or "", 4)
            starter = bool(ath.get("starter"))
            dnp = bool(ath.get("didNotPlay"))
            stats_arr = ath.get("stats") if isinstance(ath.get("stats"), list) else []
            if dnp or not stats_arr:
                dnp_names.append(name)
                continue
            active_players.append({
                "id": aid_clean,
                "name": name,
                "fullName": full_name or name,
                "brefUrl": resolve_bref_url(full_name or name, bref_index),
                "pos": pos,
                "jersey": jersey,
                "starter": starter,
                "min": col(stats_arr, "MIN", "0"),
                "pts": col(stats_arr, "PTS", "0"),
                "reb": col(stats_arr, "REB", "0"),
                "ast": col(stats_arr, "AST", "0"),
                "stl": col(stats_arr, "STL", "0"),
                "blk": col(stats_arr, "BLK", "0"),
                "to": col(stats_arr, "TO", "0"),
                "fg": col(stats_arr, "FG", "0-0"),
                "tp": col(stats_arr, "3PT", "0-0"),
                "ft": col(stats_arr, "FT", "0-0"),
                "pm": col(stats_arr, "+/-", "0"),
            })

        active_players.sort(
            key=lambda pl: (
                0 if pl["starter"] else 1,
                -_parse_int_safe(pl["pts"]),
                -_parse_int_safe(pl["min"]),
            )
        )
        target["players"] = active_players[:20]
        target["dnpNames"] = dnp_names[:10]

    has_boxscore = bool(away_side["players"] or home_side["players"])

    # 2. Team season / game leaders (shown for upcoming games or summary context)
    cat_labels = {
        "pointsPerGame": "PPG",
        "reboundsPerGame": "RPG",
        "assistsPerGame": "APG",
        "points": "PTS",
        "rebounds": "REB",
        "assists": "AST",
    }
    for l_team in raw.get("leaders") or []:
        if not isinstance(l_team, dict):
            continue
        t_code = _norm_code((l_team.get("team") or {}).get("abbreviation"))
        target = by_code.get(t_code)
        if not target:
            continue
        leaders_out: list[dict[str, str]] = []
        for cat in l_team.get("leaders") or []:
            if not isinstance(cat, dict):
                continue
            cname = str(cat.get("name") or "")
            short_cat = cat_labels.get(cname) or _trunc(cat.get("shortDisplayName") or cat.get("displayName") or cname, 8)
            entries = cat.get("leaders") or []
            if not entries or not isinstance(entries[0], dict):
                continue
            top = entries[0]
            info = top.get("athlete") if isinstance(top.get("athlete"), dict) else {}
            full_name = _trunc(info.get("displayName") or info.get("shortName") or "", 40)
            pname = _trunc(info.get("shortName") or full_name, 24)
            aid_str = str(info.get("id") or "").strip()
            aid_clean = aid_str if _ATHLETE_ID_RE.fullmatch(aid_str) else ""
            pos = _trunc((info.get("position") or {}).get("abbreviation") or "", 4)
            val = _trunc(top.get("displayValue") or (top.get("mainStat") or {}).get("value") or "", 12)
            if pname and val:
                leaders_out.append({
                    "id": aid_clean,
                    "category": short_cat,
                    "name": pname,
                    "fullName": full_name or pname,
                    "brefUrl": resolve_bref_url(full_name or pname, bref_index),
                    "pos": pos,
                    "value": val,
                })
        target["leaders"] = leaders_out[:4]

    # 3. Side-by-side team statistics
    t_stat_maps: dict[str, dict[str, str]] = {}
    for t_entry in boxscore.get("teams") or []:
        if not isinstance(t_entry, dict):
            continue
        t_code = _norm_code((t_entry.get("team") or {}).get("abbreviation"))
        if not t_code:
            continue
        smap: dict[str, str] = {}
        for st in t_entry.get("statistics") or []:
            if isinstance(st, dict):
                k = str(st.get("name") or "").strip()
                v = _trunc(st.get("displayValue") or "", 20)
                if k and v:
                    smap[k] = v
        t_stat_maps[t_code] = smap

    amap = t_stat_maps.get(away_side["abbr"], {})
    hmap = t_stat_maps.get(home_side["abbr"], {})
    team_stats: list[dict[str, Any]] = []

    def add_stat_row(
        key: str,
        label: str,
        a_disp: str,
        h_disp: str,
        a_num: float,
        h_num: float,
        lower_better: bool = False,
    ) -> None:
        if not a_disp and not h_disp:
            return
        team_stats.append({
            "key": key,
            "label": label,
            "awayDisplay": a_disp or "-",
            "homeDisplay": h_disp or "-",
            "awayNum": a_num,
            "homeNum": h_num,
            "lowerBetter": lower_better,
        })

    if has_boxscore or "fieldGoalsMade-fieldGoalsAttempted" in amap or "fieldGoalsMade-fieldGoalsAttempted" in hmap:
        def fmt_shot(m: dict[str, str], made_key: str, pct_key: str) -> tuple[str, float]:
            ma = m.get(made_key, "")
            pct = m.get(pct_key, "")
            if ma and pct:
                p_clean = pct if pct.endswith("%") else f"{pct}%"
                return f"{ma} ({p_clean})", _parse_float(pct)
            if pct:
                p_clean = pct if pct.endswith("%") else f"{pct}%"
                return p_clean, _parse_float(pct)
            return ma, _parse_float(ma)

        a_d, a_n = fmt_shot(amap, "fieldGoalsMade-fieldGoalsAttempted", "fieldGoalPct")
        h_d, h_n = fmt_shot(hmap, "fieldGoalsMade-fieldGoalsAttempted", "fieldGoalPct")
        add_stat_row("fg", "FG", a_d, h_d, a_n, h_n)

        a_d, a_n = fmt_shot(amap, "threePointFieldGoalsMade-threePointFieldGoalsAttempted", "threePointFieldGoalPct")
        h_d, h_n = fmt_shot(hmap, "threePointFieldGoalsMade-threePointFieldGoalsAttempted", "threePointFieldGoalPct")
        add_stat_row("tp", "3PT", a_d, h_d, a_n, h_n)

        a_d, a_n = fmt_shot(amap, "freeThrowsMade-freeThrowsAttempted", "freeThrowPct")
        h_d, h_n = fmt_shot(hmap, "freeThrowsMade-freeThrowsAttempted", "freeThrowPct")
        add_stat_row("ft", "FT", a_d, h_d, a_n, h_n)

        def fmt_reb(m: dict[str, str]) -> tuple[str, float]:
            tot = m.get("totalRebounds", "")
            off = m.get("offensiveRebounds", "")
            if tot and off:
                return f"{tot} ({off} off)", _parse_float(tot)
            return tot, _parse_float(tot)

        a_d, a_n = fmt_reb(amap)
        h_d, h_n = fmt_reb(hmap)
        add_stat_row("reb", "Rebounds", a_d, h_d, a_n, h_n)

        for key, label, espn_key, low_b in (
            ("ast", "Assists", "assists", False),
            ("stl", "Steals", "steals", False),
            ("blk", "Blocks", "blocks", False),
            ("to", "Turnovers", "totalTurnovers", True),
            ("pip", "Pts in Paint", "pointsInPaint", False),
            ("fb", "Fast Break", "fastBreakPoints", False),
            ("lead", "Biggest Lead", "largestLead", False),
        ):
            av = amap.get(espn_key) or (amap.get("turnovers", "") if espn_key == "totalTurnovers" else "")
            hv = hmap.get(espn_key) or (hmap.get("turnovers", "") if espn_key == "totalTurnovers" else "")
            add_stat_row(key, label, av, hv, _parse_float(av), _parse_float(hv), lower_better=low_b)
    else:
        # Upcoming pre-game season averages
        for key, label, espn_key, suffix, low_b, compare_bar in (
            ("ppg", "Pts / Game", "avgPoints", "", False, True),
            ("oppg", "Opp Pts / G", "avgPointsAgainst", "", True, True),
            ("fgp", "FG %", "fieldGoalPct", "%", False, True),
            ("tpp", "3P %", "threePointFieldGoalPct", "%", False, True),
            ("rpg", "Reb / Game", "avgRebounds", "", False, True),
            ("apg", "Ast / Game", "avgAssists", "", False, True),
            ("spg", "Stl / Game", "avgSteals", "", False, True),
            ("bpg", "Blk / Game", "avgBlocks", "", False, True),
            ("topg", "TO / Game", "avgTotalTurnovers", "", True, True),
            ("l10", "Last 10", "Last Ten Games", "", False, True),
            ("strk", "Streak", "streak", "", False, False),
        ):
            av = amap.get(espn_key, "")
            hv = hmap.get(espn_key, "")
            if suffix and av and not av.endswith(suffix):
                av = av + suffix
            if suffix and hv and not hv.endswith(suffix):
                hv = hv + suffix
            an = _parse_float(av) if compare_bar else 0.0
            hn = _parse_float(hv) if compare_bar else 0.0
            add_stat_row(key, label, av, hv, an, hn, lower_better=low_b)

    return {
        "ok": True,
        "eventId": event_id,
        "state": state,
        "statusText": status_text,
        "hasBoxscore": has_boxscore,
        "away": away_side,
        "home": home_side,
        "teamStats": team_stats,
    }


def fetch_game_stats(
    event_id: str,
    *,
    force: bool = False,
    base_url: str = ESPN_BASE,
    allow_test_host: str | None = None,
    ssl_ctx: ssl.SSLContext | None = None,
) -> dict[str, Any]:
    eid = str(event_id or "").strip()
    if not _ESPN_EVENT_ID_RE.match(eid):
        raise ValueError("Invalid ESPN event ID")

    cache_path = os.path.join(_cache_dir(), f"stats_{eid}_v2.json")
    if not force:
        try:
            st = os.lstat(cache_path)
            if stat.S_ISREG(st.st_mode) and st.st_uid == os.getuid():
                age = time.time() - st.st_mtime
                if age < STATS_POST_CACHE_TTL_SEC:
                    raw = _open_private_read(cache_path, MAX_RESPONSE_BYTES)
                    if raw:
                        cached = json.loads(raw.decode("utf-8"))
                        if isinstance(cached, dict) and cached.get("ok"):
                            ttl = STATS_POST_CACHE_TTL_SEC if cached.get("state") == "post" else STATS_LIVE_CACHE_TTL_SEC
                            if age < ttl:
                                return cached
        except Exception:
            pass

    data = fetch_espn_json(f"{base_url}/summary?event={eid}", allow_test_host=allow_test_host, ssl_ctx=ssl_ctx)
    bref_idx = _load_bref_index(force=False, allow_network=(allow_test_host is None))
    parsed = parse_game_summary(eid, data, bref_index=bref_idx)
    try:
        _write_private_atomic(cache_path, json.dumps(parsed).encode("utf-8"))
    except OSError:
        pass
    return parsed


def parse_standings(raw: dict[str, Any]) -> dict[str, Any]:
    east: list[dict[str, Any]] = []
    west: list[dict[str, Any]] = []

    def _fmt_diff(raw_diff: str) -> str:
        s = raw_diff.strip()
        if not s:
            return "0.0"
        try:
            v = float(s)
            if v > 0:
                return f"+{v:.1f}"
            return f"{v:.1f}"
        except ValueError:
            return s

    for child in raw.get("children") or []:
        if not isinstance(child, dict):
            continue
        cname = str(child.get("name") or child.get("abbreviation") or "").lower()
        target = east if "east" in cname else (west if "west" in cname else None)
        if target is None:
            continue
        entries = ((child.get("standings") or {}).get("entries")) or []
        for ent in entries:
            if not isinstance(ent, dict):
                continue
            tm = ent.get("team") if isinstance(ent.get("team"), dict) else {}
            abbr = _norm_code(tm.get("abbreviation"))
            if not abbr:
                continue
            name = _trunc(tm.get("shortDisplayName") or tm.get("name") or abbr, 22)
            smap: dict[str, str] = {}
            vmap: dict[str, float] = {}
            for st in ent.get("stats") or []:
                if not isinstance(st, dict):
                    continue
                k = str(st.get("name") or "").strip()
                if not k:
                    continue
                dv = _trunc(st.get("displayValue") or "", 14)
                if dv:
                    smap[k] = dv
                val = st.get("value")
                if isinstance(val, (int, float)):
                    vmap[k] = float(val)

            seed = int(round(vmap.get("playoffSeed", _parse_float(smap.get("playoffSeed", "99")))))
            wins = int(round(vmap.get("wins", _parse_float(smap.get("wins", "0")))))
            losses = int(round(vmap.get("losses", _parse_float(smap.get("losses", "0")))))
            win_pct_val = vmap.get("winPercent", _parse_float(smap.get("winPercent", "0")))
            pct = smap.get("winPercent") or f"{win_pct_val:.3f}".lstrip("0")
            gb = smap.get("gamesBehind") or "-"
            if gb in ("0", "0.0"):
                gb = "-"
            target.append({
                "seed": seed if 1 <= seed <= 15 else 99,
                "abbr": abbr,
                "name": name,
                "w": wins,
                "l": losses,
                "pct": pct,
                "gb": gb,
                "l10": smap.get("Last Ten Games") or "-",
                "streak": smap.get("streak") or "-",
                "diff": _fmt_diff(smap.get("differential") or ""),
                "home": smap.get("Home") or "-",
                "away": smap.get("Road") or "-",
                "_pctVal": win_pct_val,
            })

    for conf_list in (east, west):
        conf_list.sort(key=lambda r: (r["seed"], -r["_pctVal"], -r["w"], r["abbr"]))
        for idx, row in enumerate(conf_list, start=1):
            if row["seed"] > 15:
                row["seed"] = idx
            row.pop("_pctVal", None)

    season_obj = raw.get("season") if isinstance(raw.get("season"), dict) else {}
    season_label = _trunc(season_obj.get("displayName") or str(season_obj.get("year") or ""), 20)
    return {
        "ok": True,
        "season": season_label,
        "east": east[:15],
        "west": west[:15],
    }


def fetch_standings(
    *,
    force: bool = False,
    standings_url: str = ESPN_STANDINGS_URL,
    allow_test_host: str | None = None,
    ssl_ctx: ssl.SSLContext | None = None,
) -> dict[str, Any]:
    cache_path = os.path.join(_cache_dir(), "standings.json")
    if not force:
        try:
            st = os.lstat(cache_path)
            if (
                stat.S_ISREG(st.st_mode)
                and st.st_uid == os.getuid()
                and (time.time() - st.st_mtime) < STANDINGS_CACHE_TTL_SEC
            ):
                raw = _open_private_read(cache_path, MAX_RESPONSE_BYTES)
                if raw:
                    cached = json.loads(raw.decode("utf-8"))
                    if isinstance(cached, dict) and cached.get("ok"):
                        return cached
        except Exception:
            pass

    data = fetch_espn_json(standings_url, allow_test_host=allow_test_host, ssl_ctx=ssl_ctx)
    parsed = parse_standings(data)
    try:
        _write_private_atomic(cache_path, json.dumps(parsed).encode("utf-8"))
    except OSError:
        pass
    return parsed


# ==================== PLAYER SEARCH, SEASON STATS & BASKETBALL-REFERENCE ====================


def _fold_player_name(name: str, *, strip_suffix: bool = False) -> str:
    s = unicodedata.normalize("NFKD", str(name or "")).encode("ascii", "ignore").decode("ascii").lower()
    if strip_suffix:
        s = re.sub(r"\b(?:jr|sr|ii|iii|iv|v)\b\.?", "", s)
    return "".join(ch for ch in s if ch.isalnum())


def parse_bref_csv(csv_text: str) -> dict[str, dict[str, str]]:
    """Parse Basketball-Reference players_search_list.csv into exact & suffix-stripped lookup maps."""
    exact_cand: dict[str, tuple[int, str, str]] = {}
    nosuf_cand: dict[str, tuple[int, str, str]] = {}
    for row in csv.reader(io.StringIO(csv_text)):
        if len(row) < 4:
            continue
        bid = row[0].strip().lower()
        name = row[1].strip()
        years = row[2].strip()
        active = 1 if row[3].strip() == "1" else 0
        if not name or not _BREF_ID_RE.fullmatch(bid):
            continue
        score = (active, years, bid)
        k_exact = _fold_player_name(name, strip_suffix=False)
        if k_exact:
            prev = exact_cand.get(k_exact)
            if prev is None or score > prev:
                exact_cand[k_exact] = score
        k_nosuf = _fold_player_name(name, strip_suffix=True)
        if k_nosuf:
            prev = nosuf_cand.get(k_nosuf)
            if prev is None or score > prev:
                nosuf_cand[k_nosuf] = score
    return {
        "exact": {k: v[2] for k, v in exact_cand.items()},
        "nosuf": {k: v[2] for k, v in nosuf_cand.items()},
    }


def _load_bref_index(
    *,
    force: bool = False,
    allow_network: bool = True,
    bref_url: str = BREF_INDEX_URL,
    allow_test_host: str | None = None,
    ssl_ctx: ssl.SSLContext | None = None,
) -> dict[str, dict[str, str]]:
    cache_path = os.path.join(_cache_dir(), "bref_players.json")
    if not force:
        try:
            st = os.lstat(cache_path)
            if stat.S_ISREG(st.st_mode) and st.st_uid == os.getuid():
                age = time.time() - st.st_mtime
                if age < BREF_CACHE_TTL_SEC or not allow_network:
                    raw = _open_private_read(cache_path, MAX_RESPONSE_BYTES)
                    if raw:
                        obj = json.loads(raw.decode("utf-8"))
                        if isinstance(obj, dict) and isinstance(obj.get("exact"), dict):
                            return obj
        except Exception:
            pass
    if not allow_network:
        return {"exact": {}, "nosuf": {}}
    try:
        raw, resp_headers = _fetch_https_bytes(
            bref_url,
            allow_test_host or BREF_HOST,
            max_bytes=MAX_RESPONSE_BYTES,
            extra_headers={"Accept": "text/csv,*/*", "Accept-Encoding": "gzip"},
            ssl_ctx=ssl_ctx,
        )
        if resp_headers.get("content-encoding", "").lower() == "gzip" or raw[:2] == b"\x1f\x8b":
            raw = _safe_decompress_gzip(raw)
        idx = parse_bref_csv(raw.decode("utf-8", errors="ignore"))
        if idx["exact"]:
            try:
                _write_private_atomic(cache_path, json.dumps(idx).encode("utf-8"))
            except OSError:
                pass
        return idx
    except Exception:
        # Fallback to stale local cache if Basketball-Reference is momentarily unreachable.
        raw = _open_private_read(cache_path, MAX_RESPONSE_BYTES)
        if raw:
            try:
                obj = json.loads(raw.decode("utf-8"))
                if isinstance(obj, dict) and isinstance(obj.get("exact"), dict):
                    return obj
            except Exception:
                pass
        return {"exact": {}, "nosuf": {}}


def resolve_bref_url(full_name: str, bref_index: dict[str, Any] | None = None) -> str:
    clean = _trunc(full_name, 48)
    if not clean:
        return f"https://{BREF_HOST}/"
    if isinstance(bref_index, dict):
        exact = bref_index.get("exact") or {}
        nosuf = bref_index.get("nosuf") or {}
        bid = exact.get(_fold_player_name(clean, strip_suffix=False)) or nosuf.get(_fold_player_name(clean, strip_suffix=True)) or ""
        if isinstance(bid, str) and _BREF_ID_RE.fullmatch(bid):
            return f"https://{BREF_HOST}/players/{bid[0]}/{bid}.html"
    return f"https://{BREF_HOST}/search/search.fcgi?search={urllib.parse.quote_plus(clean)}"


def _recent_players_path() -> str:
    return os.path.join(_cache_dir(), "recent_players.json")


def load_recent_players() -> list[dict[str, Any]]:
    raw = _open_private_read(_recent_players_path(), MAX_CONFIG_BYTES)
    if not raw:
        return []
    try:
        arr = json.loads(raw.decode("utf-8"))
        if isinstance(arr, list):
            return [x for x in arr if isinstance(x, dict) and _ATHLETE_ID_RE.fullmatch(str(x.get("id") or ""))][:8]
    except Exception:
        pass
    return []


def record_recent_player(profile: dict[str, Any], limit: int = 6) -> list[dict[str, Any]]:
    aid = str(profile.get("id") or "")
    if not _ATHLETE_ID_RE.fullmatch(aid):
        return load_recent_players()
    seas = profile.get("season") if isinstance(profile.get("season"), dict) else {}
    car = profile.get("career") if isinstance(profile.get("career"), dict) else {}
    src = seas if seas.get("gp") else car
    compact = {
        "id": aid,
        "name": _trunc(profile.get("name") or "", 40),
        "team": _norm_code(profile.get("team")) or _trunc(profile.get("team") or "", 6).upper(),
        "pos": _trunc(profile.get("pos") or "", 4),
        "jersey": _trunc(profile.get("jersey") or "", 4),
        "min": _trunc(src.get("min") or "-", 8),
        "pts": _trunc(src.get("pts") or "-", 8),
        "reb": _trunc(src.get("reb") or "-", 8),
        "ast": _trunc(src.get("ast") or "-", 8),
        "brefUrl": _trunc(profile.get("brefUrl") or "", 160),
    }
    prev = [x for x in load_recent_players() if str(x.get("id") or "") != aid]
    updated = [compact] + prev[: max(0, limit - 1)]
    try:
        _write_private_atomic(_recent_players_path(), json.dumps(updated).encode("utf-8"))
    except OSError:
        pass
    return updated


def clear_recent_players() -> None:
    try:
        _write_private_atomic(_recent_players_path(), b"[]\n")
    except OSError:
        pass


def parse_player_search(raw: dict[str, Any], bref_index: dict[str, Any] | None = None) -> list[dict[str, Any]]:
    out: list[dict[str, Any]] = []
    seen: set[str] = set()
    for it in raw.get("items") or []:
        if not isinstance(it, dict):
            continue
        aid = str(it.get("id") or "").strip()
        if not _ATHLETE_ID_RE.fullmatch(aid) or aid in seen:
            continue
        name = _trunc(it.get("displayName") or it.get("name") or "", 40)
        if not name:
            continue
        team_abbr = ""
        rels = it.get("teamRelationships") or []
        if isinstance(rels, list) and rels and isinstance(rels[0], dict):
            core = rels[0].get("core") if isinstance(rels[0].get("core"), dict) else {}
            team_abbr = _norm_code(core.get("abbreviation")) or _trunc(core.get("abbreviation") or "", 6).upper()
        if not team_abbr and isinstance(it.get("team"), dict):
            team_abbr = _norm_code(it["team"].get("abbreviation")) or _trunc(it["team"].get("abbreviation") or "", 6).upper()
        pos_obj = it.get("position")
        pos = _trunc((pos_obj.get("abbreviation") if isinstance(pos_obj, dict) else pos_obj) or "", 4)
        jersey = _trunc(it.get("jersey") or "", 4)
        seen.add(aid)
        out.append({
            "id": aid,
            "name": name,
            "team": team_abbr,
            "pos": pos,
            "jersey": jersey,
            "brefUrl": resolve_bref_url(name, bref_index),
        })
        if len(out) >= 8:
            break
    return out


def search_players(
    query: str,
    *,
    search_url: str = ESPN_PLAYER_SEARCH_URL,
    bref_url: str = BREF_INDEX_URL,
    allow_test_host: str | None = None,
    ssl_ctx: ssl.SSLContext | None = None,
) -> dict[str, Any]:
    q = " ".join(str(query or "").split())[:48]
    if len(q) < 2:
        return {"ok": True, "query": q, "results": []}
    qs = urllib.parse.urlencode({
        "query": q,
        "limit": "8",
        "type": "player",
        "sport": "basketball",
        "league": "nba",
    })
    url = f"{search_url}?{qs}"
    deadline = time.monotonic() + WALL_DEADLINE_SEC

    def _fetch_search() -> dict[str, Any]:
        raw, _ = _fetch_https_bytes(
            url,
            allow_test_host or ESPN_WEB_HOST,
            max_bytes=MAX_RESPONSE_BYTES,
            extra_headers={"Accept": "application/json"},
            ssl_ctx=ssl_ctx,
            wall_deadline=deadline,
        )
        obj = json.loads(raw.decode("utf-8"))
        return obj if isinstance(obj, dict) else {}

    with concurrent.futures.ThreadPoolExecutor(max_workers=2) as pool:
        f_search = pool.submit(_fetch_search)
        f_bref = pool.submit(
            _load_bref_index,
            force=False,
            allow_network=True,
            bref_url=bref_url,
            allow_test_host=allow_test_host,
            ssl_ctx=ssl_ctx,
        )
        raw_search = f_search.result()
        bref_idx = f_bref.result()

    return {
        "ok": True,
        "query": q,
        "results": parse_player_search(raw_search, bref_idx),
    }


def _parse_stats_split(
    vals: list[Any],
    idx_map: dict[str, int],
    *,
    label: str,
    season_name: str = "",
) -> dict[str, str]:
    if not isinstance(vals, list) or not vals:
        return {}

    def get_col(key: str) -> str:
        i = idx_map.get(key)
        if i is None or i >= len(vals):
            return "-"
        v = _trunc(vals[i], 10)
        return v if v else "-"

    gp = get_col("GP")
    if gp in ("", "-", "0"):
        return {}

    return {
        "label": _trunc(label, 24),
        "season": _trunc(season_name, 16),
        "gp": gp,
        "min": get_col("MIN"),
        "pts": get_col("PTS"),
        "reb": get_col("REB"),
        "ast": get_col("AST"),
        "stl": get_col("STL"),
        "blk": get_col("BLK"),
        "to": get_col("TO"),
        "pf": get_col("PF"),
        "fgPct": get_col("FG%"),
        "tpPct": get_col("3P%"),
        "ftPct": get_col("FT%"),
    }


def _parse_stats_seasons(stats_raw: dict[str, Any]) -> tuple[dict[str, str], dict[str, str], dict[str, str]]:
    """Extract (season, lastSeason, career) per-game average splits from ESPN /stats or /overview."""
    if not isinstance(stats_raw, dict):
        return {}, {}, {}

    # Primary path: /athletes/{id}/stats response with categories[].name == "averages"
    cats = stats_raw.get("categories")
    if isinstance(cats, list) and cats:
        avg_cat = None
        for c in cats:
            if isinstance(c, dict) and str(c.get("name") or "").lower() == "averages":
                avg_cat = c
                break
        if avg_cat is None:
            for c in cats:
                if isinstance(c, dict) and isinstance(c.get("labels"), list):
                    avg_cat = c
                    break
        if isinstance(avg_cat, dict):
            labels = [str(lb or "").strip().upper() for lb in (avg_cat.get("labels") or [])]
            idx_map = {lb: i for i, lb in enumerate(labels)}

            # Group rows by season year; prefer combined Totals row when a player changed teams mid-season.
            by_year: dict[int, tuple[int, int, str, list[Any]]] = {}
            for row in avg_cat.get("statistics") or []:
                if not isinstance(row, dict):
                    continue
                s_obj = row.get("season") if isinstance(row.get("season"), dict) else {}
                year = _parse_int_safe(s_obj.get("year"))
                if year < 1946 or year > 2100:
                    continue
                vals = row.get("stats") if isinstance(row.get("stats"), list) else []
                if not vals:
                    continue
                gp_idx = idx_map.get("GP")
                gp_num = _parse_int_safe(vals[gp_idx]) if (gp_idx is not None and gp_idx < len(vals)) else 0
                if gp_num <= 0:
                    continue
                slug = str(row.get("teamSlug") or "").lower()
                is_totals = 1 if (row.get("teamId") is None or "totals" in slug) else 0
                s_disp = _trunc(s_obj.get("displayName") or str(year), 16)
                cand = (is_totals, gp_num, s_disp, vals)
                prev = by_year.get(year)
                if prev is None or (cand[0], cand[1]) > (prev[0], prev[1]):
                    by_year[year] = cand

            years_sorted = sorted(by_year.keys())
            season_stats: dict[str, str] = {}
            last_season_stats: dict[str, str] = {}
            if years_sorted:
                _, _, cur_disp, cur_vals = by_year[years_sorted[-1]]
                season_stats = _parse_stats_split(cur_vals, idx_map, label="Regular Season", season_name=cur_disp)
            if len(years_sorted) >= 2:
                _, _, prev_disp, prev_vals = by_year[years_sorted[-2]]
                last_season_stats = _parse_stats_split(prev_vals, idx_map, label="Last Season", season_name=prev_disp)

            career_vals = avg_cat.get("totals") if isinstance(avg_cat.get("totals"), list) else []
            career_stats = _parse_stats_split(career_vals, idx_map, label="Career", season_name="Career")
            return season_stats, last_season_stats, career_stats

    # Fallback path: /athletes/{id}/overview statistics.splits format
    stats_block = stats_raw.get("statistics") if isinstance(stats_raw.get("statistics"), dict) else {}
    labels = [str(lb or "").strip().upper() for lb in (stats_block.get("labels") or [])]
    idx_map = {lb: i for i, lb in enumerate(labels)}
    season_stats = {}
    career_stats = {}
    for sp in stats_block.get("splits") or []:
        if not isinstance(sp, dict):
            continue
        sp_name = str(sp.get("displayName") or "").lower()
        vals = sp.get("stats") if isinstance(sp.get("stats"), list) else []
        if "career" in sp_name and not career_stats:
            career_stats = _parse_stats_split(vals, idx_map, label="Career", season_name="Career")
        elif not season_stats:
            season_stats = _parse_stats_split(vals, idx_map, label=str(sp.get("displayName") or "Regular Season"))
    return season_stats, {}, career_stats


def parse_player_gamelog(gamelog_raw: dict[str, Any] | None, limit: int = 10) -> list[dict[str, Any]]:
    """Parse up to `limit` most recent Regular Season / Postseason games from ESPN /gamelog."""
    if not isinstance(gamelog_raw, dict):
        return []

    labels = [str(lb or "").strip().upper() for lb in (gamelog_raw.get("labels") or [])]
    idx_map = {lb: i for i, lb in enumerate(labels)}
    events_meta = gamelog_raw.get("events") if isinstance(gamelog_raw.get("events"), dict) else {}

    rows: list[tuple[int, int, dict[str, Any]]] = []
    seen_ids: set[str] = set()
    seq = 0

    for st in gamelog_raw.get("seasonTypes") or []:
        if not isinstance(st, dict):
            continue
        st_name = str(st.get("displayName") or "").lower()
        if "preseason" in st_name:
            continue
        for cat in st.get("categories") or []:
            if not isinstance(cat, dict):
                continue
            cat_name = str(cat.get("displayName") or "").lower()
            if "preseason" in cat_name:
                continue
            for ev in cat.get("events") or []:
                if not isinstance(ev, dict):
                    continue
                eid = str(ev.get("eventId") or "").strip()
                if not eid or eid in seen_ids:
                    continue
                vals = ev.get("stats") if isinstance(ev.get("stats"), list) else []
                if not vals:
                    continue
                seen_ids.add(eid)
                meta = events_meta.get(eid) if isinstance(events_meta.get(eid), dict) else {}
                epoch = _parse_iso_epoch(meta.get("gameDate"))
                opp_obj = meta.get("opponent") if isinstance(meta.get("opponent"), dict) else {}
                opp_raw = str(opp_obj.get("abbreviation") or "").upper()
                opp = _norm_code(opp_raw) or _trunc(opp_raw, 6)
                at_vs_raw = str(meta.get("atVs") or "").strip().lower()
                at_vs = "@" if at_vs_raw == "@" else "vs"
                res_raw = str(meta.get("gameResult") or "").strip().upper()
                result = res_raw if res_raw in ("W", "L") else ""
                score = _trunc(meta.get("score") or "", 16)

                def get_col(key: str) -> str:
                    i = idx_map.get(key)
                    if i is None or i >= len(vals):
                        return "-"
                    v = _trunc(vals[i], 10)
                    return v if v else "-"

                rows.append((
                    epoch,
                    seq,
                    {
                        "eventId": _trunc(eid, 20),
                        "epochSec": epoch,
                        "atVs": at_vs,
                        "opponent": opp,
                        "result": result,
                        "score": score,
                        "min": get_col("MIN"),
                        "pts": get_col("PTS"),
                        "reb": get_col("REB"),
                        "ast": get_col("AST"),
                        "stl": get_col("STL"),
                        "blk": get_col("BLK"),
                        "to": get_col("TO"),
                        "fg": get_col("FG"),
                        "fgPct": get_col("FG%"),
                        "tp": get_col("3PT"),
                        "tpPct": get_col("3P%"),
                        "ft": get_col("FT"),
                        "ftPct": get_col("FT%"),
                    },
                ))
                seq += 1

    rows.sort(key=lambda item: (-item[0], item[1]))
    cap = max(1, min(20, int(limit)))
    return [item[2] for item in rows[:cap]]


def parse_player_profile(
    athlete_id: str,
    bio_raw: dict[str, Any],
    stats_raw: dict[str, Any],
    bref_index: dict[str, Any] | None = None,
    gamelog_raw: dict[str, Any] | None = None,
) -> dict[str, Any]:
    ath = bio_raw.get("athlete") if isinstance(bio_raw.get("athlete"), dict) else {}
    name = _trunc(ath.get("displayName") or ath.get("fullName") or "", 40)
    tm = ath.get("team") if isinstance(ath.get("team"), dict) else {}
    team_abbr = _norm_code(tm.get("abbreviation")) or _trunc(tm.get("abbreviation") or "", 6).upper()
    team_name = _trunc(tm.get("shortDisplayName") or tm.get("name") or team_abbr, 24)
    pos = _trunc((ath.get("position") or {}).get("abbreviation") or "", 4)
    jersey = _trunc(ath.get("jersey") or "", 4)
    height = _trunc(ath.get("displayHeight") or "", 12)
    weight = _trunc(ath.get("displayWeight") or "", 12)
    age = _parse_int_safe(ath.get("age")) if ath.get("age") is not None else 0
    active = bool(ath.get("active", True))

    season_stats, last_season_stats, career_stats = _parse_stats_seasons(stats_raw)
    last10_games = parse_player_gamelog(gamelog_raw, limit=10)

    return {
        "ok": True,
        "id": athlete_id,
        "name": name,
        "team": team_abbr,
        "teamName": team_name,
        "pos": pos,
        "jersey": jersey,
        "height": height,
        "weight": weight,
        "age": age,
        "active": active,
        "brefUrl": resolve_bref_url(name, bref_index),
        "season": season_stats,
        "lastSeason": last_season_stats,
        "career": career_stats,
        "last10Games": last10_games,
    }


def fetch_player_stats(
    athlete_id: str,
    *,
    force: bool = False,
    athlete_base: str = ESPN_ATHLETE_BASE,
    bref_url: str = BREF_INDEX_URL,
    allow_test_host: str | None = None,
    ssl_ctx: ssl.SSLContext | None = None,
) -> dict[str, Any]:
    aid = str(athlete_id or "").strip()
    if not _ATHLETE_ID_RE.fullmatch(aid):
        raise ValueError("Invalid ESPN athlete ID")

    cache_path = os.path.join(_cache_dir(), f"player_{aid}_v2.json")
    if not force:
        try:
            st = os.lstat(cache_path)
            if (
                stat.S_ISREG(st.st_mode)
                and st.st_uid == os.getuid()
                and (time.time() - st.st_mtime) < PLAYER_STATS_CACHE_TTL_SEC
            ):
                raw_c = _open_private_read(cache_path, MAX_RESPONSE_BYTES)
                if raw_c:
                    cached = json.loads(raw_c.decode("utf-8"))
                    if isinstance(cached, dict) and cached.get("ok") and cached.get("name"):
                        cached["recentPlayers"] = record_recent_player(cached)
                        return cached
        except Exception:
            pass

    deadline = time.monotonic() + WALL_DEADLINE_SEC
    base = athlete_base.rstrip("/")
    host = allow_test_host or ESPN_WEB_HOST

    def _get_json(url: str) -> dict[str, Any]:
        raw, _ = _fetch_https_bytes(
            url,
            host,
            max_bytes=MAX_RESPONSE_BYTES,
            extra_headers={"Accept": "application/json"},
            ssl_ctx=ssl_ctx,
            wall_deadline=deadline,
        )
        obj = json.loads(raw.decode("utf-8"))
        return obj if isinstance(obj, dict) else {}

    def _get_json_optional(url: str) -> dict[str, Any]:
        try:
            return _get_json(url)
        except Exception:
            return {}

    with concurrent.futures.ThreadPoolExecutor(max_workers=4) as pool:
        f_bio = pool.submit(_get_json, f"{base}/{aid}")
        f_stats = pool.submit(_get_json_optional, f"{base}/{aid}/stats")
        f_gamelog = pool.submit(_get_json_optional, f"{base}/{aid}/gamelog")
        f_bref = pool.submit(
            _load_bref_index,
            force=False,
            allow_network=True,
            bref_url=bref_url,
            allow_test_host=allow_test_host,
            ssl_ctx=ssl_ctx,
        )
        bio = f_bio.result()
        stats_data = f_stats.result()
        gamelog_data = f_gamelog.result()
        bref_idx = f_bref.result()

    # Fallback to /overview if /stats was momentarily unavailable or empty.
    if not stats_data or not stats_data.get("categories"):
        ov = _get_json_optional(f"{base}/{aid}/overview")
        if ov:
            stats_data = ov

    profile = parse_player_profile(aid, bio, stats_data, bref_idx, gamelog_raw=gamelog_data)
    if not profile["name"]:
        raise ValueError("Could not load player profile right now")

    try:
        _write_private_atomic(cache_path, json.dumps(profile).encode("utf-8"))
    except OSError:
        pass
    profile["recentPlayers"] = record_recent_player(profile)
    return profile


def _top_players_cache_path() -> str:
    return os.path.join(_cache_dir(), "top_players_v3.json")


def _fmt_avg1(val: Any) -> str:
    s = str(val if val is not None else "").strip()
    if not s or s == "-":
        return "-"
    try:
        return f"{float(s):.1f}"
    except ValueError:
        return _trunc(s, 8)


def _fmt_yahoo_pct1(val: Any) -> str:
    s = str(val if val is not None else "").strip().replace("%", "")
    if not s or s == "-":
        return "-"
    try:
        v = float(s)
        if 0.0 <= v <= 1.0 and (s.startswith(".") or s.startswith("0.") or s == "1.000" or s == "1.0" or s == "1" or s == "0"):
            v *= 100.0
        return f"{v:.1f}"
    except ValueError:
        return _trunc(s, 8)


def load_cached_top_players(*, max_age_sec: int | None = None) -> dict[str, Any] | None:
    cache_path = _top_players_cache_path()
    try:
        st = os.lstat(cache_path)
        if not (stat.S_ISREG(st.st_mode) and st.st_uid == os.getuid()):
            return None
        if max_age_sec is not None and (time.time() - st.st_mtime) >= max_age_sec:
            return None
        raw = _open_private_read(cache_path, MAX_RESPONSE_BYTES)
        if not raw:
            return None
        obj = json.loads(raw.decode("utf-8"))
        if isinstance(obj, dict) and obj.get("ok") and isinstance(obj.get("players"), list) and obj["players"]:
            return obj
    except Exception:
        pass
    return None


def parse_yahoo_top_players(raw: dict[str, Any], limit: int = 20) -> list[dict[str, Any]]:
    """Parse Yahoo Fantasy NBA public read-only players sorted by season average rank (AR)."""
    if not isinstance(raw, dict):
        return []
    fc = raw.get("fantasy_content")
    if not isinstance(fc, dict):
        return []
    game = fc.get("game")
    if not isinstance(game, list) or len(game) < 2 or not isinstance(game[1], dict):
        return []
    players_obj = game[1].get("players")
    if not isinstance(players_obj, dict):
        return []

    cap = max(1, min(25, int(limit)))
    try:
        count = int(players_obj.get("count") or 0)
    except (TypeError, ValueError):
        count = 0

    out: list[dict[str, Any]] = []
    for idx in range(min(count, cap)):
        wrapper = players_obj.get(str(idx))
        if not isinstance(wrapper, dict):
            continue
        p_arr = wrapper.get("player")
        if not isinstance(p_arr, list) or not p_arr or not isinstance(p_arr[0], list):
            continue
        info: dict[str, Any] = {}
        for chunk in p_arr[0]:
            if isinstance(chunk, dict):
                info.update(chunk)
        name_obj = info.get("name") if isinstance(info.get("name"), dict) else {}
        name = _trunc(name_obj.get("full") or "", 40)
        if not name:
            continue
        team = _norm_code(info.get("editorial_team_abbr")) or _trunc(info.get("editorial_team_abbr") or "", 6).upper()
        pos = _trunc(info.get("display_position") or info.get("primary_position") or "", 10)
        jersey = _trunc(info.get("uniform_number") or "", 4)

        stat_map: dict[str, str] = {}
        if len(p_arr) > 1 and isinstance(p_arr[1], dict):
            ps = p_arr[1].get("player_stats")
            if isinstance(ps, dict):
                for s_entry in ps.get("stats") or []:
                    if isinstance(s_entry, dict) and isinstance(s_entry.get("stat"), dict):
                        sid = str(s_entry["stat"].get("stat_id") or "")
                        sval = str(s_entry["stat"].get("value") or "")
                        if sid:
                            stat_map[sid] = sval

        out.append({
            "rank": len(out) + 1,
            "id": "",
            "name": name,
            "team": team,
            "pos": pos,
            "jersey": jersey,
            "gp": _trunc(stat_map.get("0") or "-", 6),
            "min": _fmt_avg1(stat_map.get("2")),
            "pts": _fmt_avg1(stat_map.get("12")),
            "reb": _fmt_avg1(stat_map.get("15")),
            "ast": _fmt_avg1(stat_map.get("16")),
            "stl": _fmt_avg1(stat_map.get("17")),
            "blk": _fmt_avg1(stat_map.get("18")),
            "to": _fmt_avg1(stat_map.get("19")),
            "fgPct": _fmt_yahoo_pct1(stat_map.get("5")),
            "tpPct": _fmt_yahoo_pct1(stat_map.get("11")),
            "ftPct": _fmt_yahoo_pct1(stat_map.get("8")),
        })
    return out


def parse_espn_top_scorers(raw: dict[str, Any], limit: int = 20) -> list[dict[str, Any]]:
    """Fallback parser for ESPN qualified NBA season scoring leaders."""
    if not isinstance(raw, dict):
        return []
    cat_idx: dict[str, dict[str, int]] = {}
    for c in raw.get("categories") or []:
        if not isinstance(c, dict):
            continue
        cname = str(c.get("name") or "")
        names = [str(n or "") for n in (c.get("names") or [])]
        if cname and names:
            cat_idx[cname] = {n: i for i, n in enumerate(names)}

    cap = max(1, min(25, int(limit)))
    out: list[dict[str, Any]] = []
    for entry in raw.get("athletes") or []:
        if not isinstance(entry, dict):
            continue
        ath = entry.get("athlete") if isinstance(entry.get("athlete"), dict) else {}
        aid = str(ath.get("id") or "").strip()
        aid_clean = aid if _ATHLETE_ID_RE.fullmatch(aid) else ""
        name = _trunc(ath.get("displayName") or ath.get("shortName") or "", 40)
        if not name:
            continue
        team = _norm_code(ath.get("teamShortName") or ath.get("teamAbbreviation")) or _trunc(ath.get("teamShortName") or "", 6).upper()
        pos_obj = ath.get("position")
        pos = _trunc((pos_obj.get("abbreviation") if isinstance(pos_obj, dict) else pos_obj) or "", 6)
        jersey = _trunc(ath.get("jersey") or "", 4)

        by_cat: dict[str, list[Any]] = {}
        for c in entry.get("categories") or []:
            if isinstance(c, dict) and isinstance(c.get("totals"), list):
                by_cat[str(c.get("name") or "")] = c["totals"]

        def get_stat(cat_name: str, field: str) -> str:
            idx = (cat_idx.get(cat_name) or {}).get(field)
            vals = by_cat.get(cat_name) or []
            if idx is None or idx >= len(vals):
                return "-"
            return _fmt_avg1(vals[idx])

        gp_idx = (cat_idx.get("general") or {}).get("gamesPlayed")
        gen_vals = by_cat.get("general") or []
        gp = _trunc(gen_vals[gp_idx], 6) if (gp_idx is not None and gp_idx < len(gen_vals)) else "-"

        out.append({
            "rank": len(out) + 1,
            "id": aid_clean,
            "name": name,
            "team": team,
            "pos": pos,
            "jersey": jersey,
            "gp": gp,
            "min": get_stat("general", "avgMinutes"),
            "pts": get_stat("offensive", "avgPoints"),
            "reb": get_stat("general", "avgRebounds"),
            "ast": get_stat("offensive", "avgAssists"),
            "stl": get_stat("defensive", "avgSteals"),
            "blk": get_stat("defensive", "avgBlocks"),
            "to": get_stat("offensive", "avgTurnovers"),
            "fgPct": get_stat("offensive", "fieldGoalPct"),
            "tpPct": get_stat("offensive", "threePointFieldGoalPct"),
            "ftPct": get_stat("offensive", "freeThrowPct"),
        })
        if len(out) >= cap:
            break
    return out


def _resolve_espn_id_for_player(
    name: str,
    team_code: str,
    *,
    search_url: str = ESPN_PLAYER_SEARCH_URL,
    allow_test_host: str | None = None,
    ssl_ctx: ssl.SSLContext | None = None,
    deadline: float | None = None,
) -> str:
    q = " ".join(str(name or "").split())[:48]
    if len(q) < 2:
        return ""
    qs = urllib.parse.urlencode({
        "query": q,
        "limit": "5",
        "type": "player",
        "sport": "basketball",
        "league": "nba",
    })
    try:
        raw, _ = _fetch_https_bytes(
            f"{search_url}?{qs}",
            allow_test_host or ESPN_WEB_HOST,
            max_bytes=MAX_RESPONSE_BYTES,
            extra_headers={"Accept": "application/json"},
            ssl_ctx=ssl_ctx,
            wall_deadline=deadline,
        )
        obj = json.loads(raw.decode("utf-8"))
    except Exception:
        return ""
    candidates = parse_player_search(obj if isinstance(obj, dict) else {}, None)
    if not candidates:
        return ""
    want_exact = _fold_player_name(name, strip_suffix=False)
    want_nosuf = _fold_player_name(name, strip_suffix=True)
    want_team = _norm_code(team_code)

    best_id = ""
    best_score = -1
    for c in candidates:
        cid = str(c.get("id") or "")
        if not _ATHLETE_ID_RE.fullmatch(cid):
            continue
        score = 0
        cf_exact = _fold_player_name(c.get("name") or "", strip_suffix=False)
        cf_nosuf = _fold_player_name(c.get("name") or "", strip_suffix=True)
        if want_exact and cf_exact == want_exact:
            score += 10
        elif want_nosuf and cf_nosuf == want_nosuf:
            score += 8
        if want_team and _norm_code(c.get("team")) == want_team:
            score += 4
        if score > best_score:
            best_score = score
            best_id = cid
    return best_id or str(candidates[0].get("id") or "")


def fetch_top_players(
    *,
    force: bool = False,
    yahoo_url: str = YAHOO_TOP_PLAYERS_URL,
    espn_fallback_url: str = ESPN_TOP_SCORERS_URL,
    search_url: str = ESPN_PLAYER_SEARCH_URL,
    allow_test_host: str | None = None,
    ssl_ctx: ssl.SSLContext | None = None,
) -> dict[str, Any]:
    if not force:
        cached = load_cached_top_players(max_age_sec=TOP_PLAYERS_CACHE_TTL_SEC)
        if cached:
            return cached

    deadline = time.monotonic() + WALL_DEADLINE_SEC
    players: list[dict[str, Any]] = []
    source = "yahoo_fantasy"

    # Primary: Yahoo Fantasy Basketball public read-only season average rankings (sort=AR)
    try:
        raw_y, _ = _fetch_https_bytes(
            yahoo_url,
            allow_test_host or YAHOO_FANTASY_HOST,
            max_bytes=MAX_RESPONSE_BYTES,
            extra_headers={"Accept": "application/json"},
            ssl_ctx=ssl_ctx,
            wall_deadline=deadline,
        )
        y_obj = json.loads(raw_y.decode("utf-8"))
        players = parse_yahoo_top_players(y_obj, limit=20)
    except Exception:
        players = []

    if players:
        with concurrent.futures.ThreadPoolExecutor(max_workers=8) as pool:
            futs = [
                pool.submit(
                    _resolve_espn_id_for_player,
                    p["name"],
                    p["team"],
                    search_url=search_url,
                    allow_test_host=allow_test_host,
                    ssl_ctx=ssl_ctx,
                    deadline=deadline,
                )
                for p in players
            ]
            for p, fut in zip(players, futs):
                try:
                    p["id"] = fut.result()
                except Exception:
                    p["id"] = ""
    else:
        # Stale cache fallback before ESPN scoring leaders fallback
        stale = load_cached_top_players(max_age_sec=None)
        if stale:
            return stale
        source = "espn_scoring"
        raw_e, _ = _fetch_https_bytes(
            espn_fallback_url,
            allow_test_host or ESPN_WEB_HOST,
            max_bytes=MAX_RESPONSE_BYTES,
            extra_headers={"Accept": "application/json"},
            ssl_ctx=ssl_ctx,
            wall_deadline=deadline,
        )
        e_obj = json.loads(raw_e.decode("utf-8"))
        players = parse_espn_top_scorers(e_obj, limit=20)

    res = {
        "ok": True,
        "source": source,
        "players": players[:20],
    }
    if res["players"]:
        try:
            _write_private_atomic(_top_players_cache_path(), json.dumps(res).encode("utf-8"))
        except OSError:
            pass
    return res


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description="NBALens NBA helper")
    sub = parser.add_subparsers(dest="cmd", required=True)
    sub.add_parser("status")
    sub.add_parser("save-config")
    sub.add_parser("ensure-logos")
    snap_p = sub.add_parser("snapshot")
    snap_p.add_argument("--force", action="store_true")
    stats_p = sub.add_parser("game-stats")
    stats_p.add_argument("event_id")
    stats_p.add_argument("--force", action="store_true")
    stand_p = sub.add_parser("standings")
    stand_p.add_argument("--force", action="store_true")
    psearch_p = sub.add_parser("player-search")
    psearch_p.add_argument("query")
    pstats_p = sub.add_parser("player-stats")
    pstats_p.add_argument("athlete_id")
    pstats_p.add_argument("--force", action="store_true")
    top_p = sub.add_parser("top-players")
    top_p.add_argument("--force", action="store_true")
    sub.add_parser("clear-recent-players")

    args = parser.parse_args(argv)
    try:
        if args.cmd == "status":
            cfg = load_config()
            ldir, verified_logos = _scan_cached_logos(prune_invalid=True)
            cached_top = load_cached_top_players(max_age_sec=None)
            print(json.dumps({
                "ok": True,
                "configured": len(cfg["teams"]) > 0,
                "teams": cfg["teams"],
                "myServices": cfg["myServices"],
                "logoDir": ldir,
                "logosReady": len(verified_logos),
                "verifiedLogos": verified_logos,
                "recentPlayers": load_recent_players(),
                "topPlayers": (cached_top.get("players") if cached_top else []),
                "topPlayersSource": (cached_top.get("source") if cached_top else ""),
            }))
            return 0

        if args.cmd == "ensure-logos":
            ensure_team_logos(list(TEAM_ESPN_IDS.keys()))
            ldir, verified_logos = _scan_cached_logos(prune_invalid=True)
            print(json.dumps({
                "ok": True,
                "logoDir": ldir,
                "logosReady": len(verified_logos),
                "verifiedLogos": verified_logos,
            }))
            return 0

        if args.cmd == "save-config":
            raw = sys.stdin.read(MAX_CONFIG_BYTES + 1)
            if len(raw) > MAX_CONFIG_BYTES:
                raise ValueError("Config payload too large")
            payload = json.loads(raw or "{}")
            if not isinstance(payload, dict):
                raise ValueError("Invalid config payload")
            teams_in = payload.get("teams")
            if not isinstance(teams_in, list):
                teams_in = []
            svcs_in = payload.get("myServices")
            if svcs_in is not None and not isinstance(svcs_in, list):
                svcs_in = None
            cfg = save_config(teams_in, svcs_in)
            print(json.dumps({
                "ok": True,
                "configured": len(cfg["teams"]) > 0,
                "teams": cfg["teams"],
                "myServices": cfg["myServices"],
                "logoDir": _logos_dir(),
            }))
            return 0

        if args.cmd == "snapshot":
            cfg = load_config()
            snap = build_snapshot(cfg, force=bool(args.force))
            print(json.dumps(snap))
            return 0

        if args.cmd == "game-stats":
            res = fetch_game_stats(args.event_id, force=bool(args.force))
            print(json.dumps(res))
            return 0

        if args.cmd == "standings":
            res = fetch_standings(force=bool(args.force))
            print(json.dumps(res))
            return 0

        if args.cmd == "player-search":
            print(json.dumps(search_players(args.query)))
            return 0

        if args.cmd == "player-stats":
            print(json.dumps(fetch_player_stats(args.athlete_id, force=bool(args.force))))
            return 0

        if args.cmd == "top-players":
            print(json.dumps(fetch_top_players(force=bool(args.force))))
            return 0

        if args.cmd == "clear-recent-players":
            clear_recent_players()
            print(json.dumps({"ok": True, "recentPlayers": []}))
            return 0
    except Exception as exc:
        print(json.dumps({"ok": False, "error": _trunc(str(exc), 140)}))
        return 1
    return 1


if __name__ == "__main__":
    raise SystemExit(main())
