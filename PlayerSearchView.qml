import QtQuick
import QtQuick.Layouts
import qs.Commons
import qs.Commons as Commons
import qs.Ui
import "NbaModel.js" as Model

// In-panel NBA Player Search & Season Averages lookup view (Season, Last Season, Career).
// Clicking the selected player card opens the full Player Detail page (with Last 10 Games & Basketball-Reference).
Item {
  id: root

  required property var strings
  property bool active: false
  property string searchQuery: ""
  property var searchResults: []
  property bool searching: false
  property bool dropdownOpen: false
  property var selectedPlayer: null
  property bool loadingPlayer: false
  property string playerError: ""
  property var topPlayers: []
  property string topPlayersSource: ""
  property bool loadingTopPlayers: false
  property bool topPlayersExpanded: false

  property string logoDir: ""
  property int logosVersion: 0
  property var verifiedLogos: ({})

  property color fg: "#e8edf6"
  property color muted: "#7c89a1"
  property color accent: "#22d3ee"
  property color okCol: "#34d399"
  property color warnCol: "#fbbf24"
  property color critCol: "#f87171"
  property color cardBg: Qt.rgba(1, 1, 1, 0.04)
  property color cardBorder: Qt.rgba(1, 1, 1, 0.11)

  signal searchRequested(string query)
  signal searchCleared()
  signal dropdownClosed()
  signal playerRequested(string athleteId, bool force)
  signal playerDetailRequested()
  signal topPlayersRefreshRequested()
  signal topPlayersExpandToggled()

  readonly property bool searchFocused: searchInput.activeFocus
  readonly property var resArr: Model.toArray(searchResults)
  readonly property var topArr: Model.toArray(topPlayers)
  readonly property bool canExpandTop: topArr.length > 5
  readonly property bool showExpandedTop: topPlayersExpanded && canExpandTop
  readonly property var visibleTopArr: showExpandedTop ? topArr.slice(0, 20) : topArr.slice(0, 5)

  property int highlightedIndex: 0
  property bool suppressDebounce: false

  implicitHeight: bodyCol.implicitHeight

  function _t(key) {
    return root.strings ? root.strings.t(key) : ""
  }

  function _radius() {
    var cr = Style.cornerRadius
    if (cr <= 0) return Style.space(4)
    return Math.min(cr, Style.space(8))
  }

  function focusSearch(selectAllText) {
    searchInput.forceActiveFocus()
    if (selectAllText && searchInput.text.length > 0) searchInput.selectAll()
  }

  function pickPlayer(item) {
    if (!item || !item.id) return
    searchDebounce.stop()
    root.suppressDebounce = true
    searchInput.text = String(item.name || "")
    root.suppressDebounce = false
    root.playerRequested(String(item.id), false)
  }

  function clearSearch() {
    searchDebounce.stop()
    root.suppressDebounce = true
    searchInput.text = ""
    root.suppressDebounce = false
    root.highlightedIndex = 0
    root.searchCleared()
    searchInput.forceActiveFocus()
  }

  function submitSearch(event) {
    if (root.dropdownOpen && root.resArr.length > 0) {
      var idx = Math.max(0, Math.min(root.resArr.length - 1, root.highlightedIndex))
      root.pickPlayer(root.resArr[idx])
      event.accepted = true
      return
    }
    var q = searchInput.text.trim()
    if (q.length >= 2) {
      searchDebounce.stop()
      root.searchRequested(q)
      event.accepted = true
    }
  }

  onActiveChanged: {
    if (active) focusTimer.restart()
  }

  onSearchResultsChanged: highlightedIndex = 0

  onSearchQueryChanged: {
    if (searchInput.text !== searchQuery && !searchInput.activeFocus) {
      suppressDebounce = true
      searchInput.text = searchQuery
      suppressDebounce = false
    }
  }

  Timer {
    id: focusTimer
    interval: 35
    repeat: false
    onTriggered: if (root.active) root.focusSearch(true)
  }

  Timer {
    id: searchDebounce
    interval: 220
    repeat: false
    onTriggered: {
      var q = searchInput.text.trim()
      if (q.length >= 2) root.searchRequested(q)
      else root.searchCleared()
    }
  }

  Column {
    id: bodyCol
    width: parent.width
    spacing: Style.space(8)

    // ==================== SEARCH BAR ====================
    Rectangle {
      width: parent.width
      implicitHeight: Style.space(34)
      radius: root._radius()
      color: Qt.rgba(root.fg.r, root.fg.g, root.fg.b, searchInput.activeFocus ? 0.08 : 0.05)
      border.width: searchInput.activeFocus ? Math.max(1, Style.spacing.hairline * 1.5) : Style.spacing.hairline
      border.color: searchInput.activeFocus
        ? Qt.rgba(root.accent.r, root.accent.g, root.accent.b, 0.72)
        : root.cardBorder

      RowLayout {
        anchors.fill: parent
        anchors.leftMargin: Style.space(9)
        anchors.rightMargin: Style.space(7)
        spacing: Style.space(7)

        PlainText {
          text: "󰍉"
          color: (searchInput.activeFocus || root.searching) ? root.accent : root.muted
          font.family: Style.font.family
          font.pixelSize: Style.font.body
        }

        Item {
          Layout.fillWidth: true
          Layout.fillHeight: true

          PlainText {
            anchors.verticalCenter: parent.verticalCenter
            anchors.left: parent.left
            anchors.right: parent.right
            visible: searchInput.text.length === 0
            text: root._t("players.placeholder")
            color: Qt.rgba(root.muted.r, root.muted.g, root.muted.b, 0.80)
            font.family: Style.font.family
            font.pixelSize: Style.font.bodySmall
            elide: Text.ElideRight
          }

          TextInput {
            id: searchInput
            anchors.fill: parent
            verticalAlignment: TextInput.AlignVCenter
            color: root.fg
            selectionColor: Qt.rgba(root.accent.r, root.accent.g, root.accent.b, 0.35)
            selectedTextColor: root.fg
            font.family: Style.font.family
            font.pixelSize: Style.font.bodySmall
            selectByMouse: true
            maximumLength: 48
            clip: true

            onTextEdited: {
              if (root.suppressDebounce) return
              var q = text.trim()
              if (q.length >= 2) searchDebounce.restart()
              else {
                searchDebounce.stop()
                root.searchCleared()
              }
            }

            Keys.onDownPressed: function(event) {
              if (root.dropdownOpen && root.resArr.length > 0) {
                root.highlightedIndex = (root.highlightedIndex + 1) % root.resArr.length
                event.accepted = true
              }
            }

            Keys.onUpPressed: function(event) {
              if (root.dropdownOpen && root.resArr.length > 0) {
                root.highlightedIndex = (root.highlightedIndex - 1 + root.resArr.length) % root.resArr.length
                event.accepted = true
              }
            }

            Keys.onReturnPressed: function(event) { root.submitSearch(event) }
            Keys.onEnterPressed: function(event) { root.submitSearch(event) }

            Keys.onEscapePressed: function(event) {
              if (root.dropdownOpen) {
                root.dropdownClosed()
                event.accepted = true
              } else if (text.length > 0) {
                root.clearSearch()
                event.accepted = true
              }
            }
          }
        }

        PlainText {
          visible: root.searching
          text: root._t("players.searching")
          color: root.accent
          font.family: Style.font.family
          font.pixelSize: Math.max(9, Style.font.caption - 1)
        }

        Rectangle {
          visible: searchInput.text.length > 0
          implicitWidth: Style.space(20)
          implicitHeight: Style.space(20)
          radius: Style.space(4)
          color: clearMouse.containsMouse ? Qt.rgba(root.fg.r, root.fg.g, root.fg.b, 0.12) : "transparent"

          PlainText {
            anchors.centerIn: parent
            text: "󰅖"
            color: clearMouse.containsMouse ? root.fg : root.muted
            font.family: Style.font.family
            font.pixelSize: Style.font.caption
          }

          MouseArea {
            id: clearMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: root.clearSearch()
          }
        }
      }
    }

    // Error Banner
    Rectangle {
      visible: root.playerError.length > 0
      width: parent.width
      radius: root._radius()
      color: Qt.rgba(root.critCol.r, root.critCol.g, root.critCol.b, 0.14)
      border.width: Style.spacing.hairline
      border.color: Qt.rgba(root.critCol.r, root.critCol.g, root.critCol.b, 0.45)
      implicitHeight: pErrTxt.implicitHeight + Style.space(12)

      PlainText {
        id: pErrTxt
        anchors.fill: parent
        anchors.margins: Style.space(6)
        text: root.playerError
        color: root.critCol
        font.family: Style.font.family
        font.pixelSize: Style.font.caption
        wrapMode: Text.WordWrap
      }
    }

    // ==================== LIVE AUTOCOMPLETE DROPDOWN ====================
    Rectangle {
      visible: root.dropdownOpen
      width: parent.width
      radius: root._radius()
      color: root.cardBg
      border.width: Style.spacing.hairline
      border.color: root.cardBorder
      implicitHeight: dropCol.implicitHeight + Style.space(8)

      Column {
        id: dropCol
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.margins: Style.space(4)
        spacing: Style.space(2)

        PlainText {
          visible: root.searching && root.resArr.length === 0
          width: parent.width
          padding: Style.space(8)
          horizontalAlignment: Text.AlignHCenter
          text: root._t("players.searching")
          color: root.muted
          font.family: Style.font.family
          font.pixelSize: Style.font.caption
        }

        PlainText {
          visible: !root.searching && root.resArr.length === 0
          width: parent.width
          padding: Style.space(8)
          horizontalAlignment: Text.AlignHCenter
          text: root._t("players.noResults")
          color: root.muted
          font.family: Style.font.family
          font.pixelSize: Style.font.caption
        }

        Repeater {
          model: root.resArr.slice(0, 6)

          delegate: Rectangle {
            id: pRow
            required property var modelData
            required property int index
            readonly property bool isCur: index === root.highlightedIndex || pRowMouse.containsMouse

            width: dropCol.width
            implicitHeight: Style.space(34)
            radius: Style.space(4)
            color: isCur ? Qt.rgba(root.accent.r, root.accent.g, root.accent.b, 0.14) : "transparent"
            border.width: index === root.highlightedIndex ? Style.spacing.hairline : 0
            border.color: Qt.rgba(root.accent.r, root.accent.g, root.accent.b, 0.45)

            MouseArea {
              id: pRowMouse
              anchors.fill: parent
              hoverEnabled: true
              cursorShape: Qt.PointingHandCursor
              onEntered: root.highlightedIndex = pRow.index
              onClicked: root.pickPlayer(pRow.modelData)
            }

            RowLayout {
              anchors.fill: parent
              anchors.leftMargin: Style.space(8)
              anchors.rightMargin: Style.space(8)
              spacing: Style.space(8)

              TeamBadge {
                teamCode: String(pRow.modelData.team || "NBA")
                logoDir: root.logoDir
                logosVersion: root.logosVersion
                verifiedLogos: root.verifiedLogos
                compact: true
                Layout.alignment: Qt.AlignVCenter
              }

              PlainText {
                Layout.fillWidth: true
                text: String(pRow.modelData.name || "")
                color: root.fg
                font.family: Style.font.family
                font.pixelSize: Style.font.bodySmall
                font.bold: true
                elide: Text.ElideRight
              }

              PlainText {
                visible: Boolean(pRow.modelData.jersey || pRow.modelData.pos || pRow.modelData.team)
                text: {
                  var parts = []
                  if (pRow.modelData.team) parts.push(String(pRow.modelData.team))
                  if (pRow.modelData.pos) parts.push(String(pRow.modelData.pos))
                  if (pRow.modelData.jersey) parts.push("#" + String(pRow.modelData.jersey))
                  return parts.join(" · ")
                }
                color: root.muted
                font.family: Style.font.family
                font.pixelSize: Math.max(9, Style.font.caption - 1)
              }
            }
          }
        }
      }
    }

    // ==================== LOADING PLAYER STATE ====================
    Rectangle {
      visible: root.loadingPlayer && !root.dropdownOpen
      width: parent.width
      implicitHeight: Style.space(44)
      radius: root._radius()
      color: root.cardBg
      border.width: Style.spacing.hairline
      border.color: Qt.rgba(root.accent.r, root.accent.g, root.accent.b, 0.35)

      PlainText {
        anchors.centerIn: parent
        text: root._t("players.loading")
        color: root.fg
        font.family: Style.font.family
        font.pixelSize: Style.font.caption
        font.bold: true
      }
    }

    // ==================== SELECTED PLAYER SEASON AVERAGES CARD ====================
    Rectangle {
      id: pCard
      visible: Boolean(root.selectedPlayer) && !root.dropdownOpen
      width: parent.width
      radius: root._radius()
      color: pCardMouse.containsMouse
        ? Qt.rgba(root.accent.r, root.accent.g, root.accent.b, 0.08)
        : root.cardBg
      border.width: Style.spacing.hairline
      border.color: pCardMouse.containsMouse
        ? Qt.rgba(root.accent.r, root.accent.g, root.accent.b, 0.55)
        : root.cardBorder
      implicitHeight: pCardCol.implicitHeight + Style.space(20)

      readonly property var pl: root.selectedPlayer || ({})
      readonly property var seas: (pl && pl.season && pl.season.gp) ? pl.season : null
      readonly property var lastSeas: (pl && pl.lastSeason && pl.lastSeason.gp) ? pl.lastSeason : null
      readonly property var car: (pl && pl.career && pl.career.gp) ? pl.career : null
      readonly property var primaryStats: seas || lastSeas || car || ({})

      MouseArea {
        id: pCardMouse
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: root.playerDetailRequested()
      }

      Column {
        id: pCardCol
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.margins: Style.space(10)
        spacing: Style.space(10)

        // Player Identity Header + "Last 10 Games ›" detail affordance + Refresh
        RowLayout {
          width: parent.width
          spacing: Style.space(9)

          TeamBadge {
            teamCode: String(pCard.pl.team || "NBA")
            logoDir: root.logoDir
            logosVersion: root.logosVersion
            verifiedLogos: root.verifiedLogos
            compact: false
            Layout.alignment: Qt.AlignVCenter
          }

          Column {
            Layout.fillWidth: true
            spacing: Style.space(2)

            PlainText {
              width: parent.width
              elide: Text.ElideRight
              text: String(pCard.pl.name || "")
              color: pCardMouse.containsMouse ? root.accent : root.fg
              font.family: Style.font.family
              font.pixelSize: Style.font.body + 3
              font.bold: true
            }

            PlainText {
              width: parent.width
              elide: Text.ElideRight
              text: {
                var bits = []
                if (pCard.pl.teamName) bits.push(String(pCard.pl.teamName))
                else if (pCard.pl.team) bits.push(String(pCard.pl.team))
                if (pCard.pl.jersey) bits.push("#" + String(pCard.pl.jersey))
                if (pCard.pl.pos) bits.push(String(pCard.pl.pos))
                if (pCard.pl.height) bits.push(String(pCard.pl.height))
                if (pCard.pl.weight) bits.push(String(pCard.pl.weight))
                if (Number(pCard.pl.age) > 0) bits.push(root._t("players.age").arg(pCard.pl.age))
                return bits.join(" · ")
              }
              color: root.muted
              font.family: Style.font.family
              font.pixelSize: Style.font.caption
            }
          }

          Rectangle {
            radius: Math.max(2, root._radius() - 2)
            color: pCardMouse.containsMouse
              ? Qt.rgba(root.accent.r, root.accent.g, root.accent.b, 0.22)
              : Qt.rgba(root.accent.r, root.accent.g, root.accent.b, 0.11)
            border.width: Style.spacing.hairline
            border.color: pCardMouse.containsMouse
              ? root.accent
              : Qt.rgba(root.accent.r, root.accent.g, root.accent.b, 0.42)
            implicitWidth: detailPillRow.implicitWidth + Style.space(12)
            implicitHeight: Style.space(24)
            Layout.alignment: Qt.AlignVCenter

            Row {
              id: detailPillRow
              anchors.centerIn: parent
              spacing: Style.space(4)

              PlainText {
                text: root._t("players.viewDetails")
                color: pCardMouse.containsMouse ? root.fg : root.accent
                font.family: Style.font.family
                font.pixelSize: Math.max(9, Style.font.caption - 1)
                font.bold: true
                anchors.verticalCenter: parent.verticalCenter
              }

              PlainText {
                text: Commons.I18n.rightToLeft ? "󰅁" : "󰅂"
                color: root.accent
                font.family: Style.font.family
                font.pixelSize: Style.font.caption
                anchors.verticalCenter: parent.verticalCenter
              }
            }
          }

          Button {
            z: 6
            text: ""
            iconText: "󰑐"
            iconSize: Style.font.caption
            bordered: true
            horizontalPadding: Style.space(5)
            verticalPadding: Style.space(3)
            tooltipText: Model.neutralizeMarkup(root._t("action.refresh"))
            foreground: root.loadingPlayer ? root.accent : root.muted
            accent: root.accent
            onClicked: if (pCard.pl.id) root.playerRequested(String(pCard.pl.id), true)
          }
        }

        // 6 Headline Per-Game Averages Tiles (MPG prominently first!)
        RowLayout {
          width: parent.width
          spacing: Style.space(6)

          Repeater {
            model: [
              { label: root._t("players.colMpg"), val: String(pCard.primaryStats.min || "-"), hi: true },
              { label: root._t("players.colPpg"), val: String(pCard.primaryStats.pts || "-"), hi: false },
              { label: root._t("players.colRpg"), val: String(pCard.primaryStats.reb || "-"), hi: false },
              { label: root._t("players.colApg"), val: String(pCard.primaryStats.ast || "-"), hi: false },
              { label: root._t("players.colSpg"), val: String(pCard.primaryStats.stl || "-"), hi: false },
              { label: root._t("players.colBpg"), val: String(pCard.primaryStats.blk || "-"), hi: false }
            ]

            delegate: Rectangle {
              required property var modelData
              Layout.fillWidth: true
              Layout.preferredWidth: 1
              implicitHeight: Style.space(48)
              radius: Style.space(5)
              color: modelData.hi
                ? Qt.rgba(root.accent.r, root.accent.g, root.accent.b, 0.12)
                : Qt.rgba(root.fg.r, root.fg.g, root.fg.b, 0.045)
              border.width: Style.spacing.hairline
              border.color: modelData.hi
                ? Qt.rgba(root.accent.r, root.accent.g, root.accent.b, 0.45)
                : root.cardBorder

              Column {
                anchors.centerIn: parent
                spacing: Style.space(1)

                PlainText {
                  anchors.horizontalCenter: parent.horizontalCenter
                  text: modelData.val
                  color: modelData.hi ? root.accent : root.fg
                  font.family: Style.font.family
                  font.pixelSize: Style.font.body + 3
                  font.bold: true
                }

                PlainText {
                  anchors.horizontalCenter: parent.horizontalCenter
                  text: modelData.label
                  color: root.muted
                  font.family: Style.font.family
                  font.pixelSize: Math.max(8, Style.font.caption - 2)
                  font.bold: true
                }
              }
            }
          }
        }

        // Full Season, Last Season & Career Per-Game Averages Table
        Rectangle {
          visible: Boolean(pCard.seas || pCard.lastSeas || pCard.car)
          width: parent.width
          radius: Style.space(5)
          color: Qt.rgba(root.fg.r, root.fg.g, root.fg.b, 0.03)
          border.width: Style.spacing.hairline
          border.color: root.cardBorder
          implicitHeight: splitTbl.implicitHeight + Style.space(12)

          Column {
            id: splitTbl
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: Style.space(6)
            spacing: Style.space(4)

            // Column headers
            RowLayout {
              width: parent.width
              spacing: Style.space(2)

              PlainText { Layout.preferredWidth: Style.space(114); text: root._t("players.colSplit"); color: root.muted; font.family: Style.font.family; font.pixelSize: Math.max(8, Style.font.caption - 2); font.bold: true }
              PlainText { Layout.fillWidth: true; Layout.preferredWidth: 1; horizontalAlignment: Text.AlignRight; text: "GP"; color: root.muted; font.family: Style.font.family; font.pixelSize: Math.max(8, Style.font.caption - 2); font.bold: true }
              PlainText { Layout.fillWidth: true; Layout.preferredWidth: 1; horizontalAlignment: Text.AlignRight; text: "MIN"; color: root.accent; font.family: Style.font.family; font.pixelSize: Math.max(8, Style.font.caption - 2); font.bold: true }
              PlainText { Layout.fillWidth: true; Layout.preferredWidth: 1; horizontalAlignment: Text.AlignRight; text: "PTS"; color: root.muted; font.family: Style.font.family; font.pixelSize: Math.max(8, Style.font.caption - 2); font.bold: true }
              PlainText { Layout.fillWidth: true; Layout.preferredWidth: 1; horizontalAlignment: Text.AlignRight; text: "REB"; color: root.muted; font.family: Style.font.family; font.pixelSize: Math.max(8, Style.font.caption - 2); font.bold: true }
              PlainText { Layout.fillWidth: true; Layout.preferredWidth: 1; horizontalAlignment: Text.AlignRight; text: "AST"; color: root.muted; font.family: Style.font.family; font.pixelSize: Math.max(8, Style.font.caption - 2); font.bold: true }
              PlainText { Layout.fillWidth: true; Layout.preferredWidth: 1; horizontalAlignment: Text.AlignRight; text: "STL"; color: root.muted; font.family: Style.font.family; font.pixelSize: Math.max(8, Style.font.caption - 2); font.bold: true }
              PlainText { Layout.fillWidth: true; Layout.preferredWidth: 1; horizontalAlignment: Text.AlignRight; text: "BLK"; color: root.muted; font.family: Style.font.family; font.pixelSize: Math.max(8, Style.font.caption - 2); font.bold: true }
              PlainText { Layout.fillWidth: true; Layout.preferredWidth: 1; horizontalAlignment: Text.AlignRight; text: "TO"; color: root.muted; font.family: Style.font.family; font.pixelSize: Math.max(8, Style.font.caption - 2); font.bold: true }
              PlainText { Layout.fillWidth: true; Layout.preferredWidth: 1; horizontalAlignment: Text.AlignRight; text: "FG%"; color: root.muted; font.family: Style.font.family; font.pixelSize: Math.max(8, Style.font.caption - 2); font.bold: true }
              PlainText { Layout.fillWidth: true; Layout.preferredWidth: 1; horizontalAlignment: Text.AlignRight; text: "3P%"; color: root.muted; font.family: Style.font.family; font.pixelSize: Math.max(8, Style.font.caption - 2); font.bold: true }
              PlainText { Layout.fillWidth: true; Layout.preferredWidth: 1; horizontalAlignment: Text.AlignRight; text: "FT%"; color: root.muted; font.family: Style.font.family; font.pixelSize: Math.max(8, Style.font.caption - 2); font.bold: true }
            }

            Rectangle { width: parent.width; height: Style.spacing.hairline; color: root.cardBorder }

            Repeater {
              model: {
                var rows = []
                if (pCard.seas) rows.push({ name: root._t("players.seasonSplit"), yearTag: Model.shortSeasonTag(pCard.seas.season), data: pCard.seas, tier: "primary" })
                if (pCard.lastSeas) rows.push({ name: root._t("players.lastSeasonSplit"), yearTag: Model.shortSeasonTag(pCard.lastSeas.season), data: pCard.lastSeas, tier: pCard.seas ? "secondary" : "primary" })
                if (pCard.car) rows.push({ name: root._t("players.careerSplit"), yearTag: "", data: pCard.car, tier: (!pCard.seas && !pCard.lastSeas) ? "primary" : "muted" })
                return rows
              }

              delegate: RowLayout {
                required property var modelData
                readonly property var d: modelData.data
                readonly property bool isPrimary: modelData.tier === "primary"
                readonly property bool isSecondary: modelData.tier === "secondary"
                readonly property color rowCol: isPrimary ? root.fg : (isSecondary ? Qt.rgba(root.fg.r, root.fg.g, root.fg.b, 0.86) : root.muted)
                width: splitTbl.width
                spacing: Style.space(2)

                Row {
                  Layout.preferredWidth: Style.space(114)
                  spacing: Style.space(4)
                  clip: true

                  PlainText {
                    text: modelData.name
                    color: isPrimary ? root.accent : (isSecondary ? root.fg : root.muted)
                    font.family: Style.font.family
                    font.pixelSize: Style.font.caption
                    font.bold: isPrimary
                    anchors.verticalCenter: parent.verticalCenter
                  }
                  PlainText {
                    visible: Boolean(modelData.yearTag)
                    text: modelData.yearTag
                    color: Qt.rgba(root.muted.r, root.muted.g, root.muted.b, 0.85)
                    font.family: Style.font.family
                    font.pixelSize: Math.max(8, Style.font.caption - 2)
                    anchors.verticalCenter: parent.verticalCenter
                  }
                }
                PlainText { Layout.fillWidth: true; Layout.preferredWidth: 1; horizontalAlignment: Text.AlignRight; text: String(d.gp || "-"); color: rowCol; font.family: Style.font.family; font.pixelSize: Style.font.caption }
                PlainText { Layout.fillWidth: true; Layout.preferredWidth: 1; horizontalAlignment: Text.AlignRight; text: String(d.min || "-"); color: isPrimary ? root.accent : rowCol; font.family: Style.font.family; font.pixelSize: Style.font.caption; font.bold: isPrimary }
                PlainText { Layout.fillWidth: true; Layout.preferredWidth: 1; horizontalAlignment: Text.AlignRight; text: String(d.pts || "-"); color: rowCol; font.family: Style.font.family; font.pixelSize: Style.font.caption; font.bold: isPrimary }
                PlainText { Layout.fillWidth: true; Layout.preferredWidth: 1; horizontalAlignment: Text.AlignRight; text: String(d.reb || "-"); color: rowCol; font.family: Style.font.family; font.pixelSize: Style.font.caption }
                PlainText { Layout.fillWidth: true; Layout.preferredWidth: 1; horizontalAlignment: Text.AlignRight; text: String(d.ast || "-"); color: rowCol; font.family: Style.font.family; font.pixelSize: Style.font.caption }
                PlainText { Layout.fillWidth: true; Layout.preferredWidth: 1; horizontalAlignment: Text.AlignRight; text: String(d.stl || "-"); color: rowCol; font.family: Style.font.family; font.pixelSize: Style.font.caption }
                PlainText { Layout.fillWidth: true; Layout.preferredWidth: 1; horizontalAlignment: Text.AlignRight; text: String(d.blk || "-"); color: rowCol; font.family: Style.font.family; font.pixelSize: Style.font.caption }
                PlainText { Layout.fillWidth: true; Layout.preferredWidth: 1; horizontalAlignment: Text.AlignRight; text: String(d.to || "-"); color: rowCol; font.family: Style.font.family; font.pixelSize: Style.font.caption }
                PlainText { Layout.fillWidth: true; Layout.preferredWidth: 1; horizontalAlignment: Text.AlignRight; text: String(d.fgPct || "-"); color: rowCol; font.family: Style.font.family; font.pixelSize: Style.font.caption }
                PlainText { Layout.fillWidth: true; Layout.preferredWidth: 1; horizontalAlignment: Text.AlignRight; text: String(d.tpPct || "-"); color: rowCol; font.family: Style.font.family; font.pixelSize: Style.font.caption }
                PlainText { Layout.fillWidth: true; Layout.preferredWidth: 1; horizontalAlignment: Text.AlignRight; text: String(d.ftPct || "-"); color: rowCol; font.family: Style.font.family; font.pixelSize: Style.font.caption }
              }
            }
          }
        }
      }
    }

    // ==================== EMPTY WELCOME STATE ====================
    Rectangle {
      visible: !root.selectedPlayer && !root.dropdownOpen && !root.loadingPlayer && !root.showExpandedTop
      width: parent.width
      radius: root._radius()
      color: root.cardBg
      border.width: Style.spacing.hairline
      border.color: root.cardBorder
      implicitHeight: pEmptyCol.implicitHeight + Style.space(26)

      Column {
        id: pEmptyCol
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        anchors.margins: Style.space(14)
        spacing: Style.space(5)

        PlainText {
          width: parent.width
          horizontalAlignment: Text.AlignHCenter
          text: root._t("players.emptyTitle")
          color: root.fg
          font.family: Style.font.family
          font.pixelSize: Style.font.bodySmall
          font.bold: true
        }

        PlainText {
          width: parent.width
          horizontalAlignment: Text.AlignHCenter
          wrapMode: Text.WordWrap
          text: root._t("players.emptySub")
          color: root.muted
          font.family: Style.font.family
          font.pixelSize: Style.font.caption
        }
      }
    }

    // ==================== TOP 5 / TOP 20 NBA PLAYERS STRIP (YAHOO FANTASY SEASON AVG) ====================
    Column {
      visible: !root.dropdownOpen && (root.topArr.length > 0 || root.loadingTopPlayers)
      width: parent.width
      spacing: Style.space(5)

      RowLayout {
        width: parent.width
        spacing: Style.space(6)

        PlainText {
          text: "󰔸"
          color: root.accent
          font.family: Style.font.family
          font.pixelSize: Style.font.caption
        }

        PlainText {
          text: root.showExpandedTop ? root._t("players.topPlayers20") : root._t("players.topPlayers")
          color: root.muted
          font.family: Style.font.family
          font.pixelSize: Math.max(9, Style.font.caption - 1)
          font.bold: true
        }

        Rectangle {
          visible: root.topPlayersSource === "yahoo_fantasy"
          radius: Style.space(3)
          color: Qt.rgba(root.accent.r, root.accent.g, root.accent.b, 0.11)
          border.width: Style.spacing.hairline
          border.color: Qt.rgba(root.accent.r, root.accent.g, root.accent.b, 0.34)
          implicitWidth: srcLbl.implicitWidth + Style.space(10)
          implicitHeight: Style.space(16)
          Layout.alignment: Qt.AlignVCenter

          PlainText {
            id: srcLbl
            anchors.centerIn: parent
            text: root._t("players.yahooRankSource")
            color: root.accent
            font.family: Style.font.family
            font.pixelSize: Math.max(7, Style.font.caption - 3)
            font.bold: true
          }
        }

        Item { Layout.fillWidth: true }

        // Expand Top 5 <-> Top 20 toggle button
        Rectangle {
          visible: root.canExpandTop
          radius: Style.space(3)
          color: root.showExpandedTop
            ? Qt.rgba(root.accent.r, root.accent.g, root.accent.b, expMouse.containsMouse ? 0.24 : 0.16)
            : (expMouse.containsMouse ? Qt.rgba(root.accent.r, root.accent.g, root.accent.b, 0.14) : Qt.rgba(root.fg.r, root.fg.g, root.fg.b, 0.05))
          border.width: Style.spacing.hairline
          border.color: (root.showExpandedTop || expMouse.containsMouse)
            ? Qt.rgba(root.accent.r, root.accent.g, root.accent.b, 0.55)
            : root.cardBorder
          implicitWidth: expRow.implicitWidth + Style.space(10)
          implicitHeight: Style.space(19)
          Layout.alignment: Qt.AlignVCenter

          Row {
            id: expRow
            anchors.centerIn: parent
            spacing: Style.space(4)

            PlainText {
              text: root.showExpandedTop ? root._t("players.collapseTop5") : root._t("players.expandTop20")
              color: (root.showExpandedTop || expMouse.containsMouse) ? root.accent : root.fg
              font.family: Style.font.family
              font.pixelSize: Math.max(8, Style.font.caption - 2)
              font.bold: true
              anchors.verticalCenter: parent.verticalCenter
            }

            PlainText {
              text: root.showExpandedTop ? "▴" : "▾"
              color: (root.showExpandedTop || expMouse.containsMouse) ? root.accent : root.muted
              font.family: Style.font.family
              font.pixelSize: Math.max(8, Style.font.caption - 2)
              anchors.verticalCenter: parent.verticalCenter
            }
          }

          MouseArea {
            id: expMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: root.topPlayersExpandToggled()
          }
        }

        Rectangle {
          radius: Style.space(3)
          color: topRefMouse.containsMouse ? Qt.rgba(root.accent.r, root.accent.g, root.accent.b, 0.14) : "transparent"
          implicitWidth: Style.space(20)
          implicitHeight: Style.space(19)

          PlainText {
            anchors.centerIn: parent
            text: "󰑐"
            color: (root.loadingTopPlayers || topRefMouse.containsMouse) ? root.accent : root.muted
            font.family: Style.font.family
            font.pixelSize: Math.max(9, Style.font.caption - 1)
          }

          MouseArea {
            id: topRefMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: root.topPlayersRefreshRequested()
          }
        }
      }

      Rectangle {
        visible: root.loadingTopPlayers && root.topArr.length === 0
        width: parent.width
        implicitHeight: Style.space(36)
        radius: Style.space(4)
        color: root.cardBg
        border.width: Style.spacing.hairline
        border.color: root.cardBorder

        PlainText {
          anchors.centerIn: parent
          text: root._t("players.loadingTopPlayers")
          color: root.muted
          font.family: Style.font.family
          font.pixelSize: Style.font.caption
        }
      }

      // Table Header + Scrollable Rows for Top 5 / Top 20
      Rectangle {
        visible: root.visibleTopArr.length > 0
        width: parent.width
        radius: root._radius()
        color: root.cardBg
        border.width: Style.spacing.hairline
        border.color: root.cardBorder
        implicitHeight: topTblWrap.implicitHeight + Style.space(10)

        Column {
          id: topTblWrap
          anchors.left: parent.left
          anchors.right: parent.right
          anchors.top: parent.top
          anchors.margins: Style.space(5)
          spacing: Style.space(3)

          // Column Headers
          Rectangle {
            width: parent.width
            implicitHeight: Style.space(20)
            radius: Style.space(3)
            color: Qt.rgba(root.fg.r, root.fg.g, root.fg.b, 0.06)

            RowLayout {
              anchors.fill: parent
              anchors.leftMargin: Style.space(6)
              anchors.rightMargin: Style.space(6)
              spacing: Style.space(3)

              PlainText { Layout.preferredWidth: Style.space(24); horizontalAlignment: Text.AlignHCenter; text: "#"; color: root.muted; font.family: Style.font.family; font.pixelSize: Math.max(8, Style.font.caption - 2); font.bold: true }
              PlainText { Layout.fillWidth: true; text: root._t("stats.colPlayer"); color: root.muted; font.family: Style.font.family; font.pixelSize: Math.max(8, Style.font.caption - 2); font.bold: true }
              PlainText { Layout.preferredWidth: Style.space(30); horizontalAlignment: Text.AlignRight; text: "MIN"; color: root.accent; font.family: Style.font.family; font.pixelSize: Math.max(8, Style.font.caption - 2); font.bold: true }
              PlainText { Layout.preferredWidth: Style.space(30); horizontalAlignment: Text.AlignRight; text: "PTS"; color: root.fg; font.family: Style.font.family; font.pixelSize: Math.max(8, Style.font.caption - 2); font.bold: true }
              PlainText { Layout.preferredWidth: Style.space(28); horizontalAlignment: Text.AlignRight; text: "REB"; color: root.muted; font.family: Style.font.family; font.pixelSize: Math.max(8, Style.font.caption - 2); font.bold: true }
              PlainText { Layout.preferredWidth: Style.space(28); horizontalAlignment: Text.AlignRight; text: "AST"; color: root.muted; font.family: Style.font.family; font.pixelSize: Math.max(8, Style.font.caption - 2); font.bold: true }
              PlainText { Layout.preferredWidth: Style.space(24); horizontalAlignment: Text.AlignRight; text: "STL"; color: root.muted; font.family: Style.font.family; font.pixelSize: Math.max(8, Style.font.caption - 2); font.bold: true }
              PlainText { Layout.preferredWidth: Style.space(24); horizontalAlignment: Text.AlignRight; text: "BLK"; color: root.muted; font.family: Style.font.family; font.pixelSize: Math.max(8, Style.font.caption - 2); font.bold: true }
              PlainText { Layout.preferredWidth: Style.space(24); horizontalAlignment: Text.AlignRight; text: "TO"; color: root.muted; font.family: Style.font.family; font.pixelSize: Math.max(8, Style.font.caption - 2); font.bold: true }
              PlainText { Layout.preferredWidth: Style.space(33); horizontalAlignment: Text.AlignRight; text: "FG%"; color: root.muted; font.family: Style.font.family; font.pixelSize: Math.max(8, Style.font.caption - 2); font.bold: true }
              PlainText { Layout.preferredWidth: Style.space(33); horizontalAlignment: Text.AlignRight; text: "3P%"; color: root.muted; font.family: Style.font.family; font.pixelSize: Math.max(8, Style.font.caption - 2); font.bold: true }
              PlainText { Layout.preferredWidth: Style.space(33); horizontalAlignment: Text.AlignRight; text: "FT%"; color: root.muted; font.family: Style.font.family; font.pixelSize: Math.max(8, Style.font.caption - 2); font.bold: true }
            }
          }

          Flickable {
            width: parent.width
            height: root.showExpandedTop
              ? Math.min(root.selectedPlayer ? Style.space(204) : Style.space(402), topListCol.implicitHeight)
              : topListCol.implicitHeight
            contentWidth: width
            contentHeight: topListCol.implicitHeight
            clip: true
            interactive: root.showExpandedTop && topListCol.implicitHeight > height
            boundsBehavior: Flickable.StopAtBounds

            Column {
              id: topListCol
              width: parent.width
              spacing: 1

              Repeater {
                model: root.visibleTopArr

                delegate: Rectangle {
                  id: topRow
                  required property var modelData
                  required property int index
                  readonly property int rankNum: Number(modelData.rank) || (index + 1)
                  readonly property bool isCur: Boolean(root.selectedPlayer && modelData.id && String(root.selectedPlayer.id) === String(modelData.id))

                  width: topListCol.width
                  implicitHeight: Style.space(28)
                  radius: Style.space(3)
                  color: topMouse.containsMouse
                    ? Qt.rgba(root.accent.r, root.accent.g, root.accent.b, 0.14)
                    : (isCur
                      ? Qt.rgba(root.accent.r, root.accent.g, root.accent.b, 0.09)
                      : (index % 2 === 1 ? Qt.rgba(root.fg.r, root.fg.g, root.fg.b, 0.03) : "transparent"))
                  border.width: isCur ? Style.spacing.hairline : 0
                  border.color: Qt.rgba(root.accent.r, root.accent.g, root.accent.b, 0.48)

                  MouseArea {
                    id: topMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                      if (topRow.modelData.id) {
                        root.pickPlayer(topRow.modelData)
                      } else if (topRow.modelData.name) {
                        root.searchRequested(String(topRow.modelData.name))
                      }
                    }
                  }

                  RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: Style.space(6)
                    anchors.rightMargin: Style.space(6)
                    spacing: Style.space(3)

                    Rectangle {
                      Layout.preferredWidth: Style.space(24)
                      Layout.preferredHeight: Style.space(17)
                      Layout.alignment: Qt.AlignVCenter
                      radius: Style.space(3)
                      color: topRow.rankNum === 1
                        ? Qt.rgba(root.accent.r, root.accent.g, root.accent.b, 0.18)
                        : Qt.rgba(root.fg.r, root.fg.g, root.fg.b, 0.05)
                      border.width: Style.spacing.hairline
                      border.color: topRow.rankNum === 1
                        ? Qt.rgba(root.accent.r, root.accent.g, root.accent.b, 0.45)
                        : root.cardBorder

                      PlainText {
                        anchors.centerIn: parent
                        text: "#" + String(topRow.rankNum)
                        color: topRow.rankNum === 1 ? root.accent : root.muted
                        font.family: Style.font.family
                        font.pixelSize: Math.max(7, Style.font.caption - 3)
                        font.bold: true
                      }
                    }

                    RowLayout {
                      Layout.fillWidth: true
                      spacing: Style.space(5)

                      TeamBadge {
                        teamCode: String(topRow.modelData.team || "NBA")
                        logoDir: root.logoDir
                        logosVersion: root.logosVersion
                        verifiedLogos: root.verifiedLogos
                        compact: true
                        Layout.alignment: Qt.AlignVCenter
                      }

                      PlainText {
                        Layout.fillWidth: true
                        elide: Text.ElideRight
                        text: String(topRow.modelData.name || "")
                        color: topMouse.containsMouse ? root.accent : root.fg
                        font.family: Style.font.family
                        font.pixelSize: Math.max(9, Style.font.caption - 1)
                        font.bold: topRow.isCur || topRow.rankNum === 1
                        Layout.alignment: Qt.AlignVCenter
                      }
                    }

                    PlainText { Layout.preferredWidth: Style.space(30); horizontalAlignment: Text.AlignRight; text: String(topRow.modelData.min || "-"); color: root.accent; font.family: Style.font.family; font.pixelSize: Math.max(9, Style.font.caption - 1); font.bold: true }
                    PlainText { Layout.preferredWidth: Style.space(30); horizontalAlignment: Text.AlignRight; text: String(topRow.modelData.pts || "-"); color: root.fg; font.family: Style.font.family; font.pixelSize: Math.max(9, Style.font.caption - 1); font.bold: true }
                    PlainText { Layout.preferredWidth: Style.space(28); horizontalAlignment: Text.AlignRight; text: String(topRow.modelData.reb || "-"); color: root.fg; font.family: Style.font.family; font.pixelSize: Math.max(9, Style.font.caption - 1) }
                    PlainText { Layout.preferredWidth: Style.space(28); horizontalAlignment: Text.AlignRight; text: String(topRow.modelData.ast || "-"); color: root.fg; font.family: Style.font.family; font.pixelSize: Math.max(9, Style.font.caption - 1) }
                    PlainText { Layout.preferredWidth: Style.space(24); horizontalAlignment: Text.AlignRight; text: String(topRow.modelData.stl || "-"); color: root.muted; font.family: Style.font.family; font.pixelSize: Math.max(8, Style.font.caption - 2) }
                    PlainText { Layout.preferredWidth: Style.space(24); horizontalAlignment: Text.AlignRight; text: String(topRow.modelData.blk || "-"); color: root.muted; font.family: Style.font.family; font.pixelSize: Math.max(8, Style.font.caption - 2) }
                    PlainText { Layout.preferredWidth: Style.space(24); horizontalAlignment: Text.AlignRight; text: String(topRow.modelData.to || "-"); color: root.muted; font.family: Style.font.family; font.pixelSize: Math.max(8, Style.font.caption - 2) }
                    PlainText { Layout.preferredWidth: Style.space(33); horizontalAlignment: Text.AlignRight; text: String(topRow.modelData.fgPct || "-"); color: root.muted; font.family: Style.font.family; font.pixelSize: Math.max(8, Style.font.caption - 2) }
                    PlainText { Layout.preferredWidth: Style.space(33); horizontalAlignment: Text.AlignRight; text: String(topRow.modelData.tpPct || "-"); color: root.muted; font.family: Style.font.family; font.pixelSize: Math.max(8, Style.font.caption - 2) }
                    PlainText { Layout.preferredWidth: Style.space(33); horizontalAlignment: Text.AlignRight; text: String(topRow.modelData.ftPct || "-"); color: root.muted; font.family: Style.font.family; font.pixelSize: Math.max(8, Style.font.caption - 2) }
                  }
                }
              }
            }
          }
        }
      }
    }
  }
}
