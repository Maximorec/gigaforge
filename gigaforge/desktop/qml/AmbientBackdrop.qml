import QtQuick
import QtQuick.Window

Item {
    id: root

    property string themeName: "pearl"
    property bool light: true
    property color fieldColor: "#E7EFF3"
    property color railColor: "#DDEAF2F4"
    property color energyColor: "#28E8C5"
    property color secondaryEnergyColor: "#4D9FFF"
    property color prismStart: energyColor
    property color prismEnd: secondaryEnergyColor
    property real energyLevel: 0.12
    property real railWidth: 216
    property bool motionEnabled: true
    property bool fieldActive: true
    property var visualSettings: ({})
    property string workMode: ""
    property bool typing: false
    property bool reading: false
    property string organismState: "awake"
    property var semanticActivity: ({})

    readonly property bool animationActive: fieldActive && (!Window.window || Window.window.active)
    readonly property real fieldPhase: livingField.displayPhase
    readonly property real fieldPulse: livingField.displayPulse
    readonly property string fieldTint: livingField.displayTint
    readonly property bool photonicReferenceActive: livingField.useReferenceField
    readonly property string rendererName: livingField.rendererName
    readonly property string referenceStatus: livingField.referenceStatus
    readonly property int qualityPressure: livingField.loadPressure
    readonly property string qualityState: livingField.qualityState
    readonly property real renderScale: livingField.renderScale
    readonly property real renderedPixels: livingField.estimatedPixels * renderScale * renderScale

    clip: true

    Rectangle {
        anchors.fill: parent
        color: root.fieldColor
    }

    // A low contrast pigment wash sits below the animated field. The paired
    // gradients give the graphite/verdant materials the reference's teal →
    // indigo → mint atmosphere without adding another full-screen shader pass.
    Rectangle {
        anchors.fill: parent
        visible: !root.light
        opacity: 0.82 + root.energyLevel * 0.18
        gradient: Gradient {
            orientation: Gradient.Horizontal
            GradientStop { position: 0.0; color: root.themeName === "verdant" ? "#1424A879"
                : root.themeName === "jubilee" ? "#1433F2D2" : "#1428E8C5" }
            GradientStop { position: 0.28; color: "#00070B12" }
            GradientStop { position: 0.70; color: root.themeName === "verdant" ? "#104D9FFF" : "#124D9FFF" }
            GradientStop { position: 1.0; color: root.themeName === "verdant" ? "#18B5A0E8"
                : root.themeName === "jubilee" ? "#1BA68BFF" : "#1BA58BFA" }
        }
    }

    Rectangle {
        anchors.fill: parent
        visible: !root.light
        opacity: 0.72 + root.energyLevel * 0.22
        gradient: Gradient {
            orientation: Gradient.Vertical
            GradientStop { position: 0.0; color: root.themeName === "jubilee" ? "#1033F2D2" : "#1028E8C5" }
            GradientStop { position: 0.30; color: "#00070B12" }
            GradientStop { position: 0.68; color: root.themeName === "verdant" ? "#0C44C6A0" : "#104D9FFF" }
            GradientStop { position: 1.0; color: root.themeName === "verdant" ? "#1644C6A0"
                : root.themeName === "jubilee" ? "#16A68BFF" : "#16A58BFA" }
        }
    }

    Image {
        id: watercolorWash
        anchors.fill: parent
        visible: root.light
        source: "../../assets/watercolor-wash-v3.png"
        fillMode: Image.PreserveAspectCrop
        opacity: 0.48
        scale: 1.025
        smooth: true
    }

    Rectangle {
        anchors.left: parent.left
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        width: root.railWidth
        color: root.railColor
    }

    LivingField {
        id: livingField
        anchors.fill: parent
        themeName: root.themeName
        motionEnabled: root.motionEnabled
        active: root.animationActive
        energyLevel: root.energyLevel
        stateColor: root.energyColor
        visualSettings: root.visualSettings
        workMode: root.workMode
        typing: root.typing
        reading: root.reading
        organismState: root.organismState
        semanticActivity: root.semanticActivity
    }

    // Confine the new accent to the inset between the rail and the reading
    // surface. Neither text masks nor the optional renderer need another pass.
    Loader {
        id: seam
        objectName: "prismSeamLoader"
        active: !livingField.conservativeGraphics && livingField.fieldIntensity > 0
            && root.visible && root.railWidth > 0 && root.height > 120
        x: root.railWidth + 3
        y: 58
        width: 16
        height: Math.max(0, root.height - 98)
        sourceComponent: PrismSeam {
            startInk: root.prismStart
            endInk: root.prismEnd
            phase: livingField.effectiveMotionEnabled ? livingField.displayPhase : 0
            intensity: livingField.fieldIntensity * (root.reading ? 0.55 : 1)
        }
    }
}
