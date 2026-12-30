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
  "www.basketball-reference.com": true,
  "basketball-reference.com": true,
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

function quarterLabel(idx) {
  var n = Number(idx) || 0
  if (n < 4) return "Q" + String(n + 1)
  if (n === 4) return "OT"
  return String(n - 3) + "OT"
}

function teamStatWinner(awayNum, homeNum, lowerBetter) {
  var a = Number(awayNum) || 0
  var h = Number(homeNum) || 0
  if (a === h || (a <= 0 && h <= 0)) return "tie"
  if (lowerBetter) return a < h ? "away" : "home"
  return a > h ? "away" : "home"
}

function findStandingsRecord(standingsData, teamCode) {
  if (!standingsData) return ""
  var code = normalizeTeamCode(teamCode)
  if (!code) return ""
  var groups = [toArray(standingsData.east), toArray(standingsData.west)]
  for (var g = 0; g < groups.length; g++) {
    var list = groups[g]
    for (var i = 0; i < list.length; i++) {
      var row = list[i]
      if (!row) continue
      if (normalizeTeamCode(row.abbr) === code && row.w !== undefined && row.l !== undefined) {
        return String(Math.max(0, Number(row.w) || 0)) + "-" + String(Math.max(0, Number(row.l) || 0))
      }
    }
  }
  return ""
}

function resolveTeamRecord(gameSide, statsSide, standingsData, gameState) {
  var rec = truncateText((gameSide && gameSide.record) || "", 16)
  if (rec) return rec
  rec = truncateText((statsSide && statsSide.record) || "", 16)
  if (rec) return rec
  var st = String(gameState || "pre").toLowerCase()
  if (st !== "post") {
    var abbr = (gameSide && gameSide.abbr) || (statsSide && statsSide.abbr) || ""
    rec = findStandingsRecord(standingsData, abbr)
    if (rec) return rec
  }
  return ""
}

function teamStatShare(awayNum, homeNum) {
  var a = Math.max(0, Number(awayNum) || 0)
  var h = Math.max(0, Number(homeNum) || 0)
  if (a + h <= 0) return { awayPct: 0.5, homePct: 0.5 }
  var ap = Math.max(0.08, Math.min(0.92, a / (a + h)))
  return { awayPct: ap, homePct: 1.0 - ap }
}

function buildDemoGameStats(eventId) {
  var eid = String(eventId || "")
  if (eid === "401910172") {
    return {
      ok: true,
      eventId: eid,
      state: "pre",
      statusText: "8:00 PM",
      hasBoxscore: false,
      away: {
        abbr: "BOS",
        name: "Celtics",
        score: 0,
        record: "21-6",
        linescores: [],
        players: [],
        dnpNames: [],
        leaders: [
          { category: "PPG", name: "J. Tatum", pos: "F", value: "28.4" },
          { category: "RPG", name: "J. Tatum", pos: "F", value: "8.9" },
          { category: "APG", name: "D. White", pos: "G", value: "6.4" }
        ]
      },
      home: {
        abbr: "LAL",
        name: "Lakers",
        score: 0,
        record: "18-9",
        linescores: [],
        players: [],
        dnpNames: [],
        leaders: [
          { category: "PPG", name: "L. Doncic", pos: "G", value: "29.1" },
          { category: "RPG", name: "L. James", pos: "F", value: "8.2" },
          { category: "APG", name: "L. Doncic", pos: "G", value: "8.7" }
        ]
      },
      teamStats: [
        { key: "ppg", label: "Pts / Game", awayDisplay: "119.4", homeDisplay: "116.2", awayNum: 119.4, homeNum: 116.2, lowerBetter: false },
        { key: "oppg", label: "Opp Pts / G", awayDisplay: "108.6", homeDisplay: "112.1", awayNum: 108.6, homeNum: 112.1, lowerBetter: true },
        { key: "fgp", label: "FG %", awayDisplay: "48%", homeDisplay: "47%", awayNum: 48, homeNum: 47, lowerBetter: false },
        { key: "tpp", label: "3P %", awayDisplay: "39%", homeDisplay: "36%", awayNum: 39, homeNum: 36, lowerBetter: false },
        { key: "rpg", label: "Reb / Game", awayDisplay: "45.2", homeDisplay: "43.8", awayNum: 45.2, homeNum: 43.8, lowerBetter: false },
        { key: "apg", label: "Ast / Game", awayDisplay: "27.1", homeDisplay: "26.4", awayNum: 27.1, homeNum: 26.4, lowerBetter: false },
        { key: "topg", label: "TO / Game", awayDisplay: "12.2", homeDisplay: "13.9", awayNum: 12.2, homeNum: 13.9, lowerBetter: true }
      ]
    }
  }

  return {
    ok: true,
    eventId: eid || "401910110",
    state: eid === "401910148" ? "in" : "post",
    statusText: eid === "401910148" ? "Q3 · 4:18" : "Final",
    hasBoxscore: true,
    away: {
      abbr: "PHX",
      name: "Suns",
      score: 111,
      record: "14-13",
      linescores: ["28", "26", "31", "26"],
      players: [
        { name: "D. Booker", pos: "G", starter: true, min: "37", pts: "31", reb: "4", ast: "7", stl: "1", blk: "0", to: "3", fg: "11-22", tp: "4-9", ft: "5-6", pm: "-4" },
        { name: "K. Durant", pos: "F", starter: true, min: "36", pts: "27", reb: "8", ast: "4", stl: "0", blk: "2", to: "2", fg: "10-19", tp: "3-7", ft: "4-4", pm: "-2" },
        { name: "B. Beal", pos: "G", starter: true, min: "31", pts: "16", reb: "3", ast: "5", stl: "2", blk: "0", to: "2", fg: "6-14", tp: "2-5", ft: "2-2", pm: "-7" },
        { name: "J. Nurkic", pos: "C", starter: true, min: "27", pts: "11", reb: "12", ast: "3", stl: "1", blk: "1", to: "3", fg: "5-9", tp: "0-1", ft: "1-2", pm: "-9" },
        { name: "G. Allen", pos: "G", starter: true, min: "29", pts: "12", reb: "3", ast: "2", stl: "1", blk: "0", to: "1", fg: "4-8", tp: "4-7", ft: "0-0", pm: "-5" },
        { name: "R. O'Neale", pos: "F", starter: false, min: "22", pts: "8", reb: "5", ast: "2", stl: "1", blk: "1", to: "0", fg: "3-7", tp: "2-6", ft: "0-0", pm: "+3" }
      ],
      dnpNames: ["M. Plumlee"],
      leaders: []
    },
    home: {
      abbr: "LAL",
      name: "Lakers",
      score: 118,
      record: "18-9",
      linescores: ["31", "29", "28", "30"],
      players: [
        { id: "3945274", name: "L. Doncic", fullName: "Luka Doncic", pos: "G", starter: true, min: "36", pts: "34", reb: "9", ast: "11", stl: "2", blk: "0", to: "3", fg: "12-23", tp: "5-11", ft: "5-6", pm: "+12", brefUrl: "https://www.basketball-reference.com/players/d/doncilu01.html" },
        { id: "1966", name: "L. James", fullName: "LeBron James", pos: "F", starter: true, min: "35", pts: "26", reb: "8", ast: "9", stl: "1", blk: "1", to: "2", fg: "10-17", tp: "2-5", ft: "4-5", pm: "+9", brefUrl: "https://www.basketball-reference.com/players/j/jamesle01.html" },
        { id: "4066457", name: "A. Reaves", fullName: "Austin Reaves", pos: "G", starter: true, min: "33", pts: "21", reb: "5", ast: "6", stl: "1", blk: "0", to: "1", fg: "7-13", tp: "3-7", ft: "4-4", pm: "+11", brefUrl: "https://www.basketball-reference.com/players/r/reaveau01.html" },
        { id: "4066648", name: "R. Hachimura", fullName: "Rui Hachimura", pos: "F", starter: true, min: "30", pts: "15", reb: "6", ast: "1", stl: "0", blk: "1", to: "1", fg: "6-11", tp: "2-4", ft: "1-2", pm: "+6", brefUrl: "https://www.basketball-reference.com/players/h/hachiru01.html" },
        { id: "4397077", name: "J. Hayes", fullName: "Jaxson Hayes", pos: "C", starter: true, min: "24", pts: "10", reb: "9", ast: "2", stl: "1", blk: "2", to: "1", fg: "5-6", tp: "0-0", ft: "0-0", pm: "+8", brefUrl: "https://www.basketball-reference.com/players/h/hayesja02.html" },
        { id: "2578185", name: "D. Finney-Smith", fullName: "Dorian Finney-Smith", pos: "F", starter: false, min: "25", pts: "9", reb: "5", ast: "2", stl: "2", blk: "1", to: "0", fg: "3-7", tp: "3-6", ft: "0-0", pm: "+4", brefUrl: "https://www.basketball-reference.com/players/f/finnedo01.html" }
      ],
      dnpNames: ["J. Vanderbilt"],
      leaders: []
    },
    teamStats: [
      { key: "fg", label: "FG", awayDisplay: "41-85 (48%)", homeDisplay: "44-84 (52%)", awayNum: 48, homeNum: 52, lowerBetter: false },
      { key: "tp", label: "3PT", awayDisplay: "15-37 (41%)", homeDisplay: "15-35 (43%)", awayNum: 41, homeNum: 43, lowerBetter: false },
      { key: "ft", label: "FT", awayDisplay: "14-18 (78%)", homeDisplay: "15-19 (79%)", awayNum: 78, homeNum: 79, lowerBetter: false },
      { key: "reb", label: "Rebounds", awayDisplay: "38 (7 off)", homeDisplay: "46 (10 off)", awayNum: 38, homeNum: 46, lowerBetter: false },
      { key: "ast", label: "Assists", awayDisplay: "25", homeDisplay: "31", awayNum: 25, homeNum: 31, lowerBetter: false },
      { key: "stl", label: "Steals", awayDisplay: "6", homeDisplay: "8", awayNum: 6, homeNum: 8, lowerBetter: false },
      { key: "blk", label: "Blocks", awayDisplay: "4", homeDisplay: "5", awayNum: 4, homeNum: 5, lowerBetter: false },
      { key: "to", label: "Turnovers", awayDisplay: "14", homeDisplay: "10", awayNum: 14, homeNum: 10, lowerBetter: true },
      { key: "pip", label: "Pts in Paint", awayDisplay: "44", homeDisplay: "52", awayNum: 44, homeNum: 52, lowerBetter: false },
      { key: "fb", label: "Fast Break", awayDisplay: "13", homeDisplay: "21", awayNum: 13, homeNum: 21, lowerBetter: false },
      { key: "lead", label: "Biggest Lead", awayDisplay: "6", homeDisplay: "15", awayNum: 6, homeNum: 15, lowerBetter: false }
    ]
  }
}

function defaultStandingsConf(followedTeams) {
  var arr = toArray(followedTeams)
  if (arr.length > 0) {
    var tm = getTeam(arr[0])
    if (tm && tm.conf === "East") return "East"
    if (tm && tm.conf === "West") return "West"
  }
  return "East"
}

function buildDemoStandings() {
  return {
    ok: true,
    season: "2026-27",
    east: [
      { seed: 1, abbr: "BOS", name: "Celtics", w: 20, l: 8, pct: ".714", gb: "-", l10: "8-2", streak: "W8", diff: "+9.6" },
      { seed: 2, abbr: "PHI", name: "76ers", w: 19, l: 9, pct: ".679", gb: "1", l10: "5-5", streak: "W1", diff: "-0.8" },
      { seed: 3, abbr: "MIA", name: "Heat", w: 18, l: 9, pct: ".667", gb: "1.5", l10: "8-2", streak: "W1", diff: "+2.4" },
      { seed: 4, abbr: "ATL", name: "Hawks", w: 16, l: 10, pct: ".615", gb: "3", l10: "6-4", streak: "W1", diff: "+2.1" },
      { seed: 5, abbr: "DET", name: "Pistons", w: 16, l: 11, pct: ".593", gb: "3.5", l10: "5-5", streak: "W1", diff: "+4.0" },
      { seed: 6, abbr: "ORL", name: "Magic", w: 14, l: 12, pct: ".538", gb: "5", l10: "7-3", streak: "W1", diff: "0.0" },
      { seed: 7, abbr: "NYK", name: "Knicks", w: 14, l: 13, pct: ".519", gb: "5.5", l10: "5-5", streak: "L2", diff: "+1.1" },
      { seed: 8, abbr: "CLE", name: "Cavaliers", w: 13, l: 14, pct: ".481", gb: "6.5", l10: "4-6", streak: "L1", diff: "-0.5" },
      { seed: 9, abbr: "IND", name: "Pacers", w: 12, l: 15, pct: ".444", gb: "7.5", l10: "5-5", streak: "W2", diff: "-1.9" },
      { seed: 10, abbr: "CHI", name: "Bulls", w: 11, l: 16, pct: ".407", gb: "8.5", l10: "4-6", streak: "L2", diff: "-2.8" },
      { seed: 11, abbr: "TOR", name: "Raptors", w: 10, l: 18, pct: ".357", gb: "10", l10: "3-7", streak: "L3", diff: "-4.2" },
      { seed: 12, abbr: "CHA", name: "Hornets", w: 9, l: 19, pct: ".321", gb: "11", l10: "4-6", streak: "W1", diff: "-5.1" },
      { seed: 13, abbr: "BKN", name: "Nets", w: 8, l: 20, pct: ".286", gb: "12", l10: "2-8", streak: "L4", diff: "-6.4" },
      { seed: 14, abbr: "WAS", name: "Wizards", w: 7, l: 21, pct: ".250", gb: "13", l10: "2-8", streak: "L3", diff: "-8.0" },
      { seed: 15, abbr: "MIL", name: "Bucks", w: 5, l: 24, pct: ".172", gb: "15.5", l10: "3-7", streak: "L6", diff: "-10.5" }
    ],
    west: [
      { seed: 1, abbr: "SAS", name: "Spurs", w: 23, l: 6, pct: ".793", gb: "-", l10: "8-2", streak: "L1", diff: "+9.8" },
      { seed: 2, abbr: "LAL", name: "Lakers", w: 21, l: 6, pct: ".778", gb: "1", l10: "7-3", streak: "W3", diff: "+5.7" },
      { seed: 3, abbr: "HOU", name: "Rockets", w: 21, l: 7, pct: ".750", gb: "1.5", l10: "8-2", streak: "W2", diff: "+9.0" },
      { seed: 4, abbr: "MIN", name: "Timberwolves", w: 20, l: 9, pct: ".690", gb: "3", l10: "6-4", streak: "L2", diff: "+7.5" },
      { seed: 5, abbr: "MEM", name: "Grizzlies", w: 19, l: 10, pct: ".655", gb: "4", l10: "5-5", streak: "L1", diff: "+6.1" },
      { seed: 6, abbr: "POR", name: "Trail Blazers", w: 16, l: 11, pct: ".593", gb: "6", l10: "5-5", streak: "W1", diff: "+3.1" },
      { seed: 7, abbr: "OKC", name: "Thunder", w: 16, l: 12, pct: ".571", gb: "6.5", l10: "6-4", streak: "W2", diff: "+4.2" },
      { seed: 8, abbr: "DEN", name: "Nuggets", w: 15, l: 13, pct: ".536", gb: "7.5", l10: "5-5", streak: "L1", diff: "+1.4" },
      { seed: 9, abbr: "GSW", name: "Warriors", w: 14, l: 14, pct: ".500", gb: "8.5", l10: "4-6", streak: "W1", diff: "+0.3" },
      { seed: 10, abbr: "DAL", name: "Mavericks", w: 13, l: 15, pct: ".464", gb: "9.5", l10: "5-5", streak: "L1", diff: "-1.2" },
      { seed: 11, abbr: "PHX", name: "Suns", w: 12, l: 16, pct: ".429", gb: "10.5", l10: "4-6", streak: "L2", diff: "-2.1" },
      { seed: 12, abbr: "LAC", name: "Clippers", w: 11, l: 17, pct: ".393", gb: "11.5", l10: "3-7", streak: "L1", diff: "-3.4" },
      { seed: 13, abbr: "NOP", name: "Pelicans", w: 9, l: 19, pct: ".321", gb: "13.5", l10: "3-7", streak: "L3", diff: "-5.8" },
      { seed: 14, abbr: "UTA", name: "Jazz", w: 7, l: 21, pct: ".250", gb: "15.5", l10: "2-8", streak: "L4", diff: "-7.9" },
      { seed: 15, abbr: "SAC", name: "Kings", w: 4, l: 22, pct: ".154", gb: "17.5", l10: "2-8", streak: "W1", diff: "-11.3" }
    ]
  }
}

function shortSeasonTag(seasonStr) {
  var s = String(seasonStr || "").trim()
  var m = /^20([0-9]{2}-[0-9]{2})$/.exec(s)
  if (m) return m[1]
  var m2 = /^19([0-9]{2}-[0-9]{2})$/.exec(s)
  if (m2) return m2[1]
  return ""
}

function computeLast10Averages(games) {
  var arr = toArray(games)
  if (arr.length === 0) return null
  var n = arr.length
  var sums = { min: 0, pts: 0, reb: 0, ast: 0, stl: 0, blk: 0, to: 0 }
  var fgm = 0, fga = 0, tpm = 0, tpa = 0, ftm = 0, fta = 0
  var wins = 0, losses = 0

  function addNum(key, raw) {
    var v = Number(String(raw || "0").trim())
    if (!isNaN(v)) sums[key] += v
  }
  function parseMadeAtt(raw) {
    var m = /^([0-9]+)-([0-9]+)$/.exec(String(raw || "").trim())
    if (!m) return [0, 0]
    return [Number(m[1]) || 0, Number(m[2]) || 0]
  }

  for (var i = 0; i < n; i++) {
    var g = arr[i] || {}
    addNum("min", g.min)
    addNum("pts", g.pts)
    addNum("reb", g.reb)
    addNum("ast", g.ast)
    addNum("stl", g.stl)
    addNum("blk", g.blk)
    addNum("to", g.to)
    var fg = parseMadeAtt(g.fg); fgm += fg[0]; fga += fg[1]
    var tp = parseMadeAtt(g.tp); tpm += tp[0]; tpa += tp[1]
    var ft = parseMadeAtt(g.ft); ftm += ft[0]; fta += ft[1]
    if (g.result === "W") wins++
    else if (g.result === "L") losses++
  }

  function avg1(v) { return (v / n).toFixed(1) }
  function pctStr(made, att) {
    if (att <= 0) return "-"
    return ((made / att) * 100).toFixed(1) + "%"
  }

  return {
    count: n,
    wins: wins,
    losses: losses,
    min: avg1(sums.min),
    pts: avg1(sums.pts),
    reb: avg1(sums.reb),
    ast: avg1(sums.ast),
    stl: avg1(sums.stl),
    blk: avg1(sums.blk),
    to: avg1(sums.to),
    fgPct: pctStr(fgm, fga),
    tpPct: pctStr(tpm, tpa),
    ftPct: pctStr(ftm, fta)
  }
}

function buildDemoPlayerState() {
  return {
    query: "Luka Doncic",
    results: [
      { id: "3945274", name: "Luka Doncic", team: "LAL", pos: "G", jersey: "77", brefUrl: "https://www.basketball-reference.com/players/d/doncilu01.html" },
      { id: "5104157", name: "Victor Wembanyama", team: "SAS", pos: "F", jersey: "1", brefUrl: "https://www.basketball-reference.com/players/w/wembavi01.html" }
    ],
    selected: {
      ok: true,
      id: "3945274",
      name: "Luka Doncic",
      team: "LAL",
      teamName: "Lakers",
      pos: "G",
      jersey: "77",
      height: "6' 8\"",
      weight: "230 lbs",
      age: 27,
      active: true,
      brefUrl: "https://www.basketball-reference.com/players/d/doncilu01.html",
      season: {
        label: "Regular Season",
        season: "2026-27",
        gp: "23",
        min: "36.4",
        pts: "36.4",
        reb: "6.7",
        ast: "7.8",
        stl: "1.8",
        blk: "0.5",
        to: "5.0",
        pf: "3.1",
        fgPct: "45.7",
        tpPct: "36.1",
        ftPct: "85.7"
      },
      lastSeason: {
        label: "Last Season",
        season: "2025-26",
        gp: "64",
        min: "35.8",
        pts: "33.5",
        reb: "7.7",
        ast: "8.3",
        stl: "1.6",
        blk: "0.5",
        to: "4.0",
        pf: "2.4",
        fgPct: "47.6",
        tpPct: "36.6",
        ftPct: "78.0"
      },
      career: {
        label: "Career",
        season: "Career",
        gp: "537",
        min: "35.1",
        pts: "29.5",
        reb: "8.4",
        ast: "8.2",
        stl: "1.3",
        blk: "0.5",
        to: "4.0",
        pf: "2.3",
        fgPct: "46.8",
        tpPct: "35.3",
        ftPct: "76.0"
      },
      last10Games: [
        { eventId: "401910142", epochSec: 1797642000, atVs: "@",  opponent: "MIN", result: "W", score: "131-116", min: "37", pts: "42", reb: "8",  ast: "11", stl: "1", blk: "0", to: "6", fg: "14-27", fgPct: "51.9", tp: "6-16", tpPct: "37.5", ft: "8-10", ftPct: "80.0" },
        { eventId: "401910129", epochSec: 1797475620, atVs: "@",  opponent: "MIN", result: "W", score: "121-118", min: "35", pts: "42", reb: "4",  ast: "4",  stl: "0", blk: "0", to: "5", fg: "13-28", fgPct: "46.4", tp: "8-16", tpPct: "50.0", ft: "8-10", ftPct: "80.0" },
        { eventId: "401937101", epochSec: 1796601600, atVs: "@",  opponent: "OKC", result: "W", score: "117-113", min: "38", pts: "27", reb: "9",  ast: "8",  stl: "2", blk: "1", to: "4", fg: "9-21",  fgPct: "42.9", tp: "4-11", tpPct: "36.4", ft: "5-6",  ftPct: "83.3" },
        { eventId: "401910081", epochSec: 1796259600, atVs: "@",  opponent: "NOP", result: "W", score: "129-123", min: "36", pts: "45", reb: "7",  ast: "10", stl: "3", blk: "0", to: "4", fg: "15-26", fgPct: "57.7", tp: "6-13", tpPct: "46.2", ft: "9-10", ftPct: "90.0" },
        { eventId: "401910064", epochSec: 1796085000, atVs: "@",  opponent: "HOU", result: "L", score: "110-105", min: "37", pts: "26", reb: "1",  ast: "9",  stl: "1", blk: "0", to: "5", fg: "9-26",  fgPct: "34.6", tp: "2-11", tpPct: "18.2", ft: "6-6",  ftPct: "100.0" },
        { eventId: "401910051", epochSec: 1795986000, atVs: "@",  opponent: "MEM", result: "W", score: "103-95",  min: "36", pts: "38", reb: "7",  ast: "6",  stl: "1", blk: "2", to: "4", fg: "13-27", fgPct: "48.1", tp: "6-12", tpPct: "50.0", ft: "6-6",  ftPct: "100.0" },
        { eventId: "401909333", epochSec: 1795833000, atVs: "@",  opponent: "SAS", result: "L", score: "99-96",   min: "37", pts: "31", reb: "8",  ast: "7",  stl: "2", blk: "1", to: "5", fg: "10-24", fgPct: "41.7", tp: "3-10", tpPct: "30.0", ft: "8-9",  ftPct: "88.9" },
        { eventId: "401910044", epochSec: 1795489200, atVs: "vs", opponent: "UTA", result: "W", score: "109-94",  min: "34", pts: "28", reb: "6",  ast: "9",  stl: "2", blk: "0", to: "3", fg: "10-20", fgPct: "50.0", tp: "4-11", tpPct: "36.4", ft: "4-5",  ftPct: "80.0" },
        { eventId: "401910022", epochSec: 1795316400, atVs: "vs", opponent: "PHX", result: "W", score: "118-111", min: "36", pts: "34", reb: "9",  ast: "11", stl: "2", blk: "0", to: "3", fg: "12-23", fgPct: "52.2", tp: "5-11", tpPct: "45.5", ft: "5-6",  ftPct: "83.3" },
        { eventId: "401910008", epochSec: 1795143600, atVs: "vs", opponent: "DEN", result: "W", score: "122-115", min: "38", pts: "39", reb: "10", ast: "8",  stl: "1", blk: "1", to: "4", fg: "13-25", fgPct: "52.0", tp: "5-12", tpPct: "41.7", ft: "8-9",  ftPct: "88.9" }
      ]
    },
    topPlayersSource: "yahoo_fantasy",
    topPlayers: [
      { rank: 1,  id: "5104157", name: "Victor Wembanyama",       team: "SAS", pos: "C",        jersey: "1",  gp: "28", min: "31.7", pts: "31.9", reb: "12.5", ast: "3.1",  stl: "1.3", blk: "3.8", to: "2.2", fgPct: "53.1", tpPct: "33.9", ftPct: "79.5" },
      { rank: 2,  id: "3945274", name: "Luka Dončić",             team: "LAL", pos: "PG,SG",    jersey: "77", gp: "23", min: "36.4", pts: "36.4", reb: "6.7",  ast: "7.8",  stl: "1.8", blk: "0.5", to: "5.0", fgPct: "45.7", tpPct: "36.1", ftPct: "85.7" },
      { rank: 3,  id: "5041939", name: "Cooper Flagg",            team: "DAL", pos: "SG,SF,PF", jersey: "32", gp: "26", min: "35.0", pts: "26.6", reb: "6.8",  ast: "7.7",  stl: "2.2", blk: "1.0", to: "2.9", fgPct: "48.7", tpPct: "38.2", ftPct: "82.4" },
      { rank: 4,  id: "3975",    name: "Stephen Curry",           team: "GSW", pos: "PG",       jersey: "30", gp: "16", min: "28.0", pts: "28.9", reb: "3.6",  ast: "4.1",  stl: "0.8", blk: "0.2", to: "2.6", fgPct: "47.2", tpPct: "42.8", ftPct: "93.1" },
      { rank: 5,  id: "3936299", name: "Jamal Murray",            team: "DEN", pos: "PG",       jersey: "27", gp: "25", min: "36.3", pts: "26.0", reb: "4.5",  ast: "5.5",  stl: "1.4", blk: "1.0", to: "2.3", fgPct: "49.1", tpPct: "41.5", ftPct: "88.9" },
      { rank: 6,  id: "3112335", name: "Nikola Jokić",            team: "DEN", pos: "C",        jersey: "15", gp: "26", min: "36.4", pts: "24.0", reb: "10.2", ast: "8.7",  stl: "1.4", blk: "0.8", to: "3.1", fgPct: "58.4", tpPct: "37.6", ftPct: "81.2" },
      { rank: 7,  id: "6583",    name: "Anthony Davis",           team: "WAS", pos: "PF,C",     jersey: "3",  gp: "22", min: "34.1", pts: "25.4", reb: "11.3", ast: "3.4",  stl: "1.3", blk: "2.4", to: "2.1", fgPct: "54.2", tpPct: "29.4", ftPct: "80.5" },
      { rank: 8,  id: "4594268", name: "Anthony Edwards",         team: "MIN", pos: "SG,SF",    jersey: "5",  gp: "27", min: "35.8", pts: "27.8", reb: "5.6",  ast: "4.8",  stl: "1.5", blk: "0.7", to: "3.0", fgPct: "46.8", tpPct: "39.7", ftPct: "84.1" },
      { rank: 9,  id: "6450",    name: "Kawhi Leonard",           team: "TOR", pos: "SF,PF",    jersey: "2",  gp: "20", min: "33.5", pts: "24.2", reb: "6.4",  ast: "3.8",  stl: "1.9", blk: "0.9", to: "1.8", fgPct: "51.6", tpPct: "40.2", ftPct: "88.6" },
      { rank: 10, id: "3136195", name: "Karl-Anthony Towns",      team: "NYK", pos: "PF,C",     jersey: "32", gp: "26", min: "34.6", pts: "24.9", reb: "12.1", ast: "3.2",  stl: "0.9", blk: "0.9", to: "2.7", fgPct: "52.3", tpPct: "41.8", ftPct: "86.0" },
      { rank: 11, id: "4433134", name: "Scottie Barnes",          team: "TOR", pos: "SG,SF,PF", jersey: "4",  gp: "27", min: "35.4", pts: "28.4", reb: "8.1",  ast: "6.3",  stl: "1.6", blk: "1.3", to: "2.8", fgPct: "49.5", tpPct: "35.0", ftPct: "79.8" },
      { rank: 12, id: "4278073", name: "Shai Gilgeous-Alexander", team: "OKC", pos: "PG",       jersey: "2",  gp: "25", min: "34.2", pts: "29.6", reb: "5.2",  ast: "6.4",  stl: "1.9", blk: "0.9", to: "2.4", fgPct: "52.9", tpPct: "36.4", ftPct: "89.3" },
      { rank: 13, id: "4433255", name: "Chet Holmgren",           team: "OKC", pos: "PF,C",     jersey: "7",  gp: "26", min: "31.9", pts: "19.8", reb: "8.9",  ast: "2.5",  stl: "0.8", blk: "2.7", to: "1.7", fgPct: "51.8", tpPct: "37.9", ftPct: "82.1" },
      { rank: 14, id: "4396993", name: "Tyrese Haliburton",       team: "IND", pos: "PG,SG",    jersey: "0",  gp: "27", min: "34.5", pts: "21.4", reb: "3.9",  ast: "10.6", stl: "1.4", blk: "0.6", to: "2.2", fgPct: "47.9", tpPct: "39.1", ftPct: "86.4" },
      { rank: 15, id: "4431678", name: "Tyrese Maxey",            team: "PHI", pos: "PG,SG",    jersey: "0",  gp: "26", min: "36.9", pts: "27.1", reb: "3.7",  ast: "6.5",  stl: "1.6", blk: "0.4", to: "2.1", fgPct: "46.4", tpPct: "38.5", ftPct: "87.9" },
      { rank: 16, id: "4065648", name: "Jayson Tatum",            team: "BOS", pos: "SF,PF",    jersey: "0",  gp: "26", min: "35.0", pts: "27.5", reb: "8.6",  ast: "5.4",  stl: "1.2", blk: "0.6", to: "2.8", fgPct: "45.8", tpPct: "36.9", ftPct: "83.5" },
      { rank: 17, id: "4432166", name: "Cade Cunningham",         team: "DET", pos: "PG,SG",    jersey: "2",  gp: "27", min: "35.6", pts: "25.2", reb: "6.3",  ast: "9.4",  stl: "1.1", blk: "0.8", to: "3.9", fgPct: "46.2", tpPct: "35.8", ftPct: "85.2" },
      { rank: 18, id: "4066261", name: "Bam Adebayo",             team: "MIA", pos: "PF,C",     jersey: "13", gp: "26", min: "34.4", pts: "21.8", reb: "10.4", ast: "4.1",  stl: "1.4", blk: "1.1", to: "2.0", fgPct: "51.1", tpPct: "33.3", ftPct: "78.4" },
      { rank: 19, id: "4871144", name: "Alperen Şengün",          team: "HOU", pos: "C",        jersey: "28", gp: "27", min: "33.2", pts: "22.3", reb: "10.6", ast: "5.4",  stl: "1.2", blk: "1.0", to: "2.6", fgPct: "53.7", tpPct: "31.2", ftPct: "75.6" },
      { rank: 20, id: "4869342", name: "Dyson Daniels",           team: "ATL", pos: "PG,SG",    jersey: "5",  gp: "26", min: "33.8", pts: "15.1", reb: "5.8",  ast: "4.4",  stl: "3.1", blk: "0.8", to: "1.9", fgPct: "48.9", tpPct: "34.7", ftPct: "72.0" }
    ]
  }
}
