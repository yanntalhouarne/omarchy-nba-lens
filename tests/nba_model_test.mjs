import assert from "node:assert/strict"
import fs from "node:fs"
import path from "node:path"
import vm from "node:vm"
import { fileURLToPath } from "node:url"

const __dirname = path.dirname(fileURLToPath(import.meta.url))
const src = fs.readFileSync(path.join(__dirname, "..", "NbaModel.js"), "utf8")
  .replace(/^\.pragma library\s*/m, "")

const ctx = { Date, Math, Number, String, Boolean, Array, Object, RegExp, encodeURIComponent }
vm.createContext(ctx)
vm.runInContext(src, ctx)

// 1. All 30 NBA teams present (15 East, 15 West) and ESPN abbreviation normalization works.
assert.equal(ctx.TEAMS.length, 30)
assert.equal(ctx.getTeamsByConference("East").length, 15)
assert.equal(ctx.getTeamsByConference("West").length, 15)
assert.equal(ctx.normalizeTeamCode("gs"), "GSW")
assert.equal(ctx.normalizeTeamCode("SA"), "SAS")
assert.equal(ctx.normalizeTeamCode("NY"), "NYK")
assert.equal(ctx.normalizeTeamCode("NO"), "NOP")
assert.equal(ctx.normalizeTeamCode("UTAH"), "UTA")
assert.equal(ctx.normalizeTeamCode("WSH"), "WAS")
assert.equal(ctx.normalizeTeamCode("13"), "LAL")
assert.equal(ctx.normalizeTeamCode("INVALID"), "")

// 2. Direct-to-game League Pass deep-link when nbaGameId is present!
const lpGame = {
  nbaGameId: "0022600404",
  away: { abbr: "SAC", name: "Kings" },
  home: { abbr: "MIA", name: "Heat" },
  videoLinks: {}
}
const lpOpts = ctx.resolveWatchOptions([{ name: "NBA League Pass", market: "Away", type: "Subscription Package" }], ["league_pass"], lpGame)
assert.equal(lpOpts[0].id, "league_pass")
assert.equal(lpOpts[0].direct, true)
assert.equal(lpOpts[0].url, "https://www.nba.com/game/sac-vs-mia-0022600404?watch")

// 3. Direct Prime Video & Peacock per-game videoLinks override hub URLs.
const primeGame = {
  nbaGameId: "0022600405",
  away: { abbr: "GSW", name: "Warriors" },
  home: { abbr: "SAS", name: "Spurs" },
  videoLinks: { prime: "https://www.amazon.com/gp/video/detail/amzn1.dv.gti.28df8180-817f-444c-bff6-937fbda99d46" }
}
const primeOpts = ctx.resolveWatchOptions([{ name: "Prime Video", market: "National", type: "Streaming" }], ["prime"], primeGame)
assert.equal(primeOpts.length, 1)
assert.equal(primeOpts[0].id, "prime")
assert.equal(primeOpts[0].direct, true)
assert.equal(primeOpts[0].url, primeGame.videoLinks.prime)

// 4. NBC maps to Peacock + NBC + YouTube TV + Fubo + Hulu, prioritizing user's owned services first.
const nbcOpts = ctx.resolveWatchOptions([{ name: "NBC", market: "National", type: "TV" }], ["youtube_tv", "peacock"])
const nbcIds = nbcOpts.map(o => o.id)
assert.ok(nbcIds.includes("peacock"))
assert.ok(nbcIds.includes("youtube_tv"))
assert.ok(nbcIds.includes("nbc"))
assert.equal(nbcOpts[0].owned, true)
assert.equal(nbcOpts[1].owned, true)

// 5. Radio is filtered out, ESPN gets direct game URL from espnId when available.
const espnOpts = ctx.resolveWatchOptions([
  { name: "ERADM", market: "National", type: "Radio" },
  { name: "ESPN", market: "National", type: "TV" }
], ["youtube_tv"], { espnId: "401910148" })
assert.equal(espnOpts[0].id, "youtube_tv")
const espnEntry = espnOpts.find(o => o.id === "espn")
assert.ok(espnEntry)
assert.equal(espnEntry.url, "https://www.espn.com/nba/game/_/gameId/401910148")
assert.ok(!espnOpts.some(o => o.name.includes("ERADM")))

// 6. YouTube Highlights URL & Past game replay/box-score options.
const pastGame = {
  id: "401910110",
  espnId: "401910110",
  nbaGameId: "0022600370",
  epochSec: 1797480000,
  away: { abbr: "PHX", name: "Suns", score: 111 },
  home: { abbr: "LAL", name: "Lakers", score: 118 }
}
const ytUrl = ctx.buildYoutubeHighlightsUrl(pastGame)
assert.ok(ytUrl.startsWith("https://www.youtube.com/results?search_query=NBA+Full+Game+Highlights+Suns+vs+Lakers+"))
const pastOpts = ctx.buildPastWatchOptions(pastGame, ["league_pass"])
assert.equal(pastOpts[0].id, "youtube")
assert.equal(pastOpts[0].url, ytUrl)
assert.equal(pastOpts[1].id, "league_pass")
assert.equal(pastOpts[1].url, "https://www.nba.com/game/phx-vs-lal-0022600370?watch")
assert.equal(pastOpts[2].id, "espn")
assert.equal(pastOpts[2].url, "https://www.espn.com/nba/boxscore/_/gameId/401910110")

// 7. Strict HTTPS watch URL allowlist rejects unsafe schemes, shell chars, and unknown domains.
assert.equal(ctx.sanitizeWatchUrl("https://tv.youtube.com/"), "https://tv.youtube.com/")
assert.equal(ctx.sanitizeWatchUrl("https://www.youtube.com/results?search_query=NBA+Heat+vs+Knicks"), "https://www.youtube.com/results?search_query=NBA+Heat+vs+Knicks")
assert.equal(ctx.sanitizeWatchUrl("https://www.nba.com/game/sac-vs-mia-0022600404?watch"), "https://www.nba.com/game/sac-vs-mia-0022600404?watch")
assert.equal(ctx.sanitizeWatchUrl("https://www.basketball-reference.com/players/d/doncilu01.html"), "https://www.basketball-reference.com/players/d/doncilu01.html")
assert.equal(ctx.sanitizeWatchUrl("http://tv.youtube.com/"), "")
assert.equal(ctx.sanitizeWatchUrl("javascript:alert(1)"), "")
assert.equal(ctx.sanitizeWatchUrl("file:///etc/passwd"), "")
assert.equal(ctx.sanitizeWatchUrl("https://evil.example.com/watch"), "")
assert.equal(ctx.sanitizeWatchUrl("https://www.nba.com/watch;rm -rf /"), "")

// 8. Markup neutralization for untrusted tooltip sinks.
assert.equal(ctx.neutralizeMarkup('<img src="https://x.invalid/a"> & <b>Hi</b>'), '&lt;img src="https://x.invalid/a"&gt; &amp; &lt;b&gt;Hi&lt;/b&gt;')

// 9. Bar state and spoiler-free formatting.
const demo = ctx.buildDemoState()
assert.equal(ctx.computeBarState(true, demo.liveGames, demo.upcomingGames), "live")
assert.equal(ctx.computeBarState(true, [], demo.upcomingGames), "upcoming")
assert.equal(ctx.computeBarState(false, [], []), "unconfigured")
assert.equal(ctx.formatGameShort(demo.liveGames[0], false), "LAL 86-82 DEN")
assert.equal(ctx.formatGameShort(demo.liveGames[0], true), "LAL @ DEN LIVE")

// 10. Game stats helpers (quarter labels, winner highlighting including lowerBetter, shares, demo stats).
assert.equal(ctx.quarterLabel(0), "Q1")
assert.equal(ctx.quarterLabel(3), "Q4")
assert.equal(ctx.quarterLabel(4), "OT")
assert.equal(ctx.quarterLabel(5), "2OT")
assert.equal(ctx.teamStatWinner(45, 51, false), "home")
assert.equal(ctx.teamStatWinner(14, 18, true), "away")
assert.equal(ctx.teamStatWinner(10, 10, false), "tie")
const share = ctx.teamStatShare(30, 70)
assert.ok(Math.abs(share.awayPct - 0.3) < 0.001 && Math.abs(share.homePct - 0.7) < 0.001)
const demoStats = ctx.buildDemoGameStats("401910110")
assert.equal(demoStats.hasBoxscore, true)
assert.ok(demoStats.home.players.length >= 5)
assert.ok(demoStats.teamStats.length >= 8)
const demoPreStats = ctx.buildDemoGameStats("401910172")
assert.equal(demoPreStats.hasBoxscore, false)
assert.ok(demoPreStats.home.leaders.length >= 3)

// 11. Standings defaults & demo standings.
assert.equal(ctx.defaultStandingsConf(["MIA"]), "East")
assert.equal(ctx.defaultStandingsConf(["LAL", "MIA"]), "West")
assert.equal(ctx.defaultStandingsConf([]), "East")
const demoSt = ctx.buildDemoStandings()
assert.equal(demoSt.east.length, 15)
assert.equal(demoSt.west.length, 15)
assert.equal(demoSt.east[0].seed, 1)

// 11b. Team record resolution (game -> stats -> standings fallback for pre/in, never standings for post).
assert.equal(ctx.findStandingsRecord(demoSt, "LAL"), "21-6")
assert.equal(ctx.findStandingsRecord(demoSt, "SA"), "23-6")
assert.equal(ctx.findStandingsRecord(demoSt, "INVALID"), "")
assert.equal(ctx.resolveTeamRecord({ abbr: "LAL", record: "18-9" }, { record: "20-9" }, demoSt, "pre"), "18-9")
assert.equal(ctx.resolveTeamRecord({ abbr: "LAL", record: "" }, { record: "18-9" }, demoSt, "pre"), "18-9")
assert.equal(ctx.resolveTeamRecord({ abbr: "LAL", record: "" }, null, demoSt, "pre"), "21-6")
assert.equal(ctx.resolveTeamRecord({ abbr: "LAL", record: "" }, null, demoSt, "in"), "21-6")
assert.equal(ctx.resolveTeamRecord({ abbr: "LAL", record: "" }, null, demoSt, "post"), "")
assert.equal(ctx.resolveTeamRecord({ abbr: "LAL", record: "17-9" }, null, demoSt, "post"), "17-9")
assert.equal(ctx.resolveTeamRecord({ abbr: "LAL", record: "18-9\n<img src=x>" }, null, demoSt, "pre").length <= 16, true)

// 12. Player short season tag, Last 10 averages computation, and demo player state.
assert.equal(ctx.shortSeasonTag("2026-27"), "26-27")
assert.equal(ctx.shortSeasonTag("2025-26"), "25-26")
assert.equal(ctx.shortSeasonTag("Career"), "")
assert.equal(ctx.computeLast10Averages([]), null)
const demoPlayer = ctx.buildDemoPlayerState()
assert.equal(demoPlayer.selected.season.season, "2026-27")
assert.equal(demoPlayer.selected.lastSeason.season, "2025-26")
assert.equal(demoPlayer.selected.last10Games.length, 10)
assert.equal(demoPlayer.topPlayersSource, "yahoo_fantasy")
assert.equal(demoPlayer.topPlayers.length, 20)
assert.equal(demoPlayer.topPlayers[0].rank, 1)
assert.equal(demoPlayer.topPlayers[0].fgPct, "53.1")
assert.equal(demoPlayer.topPlayers[0].tpPct, "33.9")
assert.equal(demoPlayer.topPlayers[0].ftPct, "79.5")
assert.equal(demoPlayer.topPlayers[0].to, "2.2")
assert.equal(demoPlayer.topPlayers[19].rank, 20)
const l10 = ctx.computeLast10Averages(demoPlayer.selected.last10Games)
assert.equal(l10.count, 10)
assert.equal(l10.wins, 8)
assert.equal(l10.losses, 2)
assert.equal(l10.pts, "35.2")
assert.ok(l10.fgPct.endsWith("%"))
assert.ok(l10.tpPct.endsWith("%"))
assert.ok(l10.ftPct.endsWith("%"))

console.log("nba_model_test.mjs: ALL TESTS PASSED")
