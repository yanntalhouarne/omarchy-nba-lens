import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import qs.Commons
import qs.Commons as Commons
import qs.Ui
import "NbaModel.js" as Model

// NBALens: NBA team schedule, live scores, and 1-click streaming launcher for Omarchy.
BarWidget {
  id: root

  property bool popupOpen: false
  property string activeTab: "games" // "games" | "results" | "league" | "standings"
  property bool setupOpen: false
  property bool demoMode: false
  property string previewBarDisplay: ""
  property int previewSpoilerFree: -1

  readonly property string barDisplayMode: previewBarDisplay || String(setting("barDisplay", "icon") || "icon")
  readonly property int refreshIntervalSec: Math.max(30, Math.min(900, Math.round(Number(setting("refreshIntervalSec", 60)) || 60)))
  readonly property bool spoilerFree: previewSpoilerFree >= 0 ? (previewSpoilerFree === 1) : (setting("spoilerFree", false) === true)
  readonly property bool desktopNotifications: setting("desktopNotifications", false) === true

  property bool configured: false
  property var followedTeams: []
  property var myServices: ["league_pass", "youtube_tv", "peacock", "prime"]
  property int nowEpochSec: 0
  property string logoDir: ""
  property int logosVersion: 0
  property var verifiedLogos: ({})
  property var liveGames: []
  property var upcomingGames: []
  property var recentGames: []
  property var leagueGames: []

  property bool loadingSnapshot: false
  property bool savingConfig: false
  property string lastError: ""
  property string toastText: ""
  property bool toastIsError: false
  property string lastNotifiedLiveIds: ""
  property var gameStatsById: ({})
  property string loadingStatsId: ""
  property string statsError: ""
  property var standingsData: null
  property bool loadingStandings: false
  property string standingsError: ""
  property double standingsFetchedAtMs: 0

  // Player lookup state (Tab 5: Players)
  property string playerSearchQuery: ""
  property var playerSearchResults: []
  property bool searchingPlayers: false
  property bool playerDropdownOpen: false
  property var selectedPlayer: null
  property bool playerDetailOpen: false
  property bool loadingPlayer: false
  property string playerError: ""
  property var topPlayers: []
  property string topPlayersSource: ""
  property bool loadingTopPlayers: false
  property double topPlayersFetchedAtMs: 0
  property string queuedPlayerQuery: ""
  property string queuedPlayerId: ""
  property bool queuedPlayerForce: false

  readonly property var demoData: demoMode ? Model.buildDemoState() : null
  readonly property var demoPlayerData: demoMode ? Model.buildDemoPlayerState() : null
  readonly property bool effectiveConfigured: (demoMode && demoData) ? demoData.configured : configured
  readonly property var effectiveTeams: (demoMode && demoData) ? demoData.teams : followedTeams
  readonly property var effectiveServices: (demoMode && demoData) ? demoData.myServices : myServices
  readonly property int effectiveNowEpoch: (demoMode && demoData) ? demoData.nowEpochSec : nowEpochSec
  readonly property var effectiveLive: (demoMode && demoData) ? demoData.liveGames : liveGames
  readonly property var effectiveUpcoming: (demoMode && demoData) ? demoData.upcomingGames : upcomingGames
  readonly property var effectiveRecent: (demoMode && demoData) ? demoData.recentGames : recentGames
  readonly property var effectiveLeague: (demoMode && demoData) ? demoData.leagueGames : leagueGames
  readonly property var effectiveStandings: demoMode ? Model.buildDemoStandings() : standingsData
  readonly property var effectivePlayerResults: (demoMode && demoPlayerData) ? demoPlayerData.results : playerSearchResults
  readonly property var effectiveSelectedPlayer: (demoMode && demoPlayerData) ? demoPlayerData.selected : selectedPlayer
  readonly property var effectiveTopPlayers: (demoMode && demoPlayerData) ? demoPlayerData.topPlayers : topPlayers
  readonly property string effectiveTopPlayersSource: (demoMode && demoPlayerData) ? String(demoPlayerData.topPlayersSource || "") : topPlayersSource

  readonly property string barState: Model.computeBarState(effectiveConfigured, effectiveLive, effectiveUpcoming)
  readonly property bool showBarPill: barDisplayMode === "pill" && !vertical && effectiveConfigured

  readonly property string pluginDir: {
    var u = String(Qt.resolvedUrl("."))
    if (u.indexOf("file://") === 0) u = u.slice(7)
    return u.replace(/\/+$/, "")
  }
  readonly property string helperPath: pluginDir + "/helpers/nba_helper.py"

  implicitWidth: button.implicitWidth
  implicitHeight: button.implicitHeight

  Commons.Translations {
    id: strings
    directory: Qt.resolvedUrl("i18n").toString()
  }

  function _showToast(msg, isErr) {
    toastText = Model.truncateText(msg, 140)
    toastIsError = Boolean(isErr)
    if (toastText) toastTimer.restart()
  }

  function _persistPatch(patch) {
    var next = Model.mergeInlineSettings(root.settings, patch)
    next.id = root.moduleName
    root.settings = next
    if (root.bar && root.bar.shell && typeof root.bar.shell.updateEntryInline === "function") {
      root.bar.shell.updateEntryInline(root.moduleName, next)
    }
  }

  function setBarDisplay(mode) {
    var next = mode === "pill" ? "pill" : "icon"
    if (demoMode) {
      previewBarDisplay = next
      return
    }
    _persistPatch({ barDisplay: next })
  }

  function setSpoilerFree(enabled) {
    var next = Boolean(enabled)
    if (demoMode) {
      previewSpoilerFree = next ? 1 : 0
      return
    }
    _persistPatch({ spoilerFree: next })
  }

  function _applyVerifiedLogos(list, bump) {
    if (!Array.isArray(list)) return 0
    var map = ({})
    var count = 0
    for (var i = 0; i < list.length; i++) {
      var code = Model.normalizeTeamCode(list[i])
      if (code && !map[code]) {
        map[code] = true
        count++
      }
    }
    root.verifiedLogos = map
    if (count > 0) {
      if (bump || root.logosVersion === 0) root.logosVersion = root.logosVersion + 1
    } else {
      root.logosVersion = 0
    }
    return count
  }

  function _applySnapshot(d) {
    root.configured = Boolean(d.configured)
    if (Array.isArray(d.teams)) root.followedTeams = d.teams
    if (Array.isArray(d.myServices)) root.myServices = d.myServices
    if (d.nowEpochSec) root.nowEpochSec = Number(d.nowEpochSec) || 0
    if (d.logoDir) root.logoDir = String(d.logoDir)
    if (Array.isArray(d.verifiedLogos)) root._applyVerifiedLogos(d.verifiedLogos, false)
    root.liveGames = d.liveGames || []
    root.upcomingGames = d.upcomingGames || []
    root.recentGames = d.recentGames || []
    root.leagueGames = d.leagueGames || []
    root.lastError = ""

    if (root.desktopNotifications && !root.demoMode && root.liveGames.length > 0) {
      var ids = []
      for (var i = 0; i < root.liveGames.length; i++) ids.push(String(root.liveGames[i].id || ""))
      var sig = ids.sort().join(",")
      if (sig && sig !== root.lastNotifiedLiveIds) {
        root.lastNotifiedLiveIds = sig
        var first = root.liveGames[0]
        var body = strings.t("notify.tipoff").arg(Model.formatGameShort(first, root.spoilerFree))
        Quickshell.execDetached(["notify-send", "--app-name=NBALens", "--", strings.t("plugin.name"), Model.truncateText(body, 140)])
      }
    } else if (root.liveGames.length === 0) {
      root.lastNotifiedLiveIds = ""
    }
  }

  function open(tab) {
    if (tab) activeTab = tab
    popupOpen = true
    if (!demoMode) {
      if (!configured) setupOpen = true
      if (logosVersion === 0) ensureLogos()
      refreshSnapshot(false)
      if (activeTab === "standings") requestStandings(false)
      if (activeTab === "players") requestTopPlayers(false)
    }
  }

  function close() {
    popupOpen = false
    playerDetailOpen = false
  }

  function checkStatus() {
    if (demoMode || statusProc.running) return
    statusProc.buf = ""
    statusProc.command = ["python3", "-B", helperPath, "status"]
    statusProc.running = true
  }

  function ensureLogos() {
    if (demoMode || logosProc.running) return
    logosProc.buf = ""
    logosProc.command = ["python3", "-B", helperPath, "ensure-logos"]
    logosProc.running = true
    logosWatchdog.restart()
  }

  function refreshSnapshot(force) {
    if (demoMode || savingConfig || snapshotProc.running) return
    loadingSnapshot = true
    snapshotProc.buf = ""
    var cmd = ["python3", "-B", helperPath, "snapshot"]
    if (force) cmd.push("--force")
    snapshotProc.command = cmd
    snapshotProc.running = true
    snapshotWatchdog.restart()
  }

  function saveConfig(teams, services) {
    if (demoMode) {
      root.setupOpen = false
      _showToast(strings.t("toast.saved").arg(Model.toArray(teams).join(", ")), false)
      return
    }
    if (saveProc.running) return
    savingConfig = true
    lastError = ""
    saveProc.buf = ""
    saveProc.payload = JSON.stringify({
      teams: Model.toArray(teams),
      myServices: Model.toArray(services)
    }) + "\n"
    saveProc.stdinEnabled = true
    saveProc.command = ["python3", "-B", helperPath, "save-config"]
    saveProc.running = true
    saveWatchdog.restart()
  }

  function openWatchUrl(rawUrl, serviceName) {
    var safe = Model.sanitizeWatchUrl(rawUrl)
    if (!safe) return
    if (demoMode) {
      _showToast(strings.t("toast.opening").arg(serviceName || safe), false)
      return
    }
    Quickshell.execDetached(["xdg-open", safe])
    _showToast(strings.t("toast.opening").arg(serviceName || safe), false)
  }

  function requestGameStats(eventId, force) {
    var eid = String(eventId || "").trim()
    if (!/^[0-9]{6,14}$/.test(eid)) return
    if (demoMode) {
      var nextDemo = Object.assign({}, root.gameStatsById)
      nextDemo[eid] = Model.buildDemoGameStats(eid)
      root.gameStatsById = nextDemo
      root.loadingStatsId = ""
      root.statsError = ""
      return
    }
    var existing = root.gameStatsById[eid]
    if (!force && existing && existing.ok) {
      var ageMs = Date.now() - Number(existing._fetchedAtMs || 0)
      var ttlMs = existing.state === "post" ? 3600000 : 25000
      if (ageMs < ttlMs) return
    }
    if (statsProc.running) {
      if (statsProc.pendingEventId === eid && !force) return
      statsProc.running = false
    }
    root.loadingStatsId = eid
    root.statsError = ""
    statsProc.pendingEventId = eid
    statsProc.buf = ""
    var cmd = ["python3", "-B", helperPath, "game-stats", eid]
    if (force) cmd.push("--force")
    statsProc.command = cmd
    statsProc.running = true
    statsWatchdog.restart()
  }

  function requestStandings(force) {
    if (demoMode) return
    if (!force && root.standingsData && root.standingsData.ok && (Date.now() - root.standingsFetchedAtMs) < 300000) {
      return
    }
    if (standingsProc.running) {
      if (!force) return
      standingsProc.running = false
    }
    root.loadingStandings = true
    root.standingsError = ""
    standingsProc.buf = ""
    var cmd = ["python3", "-B", helperPath, "standings"]
    if (force) cmd.push("--force")
    standingsProc.command = cmd
    standingsProc.running = true
    standingsWatchdog.restart()
  }

  function runPlayerSearch(query) {
    var q = String(query || "").trim()
    playerSearchQuery = q
    playerError = ""
    if (demoMode) return
    if (q.length < 2) {
      playerSearchResults = []
      searchingPlayers = false
      playerDropdownOpen = false
      return
    }
    playerDropdownOpen = true
    if (playerSearchProc.running) {
      queuedPlayerQuery = q
      searchingPlayers = true
      return
    }
    searchingPlayers = true
    playerSearchProc.buf = ""
    playerSearchProc.activeQuery = q
    playerSearchProc.command = ["python3", "-B", helperPath, "player-search", q]
    playerSearchProc.running = true
    playerSearchWatchdog.restart()
  }

  function clearPlayerSearch() {
    playerSearchQuery = ""
    queuedPlayerQuery = ""
    playerSearchResults = []
    searchingPlayers = false
    playerDropdownOpen = false
    playerError = ""
  }

  function requestPlayerStats(athleteId, force) {
    var aid = String(athleteId || "").trim()
    if (!/^[0-9]{1,10}$/.test(aid)) return
    playerDropdownOpen = false
    playerError = ""
    if (demoMode) return
    if (playerStatsProc.running) {
      queuedPlayerId = aid
      queuedPlayerForce = Boolean(force)
      loadingPlayer = true
      return
    }
    loadingPlayer = true
    playerStatsProc.buf = ""
    var cmd = ["python3", "-B", helperPath, "player-stats", aid]
    if (force) cmd.push("--force")
    playerStatsProc.command = cmd
    playerStatsProc.running = true
    playerStatsWatchdog.restart()
  }

  function requestTopPlayers(force) {
    if (demoMode) return
    if (!force && Model.toArray(root.topPlayers).length > 0 && root.topPlayersFetchedAtMs > 0 && (Date.now() - root.topPlayersFetchedAtMs) < 1800000) {
      return
    }
    if (topPlayersProc.running) {
      if (!force) return
      topPlayersProc.running = false
    }
    root.loadingTopPlayers = true
    topPlayersProc.buf = ""
    var cmd = ["python3", "-B", helperPath, "top-players"]
    if (force) cmd.push("--force")
    topPlayersProc.command = cmd
    topPlayersProc.running = true
    topPlayersWatchdog.restart()
  }

  function openPlayerProfile(athleteId, playerName) {
    var aid = String(athleteId || "").trim()
    var pname = String(playerName || "").trim()
    root.activeTab = "players"
    root.setupOpen = false
    root.playerDetailOpen = false
    root.playerDropdownOpen = false
    root.playerError = ""
    root.requestTopPlayers(false)
    if (pname) root.playerSearchQuery = pname
    if (/^[0-9]{1,10}$/.test(aid)) {
      if (!root.selectedPlayer || String(root.selectedPlayer.id || "") !== aid) {
        root.selectedPlayer = null
      }
      root.requestPlayerStats(aid, false)
    } else if (pname.length >= 2) {
      root.runPlayerSearch(pname)
    }
  }

  Component.onCompleted: {
    if (!demoMode) checkStatus()
  }

  Component.onDestruction: {
    snapshotWatchdog.stop()
    saveWatchdog.stop()
    statsWatchdog.stop()
    standingsWatchdog.stop()
    logosWatchdog.stop()
    playerSearchWatchdog.stop()
    playerStatsWatchdog.stop()
    topPlayersWatchdog.stop()
    if (statusProc.running) statusProc.running = false
    if (logosProc.running) logosProc.running = false
    if (snapshotProc.running) snapshotProc.running = false
    if (statsProc.running) statsProc.running = false
    if (standingsProc.running) standingsProc.running = false
    if (playerSearchProc.running) playerSearchProc.running = false
    if (playerStatsProc.running) playerStatsProc.running = false
    if (topPlayersProc.running) topPlayersProc.running = false
    if (saveProc.running) {
      saveProc.payload = ""
      saveProc.stdinEnabled = false
      saveProc.running = false
    }
  }

  Timer {
    id: pollTimer
    interval: root.refreshIntervalSec * 1000
    repeat: true
    running: !root.demoMode && root.configured
    onTriggered: root.refreshSnapshot(false)
  }

  Timer {
    id: snapshotWatchdog
    interval: 20000
    repeat: false
    onTriggered: {
      if (snapshotProc.running) {
        snapshotProc.running = false
        root.loadingSnapshot = false
        root.lastError = strings.t("error.requestFailed")
      }
    }
  }

  Timer {
    id: saveWatchdog
    interval: 10000
    repeat: false
    onTriggered: {
      if (saveProc.running) {
        saveProc.running = false
        root.savingConfig = false
        root.lastError = strings.t("error.saveFailed")
      }
    }
  }

  Timer {
    id: statsWatchdog
    interval: 15000
    repeat: false
    onTriggered: {
      if (statsProc.running) {
        statsProc.running = false
        root.loadingStatsId = ""
        root.statsError = strings.t("stats.unavailable")
      }
    }
  }

  Timer {
    id: standingsWatchdog
    interval: 15000
    repeat: false
    onTriggered: {
      if (standingsProc.running) {
        standingsProc.running = false
        root.loadingStandings = false
        root.standingsError = strings.t("standings.empty")
      }
    }
  }

  Timer {
    id: logosWatchdog
    interval: 25000
    repeat: false
    onTriggered: {
      if (logosProc.running) {
        logosProc.running = false
      }
    }
  }

  Timer {
    id: playerSearchWatchdog
    interval: 10000
    repeat: false
    onTriggered: {
      if (playerSearchProc.running) {
        playerSearchProc.running = false
        root.searchingPlayers = false
        root.playerError = strings.t("error.playerSearchFailed")
      }
    }
  }

  Timer {
    id: playerStatsWatchdog
    interval: 12000
    repeat: false
    onTriggered: {
      if (playerStatsProc.running) {
        playerStatsProc.running = false
        root.loadingPlayer = false
        root.playerError = strings.t("error.playerStatsFailed")
      }
    }
  }

  Timer {
    id: topPlayersWatchdog
    interval: 15000
    repeat: false
    onTriggered: {
      if (topPlayersProc.running) {
        topPlayersProc.running = false
        root.loadingTopPlayers = false
      }
    }
  }

  Timer {
    id: toastTimer
    interval: 3500
    repeat: false
    onTriggered: {
      root.toastText = ""
      root.toastIsError = false
    }
  }

  Process {
    id: statusProc
    property string buf: ""
    stdout: SplitParser {
      splitMarker: ""
      onRead: function(chunk) { statusProc.buf += chunk }
    }
    onExited: function(code) {
      var raw = statusProc.buf.trim()
      statusProc.buf = ""
      if (code === 0 && raw) {
        try {
          var d = JSON.parse(raw)
          if (d && d.ok) {
            root.configured = Boolean(d.configured)
            if (Array.isArray(d.teams)) root.followedTeams = d.teams
            if (Array.isArray(d.myServices)) root.myServices = d.myServices
            if (Array.isArray(d.topPlayers) && d.topPlayers.length > 0) root.topPlayers = d.topPlayers
            if (d.topPlayersSource) root.topPlayersSource = String(d.topPlayersSource)
            if (d.logoDir) root.logoDir = String(d.logoDir)
            var readyCount = Array.isArray(d.verifiedLogos)
              ? root._applyVerifiedLogos(d.verifiedLogos, false)
              : (Number(d.logosReady) || 0)
            if (readyCount < 30) root.ensureLogos()
            if (root.configured) root.refreshSnapshot(false)
          }
        } catch (e) {}
      }
    }
  }

  Process {
    id: logosProc
    property string buf: ""
    stdout: SplitParser {
      splitMarker: ""
      onRead: function(chunk) { logosProc.buf += chunk }
    }
    onExited: function(code) {
      logosWatchdog.stop()
      var raw = logosProc.buf.trim()
      logosProc.buf = ""
      if (code === 0 && raw) {
        try {
          var d = JSON.parse(raw)
          if (d && d.ok) {
            if (d.logoDir) root.logoDir = String(d.logoDir)
            if (Array.isArray(d.verifiedLogos)) root._applyVerifiedLogos(d.verifiedLogos, true)
          }
        } catch (e) {}
      }
    }
  }

  Process {
    id: snapshotProc
    property string buf: ""
    stdout: SplitParser {
      splitMarker: ""
      onRead: function(chunk) { snapshotProc.buf += chunk }
    }
    onExited: function(code) {
      snapshotWatchdog.stop()
      root.loadingSnapshot = false
      var raw = snapshotProc.buf.trim()
      snapshotProc.buf = ""
      if (code === 0 && raw) {
        try {
          var d = JSON.parse(raw)
          if (d && d.ok) {
            root._applySnapshot(d)
            return
          }
          if (d && d.error) {
            root.lastError = Model.truncateText(d.error, 140)
            return
          }
        } catch (e) {}
      }
      root.lastError = strings.t("error.requestFailed")
    }
  }

  Process {
    id: statsProc
    property string buf: ""
    property string pendingEventId: ""
    stdout: SplitParser {
      splitMarker: ""
      onRead: function(chunk) { statsProc.buf += chunk }
    }
    onExited: function(code) {
      if (statsProc.running) return
      statsWatchdog.stop()
      var eid = statsProc.pendingEventId
      var raw = statsProc.buf.trim()
      statsProc.buf = ""
      if (root.loadingStatsId === eid) root.loadingStatsId = ""
      if (code === 0 && raw) {
        try {
          var d = JSON.parse(raw)
          if (d && d.ok && d.eventId) {
            d._fetchedAtMs = Date.now()
            var next = Object.assign({}, root.gameStatsById)
            next[String(d.eventId)] = d
            root.gameStatsById = next
            root.statsError = ""
            return
          }
          if (d && d.error) {
            root.statsError = Model.truncateText(d.error, 140)
            return
          }
        } catch (e) {}
      }
      root.statsError = strings.t("stats.unavailable")
    }
  }

  Process {
    id: standingsProc
    property string buf: ""
    stdout: SplitParser {
      splitMarker: ""
      onRead: function(chunk) { standingsProc.buf += chunk }
    }
    onExited: function(code) {
      if (standingsProc.running) return
      standingsWatchdog.stop()
      root.loadingStandings = false
      var raw = standingsProc.buf.trim()
      standingsProc.buf = ""
      if (code === 0 && raw) {
        try {
          var d = JSON.parse(raw)
          if (d && d.ok) {
            root.standingsData = d
            root.standingsFetchedAtMs = Date.now()
            root.standingsError = ""
            return
          }
          if (d && d.error) {
            root.standingsError = Model.truncateText(d.error, 140)
            return
          }
        } catch (e) {}
      }
      root.standingsError = strings.t("standings.empty")
    }
  }

  Process {
    id: playerSearchProc
    property string buf: ""
    property string activeQuery: ""
    stdout: SplitParser {
      splitMarker: ""
      onRead: function(chunk) { playerSearchProc.buf += chunk }
    }
    onExited: function(code) {
      playerSearchWatchdog.stop()
      var raw = playerSearchProc.buf.trim()
      var finishedQuery = playerSearchProc.activeQuery
      playerSearchProc.buf = ""
      if (root.queuedPlayerQuery) {
        var nextQ = root.queuedPlayerQuery
        root.queuedPlayerQuery = ""
        root.runPlayerSearch(nextQ)
        return
      }
      root.searchingPlayers = false
      if (finishedQuery !== root.playerSearchQuery) return
      if (raw) {
        try {
          var d = JSON.parse(raw)
          if (code === 0 && d && d.ok) {
            root.playerSearchResults = Model.toArray(d.results)
            root.playerError = ""
            return
          }
          if (d && d.error) {
            root.playerError = Model.truncateText(d.error, 140)
            return
          }
        } catch (e) {}
      }
      root.playerError = strings.t("error.playerSearchFailed")
    }
  }

  Process {
    id: playerStatsProc
    property string buf: ""
    stdout: SplitParser {
      splitMarker: ""
      onRead: function(chunk) { playerStatsProc.buf += chunk }
    }
    onExited: function(code) {
      playerStatsWatchdog.stop()
      var raw = playerStatsProc.buf.trim()
      playerStatsProc.buf = ""
      if (root.queuedPlayerId) {
        var nid = root.queuedPlayerId
        var nforce = root.queuedPlayerForce
        root.queuedPlayerId = ""
        root.queuedPlayerForce = false
        root.requestPlayerStats(nid, nforce)
        return
      }
      root.loadingPlayer = false
      if (raw) {
        try {
          var d = JSON.parse(raw)
          if (code === 0 && d && d.ok) {
            root.selectedPlayer = d
            root.playerError = ""
            return
          }
          if (d && d.error) {
            root.playerError = Model.truncateText(d.error, 140)
            return
          }
        } catch (e) {}
      }
      root.playerError = strings.t("error.playerStatsFailed")
    }
  }

  Process {
    id: topPlayersProc
    property string buf: ""
    stdout: SplitParser {
      splitMarker: ""
      onRead: function(chunk) { topPlayersProc.buf += chunk }
    }
    onExited: function(code) {
      if (topPlayersProc.running) return
      topPlayersWatchdog.stop()
      root.loadingTopPlayers = false
      var raw = topPlayersProc.buf.trim()
      topPlayersProc.buf = ""
      if (code === 0 && raw) {
        try {
          var d = JSON.parse(raw)
          if (d && d.ok && Array.isArray(d.players)) {
            root.topPlayers = d.players
            root.topPlayersSource = String(d.source || "")
            root.topPlayersFetchedAtMs = Date.now()
            return
          }
        } catch (e) {}
      }
    }
  }

  Process {
    id: saveProc
    property string buf: ""
    property string payload: ""
    onRunningChanged: {
      if (running && payload) {
        write(payload)
        stdinEnabled = false
        payload = ""
      }
    }
    stdout: SplitParser {
      splitMarker: ""
      onRead: function(chunk) { saveProc.buf += chunk }
    }
    onExited: function(code) {
      saveWatchdog.stop()
      root.savingConfig = false
      var raw = saveProc.buf.trim()
      saveProc.buf = ""
      if (code === 0 && raw) {
        try {
          var d = JSON.parse(raw)
          if (d && d.ok) {
            root.configured = Boolean(d.configured)
            if (Array.isArray(d.teams)) root.followedTeams = d.teams
            if (Array.isArray(d.myServices)) root.myServices = d.myServices
            root.setupOpen = false
            root.activeTab = "games"
            root._showToast(strings.t("toast.saved").arg(root.followedTeams.join(", ")), false)
            root.refreshSnapshot(true)
            return
          }
          if (d && d.error) {
            root.lastError = Model.truncateText(d.error, 140)
            return
          }
        } catch (e) {}
      }
      root.lastError = strings.t("error.saveFailed")
    }
  }

  // ==================== BAR BUTTON ====================
  WidgetButton {
    id: button
    bar: root.bar
    text: ""
    labelVisible: false
    hasVisualContent: true
    active: root.popupOpen
    fixedWidth: root.vertical ? -1 : Math.ceil(barContent.implicitWidth + (root.showBarPill ? Style.spaceReal(12) : Style.spaceReal(9)))
    fixedHeight: root.vertical ? Math.ceil(barContent.implicitHeight + Style.spaceReal(7)) : -1
    tooltipText: {
      if (!root.effectiveConfigured) return Model.neutralizeMarkup(strings.t("tooltip.unconfigured"))
      var lv = Model.toArray(root.effectiveLive)
      if (lv.length > 0) {
        return Model.neutralizeMarkup(strings.t("tooltip.live").arg(Model.formatGameShort(lv[0], root.spoilerFree)) + "\n" + strings.t("tooltip.hint"))
      }
      var up = Model.toArray(root.effectiveUpcoming)
      if (up.length > 0) {
        var nextStr = Model.formatGameShort(up[0], false) + " · " + Model.formatTipoffLabel(up[0].epochSec, root.effectiveNowEpoch)
        return Model.neutralizeMarkup(strings.t("tooltip.upcoming").arg(nextStr) + "\n" + strings.t("tooltip.hint"))
      }
      return Model.neutralizeMarkup(strings.t("plugin.name") + "\n" + strings.t("tooltip.hint"))
    }

    onPressed: function(mouseButton) {
      if (mouseButton === Qt.RightButton) {
        if (root.popupOpen && root.activeTab === "league") root.close()
        else root.open("league")
      } else if (mouseButton === Qt.MiddleButton) {
        root.refreshSnapshot(true)
      } else {
        if (root.popupOpen) root.close()
        else root.open("games")
      }
    }

    Item {
      id: barContent
      anchors.centerIn: parent
      implicitWidth: root.showBarPill ? nbaPill.implicitWidth : barIcon.width
      implicitHeight: root.showBarPill ? nbaPill.implicitHeight : barIcon.height

      readonly property color stateCol: {
        if (root.barState === "live") return "#f97316"
        if (root.barState === "upcoming") return Commons.Color.accent
        return root.bar ? root.bar.barForeground : Commons.Color.foreground
      }

      NbaLensIcon {
        id: barIcon
        visible: !root.showBarPill
        anchors.centerIn: parent
        width: Math.max(15, Math.round(Style.font.body + 2))
        height: width
        iconColor: barContent.stateCol
      }

      Rectangle {
        id: nbaPill
        visible: root.showBarPill
        anchors.centerIn: parent
        radius: Math.min(Style.cornerRadius > 0 ? Style.cornerRadius : Style.space(4), Style.space(6))
        color: Qt.rgba(barContent.stateCol.r, barContent.stateCol.g, barContent.stateCol.b, 0.16)
        border.width: Style.spacing.hairline
        border.color: Qt.rgba(barContent.stateCol.r, barContent.stateCol.g, barContent.stateCol.b, 0.55)
        implicitWidth: pillRow.implicitWidth + Style.space(10)
        implicitHeight: Style.space(20)

        Row {
          id: pillRow
          anchors.centerIn: parent
          spacing: Style.space(4)

          NbaLensIcon {
            width: Math.max(13, Math.round(Style.font.bodySmall + 2))
            height: width
            iconColor: barContent.stateCol
            anchors.verticalCenter: parent.verticalCenter
          }

          PlainText {
            text: {
              var lv = Model.toArray(root.effectiveLive)
              if (lv.length > 0) return Model.formatGameShort(lv[0], root.spoilerFree)
              var up = Model.toArray(root.effectiveUpcoming)
              if (up.length > 0) return Model.formatGameShort(up[0], false)
              return "NBA"
            }
            color: root.bar ? root.bar.barForeground : Commons.Color.foreground
            font.family: root.bar ? root.bar.fontFamily : Style.font.family
            font.pixelSize: Math.max(10, Math.round(Style.font.bodySmall))
            font.bold: true
            anchors.verticalCenter: parent.verticalCenter
          }
        }
      }
    }
  }

  // ==================== 3-TAB KEYBOARD DASHBOARD PANEL ====================
  KeyboardPanel {
    id: popup
    anchorItem: root
    bar: root.bar
    owner: root
    open: root.popupOpen
    focusTarget: panel.defaultFocusTarget
    contentWidth: popup.fittedContentWidth(Style.space(648))
    contentHeight: popup.fittedContentHeight(panel.implicitHeight)

    NbaPanelContent {
      id: panel
      width: parent.width
      open: root.popupOpen
      strings: strings
      activeTab: root.activeTab
      setupOpen: root.setupOpen
      barDisplayMode: root.barDisplayMode
      spoilerFree: root.spoilerFree
      configured: root.effectiveConfigured
      followedTeams: root.effectiveTeams
      myServices: root.effectiveServices
      nowEpochSec: root.effectiveNowEpoch
      logoDir: root.logoDir
      logosVersion: root.logosVersion
      verifiedLogos: root.verifiedLogos
      liveGames: root.effectiveLive
      upcomingGames: root.effectiveUpcoming
      recentGames: root.effectiveRecent
      leagueGames: root.effectiveLeague
      loadingSnapshot: root.loadingSnapshot
      savingConfig: root.savingConfig
      lastError: root.lastError
      toastText: root.toastText
      toastIsError: root.toastIsError
      gameStatsById: root.gameStatsById
      loadingStatsId: root.loadingStatsId
      statsError: root.statsError
      standingsData: root.effectiveStandings
      loadingStandings: root.loadingStandings
      standingsError: root.standingsError
      playerSearchQuery: root.playerSearchQuery
      playerSearchResults: root.effectivePlayerResults
      searchingPlayers: root.searchingPlayers
      playerDropdownOpen: root.playerDropdownOpen
      selectedPlayer: root.effectiveSelectedPlayer
      playerDetailOpen: root.playerDetailOpen
      loadingPlayer: root.loadingPlayer
      playerError: root.playerError
      topPlayers: root.effectiveTopPlayers
      topPlayersSource: root.effectiveTopPlayersSource
      loadingTopPlayers: root.loadingTopPlayers

      onTabSelected: function(tab) {
        root.activeTab = tab
        root.setupOpen = false
        root.playerDetailOpen = false
        if (tab === "standings") root.requestStandings(false)
        if (tab === "players") root.requestTopPlayers(false)
      }
      onSetupToggled: function() { root.setupOpen = !root.setupOpen }
      onBarDisplayChanged: function(mode) { root.setBarDisplay(mode) }
      onSpoilerFreeToggled: function(enabled) { root.setSpoilerFree(enabled) }
      onCloseRequested: root.close()
      onRefreshRequested: root.refreshSnapshot(true)
      onSaveConfigRequested: function(teams, svcs) { root.saveConfig(teams, svcs) }
      onOpenWatchRequested: function(u, svcName) { root.openWatchUrl(u, svcName) }
      onGameStatsRequested: function(eid, force) { root.requestGameStats(eid, force) }
      onStandingsRequested: function(force) { root.requestStandings(force) }
      onPlayerSearchRequested: function(q) { root.runPlayerSearch(q) }
      onPlayerSearchCleared: root.clearPlayerSearch()
      onPlayerDropdownClosed: root.playerDropdownOpen = false
      onPlayerStatsRequested: function(aid, force) { root.requestPlayerStats(aid, force) }
      onPlayerDetailOpened: {
        if (root.effectiveSelectedPlayer) root.playerDetailOpen = true
      }
      onPlayerDetailClosed: root.playerDetailOpen = false
      onOpenPlayerRequested: function(aid, pname) { root.openPlayerProfile(aid, pname) }
      onTopPlayersRequested: function(force) { root.requestTopPlayers(force) }
    }
  }
}
