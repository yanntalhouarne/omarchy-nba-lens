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
  property string activeTab: "games" // "games" | "results" | "league"
  property bool setupOpen: false
  property bool demoMode: false
  property string previewBarDisplay: ""

  readonly property string barDisplayMode: previewBarDisplay || String(setting("barDisplay", "icon") || "icon")
  readonly property int refreshIntervalSec: Math.max(30, Math.min(900, Math.round(Number(setting("refreshIntervalSec", 60)) || 60)))
  readonly property bool spoilerFree: setting("spoilerFree", false) === true
  readonly property bool desktopNotifications: setting("desktopNotifications", false) === true

  property bool configured: false
  property var followedTeams: []
  property var myServices: ["league_pass", "youtube_tv", "peacock", "prime"]
  property int nowEpochSec: 0
  property string logoDir: ""
  property int logosVersion: 0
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

  readonly property var demoData: demoMode ? Model.buildDemoState() : null
  readonly property bool effectiveConfigured: (demoMode && demoData) ? demoData.configured : configured
  readonly property var effectiveTeams: (demoMode && demoData) ? demoData.teams : followedTeams
  readonly property var effectiveServices: (demoMode && demoData) ? demoData.myServices : myServices
  readonly property int effectiveNowEpoch: (demoMode && demoData) ? demoData.nowEpochSec : nowEpochSec
  readonly property var effectiveLive: (demoMode && demoData) ? demoData.liveGames : liveGames
  readonly property var effectiveUpcoming: (demoMode && demoData) ? demoData.upcomingGames : upcomingGames
  readonly property var effectiveRecent: (demoMode && demoData) ? demoData.recentGames : recentGames
  readonly property var effectiveLeague: (demoMode && demoData) ? demoData.leagueGames : leagueGames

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

  function _applySnapshot(d) {
    root.configured = Boolean(d.configured)
    if (Array.isArray(d.teams)) root.followedTeams = d.teams
    if (Array.isArray(d.myServices)) root.myServices = d.myServices
    if (d.nowEpochSec) root.nowEpochSec = Number(d.nowEpochSec) || 0
    if (d.logoDir) root.logoDir = String(d.logoDir)
    if (Number(d.logosReady) > 0 && root.logosVersion === 0) root.logosVersion = 1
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
    }
  }

  function close() {
    popupOpen = false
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

  Component.onCompleted: {
    if (!demoMode) checkStatus()
  }

  Component.onDestruction: {
    snapshotWatchdog.stop()
    saveWatchdog.stop()
    if (statusProc.running) statusProc.running = false
    if (logosProc.running) logosProc.running = false
    if (snapshotProc.running) snapshotProc.running = false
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
            if (d.logoDir) root.logoDir = String(d.logoDir)
            var readyCount = Number(d.logosReady) || 0
            if (readyCount > 0 && root.logosVersion === 0) root.logosVersion = 1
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
      var raw = logosProc.buf.trim()
      logosProc.buf = ""
      if (code === 0 && raw) {
        try {
          var d = JSON.parse(raw)
          if (d && d.ok) {
            if (d.logoDir) root.logoDir = String(d.logoDir)
            if (Number(d.logosReady) > 0) root.logosVersion = root.logosVersion + 1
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
    contentWidth: popup.fittedContentWidth(Style.space(568))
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
      liveGames: root.effectiveLive
      upcomingGames: root.effectiveUpcoming
      recentGames: root.effectiveRecent
      leagueGames: root.effectiveLeague
      loadingSnapshot: root.loadingSnapshot
      savingConfig: root.savingConfig
      lastError: root.lastError
      toastText: root.toastText
      toastIsError: root.toastIsError

      onTabSelected: function(tab) { root.activeTab = tab; root.setupOpen = false }
      onSetupToggled: function() { root.setupOpen = !root.setupOpen }
      onBarDisplayChanged: function(mode) { root.setBarDisplay(mode) }
      onCloseRequested: root.close()
      onRefreshRequested: root.refreshSnapshot(true)
      onSaveConfigRequested: function(teams, svcs) { root.saveConfig(teams, svcs) }
      onOpenWatchRequested: function(u, svcName) { root.openWatchUrl(u, svcName) }
    }
  }
}
