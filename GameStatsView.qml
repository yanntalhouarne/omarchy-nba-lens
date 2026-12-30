import QtQuick
import QtQuick.Layouts
import qs.Commons
import qs.Ui
import "NbaModel.js" as Model

// In-panel NBA Player Box Score (or pre-game Season Leaders) and side-by-side Team Stats view.
Item {
  id: root

  required property var strings
  property string mode: "players" // "players" | "teams"
  property var statsData: null
  property bool loading: false
  property string errorText: ""
  property string logoDir: ""
  property int logosVersion: 0
  property var verifiedLogos: ({})
  property string defaultSide: "away" // "away" | "home"
  property string awayRecord: ""
  property string homeRecord: ""
  property bool hideRecords: false

  property color fg: "#e8edf6"
  property color muted: "#7c89a1"
  property color accent: "#22d3ee"
  property color okCol: "#34d399"
  property color critCol: "#f87171"
  property color cardBg: Qt.rgba(1, 1, 1, 0.04)
  property color cardBorder: Qt.rgba(1, 1, 1, 0.11)

  signal retryRequested()
  signal playerClicked(string athleteId, string playerName)

  property string selectedSide: defaultSide
  onDefaultSideChanged: selectedSide = defaultSide

  readonly property var awaySide: (statsData && statsData.away) ? statsData.away : null
  readonly property var homeSide: (statsData && statsData.home) ? statsData.home : null
  readonly property string awayRecordText: hideRecords ? "" : Model.resolveTeamRecord(awaySide, { record: awayRecord }, null, statsData && statsData.state)
  readonly property string homeRecordText: hideRecords ? "" : Model.resolveTeamRecord(homeSide, { record: homeRecord }, null, statsData && statsData.state)
  readonly property var activeSide: selectedSide === "home" ? homeSide : awaySide
  readonly property bool hasBoxscore: Boolean(statsData && statsData.hasBoxscore)
  readonly property var activePlayers: activeSide ? Model.toArray(activeSide.players) : []
  readonly property var activeDnps: activeSide ? Model.toArray(activeSide.dnpNames) : []
  readonly property var awayLinescores: awaySide ? Model.toArray(awaySide.linescores) : []
  readonly property var homeLinescores: homeSide ? Model.toArray(homeSide.linescores) : []
  readonly property var teamStatsList: statsData ? Model.toArray(statsData.teamStats) : []
  readonly property int quarterCount: Math.max(awayLinescores.length, homeLinescores.length)

  implicitHeight: bodyCol.implicitHeight

  function _t(key) {
    return root.strings ? root.strings.t(key) : ""
  }

  function _pmColor(pmVal) {
    var s = String(pmVal || "").trim()
    if (s.indexOf("+") === 0 && s !== "+0") return root.okCol
    if (s.indexOf("-") === 0 && s !== "-0" && s !== "-") return root.critCol
    return root.muted
  }

  Column {
    id: bodyCol
    width: parent.width
    spacing: Style.space(6)

    // Loading state
    Rectangle {
      visible: root.loading && !root.statsData
      width: parent.width
      implicitHeight: Style.space(48)
      radius: Style.space(4)
      color: root.cardBg
      border.width: Style.spacing.hairline
      border.color: root.cardBorder

      PlainText {
        anchors.centerIn: parent
        text: root._t("stats.loading")
        color: root.muted
        font.family: Style.font.family
        font.pixelSize: Style.font.caption
      }
    }

    // Error / unavailable state
    Rectangle {
      visible: !root.loading && !root.statsData
      width: parent.width
      implicitHeight: errRow.implicitHeight + Style.space(14)
      radius: Style.space(4)
      color: root.cardBg
      border.width: Style.spacing.hairline
      border.color: root.cardBorder

      RowLayout {
        id: errRow
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        anchors.margins: Style.space(8)
        spacing: Style.space(6)

        PlainText {
          Layout.fillWidth: true
          wrapMode: Text.WordWrap
          text: root.errorText || root._t("stats.unavailable")
          color: root.muted
          font.family: Style.font.family
          font.pixelSize: Style.font.caption
        }

        Button {
          text: root._t("action.refresh")
          fontSize: Math.max(8, Style.font.caption - 2)
          bordered: true
          horizontalPadding: Style.space(7)
          verticalPadding: Style.space(2)
          foreground: root.accent
          accent: root.accent
          onClicked: root.retryRequested()
        }
      }
    }

    // ==================== PLAYER STATS (BOX SCORE OR SEASON LEADERS) ====================
    Column {
      visible: Boolean(root.statsData) && root.mode === "players"
      width: parent.width
      spacing: Style.space(6)

      // Live / Post-game full Player Box Score
      Column {
        visible: root.hasBoxscore
        width: parent.width
        spacing: Style.space(5)

        // Away / Home team switcher strip
        RowLayout {
          width: parent.width
          spacing: Style.space(5)

          Repeater {
            model: [
              { side: "away", data: root.awaySide },
              { side: "home", data: root.homeSide }
            ]
            delegate: Rectangle {
              required property var modelData
              readonly property bool active: root.selectedSide === modelData.side
              readonly property string code: String((modelData.data && modelData.data.abbr) || "")
              readonly property string tname: String((modelData.data && modelData.data.name) || code)
              readonly property string recVal: modelData.side === "home" ? root.homeRecordText : root.awayRecordText
              readonly property int scoreVal: Number((modelData.data && modelData.data.score) || 0)

              Layout.fillWidth: true
              Layout.preferredWidth: 1
              implicitHeight: Style.space(28)
              radius: Style.space(4)
              color: active
                ? Qt.rgba(root.accent.r, root.accent.g, root.accent.b, 0.16)
                : Qt.rgba(root.fg.r, root.fg.g, root.fg.b, 0.04)
              border.width: Style.spacing.hairline
              border.color: active ? root.accent : root.cardBorder

              RowLayout {
                anchors.fill: parent
                anchors.leftMargin: Style.space(6)
                anchors.rightMargin: Style.space(8)
                spacing: Style.space(5)

                TeamBadge {
                  teamCode: code
                  logoDir: root.logoDir
                  logosVersion: root.logosVersion
                  verifiedLogos: root.verifiedLogos
                  compact: true
                  selected: active
                  Layout.alignment: Qt.AlignVCenter
                }
                PlainText {
                  elide: Text.ElideRight
                  Layout.maximumWidth: Style.space(130)
                  text: tname
                  color: active ? root.fg : root.muted
                  font.family: Style.font.family
                  font.pixelSize: Style.font.caption
                  font.bold: active
                  Layout.alignment: Qt.AlignVCenter
                }
                PlainText {
                  visible: recVal !== ""
                  text: "(" + recVal + ")"
                  color: active
                    ? Qt.rgba(root.fg.r, root.fg.g, root.fg.b, 0.70)
                    : Qt.rgba(root.muted.r, root.muted.g, root.muted.b, 0.85)
                  font.family: Style.font.family
                  font.pixelSize: Math.max(8, Style.font.caption - 2)
                  Layout.alignment: Qt.AlignVCenter
                }
                Item { Layout.fillWidth: true }
                PlainText {
                  text: String(scoreVal)
                  color: active ? root.accent : root.muted
                  font.family: Style.font.family
                  font.pixelSize: Style.font.bodySmall
                  font.bold: true
                  Layout.alignment: Qt.AlignVCenter
                }
              }

              MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: root.selectedSide = modelData.side
              }
            }
          }
        }

        // Box Score column header
        Rectangle {
          width: parent.width
          implicitHeight: Style.space(20)
          radius: Style.space(3)
          color: Qt.rgba(root.fg.r, root.fg.g, root.fg.b, 0.06)

          RowLayout {
            anchors.fill: parent
            anchors.leftMargin: Style.space(6)
            anchors.rightMargin: Style.space(6)
            spacing: Style.space(4)

            PlainText { Layout.fillWidth: true; text: root._t("stats.colPlayer"); color: root.muted; font.family: Style.font.family; font.pixelSize: Math.max(8, Style.font.caption - 2); font.bold: true }
            PlainText { Layout.preferredWidth: Style.space(26); horizontalAlignment: Text.AlignRight; text: "MIN"; color: root.muted; font.family: Style.font.family; font.pixelSize: Math.max(8, Style.font.caption - 2); font.bold: true }
            PlainText { Layout.preferredWidth: Style.space(28); horizontalAlignment: Text.AlignRight; text: "PTS"; color: root.fg; font.family: Style.font.family; font.pixelSize: Math.max(8, Style.font.caption - 2); font.bold: true }
            PlainText { Layout.preferredWidth: Style.space(26); horizontalAlignment: Text.AlignRight; text: "REB"; color: root.muted; font.family: Style.font.family; font.pixelSize: Math.max(8, Style.font.caption - 2); font.bold: true }
            PlainText { Layout.preferredWidth: Style.space(26); horizontalAlignment: Text.AlignRight; text: "AST"; color: root.muted; font.family: Style.font.family; font.pixelSize: Math.max(8, Style.font.caption - 2); font.bold: true }
            PlainText { Layout.preferredWidth: Style.space(38); horizontalAlignment: Text.AlignRight; text: "FG"; color: root.muted; font.family: Style.font.family; font.pixelSize: Math.max(8, Style.font.caption - 2); font.bold: true }
            PlainText { Layout.preferredWidth: Style.space(32); horizontalAlignment: Text.AlignRight; text: "3PT"; color: root.muted; font.family: Style.font.family; font.pixelSize: Math.max(8, Style.font.caption - 2); font.bold: true }
            PlainText { Layout.preferredWidth: Style.space(28); horizontalAlignment: Text.AlignRight; text: "+/-"; color: root.muted; font.family: Style.font.family; font.pixelSize: Math.max(8, Style.font.caption - 2); font.bold: true }
          }
        }

        // Scrollable player stat rows
        Flickable {
          width: parent.width
          height: Math.min(Style.space(212), playersCol.implicitHeight)
          contentWidth: width
          contentHeight: playersCol.implicitHeight
          clip: true
          boundsBehavior: Flickable.StopAtBounds

          Column {
            id: playersCol
            width: parent.width
            spacing: 1

            Repeater {
              model: root.activePlayers
              delegate: Column {
                required property var modelData
                required property int index
                readonly property bool isFirstBench: !modelData.starter && index > 0 && root.activePlayers[index - 1] && root.activePlayers[index - 1].starter
                width: playersCol.width
                spacing: 0

                // Subtle divider between starters and bench
                Rectangle {
                  visible: isFirstBench
                  width: parent.width
                  height: Style.spacing.hairline
                  color: Qt.rgba(root.accent.r, root.accent.g, root.accent.b, 0.30)
                }

                Rectangle {
                  id: pLine
                  width: parent.width
                  implicitHeight: Style.space(22)
                  radius: Style.space(3)
                  color: boxRowMouse.containsMouse
                    ? Qt.rgba(root.accent.r, root.accent.g, root.accent.b, 0.12)
                    : (index % 2 === 1 ? Qt.rgba(root.fg.r, root.fg.g, root.fg.b, 0.03) : "transparent")

                  MouseArea {
                    id: boxRowMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.playerClicked(String(modelData.id || ""), String(modelData.fullName || modelData.name || ""))
                  }

                  RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: Style.space(6)
                    anchors.rightMargin: Style.space(6)
                    spacing: Style.space(4)

                    // Starter dot + Player Name + Position
                    RowLayout {
                      Layout.fillWidth: true
                      spacing: Style.space(4)

                      Rectangle {
                        width: Style.space(4)
                        height: width
                        radius: width / 2
                        color: modelData.starter ? root.accent : Qt.rgba(root.muted.r, root.muted.g, root.muted.b, 0.35)
                        Layout.alignment: Qt.AlignVCenter
                      }
                      PlainText {
                        Layout.fillWidth: true
                        elide: Text.ElideRight
                        text: String(modelData.name || "")
                        color: boxRowMouse.containsMouse
                          ? root.accent
                          : (modelData.starter ? root.fg : Qt.rgba(root.fg.r, root.fg.g, root.fg.b, 0.84))
                        font.family: Style.font.family
                        font.pixelSize: Math.max(9, Style.font.caption - 1)
                        font.bold: Boolean(modelData.starter)
                        Layout.alignment: Qt.AlignVCenter
                      }
                      PlainText {
                        visible: Boolean(modelData.pos)
                        text: String(modelData.pos || "")
                        color: Qt.rgba(root.muted.r, root.muted.g, root.muted.b, 0.72)
                        font.family: Style.font.family
                        font.pixelSize: Math.max(8, Style.font.caption - 2)
                        Layout.alignment: Qt.AlignVCenter
                      }
                    }

                    PlainText { Layout.preferredWidth: Style.space(26); horizontalAlignment: Text.AlignRight; text: String(modelData.min || "0"); color: root.muted; font.family: Style.font.family; font.pixelSize: Math.max(9, Style.font.caption - 1) }
                    PlainText { Layout.preferredWidth: Style.space(28); horizontalAlignment: Text.AlignRight; text: String(modelData.pts || "0"); color: root.fg; font.family: Style.font.family; font.pixelSize: Math.max(9, Style.font.caption - 1); font.bold: true }
                    PlainText { Layout.preferredWidth: Style.space(26); horizontalAlignment: Text.AlignRight; text: String(modelData.reb || "0"); color: root.fg; font.family: Style.font.family; font.pixelSize: Math.max(9, Style.font.caption - 1) }
                    PlainText { Layout.preferredWidth: Style.space(26); horizontalAlignment: Text.AlignRight; text: String(modelData.ast || "0"); color: root.fg; font.family: Style.font.family; font.pixelSize: Math.max(9, Style.font.caption - 1) }
                    PlainText { Layout.preferredWidth: Style.space(38); horizontalAlignment: Text.AlignRight; text: String(modelData.fg || "0-0"); color: root.muted; font.family: Style.font.family; font.pixelSize: Math.max(8, Style.font.caption - 2) }
                    PlainText { Layout.preferredWidth: Style.space(32); horizontalAlignment: Text.AlignRight; text: String(modelData.tp || "0-0"); color: root.muted; font.family: Style.font.family; font.pixelSize: Math.max(8, Style.font.caption - 2) }
                    PlainText { Layout.preferredWidth: Style.space(28); horizontalAlignment: Text.AlignRight; text: String(modelData.pm || "0"); color: root._pmColor(modelData.pm); font.family: Style.font.family; font.pixelSize: Math.max(8, Style.font.caption - 2); font.bold: true }
                  }
                }
              }
            }
          }
        }

        // Compact DNP footer
        PlainText {
          visible: root.activeDnps.length > 0
          width: parent.width
          elide: Text.ElideRight
          text: root._t("stats.dnpPrefix") + " " + root.activeDnps.join(", ")
          color: Qt.rgba(root.muted.r, root.muted.g, root.muted.b, 0.78)
          font.family: Style.font.family
          font.pixelSize: Math.max(8, Style.font.caption - 2)
        }
      }

      // Upcoming (pre-game) Season Leaders comparison when tip-off hasn't happened yet
      Column {
        visible: !root.hasBoxscore
        width: parent.width
        spacing: Style.space(6)

        RowLayout {
          width: parent.width
          spacing: Style.space(6)

          Repeater {
            model: [
              { data: root.awaySide, record: root.awayRecordText },
              { data: root.homeSide, record: root.homeRecordText }
            ]
            delegate: Rectangle {
              required property var modelData
              readonly property var sideData: modelData.data
              readonly property string recVal: String(modelData.record || "")
              readonly property var leaders: sideData ? Model.toArray(sideData.leaders) : []
              Layout.fillWidth: true
              Layout.preferredWidth: 1
              implicitHeight: ldrCol.implicitHeight + Style.space(12)
              radius: Style.space(4)
              color: Qt.rgba(root.fg.r, root.fg.g, root.fg.b, 0.03)
              border.width: Style.spacing.hairline
              border.color: root.cardBorder

              Column {
                id: ldrCol
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.margins: Style.space(6)
                spacing: Style.space(4)

                RowLayout {
                  width: parent.width
                  spacing: Style.space(5)
                  TeamBadge {
                    teamCode: String((sideData && sideData.abbr) || "")
                    logoDir: root.logoDir
                    logosVersion: root.logosVersion
                    verifiedLogos: root.verifiedLogos
                    compact: true
                    Layout.alignment: Qt.AlignVCenter
                  }
                  PlainText {
                    elide: Text.ElideRight
                    Layout.maximumWidth: Style.space(120)
                    text: String((sideData && sideData.name) || "")
                    color: root.fg
                    font.family: Style.font.family
                    font.pixelSize: Style.font.caption
                    font.bold: true
                    Layout.alignment: Qt.AlignVCenter
                  }
                  PlainText {
                    visible: recVal !== ""
                    text: "(" + recVal + ")"
                    color: root.muted
                    font.family: Style.font.family
                    font.pixelSize: Math.max(8, Style.font.caption - 2)
                    Layout.alignment: Qt.AlignVCenter
                  }
                  Item { Layout.fillWidth: true }
                  PlainText {
                    text: root._t("stats.leaders")
                    color: root.muted
                    font.family: Style.font.family
                    font.pixelSize: Math.max(8, Style.font.caption - 2)
                    Layout.alignment: Qt.AlignVCenter
                  }
                }

                Repeater {
                  model: leaders
                  delegate: Rectangle {
                    required property var modelData
                    width: ldrCol.width
                    implicitHeight: Style.space(20)
                    radius: Style.space(3)
                    color: ldrMouse.containsMouse ? Qt.rgba(root.accent.r, root.accent.g, root.accent.b, 0.12) : "transparent"

                    MouseArea {
                      id: ldrMouse
                      anchors.fill: parent
                      hoverEnabled: true
                      cursorShape: Qt.PointingHandCursor
                      onClicked: root.playerClicked(String(modelData.id || ""), String(modelData.fullName || modelData.name || ""))
                    }

                    RowLayout {
                      anchors.fill: parent
                      anchors.leftMargin: Style.space(2)
                      anchors.rightMargin: Style.space(2)
                      spacing: Style.space(5)

                      Rectangle {
                        radius: Style.space(2)
                        color: Qt.rgba(root.accent.r, root.accent.g, root.accent.b, 0.14)
                        implicitWidth: Style.space(30)
                        implicitHeight: Style.space(16)
                        PlainText {
                          anchors.centerIn: parent
                          text: String(modelData.category || "")
                          color: root.accent
                          font.family: Style.font.family
                          font.pixelSize: Math.max(7, Style.font.caption - 3)
                          font.bold: true
                        }
                      }
                      PlainText {
                        Layout.fillWidth: true
                        elide: Text.ElideRight
                        text: String(modelData.name || "")
                        color: ldrMouse.containsMouse ? root.accent : root.fg
                        font.family: Style.font.family
                        font.pixelSize: Math.max(9, Style.font.caption - 1)
                      }
                      PlainText {
                        text: String(modelData.value || "")
                        color: root.fg
                        font.family: Style.font.family
                        font.pixelSize: Math.max(9, Style.font.caption - 1)
                        font.bold: true
                      }
                    }
                  }
                }
              }
            }
          }
        }

        PlainText {
          width: parent.width
          horizontalAlignment: Text.AlignHCenter
          text: root._t("stats.pregameHint")
          color: root.muted
          font.family: Style.font.family
          font.pixelSize: Math.max(8, Style.font.caption - 2)
        }
      }
    }

    // ==================== TEAM STATS (LINESCORE + HEAD-TO-HEAD COMPARISON) ====================
    Column {
      visible: Boolean(root.statsData) && root.mode === "teams"
      width: parent.width
      spacing: Style.space(6)

      // Quarter-by-quarter Linescore table (for live & finished games)
      Rectangle {
        visible: root.quarterCount > 0
        width: parent.width
        implicitHeight: lsCol.implicitHeight + Style.space(10)
        radius: Style.space(4)
        color: Qt.rgba(root.fg.r, root.fg.g, root.fg.b, 0.03)
        border.width: Style.spacing.hairline
        border.color: root.cardBorder

        Column {
          id: lsCol
          anchors.left: parent.left
          anchors.right: parent.right
          anchors.top: parent.top
          anchors.margins: Style.space(5)
          spacing: Style.space(3)

          RowLayout {
            width: parent.width
            spacing: Style.space(4)
            PlainText { Layout.fillWidth: true; text: root._t("stats.quarters"); color: root.muted; font.family: Style.font.family; font.pixelSize: Math.max(8, Style.font.caption - 2); font.bold: true }
            Repeater {
              model: root.quarterCount
              delegate: PlainText {
                required property int index
                Layout.preferredWidth: Style.space(26)
                horizontalAlignment: Text.AlignRight
                text: Model.quarterLabel(index)
                color: root.muted
                font.family: Style.font.family
                font.pixelSize: Math.max(8, Style.font.caption - 2)
                font.bold: true
              }
            }
            PlainText { Layout.preferredWidth: Style.space(30); horizontalAlignment: Text.AlignRight; text: "T"; color: root.accent; font.family: Style.font.family; font.pixelSize: Math.max(8, Style.font.caption - 2); font.bold: true }
          }

          Repeater {
            model: [root.awaySide, root.homeSide]
            delegate: RowLayout {
              required property var modelData
              readonly property var qVals: modelData ? Model.toArray(modelData.linescores) : []
              width: lsCol.width
              spacing: Style.space(4)

              RowLayout {
                Layout.fillWidth: true
                spacing: Style.space(4)
                TeamBadge {
                  teamCode: String((modelData && modelData.abbr) || "")
                  logoDir: root.logoDir
                  logosVersion: root.logosVersion
                  verifiedLogos: root.verifiedLogos
                  compact: true
                  Layout.alignment: Qt.AlignVCenter
                }
                PlainText {
                  Layout.fillWidth: true
                  elide: Text.ElideRight
                  text: String((modelData && modelData.name) || "")
                  color: root.fg
                  font.family: Style.font.family
                  font.pixelSize: Math.max(9, Style.font.caption - 1)
                  font.bold: true
                  Layout.alignment: Qt.AlignVCenter
                }
              }

              Repeater {
                model: root.quarterCount
                delegate: PlainText {
                  required property int index
                  Layout.preferredWidth: Style.space(26)
                  horizontalAlignment: Text.AlignRight
                  text: index < qVals.length ? String(qVals[index]) : "-"
                  color: root.muted
                  font.family: Style.font.family
                  font.pixelSize: Math.max(9, Style.font.caption - 1)
                }
              }

              PlainText {
                Layout.preferredWidth: Style.space(30)
                horizontalAlignment: Text.AlignRight
                text: String((modelData && modelData.score) || 0)
                color: root.fg
                font.family: Style.font.family
                font.pixelSize: Style.font.caption
                font.bold: true
              }
            }
          }
        }
      }

      // Team Matchup header for side-by-side stat bars
      RowLayout {
        width: parent.width
        spacing: Style.space(6)

        TeamBadge {
          teamCode: String((root.awaySide && root.awaySide.abbr) || "")
          logoDir: root.logoDir
          logosVersion: root.logosVersion
          verifiedLogos: root.verifiedLogos
          compact: true
          Layout.alignment: Qt.AlignVCenter
        }
        PlainText {
          text: String((root.awaySide && root.awaySide.name) || "")
          color: root.fg
          font.family: Style.font.family
          font.pixelSize: Style.font.caption
          font.bold: true
          Layout.alignment: Qt.AlignVCenter
        }
        PlainText {
          visible: root.awayRecordText !== ""
          text: "(" + root.awayRecordText + ")"
          color: root.muted
          font.family: Style.font.family
          font.pixelSize: Math.max(8, Style.font.caption - 2)
          Layout.alignment: Qt.AlignVCenter
        }
        Item { Layout.fillWidth: true }
        PlainText {
          text: root.hasBoxscore ? root._t("stats.gameComparison") : root._t("stats.seasonAvg")
          color: root.muted
          font.family: Style.font.family
          font.pixelSize: Math.max(8, Style.font.caption - 2)
          font.bold: true
          Layout.alignment: Qt.AlignVCenter
        }
        Item { Layout.fillWidth: true }
        PlainText {
          text: String((root.homeSide && root.homeSide.name) || "")
          color: root.fg
          font.family: Style.font.family
          font.pixelSize: Style.font.caption
          font.bold: true
          Layout.alignment: Qt.AlignVCenter
        }
        PlainText {
          visible: root.homeRecordText !== ""
          text: "(" + root.homeRecordText + ")"
          color: root.muted
          font.family: Style.font.family
          font.pixelSize: Math.max(8, Style.font.caption - 2)
          Layout.alignment: Qt.AlignVCenter
        }
        TeamBadge {
          teamCode: String((root.homeSide && root.homeSide.abbr) || "")
          logoDir: root.logoDir
          logosVersion: root.logosVersion
          verifiedLogos: root.verifiedLogos
          compact: true
          Layout.alignment: Qt.AlignVCenter
        }
      }

      // Scrollable Team Stat comparison bars
      Flickable {
        visible: root.teamStatsList.length > 0
        width: parent.width
        height: Math.min(Style.space(226), tStatsCol.implicitHeight)
        contentWidth: width
        contentHeight: tStatsCol.implicitHeight
        clip: true
        boundsBehavior: Flickable.StopAtBounds

        Column {
          id: tStatsCol
          width: parent.width
          spacing: Style.space(5)

          Repeater {
            model: root.teamStatsList
            delegate: Column {
              required property var modelData
              readonly property string winner: Model.teamStatWinner(modelData.awayNum, modelData.homeNum, Boolean(modelData.lowerBetter))
              readonly property var share: Model.teamStatShare(modelData.awayNum, modelData.homeNum)
              readonly property bool hasBar: (Number(modelData.awayNum) || 0) > 0 || (Number(modelData.homeNum) || 0) > 0
              width: tStatsCol.width
              spacing: Style.space(2)

              RowLayout {
                width: parent.width
                spacing: Style.space(6)

                PlainText {
                  Layout.preferredWidth: Style.space(128)
                  text: String(modelData.awayDisplay || "-")
                  color: winner === "away" ? root.accent : (winner === "tie" ? root.fg : root.muted)
                  font.family: Style.font.family
                  font.pixelSize: Math.max(9, Style.font.caption - 1)
                  font.bold: winner === "away"
                }

                PlainText {
                  Layout.fillWidth: true
                  horizontalAlignment: Text.AlignHCenter
                  text: String(modelData.label || "")
                  color: root.muted
                  font.family: Style.font.family
                  font.pixelSize: Math.max(8, Style.font.caption - 2)
                  font.bold: true
                }

                PlainText {
                  Layout.preferredWidth: Style.space(128)
                  horizontalAlignment: Text.AlignRight
                  text: String(modelData.homeDisplay || "-")
                  color: winner === "home" ? root.accent : (winner === "tie" ? root.fg : root.muted)
                  font.family: Style.font.family
                  font.pixelSize: Math.max(9, Style.font.caption - 1)
                  font.bold: winner === "home"
                }
              }

              // Split proportional comparison bar
              Item {
                visible: hasBar
                width: parent.width
                height: Style.space(4)

                Rectangle {
                  anchors.left: parent.left
                  anchors.top: parent.top
                  anchors.bottom: parent.bottom
                  width: Math.max(4, Math.floor((parent.width - 2) * share.awayPct))
                  radius: 2
                  color: winner === "away"
                    ? root.accent
                    : Qt.rgba(root.fg.r, root.fg.g, root.fg.b, 0.16)
                }

                Rectangle {
                  anchors.right: parent.right
                  anchors.top: parent.top
                  anchors.bottom: parent.bottom
                  width: Math.max(4, Math.floor((parent.width - 2) * share.homePct))
                  radius: 2
                  color: winner === "home"
                    ? root.accent
                    : Qt.rgba(root.fg.r, root.fg.g, root.fg.b, 0.16)
                }
              }
            }
          }
        }
      }
    }
  }
}
