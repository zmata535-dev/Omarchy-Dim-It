import QtQuick
import QtQuick.Controls
import qs.Commons
import qs.Commons as Commons
import qs.Ui

Item {
  id: root

  property int mode: 0
  property bool selected: false
  property color firstColor: "transparent"
  property color secondColor: "transparent"
  property string firstPattern: "solid"
  property string secondPattern: "solid"
  property string tooltipText: ""

  signal clicked()

  implicitWidth: Style.space(34)
  implicitHeight: Style.space(24)

  Rectangle {
    id: frame
    anchors.fill: parent
    color: "transparent"
    radius: Style.space(2)
    border.width: root.selected ? Style.space(2) : Style.normalBorderWidth
    border.color: root.selected ? Commons.Color.accent : Commons.Color.popups.text
  }

  Canvas {
    id: swatch
    visible: root.mode !== 0
    anchors.fill: frame
    anchors.margins: Style.space(2)
    onWidthChanged: requestPaint()
    onHeightChanged: requestPaint()

    function fillTriangle(ctx, points, fillColor, pattern) {
      ctx.save()
      ctx.beginPath()
      ctx.moveTo(points[0][0], points[0][1])
      ctx.lineTo(points[1][0], points[1][1])
      ctx.lineTo(points[2][0], points[2][1])
      ctx.closePath()
      ctx.clip()

      if (pattern === "rainbow" || pattern === "rainbow-reverse" || pattern === "native") {
        var colors = pattern === "rainbow" || pattern === "rainbow-reverse"
          ? ["#ff0000", "#ff9900", "#ffff00", "#00cc44", "#0088ff", "#aa33ff"]
          : ["#000000", "#404040", "#808080", "#b0b0b0", "#ffffff"]
        if (pattern === "rainbow-reverse") colors.reverse()
        for (var i = 0; i < colors.length; i++) {
          ctx.fillStyle = colors[i]
          ctx.fillRect(width * i / colors.length, 0, width / colors.length + 1, height)
        }
      } else if (fillColor.a < 0.01) {
        var tile = Math.max(4, Math.round(Style.space(5)))
        ctx.fillStyle = "#d0d0d0"
        ctx.fillRect(0, 0, width, height)
        ctx.fillStyle = "#707070"
        for (var y = 0; y < height; y += tile) {
          for (var x = 0; x < width; x += tile) {
            if ((Math.floor(x / tile) + Math.floor(y / tile)) % 2 === 0)
              ctx.fillRect(x, y, tile, tile)
          }
        }
      } else {
        ctx.fillStyle = fillColor
        ctx.fillRect(0, 0, width, height)
      }
      ctx.restore()
    }

    onPaint: {
      if (root.mode === 0) return
      var ctx = getContext("2d")
      ctx.clearRect(0, 0, width, height)
      fillTriangle(ctx, [[0, 0], [width, 0], [0, height]], root.firstColor, root.firstPattern)
      fillTriangle(ctx, [[width, 0], [width, height], [0, height]], root.secondColor, root.secondPattern)
    }
  }

  Connections {
    target: root
    function onFirstColorChanged() { swatch.requestPaint() }
    function onSecondColorChanged() { swatch.requestPaint() }
    function onFirstPatternChanged() { swatch.requestPaint() }
    function onSecondPatternChanged() { swatch.requestPaint() }
  }

  MouseArea {
    id: mouseArea
    anchors.fill: parent
    hoverEnabled: true
    cursorShape: Qt.PointingHandCursor
    onClicked: root.clicked()
  }

  ToolTip {
    visible: mouseArea.containsMouse && root.tooltipText !== ""
    text: root.tooltipText
    delay: 400
    background: BorderSurface {
      color: Commons.Color.tooltip.background
      borderSpec: Border.localOrSurfaceSpec("tooltip", "border", Commons.Color.tooltip.border,
        Commons.Color.tooltip.border, Math.max(1, Style.normalBorderWidth))
      radius: 0
    }
    contentItem: Text {
      textFormat: Text.PlainText
      text: root.tooltipText
      color: Commons.Color.tooltip.text
      font.family: Style.font.family
      font.pixelSize: Style.font.bodySmall
      leftPadding: Style.space(8)
      rightPadding: Style.space(8)
      topPadding: Style.space(4)
      bottomPadding: Style.space(4)
    }
  }
}
