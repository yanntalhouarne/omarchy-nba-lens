.pragma library

// Pure model, team catalog, direct-to-game broadcast resolver, YouTube highlights builder, and URL safety for NBALens.

var MAX_FOLLOWED_TEAMS = 8

var TEAMS = [
  { code: "ATL", espnId: 1,  espnAbbr: "ATL",  city: "Atlanta",       name: "Hawks",         conf: "East", color: "#c8102e", alt: "#fdb927" },
  { code: "BOS", espnId: 2,  espnAbbr: "BOS",  city: "Boston",        name: "Celtics",       conf: "East", color: "#008348", alt: "#ffffff" },
  { code: "BKN", espnId: 17, espnAbbr: "BKN",  city: "Brooklyn",      name: "Nets",          conf: "East", color: "#2c313a", alt: "#ffffff" },
  { code: "CHA", espnId: 30, espnAbbr: "CHA",  city: "Charlotte",     name: "Hornets",       conf: "East", color: "#008ca8", alt: "#a78bfa" },
  { code: "CHI", espnId: 4,  espnAbbr: "CHI",  city: "Chicago",       name: "Bulls",         conf: "East", color: "#ce1141", alt: "#ffffff" },
  { code: "CLE", espnId: 5,  espnAbbr: "CLE",  city: "Cleveland",     name: "Cavaliers",     conf: "East", color: "#860038", alt: "#fdbb30" },
  { code: "DET", espnId: 8,  espnAbbr: "DET",  city: "Detroit",       name: "Pistons",       conf: "East", color: "#1d428a", alt: "#c8102e" },
  { code: "IND", espnId: 11, espnAbbr: "IND",  city: "Indiana",       name: "Pacers",        conf: "East", color: "#0c2340", alt: "#ffd520" },
  { code: "MIA", espnId: 14, espnAbbr: "MIA",  city: "Miami",         name: "Heat",          conf: "East", color: "#98002e", alt: "#f9a01b" },
  { code: "MIL", espnId: 15, espnAbbr: "MIL",  city: "Milwaukee",     name: "Bucks",         conf: "East", color: "#00471b", alt: "#eee1c6" },
  { code: "NYK", espnId: 18, espnAbbr: "NY",   city: "New York",      name: "Knicks",        conf: "East", color: "#1d428a", alt: "#f58426" },
  { code: "ORL", espnId: 19, espnAbbr: "ORL",  city: "Orlando",       name: "Magic",         conf: "East", color: "#0150b5", alt: "#c4ced4" },
  { code: "PHI", espnId: 20, espnAbbr: "PHI",  city: "Philadelphia",  name: "76ers",         conf: "East", color: "#1d428a", alt: "#e01234" },
  { code: "TOR", espnId: 28, espnAbbr: "TOR",  city: "Toronto",       name: "Raptors",       conf: "East", color: "#d91244", alt: "#ffffff" },
  { code: "WAS", espnId: 27, espnAbbr: "WSH",  city: "Washington",    name: "Wizards",       conf: "East", color: "#e31837", alt: "#93c5fd" },

  { code: "DAL", espnId: 6,  espnAbbr: "DAL",  city: "Dallas",        name: "Mavericks",     conf: "West", color: "#0064b1", alt: "#bbc4ca" },
  { code: "DEN", espnId: 7,  espnAbbr: "DEN",  city: "Denver",        name: "Nuggets",       conf: "West", color: "#0e2240", alt: "#fec524" },
  { code: "GSW", espnId: 9,  espnAbbr: "GS",   city: "Golden State",  name: "Warriors",      conf: "West", color: "#1d428a", alt: "#fdb927" },
  { code: "HOU", espnId: 10, espnAbbr: "HOU",  city: "Houston",       name: "Rockets",       conf: "West", color: "#ce0e2d", alt: "#ffffff" },
  { code: "LAC", espnId: 12, espnAbbr: "LAC",  city: "LA",            name: "Clippers",      conf: "West", color: "#1d428a", alt: "#c8102e" },
  { code: "LAL", espnId: 13, espnAbbr: "LAL",  city: "Los Angeles",   name: "Lakers",        conf: "West", color: "#552583", alt: "#fdb927" },
  { code: "MEM", espnId: 29, espnAbbr: "MEM",  city: "Memphis",       name: "Grizzlies",     conf: "West", color: "#5d76a9", alt: "#12173f" },
  { code: "MIN", espnId: 16, espnAbbr: "MIN",  city: "Minnesota",     name: "Timberwolves",  conf: "West", color: "#266092", alt: "#79bc43" },
  { code: "NOP", espnId: 3,  espnAbbr: "NO",   city: "New Orleans",   name: "Pelicans",      conf: "West", color: "#0a2240", alt: "#b4975a" },
  { code: "OKC", espnId: 25, espnAbbr: "OKC",  city: "Oklahoma City", name: "Thunder",       conf: "West", color: "#007ac1", alt: "#ef3b24" },
  { code: "PHX", espnId: 21, espnAbbr: "PHX",  city: "Phoenix",       name: "Suns",          conf: "West", color: "#29127a", alt: "#e56020" },
  { code: "POR", espnId: 22, espnAbbr: "POR",  city: "Portland",      name: "Trail Blazers", conf: "West", color: "#e03a3e", alt: "#ffffff" },
  { code: "SAC", espnId: 23, espnAbbr: "SAC",  city: "Sacramento",    name: "Kings",         conf: "West", color: "#5a2d81", alt: "#c4ced4" },
  { code: "SAS", espnId: 24, espnAbbr: "SA",   city: "San Antonio",   name: "Spurs",         conf: "West", color: "#363c47", alt: "#c4ced4" },
  { code: "UTA", espnId: 26, espnAbbr: "UTAH", city: "Utah",          name: "Jazz",          conf: "West", color: "#4e008e", alt: "#79a3dc" }
]

var USER_SERVICES = [
  { id: "league_pass", name: "NBA League Pass", shortName: "LP",      url: "https://www.nba.com/watch/league-pass-stream", bg: "#1d428a", fg: "#ffffff", accent: "#ef4444" },
  { id: "youtube_tv",  name: "YouTube TV",      shortName: "YTTV",    url: "https://tv.youtube.com/",                      bg: "#cc0000", fg: "#ffffff", accent: "#ffffff" },
  { id: "peacock",     name: "Peacock",         shortName: "Peacock", url: "https://www.peacocktv.com/sports/nba",         bg: "#111827", fg: "#ffffff", accent: "#facc15" },
  { id: "prime",       name: "Prime Video",     shortName: "Prime",   url: "https://www.amazon.com/gp/video/sports",       bg: "#0073b1", fg: "#ffffff", accent: "#38bdf8" },
  { id: "espn",        name: "ESPN",            shortName: "ESPN",    url: "https://www.espn.com/watch/",                  bg: "#c8102e", fg: "#ffffff", accent: "#ffffff" },
  { id: "hulu",        name: "Hulu + Live TV",  shortName: "Hulu",    url: "https://www.hulu.com/live-tv",                 bg: "#15803d", fg: "#ffffff", accent: "#4ade80" },
  { id: "fubo",        name: "Fubo",            shortName: "Fubo",    url: "https://www.fubo.tv/welcome/leagues/nba",      bg: "#ea580c", fg: "#ffffff", accent: "#ffffff" },
  { id: "sling",       name: "Sling TV",        shortName: "Sling",   url: "https://watch.sling.com/",                     bg: "#0369a1", fg: "#ffffff", accent: "#38bdf8" },
  { id: "dazn",        name: "DAZN",            shortName: "DAZN",    url: "https://www.dazn.com/",                        bg: "#18181b", fg: "#f8fafc", accent: "#facc15" }
]

var EXTRA_SERVICES = {
  youtube:  { id: "youtube",  name: "YouTube Highlights",    shortName: "Highlights", url: "https://www.youtube.com/@NBA",                bg: "#cc0000", fg: "#ffffff", accent: "#ffffff" },
  abc:      { id: "abc",      name: "ABC",                   shortName: "ABC",        url: "https://abc.com/watch-live",                   bg: "#1f2937", fg: "#ffffff", accent: "#e5e7eb" },
  nbc:      { id: "nbc",      name: "NBC Sports",            shortName: "NBC",        url: "https://www.nbcsports.com/watch",              bg: "#1e3a8a", fg: "#ffffff", accent: "#facc15" },
  nbatv:    { id: "nbatv",    name: "NBA TV",                shortName: "NBATV",      url: "https://www.nba.com/watch/channel/nbatv",      bg: "#1d428a", fg: "#ffffff", accent: "#60a5fa" },
  spectrum: { id: "spectrum", name: "Spectrum SportsNet+",   shortName: "SN+",        url: "https://spectrumsportsnet.com/watch",          bg: "#4c1d95", fg: "#ffffff", accent: "#fbbf24" },
  fanduel:  { id: "fanduel",  name: "FanDuel Sports Net",    shortName: "FDSN",       url: "https://fanduelsportsnetwork.com/",            bg: "#0284c7", fg: "#ffffff", accent: "#38bdf8" },
  gotham:   { id: "gotham",   name: "Gotham Sports",         shortName: "MSG",        url: "https://www.gothamsports.com/",                bg: "#1d428a", fg: "#ffffff", accent: "#f97316" },
  mnmt:     { id: "mnmt",     name: "Monumental Sports",     shortName: "MNMT",       url: "https://www.monumentalsportsnetwork.com/",     bg: "#991b1b", fg: "#ffffff", accent: "#93c5fd" },
  suns:     { id: "suns",     name: "Suns Live",             shortName: "Suns+",      url: "https://www.nba.com/suns/live",                bg: "#3b0764", fg: "#ffffff", accent: "#fb923c" },
  jazz:     { id: "jazz",     name: "Jazz+",                 shortName: "Jazz+",      url: "https://www.nba.com/jazz/jazzplus",            bg: "#4e008e", fg: "#ffffff", accent: "#79a3dc" },
  mavs:     { id: "mavs",     name: "MavsTV",                shortName: "Mavs",       url: "https://www.mavs.com/mavstv/",                 bg: "#0064b1", fg: "#ffffff", accent: "#e2e8f0" },
  blazers:  { id: "blazers",  name: "BlazerVision",          shortName: "Blzr+",      url: "https://www.nba.com/blazers/blazervision",     bg: "#b91c1c", fg: "#ffffff", accent: "#ffffff" },
  clippers: { id: "clippers", name: "ClipperVision",         shortName: "Clip+",      url: "https://www.nba.com/clippers/clippervision",   bg: "#1d428a", fg: "#ffffff", accent: "#ef4444" },
  regional: { id: "regional", name: "Local Broadcast",       shortName: "Local",      url: "https://www.nba.com/watch/league-pass-stream", bg: "#334155", fg: "#f8fafc", accent: "#94a3b8" }
}

var ALLOWED_WATCH_HOSTS = {
  "www.nba.com": true,
  "nba.com": true,
  "tv.youtube.com": true,
  "www.youtube.com": true,
  "www.peacocktv.com": true,
  "peacocktv.com": true,
  "peacocktv.app.link": true,
  "www.amazon.com": true,
  "amazon.com": true,
  "www.espn.com": true,
  "espn.com": true,
  "espn.smart.link": true,
  "abc.com": true,
  "www.abc.com": true,
  "www.nbc.com": true,
  "www.nbcsports.com": true,
  "nbcsports.com": true,
  "www.hulu.com": true,
  "hulu.com": true,
  "www.fubo.tv": true,
  "fubo.tv": true,
  "watch.sling.com": true,
  "www.dazn.com": true,
  "dazn.com": true,
  "spectrumsportsnet.com": true,
  "www.spectrumsportsnet.com": true,
  "fanduelsportsnetwork.com": true,
  "www.fanduelsportsnetwork.com": true,
  "www.gothamsports.com": true,
  "gothamsports.com": true,
  "www.monumentalsportsnetwork.com": true,
  "www.mavs.com": true,
  "www.chsn.com": true,
  "www.altitudeplus.com": true,
  "www.azfamilysports.com": true,
  "www.schnplus.com": true
}

function toArray(val) {
  if (!val) return []
  if (Array.isArray(val)) return val
  if (typeof val.length === "number") {
    var out = []
    for (var i = 0; i < val.length; i++) out.push(val[i])
    return out
  }
  return []
}

function truncateText(str, maxLen) {
  var s = String(str === undefined || str === null ? "" : str).replace(/[\r\n\t]+/g, " ").trim()
  var lim = Math.max(8, Number(maxLen) || 80)
  return s.length > lim ? (s.slice(0, lim - 1) + "…") : s
}

function neutralizeMarkup(str) {
  return String(str === undefined || str === null ? "" : str)
    .replace(/&/g, "&amp;")
    .replace(/</g, "&lt;")
    .replace(/>/g, "&gt;")
}

function mergeInlineSettings(existing, patch) {
  var out = {}
  if (existing && typeof existing === "object") {
    var keys = Object.keys(existing)
    for (var i = 0; i < keys.length; i++) out[keys[i]] = existing[keys[i]]
  }
  if (patch && typeof patch === "object") {
    var pkeys = Object.keys(patch)
    for (var j = 0; j < pkeys.length; j++) out[pkeys[j]] = patch[pkeys[j]]
  }
  return out
}

function normalizeTeamCode(raw) {
  var s = String(raw || "").trim().toUpperCase()
  if (!s) return ""
  for (var i = 0; i < TEAMS.length; i++) {
    if (TEAMS[i].code === s || TEAMS[i].espnAbbr === s || String(TEAMS[i].espnId) === s) {
      return TEAMS[i].code
    }
  }
  return ""
}

function getTeam(raw) {
  var code = normalizeTeamCode(raw)
  for (var i = 0; i < TEAMS.length; i++) {
    if (TEAMS[i].code === code) return TEAMS[i]
  }
  return null
}

function getTeamsByConference(conf) {
  var out = []
  for (var i = 0; i < TEAMS.length; i++) {
    if (!conf || TEAMS[i].conf === conf) out.push(TEAMS[i])
  }
  return out
}

function getServiceDef(serviceId) {
  for (var i = 0; i < USER_SERVICES.length; i++) {
    if (USER_SERVICES[i].id === serviceId) return USER_SERVICES[i]
  }
  if (EXTRA_SERVICES[serviceId]) return EXTRA_SERVICES[serviceId]
  return null
}

function sanitizeWatchUrl(rawUrl) {
  var s = String(rawUrl || "").trim()
  if (!s || s.length > 512) return ""
  // Allow '&' only inside query strings after '?', forbid shell chars / whitespace / control bytes.
  if (/[\x00-\x1f\x7f\s"'<>`\\;|$]/.test(s)) return ""
  var m = /^https:\/\/([a-z0-9.-]+)(?:\/[^\s#?]*(?:\?[^\s#]*)?)?$/i.exec(s)
  if (!m) return ""
  var host = m[1].toLowerCase()
  if (!ALLOWED_WATCH_HOSTS[host]) return ""
  return s
}

function buildLeaguePassGameUrl(game) {
  if (game && game.nbaGameId && /^[0-9]{8,12}$/.test(String(game.nbaGameId))) {
    var away = (normalizeTeamCode(game.away && game.away.abbr) || "nba").toLowerCase()
    var home = (normalizeTeamCode(game.home && game.home.abbr) || "nba").toLowerCase()
    return "https://www.nba.com/game/" + away + "-vs-" + home + "-" + String(game.nbaGameId) + "?watch"
  }
  return "https://www.nba.com/watch/league-pass-stream"
}

function buildEspnBoxscoreUrl(game) {
  var eid = game && (game.espnId || game.id)
  if (eid && /^[0-9]{6,12}$/.test(String(eid))) {
    return "https://www.espn.com/nba/boxscore/_/gameId/" + String(eid)
  }
  return "https://www.espn.com/nba/scoreboard"
}

function buildYoutubeHighlightsUrl(game) {
  if (!game) return "https://www.youtube.com/@NBA"
  var awayTeam = getTeam(game.away && game.away.abbr)
  var homeTeam = getTeam(game.home && game.home.abbr)
  var awayName = (awayTeam && awayTeam.name) || String((game.away && game.away.name) || "NBA")
  var homeName = (homeTeam && homeTeam.name) || String((game.home && game.home.name) || "NBA")
  var parts = ["NBA", "Full", "Game", "Highlights", awayName, "vs", homeName]
  var ep = Number(game.epochSec) || 0
  if (ep > 0) {
    var d = new Date(ep * 1000)
    var mons = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]
    parts.push(mons[d.getMonth()], String(d.getDate()), String(d.getFullYear()))
  }
  var q = parts.map(function(p) {
    return encodeURIComponent(String(p).replace(/[^a-zA-Z0-9 -]/g, "").trim())
  }).filter(function(p) { return p.length > 0 }).join("+")
  return sanitizeWatchUrl("https://www.youtube.com/results?search_query=" + q) || "https://www.youtube.com/@NBA"
}

function _serviceOwnedMap(myServices) {
  var map = {}
  var arr = toArray(myServices)
  for (var i = 0; i < arr.length; i++) {
    var id = String(arr[i] || "").trim().toLowerCase()
    if (id) map[id] = true
  }
  return map
}

function _resolveDirectUrl(serviceId, defUrl, game) {
  if (serviceId === "league_pass") {
    return buildLeaguePassGameUrl(game)
  }
  if (game && game.videoLinks && typeof game.videoLinks === "object") {
    var direct = sanitizeWatchUrl(game.videoLinks[serviceId] || "")
    if (direct) return direct
    // ABC games on NBA CDN often publish their direct ESPN+ / ESPN stream under "abc" or "espn".
    if (serviceId === "espn" && game.videoLinks["abc"]) {
      var abcDirect = sanitizeWatchUrl(game.videoLinks["abc"])
      if (abcDirect) return abcDirect
    }
    if (serviceId === "nbc" && game.videoLinks["peacock"]) {
      var pckDirect = sanitizeWatchUrl(game.videoLinks["peacock"])
      if (pckDirect) return pckDirect
    }
  }
  if (serviceId === "espn") {
    var eid = game && (game.espnId || game.id)
    if (eid && /^[0-9]{6,12}$/.test(String(eid))) {
      return "https://www.espn.com/nba/game/_/gameId/" + String(eid)
    }
  }
  return sanitizeWatchUrl(defUrl)
}

// Map a game's broadcasts array [{name, market, type}] into concrete clickable watch services
// using direct per-game URLs whenever NBA CDN provides them.
function resolveWatchOptions(broadcasts, myServices, game) {
  var list = toArray(broadcasts)
  var ownedMap = _serviceOwnedMap(myServices)
  var seen = {}
  var options = []

  function addService(serviceId, reason, priority, customLabel) {
    var def = getServiceDef(serviceId)
    if (!def) return
    var safeUrl = _resolveDirectUrl(serviceId, def.url, game)
    if (!safeUrl) return
    var isDirect = safeUrl !== def.url
    if (seen[serviceId]) {
      if (priority < seen[serviceId].priority) {
        seen[serviceId].priority = priority
        if (reason) seen[serviceId].reason = reason
      }
      return
    }
    var entry = {
      id: def.id,
      name: customLabel || def.name,
      shortName: def.shortName,
      url: safeUrl,
      direct: isDirect,
      bg: def.bg,
      fg: def.fg,
      accent: def.accent,
      reason: truncateText(reason || "", 40),
      owned: Boolean(ownedMap[serviceId]),
      priority: priority
    }
    seen[serviceId] = entry
    options.push(entry)
  }

  var hasNationalExclusive = false
  var hasAnyVideo = false

  for (var i = 0; i < list.length; i++) {
    var b = list[i] || {}
    var bType = String(b.type || "").toLowerCase()
    if (bType.indexOf("radio") !== -1) continue

    var name = truncateText(b.name || "", 48)
    var low = name.toLowerCase()
    if (!low) continue
    hasAnyVideo = true

    if (low.indexOf("prime") !== -1 || low.indexOf("amazon") !== -1) {
      hasNationalExclusive = true
      addService("prime", "Prime Video", 1)
    } else if (low.indexOf("peacock") !== -1) {
      hasNationalExclusive = true
      addService("peacock", "Peacock", 1)
    } else if (low === "nbc" || low === "nbcsn" || (low.indexOf("nbc sports") === 0 && String(b.market || "").toLowerCase() === "national")) {
      hasNationalExclusive = true
      addService("peacock", "NBC / Peacock", 1)
      addService("nbc", name, 2)
      addService("youtube_tv", "via " + name, 3)
      addService("fubo", "via " + name, 5)
      addService("hulu", "via " + name, 6)
    } else if (low.indexOf("espn") !== -1) {
      hasNationalExclusive = true
      addService("espn", name, 1)
      addService("youtube_tv", "via " + name, 2)
      addService("hulu", "via " + name, 4)
      addService("sling", "via " + name, 5)
      addService("fubo", "via " + name, 6)
    } else if (low === "abc") {
      hasNationalExclusive = true
      addService("espn", "ESPN / ABC", 1)
      addService("abc", "ABC", 2)
      addService("youtube_tv", "via ABC", 2)
      addService("hulu", "via ABC", 4)
      addService("fubo", "via ABC", 5)
    } else if (low.indexOf("nba tv") !== -1 || low === "nbatv") {
      addService("nbatv", "NBA TV", 1)
      addService("league_pass", "NBA TV / LP", 2)
      addService("youtube_tv", "via NBA TV", 3)
      addService("sling", "via NBA TV", 5)
      addService("fubo", "via NBA TV", 6)
    } else if (low.indexOf("league pass") !== -1) {
      addService("league_pass", "NBA League Pass", 1)
    } else if (low.indexOf("dazn") !== -1) {
      addService("dazn", name, 2)
      addService("league_pass", "Out of market", 3)
    } else if (low.indexOf("spectrum") !== -1) {
      addService("spectrum", name, 2)
      addService("league_pass", "Out of market", 3)
    } else if (low.indexOf("fanduel") !== -1 || low.indexOf("bally") !== -1) {
      addService("fanduel", name, 2)
      addService("league_pass", "Out of market", 3)
    } else if (low.indexOf("msg") !== -1 || low.indexOf("yes") !== -1 || low.indexOf("gotham") !== -1) {
      addService("gotham", name, 2)
      addService("league_pass", "Out of market", 3)
    } else if (low.indexOf("mnmt") !== -1 || low.indexOf("monumental") !== -1) {
      addService("mnmt", name, 2)
      addService("youtube_tv", "Local RSN", 4)
      addService("league_pass", "Out of market", 3)
    } else if (low.indexOf("suns live") !== -1) {
      addService("suns", name, 2)
      addService("league_pass", "Out of market", 3)
    } else if (low.indexOf("jazz+") !== -1) {
      addService("jazz", name, 2)
      addService("league_pass", "Out of market", 3)
    } else if (low.indexOf("mavstv") !== -1) {
      addService("mavs", name, 2)
      addService("league_pass", "Out of market", 3)
    } else if (low.indexOf("blazervision") !== -1) {
      addService("blazers", name, 2)
      addService("league_pass", "Out of market", 3)
    } else if (low.indexOf("clippervision") !== -1) {
      addService("clippers", name, 2)
      addService("league_pass", "Out of market", 3)
    } else if (low.indexOf("nbc sports") !== -1 || low.indexOf("nbcs") !== -1) {
      addService("peacock", name, 2)
      addService("youtube_tv", "via " + name, 3)
      addService("league_pass", "Out of market", 3)
    } else {
      addService("league_pass", "Out of market", 2)
      addService("regional", name, 7, name)
    }
  }

  if (!hasAnyVideo) {
    addService("league_pass", "League Pass / TBD", 2)
  } else if (!hasNationalExclusive && !seen["league_pass"]) {
    addService("league_pass", "Out of market", 3)
  }

  options.sort(function(a, b) {
    if (a.owned !== b.owned) return a.owned ? -1 : 1
    if (a.priority !== b.priority) return a.priority - b.priority
    return a.name.localeCompare(b.name)
  })
  return options
}

// Clickable replay & highlights links for completed Past games.
function buildPastWatchOptions(game, myServices) {
  var ownedMap = _serviceOwnedMap(myServices)
  var ytDef = getServiceDef("youtube")
  var lpDef = getServiceDef("league_pass")
  var espnDef = getServiceDef("espn")
  return [
    {
      id: "youtube",
      name: "YouTube Highlights",
      shortName: "Highlights",
      url: buildYoutubeHighlightsUrl(game),
      direct: true,
      bg: ytDef.bg,
      fg: ytDef.fg,
      accent: ytDef.accent,
      reason: "Full game highlights",
      owned: true
    },
    {
      id: "league_pass",
      name: "League Pass Replay",
      shortName: "Replay",
      url: buildLeaguePassGameUrl(game),
      direct: Boolean(game && game.nbaGameId),
      bg: lpDef.bg,
      fg: lpDef.fg,
      accent: lpDef.accent,
      reason: (game && game.nbaGameId) ? "Direct game replay" : "NBA League Pass",
      owned: Boolean(ownedMap["league_pass"])
    },
    {
      id: "espn",
      name: "ESPN Box Score",
      shortName: "Box Score",
      url: buildEspnBoxscoreUrl(game),
      direct: Boolean(game && (game.espnId || game.id)),
      bg: espnDef.bg,
      fg: espnDef.fg,
      accent: espnDef.accent,
      reason: "Stats & play-by-play",
      owned: Boolean(ownedMap["espn"])
    }
  ]
}

function compactBadges(watchOptions, maxCount) {
  var opts = toArray(watchOptions)
  var lim = Math.max(1, Number(maxCount) || 3)
  var out = []
  for (var i = 0; i < opts.length && out.length < lim; i++) {
    out.push(opts[i])
  }
  return out
}

function computeBarState(configured, liveGames, upcomingGames) {
  if (!configured) return "unconfigured"
  var live = toArray(liveGames)
  if (live.length > 0) return "live"
  var up = toArray(upcomingGames)
  if (up.length > 0) return "upcoming"
  return "idle"
}

function formatGameShort(game, spoilerFree) {
  if (!game) return "NBA"
  var away = normalizeTeamCode(game.away && game.away.abbr) || String((game.away && game.away.abbr) || "AWY")
  var home = normalizeTeamCode(game.home && game.home.abbr) || String((game.home && game.home.abbr) || "HME")
  if (game.state === "in") {
    if (spoilerFree) return away + " @ " + home + " LIVE"
    return away + " " + String(game.away.score || 0) + "-" + String(game.home.score || 0) + " " + home
  }
  return away + " @ " + home
}

function formatTipoffLabel(epochSec, nowEpochSec) {
  var ep = Number(epochSec) || 0
  if (ep <= 0) return ""
  var d = new Date(ep * 1000)
  var now = nowEpochSec > 0 ? new Date(nowEpochSec * 1000) : new Date()
  var sameDay = d.getFullYear() === now.getFullYear() && d.getMonth() === now.getMonth() && d.getDate() === now.getDate()
  var tom = new Date(now.getFullYear(), now.getMonth(), now.getDate() + 1)
  var isTom = d.getFullYear() === tom.getFullYear() && d.getMonth() === tom.getMonth() && d.getDate() === tom.getDate()

  var hrs = d.getHours()
  var mins = d.getMinutes()
  var ampm = hrs >= 12 ? "PM" : "AM"
  var h12 = hrs % 12
  if (h12 === 0) h12 = 12
  var timeStr = String(h12) + ":" + (mins < 10 ? "0" : "") + String(mins) + " " + ampm

  if (sameDay) return "Today · " + timeStr
  if (isTom) return "Tomorrow · " + timeStr
  var days = ["Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"]
  var mons = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]
  return days[d.getDay()] + ", " + mons[d.getMonth()] + " " + String(d.getDate()) + " · " + timeStr
}

function formatShortDate(epochSec) {
  var ep = Number(epochSec) || 0
  if (ep <= 0) return ""
  var d = new Date(ep * 1000)
  var mons = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]
  return mons[d.getMonth()] + " " + String(d.getDate())
}

function buildDemoState() {
  var now = 1797652800
  return {
    configured: true,
    teams: ["LAL", "SAS"],
    myServices: ["league_pass", "youtube_tv", "peacock", "prime"],
    nowEpochSec: now,
    liveGames: [
      {
        id: "401910148",
        espnId: "401910148",
        nbaGameId: "0022600399",
        videoLinks: {},
        epochSec: now - 3600,
        state: "in",
        statusText: "Q3 · 4:18",
        venue: "Ball Arena",
        home: { abbr: "DEN", name: "Nuggets", score: 82, record: "19-8" },
        away: { abbr: "LAL", name: "Lakers", score: 86, record: "18-9" },
        broadcasts: [
          { name: "ESPN", market: "National", type: "TV" },
          { name: "Spectrum Sports Net +", market: "Away", type: "Streaming" }
        ]
      }
    ],
    upcomingGames: [
      {
        id: "401910160",
        espnId: "401910160",
        nbaGameId: "0022600405",
        videoLinks: { prime: "https://www.amazon.com/gp/video/detail/amzn1.dv.gti.28df8180-817f-444c-bff6-937fbda99d46" },
        epochSec: now + 86400,
        state: "pre",
        statusText: "7:30 PM",
        venue: "Frost Bank Center",
        home: { abbr: "SAS", name: "Spurs", score: 0, record: "16-11" },
        away: { abbr: "GSW", name: "Warriors", score: 0, record: "17-10" },
        broadcasts: [
          { name: "Prime Video", market: "National", type: "Streaming" }
        ]
      },
      {
        id: "401910172",
        espnId: "401910172",
        nbaGameId: "0022600412",
        videoLinks: { peacock: "https://peacocktv.app.link/vBQuvdHzc7b" },
        epochSec: now + 86400 * 2 + 3600,
        state: "pre",
        statusText: "8:00 PM",
        venue: "Crypto.com Arena",
        home: { abbr: "LAL", name: "Lakers", score: 0, record: "18-9" },
        away: { abbr: "BOS", name: "Celtics", score: 0, record: "21-6" },
        broadcasts: [
          { name: "NBC", market: "National", type: "TV" },
          { name: "Peacock", market: "National", type: "Streaming" }
        ]
      },
      {
        id: "401910180",
        espnId: "401910180",
        nbaGameId: "0022600418",
        videoLinks: { dazn: "https://www.dazn.com/home/s2b6n8d7wrm2110qskzj8zg1f" },
        epochSec: now + 86400 * 3,
        state: "pre",
        statusText: "7:00 PM",
        venue: "Frost Bank Center",
        home: { abbr: "SAS", name: "Spurs", score: 0, record: "16-11" },
        away: { abbr: "OKC", name: "Thunder", score: 0, record: "22-5" },
        broadcasts: [
          { name: "NBA League Pass", market: "Away", type: "Subscription Package" },
          { name: "DAZN SAS", market: "Home", type: "Streaming" }
        ]
      },
      {
        id: "401910190",
        espnId: "401910190",
        nbaGameId: "0022600012",
        videoLinks: {},
        epochSec: now + 86400 * 5,
        state: "pre",
        statusText: "9:00 PM",
        venue: "Crypto.com Arena",
        home: { abbr: "LAL", name: "Lakers", score: 0, record: "18-9" },
        away: { abbr: "PHI", name: "76ers", score: 0, record: "15-12" },
        broadcasts: [
          { name: "ABC", market: "National", type: "TV" },
          { name: "ESPN", market: "National", type: "TV" }
        ]
      }
    ],
    recentGames: [
      {
        id: "401910110",
        espnId: "401910110",
        nbaGameId: "0022600370",
        videoLinks: {},
        epochSec: now - 86400 * 2,
        state: "post",
        statusText: "Final",
        venue: "Crypto.com Arena",
        home: { abbr: "LAL", name: "Lakers", score: 118, winner: true, record: "18-9" },
        away: { abbr: "PHX", name: "Suns", score: 111, winner: false, record: "14-13" },
        broadcasts: [{ name: "Prime Video", market: "National", type: "Streaming" }]
      },
      {
        id: "401910101",
        espnId: "401910101",
        nbaGameId: "0022600361",
        videoLinks: {},
        epochSec: now - 86400 * 3,
        state: "post",
        statusText: "Final",
        venue: "Madison Square Garden",
        home: { abbr: "NYK", name: "Knicks", score: 109, winner: false, record: "17-10" },
        away: { abbr: "SAS", name: "Spurs", score: 114, winner: true, record: "16-11" },
        broadcasts: [{ name: "NBC", market: "National", type: "TV" }]
      },
      {
        id: "401910092",
        espnId: "401910092",
        nbaGameId: "0022600348",
        videoLinks: {},
        epochSec: now - 86400 * 5,
        state: "post",
        statusText: "Final",
        venue: "Kaseya Center",
        home: { abbr: "MIA", name: "Heat", score: 108, winner: true, record: "16-11" },
        away: { abbr: "LAL", name: "Lakers", score: 103, winner: false, record: "17-9" },
        broadcasts: [{ name: "ESPN", market: "National", type: "TV" }]
      }
    ],
    leagueGames: [
      {
        id: "401910148",
        espnId: "401910148",
        nbaGameId: "0022600399",
        videoLinks: {},
        epochSec: now - 3600,
        state: "in",
        statusText: "Q3 · 4:18",
        venue: "Ball Arena",
        home: { abbr: "DEN", name: "Nuggets", score: 82, record: "19-8" },
        away: { abbr: "LAL", name: "Lakers", score: 86, record: "18-9" },
        broadcasts: [{ name: "ESPN", market: "National", type: "TV" }]
      },
      {
        id: "401910149",
        espnId: "401910149",
        nbaGameId: "0022600400",
        videoLinks: {},
        epochSec: now - 1800,
        state: "in",
        statusText: "Q2 · 6:05",
        venue: "TD Garden",
        home: { abbr: "BOS", name: "Celtics", score: 54, record: "21-6" },
        away: { abbr: "NYK", name: "Knicks", score: 49, record: "17-10" },
        broadcasts: [{ name: "Prime Video", market: "National", type: "Streaming" }]
      },
      {
        id: "401910150",
        espnId: "401910150",
        nbaGameId: "0022600401",
        videoLinks: {},
        epochSec: now + 3600,
        state: "pre",
        statusText: "9:30 PM",
        venue: "Chase Center",
        home: { abbr: "GSW", name: "Warriors", score: 0, record: "17-10" },
        away: { abbr: "OKC", name: "Thunder", score: 0, record: "22-5" },
        broadcasts: [{ name: "Peacock", market: "National", type: "Streaming" }, { name: "NBC", market: "National", type: "TV" }]
      },
      {
        id: "401910145",
        espnId: "401910145",
        nbaGameId: "0022600385",
        videoLinks: {},
        epochSec: now - 10800,
        state: "post",
        statusText: "Final",
        venue: "Kaseya Center",
        home: { abbr: "MIA", name: "Heat", score: 108, winner: true, record: "16-11" },
        away: { abbr: "MIL", name: "Bucks", score: 102, winner: false, record: "15-12" },
        broadcasts: [{ name: "NBA League Pass", market: "Away", type: "Subscription Package" }]
      }
    ]
  }
}
