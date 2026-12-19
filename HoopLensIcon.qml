import QtQuick

// Custom crisp vector basketball icon that scales cleanly in the bar and panel header.
Canvas {
  id: root
  property color iconColor: "#ffffff"
  property real strokeRatio: 0.085

  onIconColorChanged: requestPaint()
  onWidthChanged: requestPaint()
  onHeightChanged: requestPaint()

  onPaint: {
    var ctx = getContext("2d")
    ctx.reset()
    var w = width
    var h = height
    var s = Math.min(w, h)
    if (s <= 0) return

    var cx = w * 0.5
    var cy = h * 0.5
    var lw = Math.max(1.2, s * strokeRatio)
    var r = (s * 0.5) - lw * 0.8

    ctx.strokeStyle = iconColor
    ctx.lineWidth = lw
    ctx.lineCap = "round"
    ctx.lineJoin = "round"

    // Outer ball circle
    ctx.beginPath()
    ctx.arc(cx, cy, r, 0, Math.PI * 2)
    ctx.stroke()

    // Clip inner seams neatly inside the ball outline
    ctx.save()
    ctx.beginPath()
    ctx.arc(cx, cy, r - lw * 0.25, 0, Math.PI * 2)
    ctx.clip()

    // Vertical & horizontal center seams
    ctx.beginPath()
    ctx.moveTo(cx, cy - r)
    ctx.lineTo(cx, cy + r)
    ctx.moveTo(cx - r, cy)
    ctx.lineTo(cx + r, cy)
    ctx.stroke()

    // Left and right curved side seams
    ctx.beginPath()
    ctx.arc(cx - r * 1.08, cy, r * 0.82, -0.78, 0.78)
    ctx.stroke()

    ctx.beginPath()
    ctx.arc(cx + r * 1.08, cy, r * 0.82, Math.PI - 0.78, Math.PI + 0.78)
    ctx.stroke()

    ctx.restore()
  }
}
