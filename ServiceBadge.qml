import QtQuick
import QtQuick.Layouts
import qs.Commons
import qs.Commons as Commons

// Vector brand logo badge for NBA streaming & broadcast services.
// Draws recognizable offline brand marks (NBA League Pass, YouTube TV, Peacock,
// Prime Video, ESPN, ABC, NBC, NBA TV, Hulu, Fubo, Sling, DAZN, regional RSNs)
// without loading any untrusted remote images.
Rectangle {
  id: root

  required property var service
  property bool compact: true
  property bool interactive: false
  property color themeAccent: Commons.Color.accent
  property color themeFg: Commons.Color.popups.text
  property color themeMuted: Commons.Color.muted

  signal clicked()

  readonly property string sid: String((service && service.id) || "regional")
  readonly property bool isOwned: Boolean(service && service.owned)
  readonly property color brandBg: (service && service.bg) ? service.bg : "#334155"
  readonly property color brandAccent: (service && service.accent) ? service.accent : "#ffffff"

  radius: Math.min(Style.cornerRadius > 0 ? Style.cornerRadius : Style.space(4), Style.space(6))
  implicitWidth: compact
    ? (compactRow.implicitWidth + Style.space(9))
    : Math.max(Style.space(156), fullRow.implicitWidth + Style.space(14))
  implicitHeight: compact ? Style.space(20) : Style.space(34)

  color: {
    if (compact) {
      if (isOwned) return Qt.rgba(brandBg.r, brandBg.g, brandBg.b, ma.containsMouse ? 1.0 : 0.90)
      if (ma.containsMouse) return Qt.rgba(themeAccent.r, themeAccent.g, themeAccent.b, 0.16)
      return Qt.rgba(themeFg.r, themeFg.g, themeFg.b, 0.08)
    }
    if (ma.containsMouse) return Qt.rgba(themeAccent.r, themeAccent.g, themeAccent.b, 0.16)
    if (isOwned) return Qt.rgba(themeAccent.r, themeAccent.g, themeAccent.b, 0.08)
    return Qt.rgba(themeFg.r, themeFg.g, themeFg.b, 0.05)
  }
  border.width: Style.spacing.hairline
  border.color: {
    if (compact) {
      if (ma.containsMouse) return isOwned ? "#ffffff" : themeAccent
      if (isOwned) return Qt.rgba(themeAccent.r, themeAccent.g, themeAccent.b, 0.65)
      return Qt.rgba(themeFg.r, themeFg.g, themeFg.b, 0.16)
    }
    if (ma.containsMouse) return themeAccent
    if (isOwned) return Qt.rgba(themeAccent.r, themeAccent.g, themeAccent.b, 0.55)
    return Qt.rgba(themeFg.r, themeFg.g, themeFg.b, 0.14)
  }

  // Reusable mini brand-mark Canvas painter
  Component {
    id: logoCanvasComp
    Canvas {
      id: logo
      property string serviceId: root.sid
      property color fillCol: root.brandBg
      property color accCol: root.brandAccent
      onServiceIdChanged: requestPaint()
      onWidthChanged: requestPaint()
      onHeightChanged: requestPaint()

      onPaint: {
        var ctx = getContext("2d")
        ctx.reset()
        var w = width
        var h = height
        if (w <= 0 || h <= 0) return

        function roundRect(x, y, rw, rh, rad) {
          ctx.beginPath()
          ctx.moveTo(x + rad, y)
          ctx.lineTo(x + rw - rad, y)
          ctx.quadraticCurveTo(x + rw, y, x + rw, y + rad)
          ctx.lineTo(x + rw, y + rh - rad)
          ctx.quadraticCurveTo(x + rw, y + rh, x + rw - rad, y + rh)
          ctx.lineTo(x + rad, y + rh)
          ctx.quadraticCurveTo(x, y + rh, x, y + rh - rad)
          ctx.lineTo(x, y + rad)
          ctx.quadraticCurveTo(x, y, x + rad, y)
          ctx.closePath()
        }

        if (serviceId === "youtube_tv" || serviceId === "youtube") {
          // Iconic red rounded screen with white play triangle
          roundRect(0.5, 1.5, w - 1, h - 3, 3.5)
          ctx.fillStyle = "#e11d48"
          ctx.fill()
          ctx.fillStyle = "#ffffff"
          ctx.beginPath()
          ctx.moveTo(w * 0.39, h * 0.30)
          ctx.lineTo(w * 0.70, h * 0.50)
          ctx.lineTo(w * 0.39, h * 0.70)
          ctx.closePath()
          ctx.fill()
        } else if (serviceId === "peacock" || serviceId === "nbc") {
          // 6 colorful peacock feathers fanning upward
          var cols = ["#facc15", "#fb923c", "#ef4444", "#a855f7", "#3b82f6", "#22c55e"]
          var cx = w * 0.5
          var cy = h * 0.76
          for (var i = 0; i < 6; i++) {
            var ang = -Math.PI + 0.32 + i * ((Math.PI - 0.64) / 5)
            ctx.save()
            ctx.translate(cx, cy)
            ctx.rotate(ang + Math.PI * 0.5)
            ctx.fillStyle = cols[i]
            ctx.beginPath()
            ctx.ellipse(0, -h * 0.34, w * 0.10, h * 0.25, 0, 0, Math.PI * 2)
            ctx.fill()
            ctx.restore()
          }
        } else if (serviceId === "prime") {
          // Prime Video blue pill with signature curved smile arrow
          roundRect(0.5, 0.5, w - 1, h - 1, 3.5)
          ctx.fillStyle = "#00a8e1"
          ctx.fill()
          ctx.strokeStyle = "#ffffff"
          ctx.lineWidth = Math.max(1.4, h * 0.12)
          ctx.lineCap = "round"
          ctx.beginPath()
          ctx.moveTo(w * 0.18, h * 0.48)
          ctx.quadraticCurveTo(w * 0.50, h * 0.80, w * 0.80, h * 0.48)
          ctx.stroke()
          ctx.beginPath()
          ctx.moveTo(w * 0.68, h * 0.46)
          ctx.lineTo(w * 0.82, h * 0.47)
          ctx.lineTo(w * 0.77, h * 0.63)
          ctx.stroke()
        } else if (serviceId === "league_pass" || serviceId === "nbatv") {
          // NBA split blue/red shield with white center stripe
          roundRect(0.5, 0.5, w - 1, h - 1, 3.5)
          ctx.save()
          ctx.clip()
          ctx.fillStyle = "#1d428a"
          ctx.fillRect(0, 0, w * 0.52, h)
          ctx.fillStyle = "#c8102e"
          ctx.fillRect(w * 0.52, 0, w * 0.48, h)
          ctx.fillStyle = "#ffffff"
          ctx.beginPath()
          ctx.arc(w * 0.50, h * 0.50, Math.min(w, h) * 0.24, 0, Math.PI * 2)
          ctx.fill()
          ctx.restore()
        } else if (serviceId === "espn") {
          // Bold ESPN crimson block with angled speed stripe
          roundRect(0.5, 0.5, w - 1, h - 1, 3)
          ctx.fillStyle = "#d90429"
          ctx.fill()
          ctx.fillStyle = "#ffffff"
          ctx.fillRect(w * 0.18, h * 0.26, w * 0.64, h * 0.12)
          ctx.fillRect(w * 0.18, h * 0.46, w * 0.54, h * 0.12)
          ctx.fillRect(w * 0.18, h * 0.66, w * 0.64, h * 0.12)
        } else if (serviceId === "hulu") {
          roundRect(0.5, 0.5, w - 1, h - 1, 3.5)
          ctx.fillStyle = "#1ce783"
          ctx.fill()
          ctx.fillStyle = "#0b141a"
          ctx.fillRect(w * 0.28, h * 0.24, w * 0.16, h * 0.52)
          ctx.fillRect(w * 0.44, h * 0.46, w * 0.28, h * 0.14)
          ctx.fillRect(w * 0.56, h * 0.46, w * 0.16, h * 0.30)
        } else if (serviceId === "fubo") {
          roundRect(0.5, 0.5, w - 1, h - 1, 3.5)
          ctx.fillStyle = "#fa4616"
          ctx.fill()
          ctx.fillStyle = "#ffffff"
          ctx.beginPath()
          ctx.arc(w * 0.5, h * 0.5, Math.min(w, h) * 0.24, 0, Math.PI * 2)
          ctx.fill()
        } else if (serviceId === "sling") {
          ctx.beginPath()
          ctx.arc(w * 0.5, h * 0.5, Math.min(w, h) * 0.45, 0, Math.PI * 2)
          ctx.fillStyle = "#0284c7"
          ctx.fill()
          ctx.strokeStyle = "#ffffff"
          ctx.lineWidth = 1.6
          ctx.beginPath()
          ctx.arc(w * 0.5, h * 0.5, Math.min(w, h) * 0.23, 0.3, Math.PI * 1.6)
          ctx.stroke()
        } else if (serviceId === "dazn") {
          roundRect(0.5, 0.5, w - 1, h - 1, 2.5)
          ctx.fillStyle = "#18181b"
          ctx.fill()
          ctx.strokeStyle = "#facc15"
          ctx.lineWidth = 1.4
          ctx.stroke()
          ctx.fillStyle = "#ffffff"
          ctx.fillRect(w * 0.28, h * 0.30, w * 0.44, h * 0.40)
        } else if (serviceId === "abc") {
          ctx.beginPath()
          ctx.arc(w * 0.5, h * 0.5, Math.min(w, h) * 0.45, 0, Math.PI * 2)
          ctx.fillStyle = "#111827"
          ctx.fill()
          ctx.strokeStyle = "#e5e7eb"
          ctx.lineWidth = 1.2
          ctx.stroke()
        } else {
          // Regional / team stream mark: colored rounded badge with broadcast dot
          roundRect(0.5, 0.5, w - 1, h - 1, 3.5)
          ctx.fillStyle = fillCol
          ctx.fill()
          ctx.fillStyle = accCol
          ctx.beginPath()
          ctx.arc(w * 0.5, h * 0.5, Math.min(w, h) * 0.22, 0, Math.PI * 2)
          ctx.fill()
        }
      }
    }
  }

  // Compact badge layout (shown inline on each game row)
  Row {
    id: compactRow
    visible: root.compact
    anchors.centerIn: parent
    spacing: Style.space(4)

    Loader {
      width: Style.space(13)
      height: Style.space(13)
      anchors.verticalCenter: parent.verticalCenter
      sourceComponent: logoCanvasComp
    }

    PlainText {
      anchors.verticalCenter: parent.verticalCenter
      text: String((root.service && root.service.shortName) || "TV")
      color: root.isOwned ? "#ffffff" : root.themeFg
      font.family: Style.font.family
      font.pixelSize: Math.max(8, Style.font.caption - 2)
      font.bold: true
    }
  }

  // Expanded clickable watch-option card (shown inside the game watch picker)
  RowLayout {
    id: fullRow
    visible: !root.compact
    anchors.fill: parent
    anchors.leftMargin: Style.space(7)
    anchors.rightMargin: Style.space(7)
    spacing: Style.space(7)

    Loader {
      Layout.preferredWidth: Style.space(18)
      Layout.preferredHeight: Style.space(18)
      Layout.alignment: Qt.AlignVCenter
      sourceComponent: logoCanvasComp
    }

    Column {
      Layout.fillWidth: true
      Layout.alignment: Qt.AlignVCenter
      spacing: 0

      PlainText {
        width: parent.width
        elide: Text.ElideRight
        text: String((root.service && root.service.name) || "")
        color: root.themeFg
        font.family: Style.font.family
        font.pixelSize: Math.max(9, Style.font.caption - 1)
        font.bold: true
      }

      PlainText {
        visible: Boolean(root.service && root.service.reason)
        width: parent.width
        elide: Text.ElideRight
        text: String((root.service && root.service.reason) || "")
        color: root.isOwned ? root.themeAccent : root.themeMuted
        font.family: Style.font.family
        font.pixelSize: Math.max(8, Style.font.caption - 2)
      }
    }

    PlainText {
      text: "󰏌"
      color: ma.containsMouse || root.isOwned ? root.themeAccent : root.themeMuted
      font.family: Style.font.family
      font.pixelSize: Style.font.caption
      Layout.alignment: Qt.AlignVCenter
    }
  }

  MouseArea {
    id: ma
    anchors.fill: parent
    enabled: root.interactive
    hoverEnabled: root.interactive
    cursorShape: root.interactive ? Qt.PointingHandCursor : Qt.ArrowCursor
    onClicked: root.clicked()
  }
}
