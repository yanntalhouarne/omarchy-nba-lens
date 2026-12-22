import QtQuick
import QtQuick.Layouts
import qs.Commons
import qs.Commons as Commons

// Clickable Basketball-Reference icon/button badge (zero remote images).
// compact: true  -> tiny crisp orange "BR" emblem next to player rows & box scores
// compact: false -> full "BR · Basketball-Reference ↗" pill button on player profile cards
Rectangle {
  id: root

  property bool compact: true
  property string label: "Basketball-Reference"
  property color themeAccent: Commons.Color.accent
  property color themeFg: Commons.Color.popups.text
  property color themeMuted: Commons.Color.muted

  signal clicked()

  readonly property color brefOrange: "#ea580c"

  radius: compact ? Style.space(3) : Math.min(Style.cornerRadius > 0 ? Style.cornerRadius : Style.space(5), Style.space(6))
  implicitWidth: compact ? Style.space(22) : (fullRow.implicitWidth + Style.space(14))
  implicitHeight: compact ? Style.space(16) : Style.space(26)

  color: {
    if (compact) {
      return ma.containsMouse
        ? brefOrange
        : Qt.rgba(brefOrange.r, brefOrange.g, brefOrange.b, 0.22)
    }
    return ma.containsMouse
      ? Qt.rgba(brefOrange.r, brefOrange.g, brefOrange.b, 0.26)
      : Qt.rgba(brefOrange.r, brefOrange.g, brefOrange.b, 0.13)
  }
  border.width: Style.spacing.hairline
  border.color: ma.containsMouse
    ? "#fb923c"
    : Qt.rgba(brefOrange.r, brefOrange.g, brefOrange.b, compact ? 0.55 : 0.62)

  // Compact inline BR icon
  PlainText {
    visible: root.compact
    anchors.centerIn: parent
    text: "BR"
    color: ma.containsMouse ? "#ffffff" : "#fb923c"
    font.family: Style.font.family
    font.pixelSize: Math.max(8, Style.font.caption - 3)
    font.bold: true
  }

  // Full clickable Basketball-Reference button
  RowLayout {
    id: fullRow
    visible: !root.compact
    anchors.centerIn: parent
    spacing: Style.space(6)

    Rectangle {
      Layout.preferredWidth: Style.space(20)
      Layout.preferredHeight: Style.space(15)
      radius: Style.space(3)
      color: root.brefOrange

      PlainText {
        anchors.centerIn: parent
        text: "BR"
        color: "#ffffff"
        font.family: Style.font.family
        font.pixelSize: Math.max(8, Style.font.caption - 3)
        font.bold: true
      }
    }

    PlainText {
      text: root.label
      color: ma.containsMouse ? "#ffffff" : root.themeFg
      font.family: Style.font.family
      font.pixelSize: Math.max(9, Style.font.caption - 1)
      font.bold: true
    }

    PlainText {
      text: "󰏌"
      color: ma.containsMouse ? "#fb923c" : root.themeMuted
      font.family: Style.font.family
      font.pixelSize: Math.max(9, Style.font.caption - 1)
    }
  }

  MouseArea {
    id: ma
    anchors.fill: parent
    hoverEnabled: true
    cursorShape: Qt.PointingHandCursor
    onClicked: root.clicked()
  }
}
