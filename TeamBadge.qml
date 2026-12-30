import QtQuick
import qs.Commons
import "NbaModel.js" as Model

// Displays the team's official transparent PNG logo from local cache, with
// a clean color-coded pill fallback when offline or before logos finish caching.
Item {
  id: badge
  property string teamCode: ""
  property string logoDir: ""
  property int logosVersion: 0
  property var verifiedLogos: null
  property bool compact: false
  property bool selected: false
  property color fallbackBg: "#334155"

  readonly property var teamObj: Model.getTeam(teamCode)
  readonly property string displayCode: (teamObj && teamObj.code) || String(teamCode || "NBA").toUpperCase()
  readonly property color teamBg: (teamObj && teamObj.color) ? teamObj.color : fallbackBg
  readonly property color teamAccent: (teamObj && teamObj.alt) ? teamObj.alt : "#ffffff"
  readonly property bool isVerifiedLogo: Boolean(
    teamObj && teamObj.code && verifiedLogos && verifiedLogos[teamObj.code] === true
  )
  readonly property string resolvedLogoUrl: {
    if (!logoDir || !isVerifiedLogo || logosVersion <= 0) return ""
    var cleanDir = String(logoDir).replace(/\/+$/, "")
    return "file://" + cleanDir + "/" + teamObj.code + ".png"
  }
  readonly property bool hasLogo: logoImg.status === Image.Ready

  onLogosVersionChanged: {
    if (logosVersion > 1 && logoImg.status !== Image.Ready && resolvedLogoUrl) {
      logoImg.source = ""
      logoImg.source = Qt.binding(function() { return badge.resolvedLogoUrl })
    }
  }

  implicitWidth: hasLogo
    ? (compact ? Style.space(24) : Style.space(28))
    : (compact ? Style.space(34) : Style.space(40))
  implicitHeight: compact ? Style.space(24) : Style.space(28)

  readonly property int decodePx: Math.max(48, Math.min(96, Math.ceil((compact ? Style.space(24) : Style.space(28)) * 2)))

  Image {
    id: logoImg
    anchors.centerIn: parent
    width: badge.compact ? Style.space(24) : Style.space(28)
    height: width
    sourceSize: Qt.size(badge.decodePx, badge.decodePx)
    source: badge.resolvedLogoUrl
    asynchronous: true
    cache: true
    smooth: true
    mipmap: true
    fillMode: Image.PreserveAspectFit
    visible: status === Image.Ready
  }

  // Fallback pill shown only while logo PNG is downloading or unavailable offline.
  Rectangle {
    visible: !badge.hasLogo
    anchors.centerIn: parent
    width: badge.compact ? Style.space(34) : Style.space(40)
    height: badge.compact ? Style.space(18) : Style.space(22)
    radius: Math.min(Style.cornerRadius > 0 ? Style.cornerRadius : Style.space(4), Style.space(5))
    color: badge.teamBg
    border.width: badge.selected ? Math.max(1.5, Style.spacing.hairline * 2) : Style.spacing.hairline
    border.color: badge.selected ? badge.teamAccent : Qt.rgba(1, 1, 1, 0.22)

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
}
