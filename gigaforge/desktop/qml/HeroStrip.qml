pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "photonic/composition.js" as Composition
import "photonic/materia.js" as Materia

Item {
    id: root

    property var host
    property var tokens
    property string eyebrow: ""
    property string title: ""
    property string subtitle: ""
    property string micro: ""
    property string language: "ru"
    property string phaseLabel: ""
    property string phase: "ready"
    property string actionText: ""
    property real textScale: 1
    property real densityScale: 1
    property bool light: false
    property bool motionEnabled: true
    signal actionRequested()

    readonly property bool materia: !!host && host.materialDesign === true
    readonly property var material: Materia.surface("overview",0)
    function mc(c) { return Qt.rgba(c[0],c[1],c[2],c[3]) }
    readonly property bool aurea: !!host && host.aureaComposition === true
    readonly property var plan: Composition.heroPlan(Math.max(0,width-2*horizontalPadding),densityScale,textScale)
    readonly property bool narrow: width <= 900
    readonly property bool tiny: width <= 660
    readonly property bool medium: width <= 1120
    readonly property real coreColumn: tiny ? 105 : narrow ? 120 : medium ? 142 : 180
    readonly property real coreSize: tiny ? 79 : narrow ? 92 : 113
    readonly property real titleSize: aurea ? plan.titleSize : tiny ? 15 : narrow ? 17 : medium ? 18 : 20
    readonly property real horizontalPadding: aurea ? Composition.rhythm(width,densityScale).inset : 12 * densityScale
    readonly property real barHeight: 43 * densityScale

    readonly property real legacyHeight: (tiny ? 79 : narrow ? 92 : medium ? 113 : 126) * densityScale
        + barHeight + 20 * densityScale
    implicitHeight: aurea ? Math.max(legacyHeight,
        copyColumn.implicitHeight + barHeight + 30*densityScale,
        (plan.showState ? stateColumn.implicitHeight + barHeight + 36*densityScale : 0)) : legacyHeight

    Rectangle {
        anchors.fill: parent
        radius: root.tokens ? root.tokens.radius : 20
        border.width: 1
        border.color: root.materia ? root.mc(root.material.edge) : root.tokens ? root.tokens.line : "#28556A"
        gradient: Gradient {
            GradientStop {
                position: 0
                color: root.materia ? root.mc(root.material.top) : root.tokens && root.tokens.jubileeTheme
                    ? "#600A2034" : root.tokens ? root.tokens.surface2 : "#0A2034"
            }
            GradientStop {
                position: 1
                color: root.materia ? root.mc(root.material.bottom) : root.tokens && root.tokens.jubileeTheme
                    ? "#A606111B" : root.tokens ? root.tokens.surface : "#06111B"
            }
        }
    }

    Item {
        id: topRow
        objectName: "heroTop"
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.bottom: stateBar.top
        anchors.leftMargin: root.horizontalPadding
        anchors.rightMargin: root.horizontalPadding
        anchors.topMargin: 8 * root.densityScale

        Column {
            id: copyColumn
            anchors.left: parent.left
            anchors.top: parent.top
            anchors.topMargin: 4 * root.densityScale
            width: root.aurea ? root.plan.copy : Math.min(300 * root.densityScale, parent.width * 0.42)
            spacing: 0

            Text {
                objectName: "heroEyebrow"
                width: parent.width
                text: root.eyebrow
                color: root.tokens ? root.tokens.ink3 : "#92ADBC"
                font.family: root.tokens ? root.tokens.mono : "monospace"
                font.pixelSize: root.materia ? Materia.typeSize("eyebrow",root.textScale,root.tiny) : Math.round(10 * root.textScale)
                font.letterSpacing: root.materia ? 0.8 : 1.4
                font.capitalization: Font.AllUppercase
                elide: Text.ElideRight
            }
            Text {
                objectName: "heroTitle"
                width: parent.width
                topPadding: 2 * root.densityScale
                text: root.title
                color: root.tokens ? root.tokens.ink : "#E8F4FA"
                font.family: root.tokens ? root.tokens.display : "Segoe UI"
                font.pixelSize: Math.round(root.titleSize * root.textScale)
                font.bold: true
                font.letterSpacing: root.materia ? -0.3 : -0.7
                wrapMode: Text.WordWrap
                maximumLineCount: 2
                elide: Text.ElideRight
            }
            Text {
                objectName: "heroSubtitle"
                width: parent.width
                topPadding: 4 * root.densityScale
                text: root.subtitle
                color: root.tokens ? root.tokens.ink2 : "#92ADBC"
                font.family: root.tokens ? root.tokens.text : "Segoe UI"
                font.pixelSize: Math.round(11.5 * root.textScale)
                wrapMode: Text.WordWrap
                maximumLineCount: 2
                elide: Text.ElideRight
            }
            Text {
                objectName: "heroMicro"
                visible: !root.medium
                width: Math.min(200 * root.densityScale, parent.width)
                topPadding: 3 * root.densityScale
                text: root.micro
                color: root.tokens ? root.tokens.ink4 : "#7C99AB"
                font.family: root.tokens ? root.tokens.text : "Segoe UI"
                font.pixelSize: Math.round(10 * root.textScale)
                wrapMode: Text.WordWrap
                maximumLineCount: 2
                elide: Text.ElideRight
            }
        }

        Item {
            objectName: "heroCoreAnchor"
            width: root.aurea ? root.plan.core : root.coreColumn * root.densityScale
            height: Math.min(126 * root.densityScale, parent.height)
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.horizontalCenterOffset: root.aurea ? root.plan.coreCenter-parent.width/2 : 0
            anchors.bottom: parent.bottom

            readonly property bool sculpted: root.host && root.host.sculptedAnatomy === true
            readonly property bool horizontalCore: sculpted && width >= heroCoreCaption.implicitWidth + 65 * root.densityScale
            readonly property real coreSpace: Math.max(0, horizontalCore ? Math.min(height, width - heroCoreCaption.implicitWidth - 4 * root.densityScale)
                : height - heroCoreCaption.implicitHeight - 3 * root.densityScale)
            LivingCore {
                objectName: "heroCore"
                width: Math.min(root.aurea ? root.plan.coreSize : root.coreSize * root.densityScale, parent.sculpted ? Math.min(parent.coreSpace, parent.width) : parent.height * (root.aurea ? .66 : 1))
                height: width
                x: parent.horizontalCore ? Math.max(0,(parent.width-heroCoreCaption.implicitWidth-4*root.densityScale-width)/2) : (parent.width-width)/2
                y: parent.horizontalCore ? (parent.height-height)/2 : parent.sculpted ? (parent.coreSpace-height)/2 : (parent.height-height)/2 - (root.aurea ? 10 * root.densityScale : 0)
                energy: root.host ? root.host.organismEnergy : 0.14
                visualEmphasis: root.host && root.host.coreEmphasis ? root.host.coreEmphasis("hero") : 1
                organismState: root.host ? root.host.organismState : "awake"
                accent: root.host ? root.host.coreAccent : "#33F2D2"
                secondary: root.host ? root.host.organismSecondary : "#75A5FF"
                active: root.host ? root.host.activePage === "overview" : true
                motionEnabled: root.motionEnabled
            }
            Column {
                id: heroCoreCaption
                x: parent.horizontalCore ? parent.width-width : (parent.width-width)/2
                y: parent.horizontalCore ? (parent.height-height)/2 : parent.height-height
                spacing: 0
                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    objectName: "heroCoreTitle"
                    text: "GigaCore"
                    color: root.tokens ? root.tokens.ink : "#E8F4FA"
                    font.family: root.tokens ? root.tokens.display : "Segoe UI"
                    font.pixelSize: Math.round(16 * root.textScale)
                    font.bold: true
                    font.letterSpacing: -0.5
                }
                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    objectName: "heroCoreSubtitle"
                    text: root.host ? root.host.tr("Живое ядро", "Living core") : "Living core"
                    color: root.tokens ? root.tokens.ink4 : "#7C99AB"
                    font.family: root.tokens ? root.tokens.text : "Segoe UI"
                    font.pixelSize: Math.round(9 * root.textScale)
                }
            }
        }

        Rectangle {
            objectName: "heroState"
            visible: root.aurea ? root.plan.showState : !root.tiny
            width: root.aurea ? root.plan.state : Math.min(200 * root.densityScale, parent.width * 0.3)
            height: stateColumn.implicitHeight + 18 * root.densityScale
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            radius: 12 * root.densityScale
            color: root.light ? "#F2F7FBFD" : "#D9071824"
            border.width: 1
            border.color: root.tokens ? root.tokens.lineSoft : "#1C414C"

            Column {
                id: stateColumn
                anchors.fill: parent
                anchors.margins: 9 * root.densityScale
                spacing: 5 * root.densityScale

                Text {
                    text: root.language === "en" ? "State · live" : "СОСТОЯНИЕ · СЕЙЧАС"
                    color: root.tokens ? root.tokens.ink4 : "#7C99AB"
                    font.family: root.tokens ? root.tokens.mono : "monospace"
                    font.pixelSize: Math.round(9 * root.textScale)
                    font.letterSpacing: 1.0
                    elide: Text.ElideRight
                }
                Rectangle {
                    width: parent.width
                    height: 26 * root.densityScale
                    radius: 7 * root.densityScale
                    color: root.light ? "#FFFFFF" : "#0B1E2A"
                    border.width: 1
                    border.color: root.tokens ? root.tokens.line : "#28556A"
                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 8 * root.densityScale
                        anchors.rightMargin: 6 * root.densityScale
                        Text {
                            objectName: "heroStateValue"
                            Layout.fillWidth: true
                            Layout.minimumWidth: 0
                            text: root.phaseLabel
                            color: root.tokens ? root.tokens.ink : "#E8F4FA"
                            font.family: root.tokens ? root.tokens.text : "Segoe UI"
                            font.pixelSize: Math.round(10.5 * root.textScale)
                            elide: Text.ElideRight
                        }
                        Text {
                            text: "\u25BE"
                            color: root.tokens ? root.tokens.ink3 : "#92ADBC"
                            font.pixelSize: Math.round(9 * root.textScale)
                        }
                    }
                }
                Button {
                    id: newTaskButton
                    objectName: "overviewNewTaskButton"
                    text: root.actionText
                    width: parent.width
                    height: 30 * root.densityScale
                    Accessible.name: root.host
                        ? root.host.tr("Перейти к вводу новой задачи", "Focus the new task field")
                        : root.actionText
                    onClicked: root.actionRequested()
                    background: Rectangle {
                        radius: 9 * root.densityScale
                        gradient: Gradient {
                            GradientStop { position: 0; color: root.tokens ? root.tokens.primary : "#33F2D2" }
                            GradientStop { position: 1; color: root.tokens ? root.tokens.primaryDeep : "#13A993" }
                        }
                    }
                    contentItem: Text {
                        text: newTaskButton.text
                        color: root.tokens ? root.tokens.actionInk : "#030B14"
                        font.family: root.tokens ? root.tokens.text : "Segoe UI"
                        font.pixelSize: Math.round(10 * root.textScale)
                        font.bold: true
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                        elide: Text.ElideRight
                    }
                }
            }
        }
    }

    GfStateBar {
        id: stateBar
        objectName: "heroStateBar"
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.leftMargin: root.horizontalPadding
        anchors.rightMargin: root.horizontalPadding
        anchors.bottomMargin: 9 * root.densityScale
        height: root.barHeight
        tokens: root.tokens
        textScale: root.textScale
        language: root.language
        phase: root.phase
    }
}
