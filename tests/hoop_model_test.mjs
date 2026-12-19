import assert from "node:assert/strict"
import fs from "node:fs"
import path from "node:path"
import vm from "node:vm"
import { fileURLToPath } from "node:url"

const __dirname = path.dirname(fileURLToPath(import.meta.url))
const src = fs.readFileSync(path.join(__dirname, "..", "HoopModel.js"), "utf8")
  .replace(/^\.pragma library\s*/m, "")

const ctx = { Date, Math, Number, String, Boolean, Array, Object, RegExp }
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

// 2. Prime Video exclusive maps cleanly to Prime Video.
const primeOpts = ctx.resolveWatchOptions([{ name: "Prime Video", market: "National", type: "Streaming" }], ["prime"])
assert.equal(primeOpts.length, 1)
assert.equal(primeOpts[0].id, "prime")
assert.equal(primeOpts[0].owned, true)
assert.equal(primeOpts[0].url, "https://www.amazon.com/gp/video/sports")

// 3. NBC maps to Peacock + NBC + YouTube TV + Fubo + Hulu, prioritizing user's owned services first.
const nbcOpts = ctx.resolveWatchOptions([{ name: "NBC", market: "National", type: "TV" }], ["youtube_tv", "peacock"])
const nbcIds = nbcOpts.map(o => o.id)
assert.ok(nbcIds.includes("peacock"))
assert.ok(nbcIds.includes("youtube_tv"))
assert.ok(nbcIds.includes("nbc"))
assert.equal(nbcOpts[0].owned, true)
assert.equal(nbcOpts[1].owned, true)

// 4. ESPN + Radio ignores Radio and exposes ESPN + YouTube TV + Hulu + Sling + Fubo.
const espnOpts = ctx.resolveWatchOptions([
  { name: "ERADM", market: "National", type: "Radio" },
  { name: "ESPN", market: "National", type: "TV" }
], ["youtube_tv"])
assert.equal(espnOpts[0].id, "youtube_tv")
assert.ok(espnOpts.some(o => o.id === "espn"))
assert.ok(!espnOpts.some(o => o.name.includes("ERADM")))

// 5. Regional RSN + DAZN always includes out-of-market NBA League Pass.
const rsnOpts = ctx.resolveWatchOptions([{ name: "DAZN SAS", market: "Home", type: "Streaming" }], ["league_pass"])
assert.equal(rsnOpts[0].id, "league_pass")
assert.ok(rsnOpts.some(o => o.id === "dazn"))

// 6. Empty broadcasts falls back cleanly to NBA League Pass / TBD.
const emptyOpts = ctx.resolveWatchOptions([], [])
assert.equal(emptyOpts.length, 1)
assert.equal(emptyOpts[0].id, "league_pass")

// 7. Strict HTTPS watch URL allowlist rejects unsafe schemes and unknown domains.
assert.equal(ctx.sanitizeWatchUrl("https://tv.youtube.com/"), "https://tv.youtube.com/")
assert.equal(ctx.sanitizeWatchUrl("https://www.peacocktv.com/sports/nba"), "https://www.peacocktv.com/sports/nba")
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

console.log("hoop_model_test.mjs: ALL TESTS PASSED")
