import QtQuick
import QtQuick.Layouts
import qs.Commons
import qs.Commons as Commons
import qs.Ui
import "NbaModel.js" as Model

// 3-tab NBA schedule & streaming cockpit hosted inside KeyboardPanel:
//   1. Games   — Live & upcoming games for followed teams, inline service logos, click-to-watch picker
//   2. Results — Recent completed games with W/L badges & optional spoiler-free reveal
//   3. League  — Today's full NBA slate across all 30 teams with click-to-watch picker
// Plus Teams & Streaming Services drawer (with obvious Back button & always-visible tabs).
Item {
  id: popup

  required property var strings
  property bool open: false
  property string activeTab: "games" // "games" | "results" | "league" | "standings"
  property bool setupOpen: false
  property string barDisplayMode: "icon"
  property bool spoilerFree: false
  property bool configured: false
  property var followedTeams: []
  property var myServices: []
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

  // Expanded game ID showing the inline Watch / Box Score / Team Stats drawer.
  property string expandedGameId: ""
  property string expandedView: "watch" // "watch" | "players" | "teams"
  // Cached game stats map keyed by ESPN event ID.
  property var gameStatsById: ({})
  property string loadingStatsId: ""
  property string statsError: ""
  // Cached standings data (East & West conferences).
  property var standingsData: null
  property bool loadingStandings: false
  property string standingsError: ""
  property string standingsConf: "East"
  // Player lookup state (Tab 5: Players).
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
  property bool topPlayersExpanded: false
  // Per-game score reveal map when spoilerFree is active.
  property var revealedIds: ({})
  // Draft state inside Teams & Services setup drawer.
  property var draftTeams: []
  property var draftServices: []
  property string setupConfFilter: "West" // "West" | "East"

  signal tabSelected(string tab)
  signal setupToggled()
  signal barDisplayChanged(string mode)
  signal spoilerFreeToggled(bool enabled)
  signal closeRequested()
  signal refreshRequested()
  signal saveConfigRequested(var teams, var services)
  signal openWatchRequested(string url, string serviceName)
  signal gameStatsRequested(string eventId, bool force)
  signal standingsRequested(bool force)
  signal playerSearchRequested(string query)
  signal playerSearchCleared()
  signal playerDropdownClosed()
  signal playerStatsRequested(string athleteId, bool force)
  signal playerDetailOpened()
  signal playerDetailClosed()
  signal openPlayerRequested(string athleteId, string playerName)
  signal topPlayersRequested(bool force)

  implicitWidth: Style.space(648)
  implicitHeight: mainCol.implicitHeight
  readonly property alias defaultFocusTarget: keySink

  readonly property color fg: Commons.Color.popups.text
  readonly property color muted: Commons.Color.muted
  readonly property color accent: Commons.Color.accent
  readonly property color warnCol: Commons.Color.warning
  readonly property color critCol: Commons.Color.urgent
  readonly property color okCol: "#34d399"
  readonly property color liveCol: "#f97316"
  readonly property color cardBg: Qt.rgba(fg.r, fg.g, fg.b, 0.04)
  readonly property color cardBorder: Qt.rgba(fg.r, fg.g, fg.b, 0.11)

  readonly property bool showSetupDrawer: setupOpen || !configured

  function _syncDraftFromSaved() {
    draftTeams = Model.toArray(followedTeams).slice()
    draftServices = Model.toArray(myServices).slice()
  }

  onShowSetupDrawerChanged: {
    if (showSetupDrawer) _syncDraftFromSaved()
  }
  onFollowedTeamsChanged: {
    if (showSetupDrawer && draftTeams.length === 0) _syncDraftFromSaved()
    standingsConf = Model.defaultStandingsConf(followedTeams)
  }
  onOpenChanged: {
    if (!open) {
      expandedGameId = ""
      expandedView = "watch"
      topPlayersExpanded = false
    } else if (showSetupDrawer) {
      _syncDraftFromSaved()
    }
  }
  onActiveTabChanged: {
    expandedGameId = ""
    expandedView = "watch"
  }
  onPlayerDetailOpenChanged: {
    if (playerDetailOpen && open) keySink.forceActiveFocus()
  }
  onSpoilerFreeChanged: {
    if (spoilerFree) revealedIds = ({})
  }

  function _cardRadius() {
    var cr = Style.cornerRadius
    if (cr <= 0) return Style.space(4)
    return Math.min(cr, Style.space(8))
  }

  function _hasDraftTeam(code) {
    return draftTeams.indexOf(code) !== -1
  }

  function _toggleDraftTeam(code) {
    var next = draftTeams.slice()
    var idx = next.indexOf(code)
    if (idx !== -1) {
      next.splice(idx, 1)
    } else if (next.length < Model.MAX_FOLLOWED_TEAMS) {
      next.push(code)
    }
    draftTeams = next
  }

  function _hasDraftService(sid) {
    return draftServices.indexOf(sid) !== -1
  }

  function _toggleDraftService(sid) {
    var next = draftServices.slice()
    var idx = next.indexOf(sid)
    if (idx !== -1) next.splice(idx, 1)
    else next.push(sid)
    draftServices = next
  }

  function _isFollowed(code) {
    var arr = Model.toArray(followedTeams)
    var norm = Model.normalizeTeamCode(code)
    return arr.indexOf(norm) !== -1
  }

  function _isScoreHidden(game) {
    if (!spoilerFree || !game) return false
    return !revealedIds[String(game.id || "")]
  }

  function _revealScore(gameId) {
    var next = Object.assign({}, revealedIds)
    next[String(gameId)] = true
    revealedIds = next
  }

  function _toggleExpanded(gameId) {
    var gid = String(gameId || "")
    if (expandedGameId === gid) {
      expandedGameId = ""
      expandedView = "watch"
    } else {
      expandedGameId = gid
      expandedView = "watch"
    }
  }

  function _selectExpandedView(espnId, viewMode) {
    expandedView = viewMode
    var eid = String(espnId || "")
    if ((viewMode === "players" || viewMode === "teams") && eid) {
      gameStatsRequested(eid, false)
    }
  }

  // Combined live + upcoming followed games for Tab 1.
  readonly property var combinedGames: {
    var out = []
    var lv = Model.toArray(liveGames)
    var up = Model.toArray(upcomingGames)
    for (var i = 0; i < lv.length; i++) out.push(lv[i])
    for (var j = 0; j < up.length; j++) out.push(up[j])
    return out
  }

  Item {
    id: keySink
    focus: popup.open && (popup.activeTab !== "players" || popup.playerDetailOpen)
    Keys.onPressed: function(event) {
      if (playerSearchView.visible && playerSearchView.searchFocused) return
      if (event.key === Qt.Key_Escape) {
        if (popup.configured && popup.setupOpen) {
          popup.setupToggled()
        } else if (popup.activeTab === "players" && popup.playerDetailOpen) {
          popup.playerDetailClosed()
        } else if (popup.expandedGameId !== "") {
          popup.expandedGameId = ""
        } else {
          popup.closeRequested()
        }
        event.accepted = true
      } else if (event.key === Qt.Key_1) {
        popup.tabSelected("games"); event.accepted = true
      } else if (event.key === Qt.Key_2) {
        popup.tabSelected("results"); event.accepted = true
      } else if (event.key === Qt.Key_3) {
        popup.tabSelected("league"); event.accepted = true
      } else if (event.key === Qt.Key_4) {
        popup.tabSelected("standings"); event.accepted = true
      } else if (event.key === Qt.Key_5) {
        popup.tabSelected("players"); event.accepted = true
      } else if (event.key === Qt.Key_R && !(event.modifiers & Qt.ControlModifier)) {
        popup.refreshRequested(); event.accepted = true
      } else if (event.key === Qt.Key_H && !(event.modifiers & Qt.ControlModifier)) {
        popup.spoilerFreeToggled(!popup.spoilerFree); event.accepted = true
      }
    }
  }

  // Reusable main-window "Hide Scores" / "Scores Hidden" spoiler-free toggle pill.
  Component {
    id: spoilerToggleComp

    Rectangle {
      id: spBtn
      radius: Math.max(2, popup._cardRadius() - 2)
      color: popup.spoilerFree
        ? (spMouse.containsMouse ? Qt.rgba(popup.warnCol.r, popup.warnCol.g, popup.warnCol.b, 0.28) : Qt.rgba(popup.warnCol.r, popup.warnCol.g, popup.warnCol.b, 0.17))
        : (spMouse.containsMouse ? Qt.rgba(popup.accent.r, popup.accent.g, popup.accent.b, 0.14) : popup.cardBg)
      border.width: Style.spacing.hairline
      border.color: popup.spoilerFree
        ? Qt.rgba(popup.warnCol.r, popup.warnCol.g, popup.warnCol.b, 0.72)
        : (spMouse.containsMouse ? Qt.rgba(popup.accent.r, popup.accent.g, popup.accent.b, 0.55) : popup.cardBorder)
      implicitWidth: spRow.implicitWidth + Style.space(12)
      implicitHeight: Style.space(22)

      Row {
        id: spRow
        anchors.centerIn: parent
        spacing: Style.space(4)

        PlainText {
          text: popup.spoilerFree ? "󰈉" : "󰈈"
          color: popup.spoilerFree ? popup.warnCol : (spMouse.containsMouse ? popup.accent : popup.muted)
          font.family: Style.font.family
          font.pixelSize: Style.font.caption
          anchors.verticalCenter: parent.verticalCenter
        }

        PlainText {
          text: popup.spoilerFree ? popup.strings.t("action.scoresHidden") : popup.strings.t("action.hideScores")
          color: popup.spoilerFree ? popup.warnCol : (spMouse.containsMouse ? popup.fg : popup.muted)
          font.family: Style.font.family
          font.pixelSize: Math.max(9, Style.font.caption - 1)
          font.bold: popup.spoilerFree
          anchors.verticalCenter: parent.verticalCenter
        }
      }

      MouseArea {
        id: spMouse
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: popup.spoilerFreeToggled(!popup.spoilerFree)
      }
    }
  }

  // Reusable game row card with inline streaming logos + expandable click-to-watch picker.
  Component {
    id: gameCardComp

    Rectangle {
      id: gCard
      property var gameData: null
      property bool showWatchPicker: true
      readonly property var modelData: gameData

      readonly property string gid: String((modelData && modelData.id) || "")
      readonly property string espnEventId: String((modelData && (modelData.espnId || modelData.id)) || "")
      readonly property bool isLive: String((modelData && modelData.state) || "") === "in"
      readonly property bool isPost: String((modelData && modelData.state) || "") === "post"
      readonly property bool isExpanded: showWatchPicker && popup.expandedGameId === gid && gid !== ""
      readonly property var watchOpts: isPost
        ? Model.buildPastWatchOptions(modelData, popup.myServices)
        : Model.resolveWatchOptions(modelData ? modelData.broadcasts : [], popup.myServices, modelData)
      readonly property var rowBadges: isPost ? [] : Model.compactBadges(watchOpts, 3)
      readonly property bool hideScore: (isLive || isPost) && popup._isScoreHidden(modelData)

      readonly property string awayCode: Model.normalizeTeamCode(modelData && modelData.away && modelData.away.abbr) || String((modelData && modelData.away && modelData.away.abbr) || "AWY")
      readonly property string homeCode: Model.normalizeTeamCode(modelData && modelData.home && modelData.home.abbr) || String((modelData && modelData.home && modelData.home.abbr) || "HME")
      readonly property bool awayFollowed: popup._isFollowed(awayCode)
      readonly property bool homeFollowed: popup._isFollowed(homeCode)
      readonly property var statsEntry: (popup.gameStatsById && espnEventId) ? (popup.gameStatsById[espnEventId] || null) : null
      readonly property string awayRecord: Model.resolveTeamRecord(
        modelData && modelData.away,
        statsEntry && statsEntry.away,
        popup.standingsData,
        modelData && modelData.state
      )
      readonly property string homeRecord: Model.resolveTeamRecord(
        modelData && modelData.home,
        statsEntry && statsEntry.home,
        popup.standingsData,
        modelData && modelData.state
      )

      // Result badge ("W" / "L") if a followed team finished this game.
      readonly property string followedOutcome: {
        if (!isPost || hideScore || !modelData || !modelData.away || !modelData.home) return ""
        var aScore = Number(modelData.away.score) || 0
        var hScore = Number(modelData.home.score) || 0
        if (awayFollowed && !homeFollowed) return aScore > hScore ? "W" : (aScore < hScore ? "L" : "")
        if (homeFollowed && !awayFollowed) return hScore > aScore ? "W" : (hScore < aScore ? "L" : "")
        return ""
      }

      width: parent ? parent.width : Style.space(540)
      implicitHeight: gCol.implicitHeight + Style.space(14)
      radius: Math.max(2, popup._cardRadius() - 2)
      color: isExpanded
        ? Qt.rgba(popup.accent.r, popup.accent.g, popup.accent.b, 0.08)
        : (isLive ? Qt.rgba(popup.liveCol.r, popup.liveCol.g, popup.liveCol.b, 0.07) : popup.cardBg)
      border.width: Style.spacing.hairline
      border.color: isExpanded
        ? Qt.rgba(popup.accent.r, popup.accent.g, popup.accent.b, 0.55)
        : (isLive ? Qt.rgba(popup.liveCol.r, popup.liveCol.g, popup.liveCol.b, 0.45) : popup.cardBorder)

      Column {
        id: gCol
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.margins: Style.space(8)
        spacing: Style.space(6)

        // Clickable main game summary area
        Item {
          width: parent.width
          implicitHeight: summaryCol.implicitHeight

          MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: {
              if (gCard.showWatchPicker) {
                popup._toggleExpanded(gCard.gid)
              } else if (gCard.hideScore) {
                popup._revealScore(gCard.gid)
              }
            }
          }

          Column {
            id: summaryCol
            width: parent.width
            spacing: Style.space(5)

            // Row 1: Matchup + Score + Status/Tip-off time
            RowLayout {
              width: parent.width
              spacing: Style.space(6)

              // Away team logo + name (+ record when expanded) + score
              TeamBadge {
                teamCode: gCard.awayCode
                logoDir: popup.logoDir
                logosVersion: popup.logosVersion
                verifiedLogos: popup.verifiedLogos
                compact: true
                selected: gCard.awayFollowed
                Layout.alignment: Qt.AlignVCenter
              }
              Column {
                spacing: 0
                Layout.alignment: Qt.AlignVCenter
                PlainText {
                  text: String((gCard.modelData && gCard.modelData.away && gCard.modelData.away.name) || gCard.awayCode)
                  color: gCard.awayFollowed ? popup.fg : popup.muted
                  font.family: Style.font.family
                  font.pixelSize: Style.font.caption
                  font.bold: gCard.awayFollowed
                }
                PlainText {
                  visible: gCard.isExpanded && !popup.spoilerFree && gCard.awayRecord !== ""
                  text: gCard.awayRecord
                  color: gCard.awayFollowed
                    ? Qt.rgba(popup.fg.r, popup.fg.g, popup.fg.b, 0.72)
                    : Qt.rgba(popup.muted.r, popup.muted.g, popup.muted.b, 0.88)
                  font.family: Style.font.family
                  font.pixelSize: Math.max(8, Style.font.caption - 2)
                }
              }
              PlainText {
                visible: (gCard.isLive || gCard.isPost) && !gCard.hideScore
                text: String((gCard.modelData && gCard.modelData.away && gCard.modelData.away.score) || 0)
                color: popup.fg
                font.family: Style.font.family
                font.pixelSize: Style.font.bodySmall
                font.bold: true
                Layout.alignment: Qt.AlignVCenter
              }

              PlainText {
                text: "@"
                color: popup.muted
                font.family: Style.font.family
                font.pixelSize: Math.max(9, Style.font.caption - 1)
                Layout.alignment: Qt.AlignVCenter
              }

              // Home team logo + name (+ record when expanded) + score
              TeamBadge {
                teamCode: gCard.homeCode
                logoDir: popup.logoDir
                logosVersion: popup.logosVersion
                verifiedLogos: popup.verifiedLogos
                compact: true
                selected: gCard.homeFollowed
                Layout.alignment: Qt.AlignVCenter
              }
              Column {
                spacing: 0
                Layout.alignment: Qt.AlignVCenter
                PlainText {
                  text: String((gCard.modelData && gCard.modelData.home && gCard.modelData.home.name) || gCard.homeCode)
                  color: gCard.homeFollowed ? popup.fg : popup.muted
                  font.family: Style.font.family
                  font.pixelSize: Style.font.caption
                  font.bold: gCard.homeFollowed
                }
                PlainText {
                  visible: gCard.isExpanded && !popup.spoilerFree && gCard.homeRecord !== ""
                  text: gCard.homeRecord
                  color: gCard.homeFollowed
                    ? Qt.rgba(popup.fg.r, popup.fg.g, popup.fg.b, 0.72)
                    : Qt.rgba(popup.muted.r, popup.muted.g, popup.muted.b, 0.88)
                  font.family: Style.font.family
                  font.pixelSize: Math.max(8, Style.font.caption - 2)
                }
              }
              PlainText {
                visible: (gCard.isLive || gCard.isPost) && !gCard.hideScore
                text: String((gCard.modelData && gCard.modelData.home && gCard.modelData.home.score) || 0)
                color: popup.fg
                font.family: Style.font.family
                font.pixelSize: Style.font.bodySmall
                font.bold: true
                Layout.alignment: Qt.AlignVCenter
              }

              Item { Layout.fillWidth: true }

              // W/L badge for finished followed team games
              Rectangle {
                visible: gCard.followedOutcome !== ""
                radius: Style.space(3)
                implicitWidth: Style.space(20)
                implicitHeight: Style.space(18)
                color: gCard.followedOutcome === "W"
                  ? Qt.rgba(popup.okCol.r, popup.okCol.g, popup.okCol.b, 0.18)
                  : Qt.rgba(popup.critCol.r, popup.critCol.g, popup.critCol.b, 0.18)
                border.width: Style.spacing.hairline
                border.color: gCard.followedOutcome === "W" ? popup.okCol : popup.critCol
                PlainText {
                  anchors.centerIn: parent
                  text: gCard.followedOutcome
                  color: gCard.followedOutcome === "W" ? popup.okCol : popup.critCol
                  font.family: Style.font.family
                  font.pixelSize: Math.max(8, Style.font.caption - 2)
                  font.bold: true
                }
              }

              // Live pill OR Tip-off date/time OR Final
              Rectangle {
                visible: gCard.isLive
                radius: Style.space(3)
                implicitWidth: liveRow.implicitWidth + Style.space(10)
                implicitHeight: Style.space(18)
                color: Qt.rgba(popup.liveCol.r, popup.liveCol.g, popup.liveCol.b, 0.20)
                border.width: Style.spacing.hairline
                border.color: Qt.rgba(popup.liveCol.r, popup.liveCol.g, popup.liveCol.b, 0.65)
                Row {
                  id: liveRow
                  anchors.centerIn: parent
                  spacing: Style.space(4)
                  Rectangle {
                    width: Style.space(5); height: width; radius: width / 2
                    color: popup.liveCol
                    anchors.verticalCenter: parent.verticalCenter
                  }
                  PlainText {
                    text: String((gCard.modelData && gCard.modelData.statusText) || strings.t("status.live"))
                    color: popup.liveCol
                    font.family: Style.font.family
                    font.pixelSize: Math.max(8, Style.font.caption - 2)
                    font.bold: true
                    anchors.verticalCenter: parent.verticalCenter
                  }
                }
              }

              PlainText {
                visible: !gCard.isLive
                text: {
                  if (gCard.isPost) {
                    var dt = Model.formatShortDate(gCard.modelData && gCard.modelData.epochSec)
                    var st = String((gCard.modelData && gCard.modelData.statusText) || strings.t("status.final"))
                    return dt ? (dt + " · " + st) : st
                  }
                  return Model.formatTipoffLabel(gCard.modelData && gCard.modelData.epochSec, popup.nowEpochSec)
                    || String((gCard.modelData && gCard.modelData.statusText) || "")
                }
                color: popup.muted
                font.family: Style.font.family
                font.pixelSize: Math.max(9, Style.font.caption - 1)
                Layout.alignment: Qt.AlignVCenter
              }
            }

            // Row 2: Live/upcoming streaming logos OR Past-game 1-click YouTube Highlights + Replay pill
            RowLayout {
              width: parent.width
              spacing: Style.space(5)
              visible: gCard.showWatchPicker || gCard.hideScore

              Row {
                visible: gCard.showWatchPicker && !gCard.isPost
                spacing: Style.space(4)
                Repeater {
                  model: gCard.rowBadges
                  delegate: ServiceBadge {
                    required property var modelData
                    service: modelData
                    compact: true
                    interactive: false
                    themeAccent: popup.accent
                    themeFg: popup.fg
                    themeMuted: popup.muted
                  }
                }
                PlainText {
                  visible: gCard.watchOpts.length > gCard.rowBadges.length
                  text: "+" + String(gCard.watchOpts.length - gCard.rowBadges.length)
                  color: popup.muted
                  font.family: Style.font.family
                  font.pixelSize: Math.max(8, Style.font.caption - 2)
                  anchors.verticalCenter: parent.verticalCenter
                }
              }

              // Direct 1-click YouTube Highlights pill right next to every past game!
              ServiceBadge {
                visible: gCard.isPost
                z: 5
                service: ({
                  id: "youtube",
                  name: "YouTube Highlights",
                  shortName: strings.t("action.highlights"),
                  bg: "#991b1b",
                  fg: "#ffffff",
                  accent: "#ffffff",
                  owned: true
                })
                compact: true
                interactive: true
                themeAccent: popup.accent
                themeFg: popup.fg
                themeMuted: popup.muted
                onClicked: popup.openWatchRequested(Model.buildYoutubeHighlightsUrl(gCard.modelData), "YouTube Highlights")
              }

              // Explicit per-game Reveal pill when Hide Scores is active (never spoils on card click)
              Rectangle {
                visible: gCard.hideScore
                z: 6
                radius: Style.space(3)
                color: revMouse.containsMouse
                  ? Qt.rgba(popup.warnCol.r, popup.warnCol.g, popup.warnCol.b, 0.25)
                  : Qt.rgba(popup.warnCol.r, popup.warnCol.g, popup.warnCol.b, 0.13)
                border.width: Style.spacing.hairline
                border.color: Qt.rgba(popup.warnCol.r, popup.warnCol.g, popup.warnCol.b, 0.60)
                implicitWidth: revRow.implicitWidth + Style.space(10)
                implicitHeight: Style.space(18)
                Layout.alignment: Qt.AlignVCenter

                Row {
                  id: revRow
                  anchors.centerIn: parent
                  spacing: Style.space(4)
                  PlainText {
                    text: "󰈈"
                    color: popup.warnCol
                    font.family: Style.font.family
                    font.pixelSize: Math.max(9, Style.font.caption - 1)
                    anchors.verticalCenter: parent.verticalCenter
                  }
                  PlainText {
                    text: popup.strings.t("action.reveal")
                    color: popup.warnCol
                    font.family: Style.font.family
                    font.pixelSize: Math.max(8, Style.font.caption - 2)
                    font.bold: true
                    anchors.verticalCenter: parent.verticalCenter
                  }
                }

                MouseArea {
                  id: revMouse
                  anchors.fill: parent
                  hoverEnabled: true
                  cursorShape: Qt.PointingHandCursor
                  onClicked: popup._revealScore(gCard.gid)
                }
              }

              Item { Layout.fillWidth: true }

              PlainText {
                visible: gCard.showWatchPicker && Boolean(gCard.modelData && gCard.modelData.venue) && !gCard.isExpanded
                Layout.maximumWidth: Style.space(160)
                elide: Text.ElideRight
                text: String((gCard.modelData && gCard.modelData.venue) || "")
                color: Qt.rgba(popup.muted.r, popup.muted.g, popup.muted.b, 0.78)
                font.family: Style.font.family
                font.pixelSize: Math.max(8, Style.font.caption - 2)
                Layout.alignment: Qt.AlignVCenter
              }

              Rectangle {
                visible: gCard.showWatchPicker
                radius: Style.space(3)
                color: gCard.isExpanded
                  ? Qt.rgba(popup.accent.r, popup.accent.g, popup.accent.b, 0.16)
                  : Qt.rgba(popup.fg.r, popup.fg.g, popup.fg.b, 0.06)
                border.width: Style.spacing.hairline
                border.color: gCard.isExpanded
                  ? Qt.rgba(popup.accent.r, popup.accent.g, popup.accent.b, 0.55)
                  : popup.cardBorder
                implicitWidth: watchPillTxt.implicitWidth + Style.space(10)
                implicitHeight: Style.space(18)
                Layout.leftMargin: Style.space(4)
                Layout.alignment: Qt.AlignVCenter

                PlainText {
                  id: watchPillTxt
                  anchors.centerIn: parent
                  text: gCard.isExpanded
                    ? (strings.t("action.hideWatch") + " ▴")
                    : ((gCard.isPost ? strings.t("action.replay") : strings.t("action.watch")) + " ▾")
                  color: gCard.isExpanded ? popup.accent : popup.fg
                  font.family: Style.font.family
                  font.pixelSize: Math.max(8, Style.font.caption - 2)
                  font.bold: true
                }
              }
            }
          }
        }

        // Expandable Watch / Player Box Score / Team Stats Drawer
        Column {
          visible: gCard.isExpanded
          width: parent.width
          spacing: Style.space(6)

          Rectangle {
            width: parent.width
            height: Style.spacing.hairline
            color: popup.cardBorder
          }

          // Mode selector bar: Watch/Replay · Player Stats (Box Score) · Team Stats
          RowLayout {
            width: parent.width
            spacing: Style.space(5)

            Repeater {
              model: [
                {
                  id: "watch",
                  glyph: gCard.isPost ? "󰋚" : "󰻏",
                  label: gCard.isPost ? strings.t("action.replay") : strings.t("action.watch")
                },
                {
                  id: "players",
                  glyph: "󰘱",
                  label: (gCard.isLive || gCard.isPost) ? strings.t("stats.boxScore") : strings.t("stats.playerStats")
                },
                {
                  id: "teams",
                  glyph: "󰄨",
                  label: strings.t("stats.teamStats")
                }
              ]
              delegate: Rectangle {
                required property var modelData
                readonly property bool active: popup.expandedView === modelData.id
                radius: Math.max(2, popup._cardRadius() - 2)
                color: active
                  ? Qt.rgba(popup.accent.r, popup.accent.g, popup.accent.b, 0.20)
                  : Qt.rgba(popup.fg.r, popup.fg.g, popup.fg.b, 0.05)
                border.width: Style.spacing.hairline
                border.color: active ? popup.accent : popup.cardBorder
                implicitWidth: modeRow.implicitWidth + Style.space(12)
                implicitHeight: Style.space(22)

                Row {
                  id: modeRow
                  anchors.centerIn: parent
                  spacing: Style.space(4)
                  PlainText {
                    text: modelData.glyph
                    color: active ? popup.accent : popup.muted
                    font.family: Style.font.family
                    font.pixelSize: Style.font.caption
                    anchors.verticalCenter: parent.verticalCenter
                  }
                  PlainText {
                    text: modelData.label
                    color: active ? popup.fg : popup.muted
                    font.family: Style.font.family
                    font.pixelSize: Math.max(8, Style.font.caption - 2)
                    font.bold: active
                    anchors.verticalCenter: parent.verticalCenter
                  }
                }

                MouseArea {
                  anchors.fill: parent
                  cursorShape: Qt.PointingHandCursor
                  onClicked: popup._selectExpandedView(gCard.espnEventId, modelData.id)
                }
              }
            }

            Item { Layout.fillWidth: true }

            Button {
              visible: popup.expandedView === "players" || popup.expandedView === "teams"
              text: ""
              iconText: "󰑐"
              iconSize: Style.font.caption
              bordered: true
              horizontalPadding: Style.space(5)
              verticalPadding: Style.space(2)
              tooltipText: Model.neutralizeMarkup(strings.t("action.refresh"))
              foreground: popup.loadingStatsId === gCard.espnEventId ? popup.accent : popup.muted
              accent: popup.accent
              onClicked: popup.gameStatsRequested(gCard.espnEventId, true)
            }
          }

          // Mode 1: Watch / Replay streaming launcher
          Column {
            visible: popup.expandedView === "watch"
            width: parent.width
            spacing: Style.space(5)

            PlainText {
              text: gCard.isPost ? strings.t("past.pickAction") : strings.t("watch.pickService")
              color: popup.muted
              font.family: Style.font.family
              font.pixelSize: Math.max(8, Style.font.caption - 2)
              font.bold: true
            }

            GridLayout {
              width: parent.width
              columns: 2
              columnSpacing: Style.space(6)
              rowSpacing: Style.space(5)

              Repeater {
                model: gCard.watchOpts
                delegate: ServiceBadge {
                  required property var modelData
                  Layout.fillWidth: true
                  Layout.preferredWidth: 1
                  service: modelData
                  compact: false
                  interactive: true
                  themeAccent: popup.accent
                  themeFg: popup.fg
                  themeMuted: popup.muted
                  onClicked: popup.openWatchRequested(modelData.url, modelData.name)
                }
              }
            }
          }

          // Mode 2 & 3: Spoiler guard when Hide Scores is active on live/finished games
          Rectangle {
            visible: (popup.expandedView === "players" || popup.expandedView === "teams") && gCard.hideScore
            width: parent.width
            implicitHeight: guardRow.implicitHeight + Style.space(18)
            radius: Math.max(2, popup._cardRadius() - 2)
            color: Qt.rgba(popup.warnCol.r, popup.warnCol.g, popup.warnCol.b, 0.09)
            border.width: Style.spacing.hairline
            border.color: Qt.rgba(popup.warnCol.r, popup.warnCol.g, popup.warnCol.b, 0.42)

            RowLayout {
              id: guardRow
              anchors.left: parent.left
              anchors.right: parent.right
              anchors.verticalCenter: parent.verticalCenter
              anchors.margins: Style.space(9)
              spacing: Style.space(8)

              PlainText {
                text: "󰈉"
                color: popup.warnCol
                font.family: Style.font.family
                font.pixelSize: Style.font.body
              }

              PlainText {
                Layout.fillWidth: true
                wrapMode: Text.WordWrap
                text: popup.strings.t("stats.spoilerGuard")
                color: popup.fg
                font.family: Style.font.family
                font.pixelSize: Style.font.caption
              }

              Button {
                text: popup.strings.t("action.revealStats")
                iconText: "󰈈"
                fontSize: Math.max(8, Style.font.caption - 2)
                iconSize: Math.max(9, Style.font.caption - 1)
                bordered: true
                horizontalPadding: Style.space(8)
                verticalPadding: Style.space(3)
                foreground: popup.warnCol
                accent: popup.warnCol
                onClicked: {
                  popup._revealScore(gCard.gid)
                  if (gCard.espnEventId) popup.gameStatsRequested(gCard.espnEventId, false)
                }
              }
            }
          }

          // Mode 2 & 3: In-panel Player Box Score & Team Stats
          GameStatsView {
            visible: (popup.expandedView === "players" || popup.expandedView === "teams") && !gCard.hideScore
            width: parent.width
            strings: popup.strings
            mode: popup.expandedView === "teams" ? "teams" : "players"
            statsData: gCard.statsEntry
            awayRecord: gCard.awayRecord
            homeRecord: gCard.homeRecord
            hideRecords: popup.spoilerFree
            loading: popup.loadingStatsId === gCard.espnEventId
            errorText: popup.statsError
            logoDir: popup.logoDir
            logosVersion: popup.logosVersion
            verifiedLogos: popup.verifiedLogos
            defaultSide: (gCard.homeFollowed && !gCard.awayFollowed) ? "home" : "away"
            fg: popup.fg
            muted: popup.muted
            accent: popup.accent
            okCol: popup.okCol
            critCol: popup.critCol
            cardBg: popup.cardBg
            cardBorder: popup.cardBorder
            onRetryRequested: popup.gameStatsRequested(gCard.espnEventId, true)
            onPlayerClicked: function(aid, pname) { popup.openPlayerRequested(aid, pname) }
          }
        }
      }
    }
  }

  Column {
    id: mainCol
    width: parent.width
    spacing: Style.space(8)

    // ==================== HEADER ====================
    RowLayout {
      width: parent.width
      spacing: Style.space(6)

      NbaLensIcon {
        Layout.preferredWidth: Style.space(18)
        Layout.preferredHeight: Style.space(18)
        iconColor: {
          if (!popup.configured) return popup.fg
          if (Model.toArray(popup.liveGames).length > 0) return popup.liveCol
          return popup.accent
        }
        Layout.alignment: Qt.AlignVCenter
      }

      Column {
        Layout.fillWidth: true
        Layout.minimumWidth: Style.space(90)
        spacing: 1
        PlainText {
          width: parent.width
          elide: Text.ElideRight
          text: strings.t("plugin.name")
          color: popup.fg
          font.family: Style.font.family
          font.pixelSize: Style.font.body
          font.bold: true
        }
        PlainText {
          width: parent.width
          elide: Text.ElideRight
          text: {
            if (!popup.configured) return strings.t("header.unconfigured")
            var teams = Model.toArray(popup.followedTeams)
            var tStr = ""
            if (teams.length <= 2) {
              var names = []
              for (var ti = 0; ti < teams.length; ti++) {
                var tm = Model.getTeam(teams[ti])
                names.push((tm && tm.name) ? tm.name : teams[ti])
              }
              tStr = names.join(" · ")
            } else {
              tStr = teams.slice(0, 4).join(" · ")
            }
            var lv = Model.toArray(popup.liveGames).length
            if (lv > 0) return strings.t("header.live").arg(tStr).arg(lv)
            var up = Model.toArray(popup.upcomingGames).length
            return strings.t("header.upcoming").arg(tStr).arg(up)
          }
          color: popup.muted
          font.family: Style.font.family
          font.pixelSize: Style.font.caption
        }
      }

      // 3-tab strip (stays visible while Teams/Settings is open so clicking any tab returns immediately)
      Rectangle {
        visible: popup.configured
        radius: popup._cardRadius()
        color: popup.cardBg
        border.width: Style.spacing.hairline
        border.color: popup.cardBorder
        implicitWidth: tabRow.implicitWidth + Style.space(4)
        implicitHeight: Style.space(26)

        Row {
          id: tabRow
          anchors.centerIn: parent
          spacing: Style.space(2)

          Repeater {
            model: [
              { id: "games", glyph: "󰠆", label: strings.t("tab.games") },
              { id: "results", glyph: "󰋚", label: strings.t("tab.results") },
              { id: "league", glyph: "󰖟", label: strings.t("tab.league") },
              { id: "standings", glyph: "󰔸", label: strings.t("tab.standings") },
              { id: "players", glyph: "󰘱", label: strings.t("tab.players") }
            ]
            delegate: Rectangle {
              required property var modelData
              readonly property bool active: !popup.showSetupDrawer && popup.activeTab === modelData.id
              radius: Math.max(2, popup._cardRadius() - 2)
              color: active ? Qt.rgba(popup.accent.r, popup.accent.g, popup.accent.b, 0.22) : "transparent"
              implicitWidth: tabLblRow.implicitWidth + Style.space(7)
              implicitHeight: Style.space(22)

              Row {
                id: tabLblRow
                anchors.centerIn: parent
                spacing: Style.space(4)
                PlainText { text: modelData.glyph; color: active ? popup.accent : popup.muted; font.family: Style.font.family; font.pixelSize: Style.font.caption; anchors.verticalCenter: parent.verticalCenter }
                PlainText { text: modelData.label; color: active ? popup.fg : popup.muted; font.family: Style.font.family; font.pixelSize: Style.font.caption; font.bold: active; anchors.verticalCenter: parent.verticalCenter }
              }

              MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: popup.tabSelected(modelData.id)
              }
            }
          }
        }
      }

      // Inline Icon / Pill toggle
      Rectangle {
        radius: Math.max(2, popup._cardRadius() - 2)
        color: popup.cardBg
        border.width: Style.spacing.hairline
        border.color: popup.cardBorder
        implicitWidth: bdTxt.implicitWidth + Style.space(9)
        implicitHeight: Style.space(24)
        PlainText {
          id: bdTxt
          anchors.centerIn: parent
          text: popup.barDisplayMode === "pill" ? strings.t("action.barPill") : strings.t("action.barIcon")
          color: popup.muted
          font.family: Style.font.family
          font.pixelSize: Math.max(9, Style.font.caption - 1)
          font.bold: true
        }
        MouseArea {
          anchors.fill: parent
          cursorShape: Qt.PointingHandCursor
          onClicked: popup.barDisplayChanged(popup.barDisplayMode === "pill" ? "icon" : "pill")
        }
      }

      // Teams & Services settings button
      Button {
        text: ""
        iconText: "󰒓"
        iconSize: Style.font.bodySmall
        bordered: true
        active: popup.showSetupDrawer
        horizontalPadding: Style.space(6)
        verticalPadding: Style.space(3)
        tooltipText: Model.neutralizeMarkup(popup.configured && popup.showSetupDrawer ? strings.t("action.back") : strings.t("action.teams"))
        foreground: popup.showSetupDrawer ? popup.accent : popup.muted
        accent: popup.accent
        onClicked: popup.setupToggled()
      }

      // Refresh button
      Button {
        visible: popup.configured
        text: ""
        iconText: "󰑐"
        iconSize: Style.font.bodySmall
        bordered: true
        horizontalPadding: Style.space(6)
        verticalPadding: Style.space(3)
        tooltipText: Model.neutralizeMarkup(strings.t("action.refresh"))
        foreground: (popup.loadingSnapshot || popup.loadingStandings || popup.loadingPlayer || popup.loadingTopPlayers) ? popup.accent : popup.muted
        accent: popup.accent
        onClicked: {
          if (popup.activeTab === "standings") popup.standingsRequested(true)
          else if (popup.activeTab === "players") {
            if (popup.selectedPlayer && popup.selectedPlayer.id) popup.playerStatsRequested(String(popup.selectedPlayer.id), true)
            if (!popup.playerDetailOpen) popup.topPlayersRequested(true)
          }
          else popup.refreshRequested()
        }
      }
    }

    // ==================== TOAST / ERROR BANNER ====================
    Rectangle {
      visible: Boolean(popup.toastText || popup.lastError)
      width: parent.width
      implicitHeight: bannerTxt.implicitHeight + Style.space(10)
      radius: popup._cardRadius()
      color: (popup.toastIsError || (!popup.toastText && popup.lastError))
        ? Qt.rgba(popup.critCol.r, popup.critCol.g, popup.critCol.b, 0.14)
        : Qt.rgba(popup.accent.r, popup.accent.g, popup.accent.b, 0.14)
      border.width: Style.spacing.hairline
      border.color: (popup.toastIsError || (!popup.toastText && popup.lastError))
        ? Qt.rgba(popup.critCol.r, popup.critCol.g, popup.critCol.b, 0.45)
        : Qt.rgba(popup.accent.r, popup.accent.g, popup.accent.b, 0.45)

      PlainText {
        id: bannerTxt
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        anchors.margins: Style.space(8)
        wrapMode: Text.WordWrap
        text: popup.toastText || popup.lastError
        color: popup.fg
        font.family: Style.font.family
        font.pixelSize: Style.font.caption
      }
    }

    // ==================== TEAMS & STREAMING SERVICES DRAWER ====================
    Rectangle {
      visible: popup.showSetupDrawer
      width: parent.width
      implicitHeight: setupCol.implicitHeight + Style.space(18)
      radius: popup._cardRadius()
      color: popup.cardBg
      border.width: Style.spacing.hairline
      border.color: popup.cardBorder

      Column {
        id: setupCol
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.margins: Style.space(9)
        spacing: Style.space(8)

        // Setup Header with unmistakable Back button + Conference switcher
        RowLayout {
          width: parent.width
          spacing: Style.space(6)

          Button {
            visible: popup.configured
            text: strings.t("action.back")
            iconText: Commons.I18n.rightToLeft ? "󰁔" : "󰁍"
            fontSize: Math.max(9, Style.font.caption - 1)
            iconSize: Math.max(10, Style.font.caption)
            bordered: true
            horizontalPadding: Style.space(7)
            verticalPadding: Style.space(2)
            foreground: popup.accent
            accent: popup.accent
            onClicked: popup.setupToggled()
          }

          PlainText {
            Layout.fillWidth: true
            elide: Text.ElideRight
            text: strings.t("setup.title")
            color: popup.fg
            font.family: Style.font.family
            font.pixelSize: Style.font.caption
            font.bold: true
          }

          PlainText {
            text: strings.t("setup.selectedCount").arg(popup.draftTeams.length).arg(Model.MAX_FOLLOWED_TEAMS)
            color: popup.draftTeams.length > 0 ? popup.accent : popup.muted
            font.family: Style.font.family
            font.pixelSize: Math.max(9, Style.font.caption - 1)
            font.bold: true
          }
        }

        // West / East conference selector
        RowLayout {
          width: parent.width
          spacing: Style.space(6)

          Repeater {
            model: [
              { id: "West", label: strings.t("setup.west") },
              { id: "East", label: strings.t("setup.east") }
            ]
            delegate: Rectangle {
              required property var modelData
              readonly property bool active: popup.setupConfFilter === modelData.id
              Layout.fillWidth: true
              Layout.preferredWidth: 1
              implicitHeight: Style.space(24)
              radius: Math.max(2, popup._cardRadius() - 2)
              color: active ? Qt.rgba(popup.accent.r, popup.accent.g, popup.accent.b, 0.20) : popup.cardBg
              border.width: Style.spacing.hairline
              border.color: active ? popup.accent : popup.cardBorder

              PlainText {
                anchors.centerIn: parent
                text: modelData.label
                color: active ? popup.fg : popup.muted
                font.family: Style.font.family
                font.pixelSize: Math.max(9, Style.font.caption - 1)
                font.bold: active
              }

              MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: popup.setupConfFilter = modelData.id
              }
            }
          }
        }

        // 15-team 3-column grid for active conference (click to follow/unfollow)
        GridLayout {
          width: parent.width
          columns: 3
          columnSpacing: Style.space(5)
          rowSpacing: Style.space(5)

          Repeater {
            model: Model.getTeamsByConference(popup.setupConfFilter)
            delegate: Rectangle {
              required property var modelData
              readonly property bool picked: popup._hasDraftTeam(modelData.code)
              Layout.fillWidth: true
              Layout.preferredWidth: 1
              implicitHeight: Style.space(28)
              radius: Math.max(2, popup._cardRadius() - 2)
              color: picked
                ? Qt.rgba(popup.accent.r, popup.accent.g, popup.accent.b, 0.16)
                : Qt.rgba(popup.fg.r, popup.fg.g, popup.fg.b, 0.03)
              border.width: Style.spacing.hairline
              border.color: picked ? popup.accent : popup.cardBorder

              RowLayout {
                anchors.fill: parent
                anchors.leftMargin: Style.space(5)
                anchors.rightMargin: Style.space(6)
                spacing: Style.space(5)

                TeamBadge {
                  teamCode: modelData.code
                  logoDir: popup.logoDir
                  logosVersion: popup.logosVersion
                  verifiedLogos: popup.verifiedLogos
                  compact: true
                  selected: picked
                  Layout.alignment: Qt.AlignVCenter
                }
                PlainText {
                  Layout.fillWidth: true
                  elide: Text.ElideRight
                  text: modelData.name
                  color: picked ? popup.fg : popup.muted
                  font.family: Style.font.family
                  font.pixelSize: Math.max(9, Style.font.caption - 1)
                  font.bold: picked
                  Layout.alignment: Qt.AlignVCenter
                }
                PlainText {
                  visible: picked
                  text: "✓"
                  color: popup.accent
                  font.family: Style.font.family
                  font.pixelSize: Style.font.caption
                  font.bold: true
                  Layout.alignment: Qt.AlignVCenter
                }
              }

              MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: popup._toggleDraftTeam(modelData.code)
              }
            }
          }
        }

        // Followed summary pills (always visible across conferences)
        Flow {
          visible: popup.draftTeams.length > 0
          width: parent.width
          spacing: Style.space(4)
          PlainText {
            text: strings.t("setup.following")
            color: popup.muted
            font.family: Style.font.family
            font.pixelSize: Math.max(8, Style.font.caption - 2)
            height: Style.space(18)
            verticalAlignment: Text.AlignVCenter
          }
          Repeater {
            model: popup.draftTeams
            delegate: TeamBadge {
              required property string modelData
              teamCode: modelData
              logoDir: popup.logoDir
              logosVersion: popup.logosVersion
              verifiedLogos: popup.verifiedLogos
              compact: true
              selected: true
              MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: popup._toggleDraftTeam(modelData)
              }
            }
          }
        }

        Rectangle {
          width: parent.width
          height: Style.spacing.hairline
          color: popup.cardBorder
        }

        // My Streaming Services selector
        Column {
          width: parent.width
          spacing: Style.space(4)
          PlainText {
            text: strings.t("setup.servicesTitle")
            color: popup.fg
            font.family: Style.font.family
            font.pixelSize: Math.max(9, Style.font.caption - 1)
            font.bold: true
          }
          PlainText {
            width: parent.width
            wrapMode: Text.WordWrap
            text: strings.t("setup.servicesHint")
            color: popup.muted
            font.family: Style.font.family
            font.pixelSize: Math.max(8, Style.font.caption - 2)
          }

          Flow {
            width: parent.width
            spacing: Style.space(5)
            Repeater {
              model: Model.USER_SERVICES
              delegate: ServiceBadge {
                required property var modelData
                service: ({
                  id: modelData.id,
                  name: modelData.name,
                  shortName: modelData.name,
                  bg: modelData.bg,
                  fg: modelData.fg,
                  accent: modelData.accent,
                  owned: popup._hasDraftService(modelData.id)
                })
                compact: true
                interactive: true
                themeAccent: popup.accent
                themeFg: popup.fg
                themeMuted: popup.muted
                onClicked: popup._toggleDraftService(modelData.id)
              }
            }
          }
        }

        // Save / Cancel row
        RowLayout {
          width: parent.width
          spacing: Style.space(6)
          Button {
            text: strings.t("action.save")
            fontSize: Style.font.caption
            bordered: true
            horizontalPadding: Style.space(10)
            verticalPadding: Style.space(3)
            foreground: popup.accent
            accent: popup.accent
            enabled: !popup.savingConfig && popup.draftTeams.length > 0
            onClicked: popup.saveConfigRequested(popup.draftTeams, popup.draftServices)
          }
          Button {
            visible: popup.configured
            text: strings.t("action.cancel")
            fontSize: Style.font.caption
            bordered: true
            horizontalPadding: Style.space(8)
            verticalPadding: Style.space(3)
            foreground: popup.muted
            accent: popup.accent
            onClicked: popup.setupToggled()
          }
          Item { Layout.fillWidth: true }
          Button {
            visible: popup.draftTeams.length > 0
            text: strings.t("action.clearTeams")
            fontSize: Math.max(9, Style.font.caption - 1)
            bordered: true
            horizontalPadding: Style.space(7)
            verticalPadding: Style.space(2)
            foreground: popup.muted
            accent: popup.critCol
            onClicked: popup.draftTeams = []
          }
        }
      }
    }

    // ==================== TAB 1: FOLLOWED GAMES (LIVE & UPCOMING) ====================
    Column {
      visible: !popup.showSetupDrawer && popup.activeTab === "games"
      width: parent.width
      spacing: Style.space(6)

      RowLayout {
        width: parent.width
        spacing: Style.space(6)
        PlainText {
          Layout.fillWidth: true
          text: strings.t("games.sectionUpcoming")
          color: popup.muted
          font.family: Style.font.family
          font.pixelSize: Math.max(9, Style.font.caption - 1)
          font.bold: true
        }
        PlainText {
          text: strings.t("games.clickHint")
          color: Qt.rgba(popup.muted.r, popup.muted.g, popup.muted.b, 0.80)
          font.family: Style.font.family
          font.pixelSize: Math.max(8, Style.font.caption - 2)
        }
        Loader {
          sourceComponent: spoilerToggleComp
          Layout.alignment: Qt.AlignVCenter
        }
      }

      Rectangle {
        visible: popup.combinedGames.length === 0
        width: parent.width
        implicitHeight: Style.space(56)
        radius: popup._cardRadius()
        color: popup.cardBg
        border.width: Style.spacing.hairline
        border.color: popup.cardBorder
        PlainText {
          anchors.centerIn: parent
          text: popup.loadingSnapshot ? strings.t("status.loading") : strings.t("games.empty")
          color: popup.muted
          font.family: Style.font.family
          font.pixelSize: Style.font.caption
        }
      }

      Flickable {
        visible: popup.combinedGames.length > 0
        width: parent.width
        height: Math.min(Style.space(470), gamesCol.implicitHeight)
        contentWidth: width
        contentHeight: gamesCol.implicitHeight
        clip: true
        boundsBehavior: Flickable.StopAtBounds

        Column {
          id: gamesCol
          width: parent.width
          spacing: Style.space(6)

          Repeater {
            model: popup.combinedGames
            delegate: Loader {
              required property var modelData
              width: gamesCol.width
              sourceComponent: gameCardComp
              onLoaded: {
                item.gameData = modelData
                item.showWatchPicker = true
              }
              onModelDataChanged: if (item) item.gameData = modelData
            }
          }
        }
      }
    }

    // ==================== TAB 2: PAST GAMES ====================
    Column {
      visible: !popup.showSetupDrawer && popup.activeTab === "results"
      width: parent.width
      spacing: Style.space(6)

      RowLayout {
        width: parent.width
        spacing: Style.space(6)
        PlainText {
          Layout.fillWidth: true
          text: strings.t("results.section")
          color: popup.muted
          font.family: Style.font.family
          font.pixelSize: Math.max(9, Style.font.caption - 1)
          font.bold: true
        }
        PlainText {
          text: strings.t("results.clickHint")
          color: Qt.rgba(popup.muted.r, popup.muted.g, popup.muted.b, 0.80)
          font.family: Style.font.family
          font.pixelSize: Math.max(8, Style.font.caption - 2)
        }
        Loader {
          sourceComponent: spoilerToggleComp
          Layout.alignment: Qt.AlignVCenter
        }
      }

      Rectangle {
        visible: Model.toArray(popup.recentGames).length === 0
        width: parent.width
        implicitHeight: Style.space(56)
        radius: popup._cardRadius()
        color: popup.cardBg
        border.width: Style.spacing.hairline
        border.color: popup.cardBorder
        PlainText {
          anchors.centerIn: parent
          text: strings.t("results.empty")
          color: popup.muted
          font.family: Style.font.family
          font.pixelSize: Style.font.caption
        }
      }

      Flickable {
        visible: Model.toArray(popup.recentGames).length > 0
        width: parent.width
        height: Math.min(Style.space(470), resultsCol.implicitHeight)
        contentWidth: width
        contentHeight: resultsCol.implicitHeight
        clip: true
        boundsBehavior: Flickable.StopAtBounds

        Column {
          id: resultsCol
          width: parent.width
          spacing: Style.space(6)

          Repeater {
            model: Model.toArray(popup.recentGames)
            delegate: Loader {
              required property var modelData
              width: resultsCol.width
              sourceComponent: gameCardComp
              onLoaded: {
                item.gameData = modelData
                item.showWatchPicker = true
              }
              onModelDataChanged: if (item) item.gameData = modelData
            }
          }
        }
      }
    }

    // ==================== TAB 3: TODAY'S NBA LEAGUE SLATE ====================
    Column {
      visible: !popup.showSetupDrawer && popup.activeTab === "league"
      width: parent.width
      spacing: Style.space(6)

      RowLayout {
        width: parent.width
        spacing: Style.space(6)
        PlainText {
          Layout.fillWidth: true
          text: strings.t("league.section")
          color: popup.muted
          font.family: Style.font.family
          font.pixelSize: Math.max(9, Style.font.caption - 1)
          font.bold: true
        }
        PlainText {
          text: strings.t("games.clickHint")
          color: Qt.rgba(popup.muted.r, popup.muted.g, popup.muted.b, 0.80)
          font.family: Style.font.family
          font.pixelSize: Math.max(8, Style.font.caption - 2)
        }
        Loader {
          sourceComponent: spoilerToggleComp
          Layout.alignment: Qt.AlignVCenter
        }
      }

      Rectangle {
        visible: Model.toArray(popup.leagueGames).length === 0
        width: parent.width
        implicitHeight: Style.space(56)
        radius: popup._cardRadius()
        color: popup.cardBg
        border.width: Style.spacing.hairline
        border.color: popup.cardBorder
        PlainText {
          anchors.centerIn: parent
          text: strings.t("league.empty")
          color: popup.muted
          font.family: Style.font.family
          font.pixelSize: Style.font.caption
        }
      }

      Flickable {
        visible: Model.toArray(popup.leagueGames).length > 0
        width: parent.width
        height: Math.min(Style.space(470), leagueCol.implicitHeight)
        contentWidth: width
        contentHeight: leagueCol.implicitHeight
        clip: true
        boundsBehavior: Flickable.StopAtBounds

        Column {
          id: leagueCol
          width: parent.width
          spacing: Style.space(6)

          Repeater {
            model: Model.toArray(popup.leagueGames)
            delegate: Loader {
              required property var modelData
              width: leagueCol.width
              sourceComponent: gameCardComp
              onLoaded: {
                item.gameData = modelData
                item.showWatchPicker = true
              }
              onModelDataChanged: if (item) item.gameData = modelData
            }
          }
        }
      }
    }

    // ==================== TAB 4: CONFERENCE STANDINGS ====================
    StandingsView {
      visible: !popup.showSetupDrawer && popup.activeTab === "standings"
      width: parent.width
      strings: popup.strings
      standingsData: popup.standingsData
      loading: popup.loadingStandings
      errorText: popup.standingsError
      followedTeams: popup.followedTeams
      logoDir: popup.logoDir
      logosVersion: popup.logosVersion
      verifiedLogos: popup.verifiedLogos
      conference: popup.standingsConf
      fg: popup.fg
      muted: popup.muted
      accent: popup.accent
      okCol: popup.okCol
      warnCol: popup.warnCol
      critCol: popup.critCol
      cardBg: popup.cardBg
      cardBorder: popup.cardBorder
      onConferenceChanged: popup.standingsConf = conference
      onRetryRequested: popup.standingsRequested(true)
    }

    // ==================== TAB 5: PLAYER SEASON AVERAGES LOOKUP ====================
    PlayerSearchView {
      id: playerSearchView
      visible: !popup.showSetupDrawer && popup.activeTab === "players" && !(popup.playerDetailOpen && popup.selectedPlayer)
      active: popup.open && !popup.showSetupDrawer && popup.activeTab === "players" && !(popup.playerDetailOpen && popup.selectedPlayer)
      width: parent.width
      strings: popup.strings
      searchQuery: popup.playerSearchQuery
      searchResults: popup.playerSearchResults
      searching: popup.searchingPlayers
      dropdownOpen: popup.playerDropdownOpen
      selectedPlayer: popup.selectedPlayer
      loadingPlayer: popup.loadingPlayer
      playerError: popup.playerError
      topPlayers: popup.topPlayers
      topPlayersSource: popup.topPlayersSource
      loadingTopPlayers: popup.loadingTopPlayers
      topPlayersExpanded: popup.topPlayersExpanded
      logoDir: popup.logoDir
      logosVersion: popup.logosVersion
      verifiedLogos: popup.verifiedLogos
      fg: popup.fg
      muted: popup.muted
      accent: popup.accent
      okCol: popup.okCol
      warnCol: popup.warnCol
      critCol: popup.critCol
      cardBg: popup.cardBg
      cardBorder: popup.cardBorder
      onSearchRequested: function(q) { popup.playerSearchRequested(q) }
      onSearchCleared: popup.playerSearchCleared()
      onDropdownClosed: popup.playerDropdownClosed()
      onPlayerRequested: function(aid, force) { popup.playerStatsRequested(aid, force) }
      onPlayerDetailRequested: popup.playerDetailOpened()
      onTopPlayersRefreshRequested: popup.topPlayersRequested(true)
      onTopPlayersExpandToggled: popup.topPlayersExpanded = !popup.topPlayersExpanded
    }

    // ==================== TAB 5 SUBPAGE: FULL PLAYER DETAIL & LAST 10 GAMES ====================
    PlayerDetailView {
      id: playerDetailView
      visible: !popup.showSetupDrawer && popup.activeTab === "players" && popup.playerDetailOpen && Boolean(popup.selectedPlayer)
      width: parent.width
      strings: popup.strings
      player: popup.selectedPlayer
      loading: popup.loadingPlayer
      errorText: popup.playerError
      logoDir: popup.logoDir
      logosVersion: popup.logosVersion
      verifiedLogos: popup.verifiedLogos
      fg: popup.fg
      muted: popup.muted
      accent: popup.accent
      okCol: popup.okCol
      warnCol: popup.warnCol
      critCol: popup.critCol
      cardBg: popup.cardBg
      cardBorder: popup.cardBorder
      onBackRequested: popup.playerDetailClosed()
      onRefreshRequested: function(aid) { popup.playerStatsRequested(aid, true) }
      onOpenWebRequested: function(u, lbl) { popup.openWatchRequested(u, lbl) }
    }
  }
}
