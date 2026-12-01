import QtQuick
import QtQuick.Shapes

// Trance's own icon, its five bars, in one colour: no glyph in the icon font
// is close enough. One Shape, so the bar can measure its ink to centre and
// size it as it does Omarchy's own icons. iconSize is the tallest bar.
Shape {
  id: root

  property real iconSize: 16
  property color color: "white"

  // The bars span 42 by 44 units of the icon's 64; k turns units into pixels.
  readonly property real k: iconSize / 44

  width: 42 * k
  height: 44 * k
  preferredRendererType: Shape.CurveRenderer

  ShapePath {
    fillColor: root.color
    strokeWidth: -1
    strokeColor: "transparent"
    PathRectangle { x: 0 * root.k; y: 15 * root.k; width: 6 * root.k; height: 14 * root.k; radius: 3 * root.k }
    PathRectangle { x: 9 * root.k; y: 6 * root.k; width: 6 * root.k; height: 32 * root.k; radius: 3 * root.k }
    PathRectangle { x: 18 * root.k; y: 0; width: 6 * root.k; height: 44 * root.k; radius: 3 * root.k }
    PathRectangle { x: 27 * root.k; y: 9 * root.k; width: 6 * root.k; height: 26 * root.k; radius: 3 * root.k }
    PathRectangle { x: 36 * root.k; y: 17 * root.k; width: 6 * root.k; height: 10 * root.k; radius: 3 * root.k }
  }
}
