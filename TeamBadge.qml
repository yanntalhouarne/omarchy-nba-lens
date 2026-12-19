import QtQuick
import qs.Commons
import "HoopModel.js" as Model

// Crisp color-coded NBA team badge pill using official team primary/secondary hues.
Rectangle {
  id: badge
  property string teamCode: ""
  property bool compact: false
  property bool selected: false
  property color fallbackBg: "#334155"

  readonly property var teamObj: Model.getTeam(teamCode)
  readonly property string displayCode: (teamObj && teamObj.code) || String(teamCode || "NBA").toUpperCase()
  readonly property color teamBg: (teamObj && teamObj.color) ? teamObj.color : fallbackBg
  readonly property color teamAccent: (teamObj && teamObj.alt) ? teamObj.alt : "#ffffff"

  implicitWidth: compact ? Style.space(34) : Style.space(40)
  implicitHeight: compact ? Style.space(18) : Style.space(22)
  radius: Math.min(Style.cornerRadius > 0 ? Style.cornerRadius : Style.space(4), Style.space(5))
  color: teamBg
  border.width: selected ? Math.max(1.5, Style.spacing.hairline * 2) : Style.spacing.hairline
  border.color: selected ? teamAccent : Qt.rgba(1, 1, 1, 0.22)

  // Subtle top accent stripe for official dual-tone look
  Rectangle {
    anchors.left: parent.left
    anchors.right: parent.right
    anchors.bottom: parent.bottom
    anchors.leftMargin: 1
    anchors.rightMargin: 1
    anchors.bottomMargin: 1
    height: Math.max(2, Style.space(2))
    radius: 1
    color: badge.teamAccent
    opacity: 0.78
  }

  PlainText {
    anchors.centerIn: parent
    anchors.verticalCenterOffset: -1
    text: badge.displayCode
    color: "#ffffff"
    font.family: Style.font.family
    font.pixelSize: badge.compact ? Math.max(8, Style.font.caption - 2) : Math.max(9, Style.font.caption - 1)
    font.bold: true
  }
}
