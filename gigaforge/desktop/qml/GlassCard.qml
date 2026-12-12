import QtQuick
import QtQuick.Window
import "photonic/materia.js" as Materia

Rectangle {
    id: root
    ThemeTokens { id: themeTokens; themeName: bridge.appearanceTheme; light: bridge.isLightTheme; compact: bridge.density === "compact"; motion: bridge.motionEnabled }
    default property alias contentData: body.data
    property int inset: 16
    property bool flat: false
    property bool dark: false
    property bool glass: false
    property string compositionRole: "neutral"
    property string materialRole: compositionRole
    property color glassTint: themeTokens.light ? "#B8DFF0E5" : "#CC0B251B"
    property color surface: "transparent"
    property color accent: "transparent"

    // The host opts into the denser reading surface. Never repaint a
    // caller-supplied surface or another theme using Jubilee's dark palette.
    readonly property bool materia: themeTokens.jubileeTheme && surface.a === 0
        && materialRole !== "neutral" && !!Window.window && Window.window.materialDesign === true
    readonly property var material: materia ? Materia.surface(materialRole, activeFocus ? 1 : 0) : null
    function tone(c) { return Qt.rgba(c[0], c[1], c[2], c[3]) }

    readonly property bool jubileeGlass: !materia && themeTokens.jubileeTheme && root.glass && !root.dark && root.surface.a === 0
    readonly property color face: root.surface.a > 0
                                  ? root.surface
                                  : (root.dark ? themeTokens.rail : themeTokens.surface)

    radius: root.dark ? 0 : themeTokens.radius
    color: root.face
    gradient: Gradient {
        GradientStop {
            position: 0.0
            color: root.material ? root.tone(root.material.top) : root.surface.a > 0 ? root.surface
                  : root.dark ? themeTokens.rail2 : root.jubileeGlass ? "#851B3C50" : root.glass ? themeTokens.glassTop : themeTokens.surface2
        }
        GradientStop {
            position: 0.30
            color: root.material ? root.tone(root.material.middle) : root.jubileeGlass ? "#C10A2032" : root.surface.a > 0 ? root.surface
                : root.dark ? Qt.rgba(themeTokens.rail2.r * 0.7 + themeTokens.rail.r * 0.3, themeTokens.rail2.g * 0.7 + themeTokens.rail.g * 0.3, themeTokens.rail2.b * 0.7 + themeTokens.rail.b * 0.3, themeTokens.rail2.a * 0.7 + themeTokens.rail.a * 0.3)
                : root.glass ? Qt.rgba(themeTokens.glassTop.r * 0.7 + root.glassTint.r * 0.3, themeTokens.glassTop.g * 0.7 + root.glassTint.g * 0.3, themeTokens.glassTop.b * 0.7 + root.glassTint.b * 0.3, themeTokens.glassTop.a * 0.7 + root.glassTint.a * 0.3)
                : Qt.rgba(themeTokens.surface2.r * 0.7 + themeTokens.glassBottom.r * 0.3, themeTokens.surface2.g * 0.7 + themeTokens.glassBottom.g * 0.3, themeTokens.surface2.b * 0.7 + themeTokens.glassBottom.b * 0.3, themeTokens.surface2.a * 0.7 + themeTokens.glassBottom.a * 0.3)
        }
        GradientStop {
            position: 1.0
            color: root.material ? root.tone(root.material.bottom) : root.surface.a > 0 ? root.surface
                  : root.dark ? themeTokens.rail : root.jubileeGlass ? "#E5051424" : root.glass ? root.glassTint : themeTokens.glassBottom
        }
    }
    border.color: root.material ? root.tone(root.material.edge) : root.dark ? "#00000000" : root.glass ? themeTokens.lineStrong : themeTokens.line
    border.width: root.flat || root.dark ? 0 : 1

    Rectangle {
        visible: root.glass && !root.dark && !root.materia
        anchors.fill: parent
        anchors.margins: 1
        radius: Math.max(0, root.radius - 1)
        color: "transparent"
        border.color: themeTokens.glassHighlight
        border.width: 1
    }

    Rectangle {
        visible: root.glass && !root.dark && !root.materia
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.margins: 1
        height: 1
        color: themeTokens.glassHighlight
        radius: 1
    }

    // Structural reflection for the dense Materia surface. It stays beneath
    // controls and text, and does not allocate an offscreen render target.
    Rectangle {
        visible: root.materia && !root.dark && !root.flat && root.width > 48
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.leftMargin: root.radius
        anchors.rightMargin: root.radius
        anchors.topMargin: 2
        height: 1
        color: root.material ? root.tone(root.material.highlight) : "transparent"
    }

    // Cheap native glass bevel, below content: no framebuffer or blur per card.
    Rectangle {
        visible: root.jubileeGlass
        anchors.fill: parent
        anchors.margins: 3
        radius: Math.max(0, root.radius - 3)
        color: "transparent"
        border.color: "#355FD4F1"
        border.width: 1
    }
    Rectangle {
        visible: root.jubileeGlass
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.leftMargin: root.radius
        anchors.rightMargin: root.radius
        anchors.topMargin: 2
        height: 1
        gradient: Gradient {
            orientation: Gradient.Horizontal
            GradientStop { position: 0; color: "#0039F6D6" }
            GradientStop { position: 0.23; color: "#CE8AFCEB" }
            GradientStop { position: 0.65; color: "#527CC7FF" }
            GradientStop { position: 1; color: "#00B38BFF" }
        }
    }
    // Local optical bevels. No layer.enabled, offscreen blur or capture per panel.
    Rectangle {
        visible: root.jubileeGlass && root.width > 64 && root.height > 32
        anchors.left: parent.left; anchors.right: parent.right; anchors.bottom: parent.bottom
        anchors.leftMargin: root.radius; anchors.rightMargin: root.radius; anchors.bottomMargin: 2
        height: 2
        gradient: Gradient {
            orientation: Gradient.Horizontal
            GradientStop { position: 0; color: "#001E8EA8" }
            GradientStop { position: 0.35; color: "#153DBCC8" }
            GradientStop { position: 0.78; color: "#8A9A89EB" }
            GradientStop { position: 1; color: "#00B38BFF" }
        }
    }
    Rectangle {
        visible: root.jubileeGlass && root.height > 64 && root.width > 32
        anchors.top: parent.top; anchors.bottom: parent.bottom; anchors.left: parent.left
        anchors.topMargin: root.radius; anchors.bottomMargin: root.radius; anchors.leftMargin: 2
        width: 1
        gradient: Gradient {
            GradientStop { position: 0; color: "#675DF4D9" }
            GradientStop { position: 0.45; color: "#1427BCE8" }
            GradientStop { position: 1; color: "#004AA4E2" }
        }
    }
    Rectangle {
        visible: root.accent.a > 0
        anchors.left: parent.left
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        width: 3
        color: root.accent
        radius: 2
    }

    Item {
        id: body
        anchors.fill: parent
        anchors.margins: root.inset
    }
}
