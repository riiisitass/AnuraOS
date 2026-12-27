import QtQuick
import QtQuick.Shapes

// La flecha del puntero, dibujada al tamaño en que se verá.
Shape {
    id: art
    property real size: 24
    width: size * 0.62; height: size * 0.86
    preferredRendererType: Shape.CurveRenderer
    ShapePath {
        scale: Qt.size(art.size / 24, art.size / 24)
        strokeWidth: 1.4; strokeColor: "white"; fillColor: "#0B0E14"; joinStyle: ShapePath.RoundJoin
        PathSvg { path: "M1.2 1.2 L1.2 16.6 L5.2 13.2 L7.9 19.4 L10.9 18.1 L8.2 12.1 L13.4 11.7 Z" }
    }
}
