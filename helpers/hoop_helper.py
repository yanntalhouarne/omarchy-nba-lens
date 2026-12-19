#!/usr/bin/env python3
"""HoopLens hardened NBA schedule, live score, and broadcast helper.

Fetches public read-only NBA JSON strictly over HTTPS from fixed host
https://site.api.espn.com (no redirects, wall-clock bounded reads, response
size capped at 2 MiB) and stores followed teams / streaming service
preferences atomically in ~/.config/omarchy/hoop-lens/config.json.
"""

from __future__ import annotations

import argparse
import datetime
import json
import os
import ssl
import stat
import sys
import tempfile
import time
import urllib.error
import urllib.parse
import urllib.request
from typing import Any

ESPN_HOST = "site.api.espn.com"
ESPN_BASE = f"https://{ESPN_HOST}/apis/site/v2/sports/basketball/nba"
MAX_RESPONSE_BYTES = 2 * 1024 * 1024
MAX_CONFIG_BYTES = 16 * 1024
MAX_FOLLOWED_TEAMS = 8
SCHEDULE_CACHE_TTL_SEC = 120
REQUEST_TIMEOUT_SEC = 8.0
WALL_DEADLINE_SEC = 10.0

TEAM_ESPN_IDS: dict[str, int] = {
    "ATL": 1,  "BOS": 2,  "BKN": 17, "CHA": 30, "CHI": 4,
    "CLE": 5,  "DAL": 6,  "DEN": 7,  "DET": 8,  "GSW": 9,
    "HOU": 10, "IND": 11, "LAC": 12, "LAL": 13, "MEM": 29,
    "MIA": 14, "MIL": 15, "MIN": 16, "NOP": 3,  "NYK": 18,
    "OKC": 25, "ORL": 19, "PHI": 20, "PHX": 21, "POR": 22,
    "SAC": 23, "SAS": 24, "TOR": 28, "UTA": 26, "WAS": 27,
}

ESPN_ABBR_TO_CODE: dict[str, str] = {
    "GS": "GSW",
    "NO": "NOP",
    "NY": "NYK",
    "SA": "SAS",
    "UTAH": "UTA",
    "WSH": "WAS",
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


def _trunc(val: Any, limit: int = 80) -> str:
    s = " ".join(str(val if val is not None else "").split())
    if len(s) > limit:
        return s[: limit - 1] + "…"
    return s


def _norm_code(raw: Any) -> str:
    s = str(raw or "").strip().upper()
    s = ESPN_ABBR_TO_CODE.get(s, s)
    return s if s in TEAM_ESPN_IDS else ""


def _config_dir() -> str:
    base = os.environ.get("XDG_CONFIG_HOME") or os.path.join(os.path.expanduser("~"), ".config")
    return os.path.join(base, "omarchy", "hoop-lens")


def _config_path() -> str:
    return os.path.join(_config_dir(), "config.json")


def _cache_dir() -> str:
    base = os.environ.get("XDG_CACHE_HOME") or os.path.join(os.path.expanduser("~"), ".cache")
    return os.path.join(base, "omarchy", "hoop-lens")


def _open_private_read(path: str, max_bytes: int) -> bytes | None:
    flags = os.O_RDONLY | getattr(os, "O_NOFOLLOW", 0) | getattr(os, "O_NONBLOCK", 0)
    try:
        fd = os.open(path, flags)
    except FileNotFoundError:
        return None
    except OSError:
        return None
    try:
        st = os.fstat(fd)
        if not stat.S_ISREG(st.st_mode):
            return None
        if st.st_uid != os.getuid():
            return None
        if st.st_size > max_bytes:
            return None
        with os.fdopen(fd, "rb") as f:
            fd = -1
            return f.read(max_bytes + 1)[:max_bytes]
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
    fd, tmp_path = tempfile.mkstemp(prefix=".hoop-", suffix=".tmp", dir=parent)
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


def fetch_espn_json(url: str, *, allow_test_host: str | None = None, ssl_ctx: ssl.SSLContext | None = None) -> dict[str, Any]:
    parsed = urllib.parse.urlparse(url)
    allowed_host = allow_test_host or ESPN_HOST
    if parsed.scheme != "https" or (parsed.hostname or "").lower() != allowed_host.lower():
        raise ValueError(f"Refused URL outside fixed HTTPS origin: {url}")

    ctx = ssl_ctx if ssl_ctx is not None else ssl.create_default_context()
    opener = urllib.request.build_opener(
        urllib.request.HTTPSHandler(context=ctx),
        _NoRedirectHandler(),
    )
    req = urllib.request.Request(
        url,
        headers={
            "User-Agent": "HoopLens/1.0 (+https://github.com/yanntalhouarne/omarchy-hoop-lens)",
            "Accept": "application/json",
        },
        method="GET",
    )

    deadline = time.monotonic() + WALL_DEADLINE_SEC
    buf = bytearray()
    with opener.open(req, timeout=REQUEST_TIMEOUT_SEC) as resp:
        while True:
            if time.monotonic() > deadline:
                raise TimeoutError("Response exceeded wall-clock deadline")
            remaining = MAX_RESPONSE_BYTES - len(buf)
            if remaining <= 0:
                raise ValueError("Response exceeded size cap")
            chunk = resp.read1(min(65536, remaining + 1)) if hasattr(resp, "read1") else resp.read(min(65536, remaining + 1))
            if not chunk:
                break
            buf.extend(chunk)
            if len(buf) > MAX_RESPONSE_BYTES:
                raise ValueError("Response exceeded size cap")

    obj = json.loads(buf.decode("utf-8"))
    if not isinstance(obj, dict):
        raise ValueError("Expected JSON object from ESPN API")
    return obj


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
    if isinstance(recs, list) and recs:
        first = recs[0]
        if isinstance(first, dict):
            return _trunc(first.get("summary") or first.get("displayValue") or "", 16)
    return ""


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

    # Schedule endpoint: broadcasts[{market:{type}, type:{shortName}, media:{shortName}}]
    # Scoreboard endpoint: broadcasts[{market:"national", names:["Prime Video"]}] + geoBroadcasts[...]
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
        "epochSec": epoch,
        "state": state,
        "statusText": status_text,
        "venue": venue,
        "home": side(home_raw),
        "away": side(away_raw),
        "broadcasts": _extract_broadcasts(comp),
    }


def _load_team_schedule_cached(team_code: str, force: bool, base_url: str, *, allow_test_host: str | None = None, ssl_ctx: ssl.SSLContext | None = None) -> dict[str, Any]:
    tid = TEAM_ESPN_IDS[team_code]
    cache_path = os.path.join(_cache_dir(), f"sched_{tid}.json")
    if not force:
        try:
            st = os.stat(cache_path)
            if (time.time() - st.st_mtime) < SCHEDULE_CACHE_TTL_SEC:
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
    allow_test_host: str | None = None,
    ssl_ctx: ssl.SSLContext | None = None,
) -> dict[str, Any]:
    now_epoch = int(time.time())
    teams: list[str] = list(cfg.get("teams") or [])
    my_services: list[str] = list(cfg.get("myServices") or [])

    # Always fetch today's NBA scoreboard (fast, ~240 KB) for live scores & League tab.
    sb_data = fetch_espn_json(f"{base_url}/scoreboard", allow_test_host=allow_test_host, ssl_ctx=ssl_ctx)
    league_games: list[dict[str, Any]] = []
    live_by_id: dict[str, dict[str, Any]] = {}
    for ev in sb_data.get("events") or []:
        g = parse_event(ev)
        if g:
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
                team_games_by_id[gid] = g

    live_games: list[dict[str, Any]] = []
    upcoming_games: list[dict[str, Any]] = []
    recent_games: list[dict[str, Any]] = []

    for g in team_games_by_id.values():
        if g["state"] == "in":
            live_games.append(g)
        elif g["state"] == "pre":
            # Keep upcoming games from 3h ago onward (handles slightly delayed tip-offs).
            if g["epochSec"] == 0 or g["epochSec"] >= now_epoch - 10800:
                upcoming_games.append(g)
        elif g["state"] == "post":
            recent_games.append(g)

    live_games.sort(key=lambda g: g["epochSec"])
    upcoming_games.sort(key=lambda g: g["epochSec"])
    recent_games.sort(key=lambda g: g["epochSec"], reverse=True)

    return {
        "ok": True,
        "configured": len(teams) > 0,
        "teams": teams,
        "myServices": my_services,
        "nowEpochSec": now_epoch,
        "liveGames": live_games[:12],
        "upcomingGames": upcoming_games[:20],
        "recentGames": recent_games[:16],
        "leagueGames": league_games[:20],
    }


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description="HoopLens NBA helper")
    sub = parser.add_subparsers(dest="cmd", required=True)
    sub.add_parser("status")
    sub.add_parser("save-config")
    snap_p = sub.add_parser("snapshot")
    snap_p.add_argument("--force", action="store_true")

    args = parser.parse_args(argv)
    try:
        if args.cmd == "status":
            cfg = load_config()
            print(json.dumps({
                "ok": True,
                "configured": len(cfg["teams"]) > 0,
                "teams": cfg["teams"],
                "myServices": cfg["myServices"],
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
            }))
            return 0

        if args.cmd == "snapshot":
            cfg = load_config()
            snap = build_snapshot(cfg, force=bool(args.force))
            print(json.dumps(snap))
            return 0
    except Exception as exc:
        print(json.dumps({"ok": False, "error": _trunc(str(exc), 140)}))
        return 1
    return 1


if __name__ == "__main__":
    raise SystemExit(main())
