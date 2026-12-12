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
    property color glassTint: themeTokens.light ? "#B8DFF0E5" : "#CC0B251B"
    property color surface: "transparent"
    property color accent: "transparent"
    property string compositionRole: ""
    property string materialRole: compositionRole !== "" ? compositionRole : "neutral"
    readonly property bool materia: themeTokens.jubileeTheme && Window.window && Window.window.materialDesign === true
        && (!root.dark || root.materialRole === "navigation") && !root.flat && root.surface.a === 0
    readonly property var material: Materia.surface(materialRole, focusAccent)
    function materialColor(value) { return Qt.rgba(value[0],value[1],value[2],value[3]) }
    readonly property bool smartFocus: aurea && Window.window && Window.window.smartComposition === true
        && compositionRole !== "" && Window.window.compositionFocus === compositionRole
    property real focusAccent: aurea && compositionRole !== "" && Window.window
        && Window.window.harmoniaEnabled === true && typeof Window.window.surfaceEmphasis === "function"
        ? Window.window.surfaceEmphasis(compositionRole) : smartFocus ? 1 : 0
    Behavior on focusAccent { NumberAnimation { duration: bridge.motionEnabled && Window.window && Window.window.jubileeVisualSettings && Window.window.jubileeVisualSettings.motion !== false && Window.window.active ? 280 : 0; easing.type: Easing.OutCubic } }

    readonly property bool aurea: themeTokens.jubileeTheme && Window.window && Window.window.aureaComposition === true
    readonly property bool sculpted: aurea && Window.window.sculptedAnatomy === true
    readonly property bool jubileeGlass: themeTokens.jubileeTheme && root.glass && !root.dark && root.surface.a === 0
    readonly property color face: root.surface.a > 0
                                  ? root.surface
                                  : (root.dark ? themeTokens.rail : themeTokens.surface)

    radius: root.dark ? 0 : themeTokens.radius
    color: root.face
    gradient: Gradient {
        GradientStop {
            position: 0.0
            color: root.materia ? root.materialColor(root.material.top) : root.surface.a > 0 ? root.surface
                  : root.dark ? themeTokens.rail2 : root.jubileeGlass ? (root.sculpted ? "#DE122632" : root.aurea ? "#C4122634" : "#851B3C50") : root.glass ? themeTokens.glassTop : themeTokens.surface2
        }
        GradientStop {
            position: 0.30
            color: root.materia ? root.materialColor(root.material.middle) : root.jubileeGlass ? (root.sculpted ? "#E90C1925" : root.aurea ? "#D70C1928" : "#C10A2032") : root.surface.a > 0 ? root.surface
                : root.dark ? Qt.rgba(themeTokens.rail2.r * 0.7 + themeTokens.rail.r * 0.3, themeTokens.rail2.g * 0.7 + themeTokens.rail.g * 0.3, themeTokens.rail2.b * 0.7 + themeTokens.rail.b * 0.3, themeTokens.rail2.a * 0.7 + themeTokens.rail.a * 0.3)
                : root.glass ? Qt.rgba(themeTokens.glassTop.r * 0.7 + root.glassTint.r * 0.3, themeTokens.glassTop.g * 0.7 + root.glassTint.g * 0.3, themeTokens.glassTop.b * 0.7 + root.glassTint.b * 0.3, themeTokens.glassTop.a * 0.7 + root.glassTint.a * 0.3)
                : Qt.rgba(themeTokens.surface2.r * 0.7 + themeTokens.glassBottom.r * 0.3, themeTokens.surface2.g * 0.7 + themeTokens.glassBottom.g * 0.3, themeTokens.surface2.b * 0.7 + themeTokens.glassBottom.b * 0.3, themeTokens.surface2.a * 0.7 + themeTokens.glassBottom.a * 0.3)
        }
        GradientStop {
            position: 1.0
            color: root.materia ? root.materialColor(root.material.bottom) : root.surface.a > 0 ? root.surface
                  : root.dark ? themeTokens.rail : root.jubileeGlass ? (root.sculpted ? "#F207111D" : root.aurea ? "#ED07111E" : "#E5051424") : root.glass ? root.glassTint : themeTokens.glassBottom
        }
    }
    border.color: root.materia ? root.materialColor(root.material.edge) : root.dark ? "#00000000" : root.glass ? (root.aurea ? (root.focusAccent > 0 ? Qt.rgba(.30+root.focusAccent*.12,.44+root.focusAccent*.22,.50+root.focusAccent*.17,.44+root.focusAccent*.25) : "#704C7180") : themeTokens.lineStrong) : themeTokens.line
    border.width: root.materia ? 1 : root.flat || root.dark ? 0 : 1

    Rectangle {
        visible: !root.materia && root.glass && !root.dark && !(root.jubileeGlass && root.sculpted)
        anchors.fill: parent
        anchors.margins: 1
        radius: Math.max(0, root.radius - 1)
        color: "transparent"
        border.color: themeTokens.glassHighlight
        border.width: 1
    }

    Rectangle {
        visible: !root.materia && root.glass && !root.dark && !(root.jubileeGlass && root.sculpted)
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.margins: 1
        height: 1
        color: themeTokens.glassHighlight
        radius: 1
    }

    // Cheap native glass bevel, below content: no framebuffer or blur per card.
    Rectangle {
        visible: !root.materia && root.jubileeGlass && !root.aurea
        anchors.fill: parent
        anchors.margins: 3
        radius: Math.max(0, root.radius - 3)
        color: "transparent"
        border.color: "#355FD4F1"
        border.width: 1
    }
    Rectangle {
        visible: !root.materia && root.jubileeGlass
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
            GradientStop { position: 0.23; color: root.sculpted ? Qt.rgba(.54,.91,.92,.19+.26*root.focusAccent) : root.aurea ? "#668AFCEB" : "#CE8AFCEB" }
            GradientStop { position: 0.65; color: "#527CC7FF" }
            GradientStop { position: 1; color: "#00B38BFF" }
        }
    }
    // Local optical bevels. No layer.enabled, offscreen blur or capture per panel.
    Rectangle {
        visible: !root.materia && root.jubileeGlass && root.width > 64 && root.height > 32
        anchors.left: parent.left; anchors.right: parent.right; anchors.bottom: parent.bottom
        anchors.leftMargin: root.radius; anchors.rightMargin: root.radius; anchors.bottomMargin: 2
        height: 2
        gradient: Gradient {
            orientation: Gradient.Horizontal
            GradientStop { position: 0; color: "#001E8EA8" }
            GradientStop { position: 0.35; color: "#153DBCC8" }
            GradientStop { position: 0.78; color: root.sculpted ? "#269A89EB" : root.aurea ? "#429A89EB" : "#8A9A89EB" }
            GradientStop { position: 1; color: "#00B38BFF" }
        }
    }
    Rectangle {
        visible: !root.materia && root.jubileeGlass && root.height > 64 && root.width > 32
        anchors.top: parent.top; anchors.bottom: parent.bottom; anchors.left: parent.left
        anchors.topMargin: root.radius; anchors.bottomMargin: root.radius; anchors.leftMargin: 2
        width: 1
        gradient: Gradient {
            GradientStop { position: 0; color: root.sculpted ? "#205DF4D9" : root.aurea ? "#305DF4D9" : "#675DF4D9" }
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

    // A single directional reflection and a lower recessed edge. Static geometry,
    // no blur, captures, shaders or per-panel animation timers.
    Rectangle {
        visible: root.materia && root.width > 2*root.radius + 8
        anchors.top: parent.top; anchors.left: parent.left; anchors.right: parent.right
        anchors.topMargin: 2; anchors.leftMargin: root.radius; anchors.rightMargin: root.radius
        height: 1
        gradient: Gradient {
            orientation: Gradient.Horizontal
            GradientStop { position: 0; color: "transparent" }
            GradientStop { position: 0.26; color: root.materialColor(root.material.highlight) }
            GradientStop { position: 0.83; color: "transparent" }
        }
    }
    Rectangle {
        visible: root.materia && root.height > 8 && root.width > 2*root.radius + 8
        anchors.bottom: parent.bottom; anchors.left: parent.left; anchors.right: parent.right
        anchors.bottomMargin: 2; anchors.leftMargin: root.radius; anchors.rightMargin: root.radius
        height: 1; color: root.materialColor(root.material.shade)
    }
    Item {
        id: body
        anchors.fill: parent
        anchors.margins: root.inset
    }
}
