pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls

// Native swatch miniature, not a second live renderer. Its four colours
// come from the same material tokens as the workspace it selects.
Button {
    id: tile
    required property var host
    required property ThemeTokens tokens
    required property string theme
    property int previewHeight: 86
    readonly property bool selected: bridge.appearanceTheme === theme
    readonly property bool animate: bridge.motionEnabled && !host.safeGraphics
    objectName: "settingsThemeButton_" + theme
    implicitHeight: previewHeight + 44
    padding: 6
    hoverEnabled: true
    Accessible.name: text
    Accessible.selected: selected
    onClicked: bridge.setAppearanceTheme(theme)
    Keys.onReturnPressed: click()
    Keys.onEnterPressed: click()
    scale: down && animate ? 0.966 : hovered && animate ? 1.012 : 1
    Behavior on scale {
        enabled: tile.animate
        NumberAnimation { duration: 135; easing.type: Easing.OutCubic }
    }

    ThemeTokens {
        id: sample
        themeName: tile.theme
    }

    background: Rectangle {
        radius: tile.tokens.radiusInner
        color: tile.selected ? tile.tokens.primaryTint : tile.hovered ? tile.tokens.surface3 : tile.tokens.surface2
        border.color: tile.visualFocus ? tile.tokens.ink
            : tile.selected ? tile.tokens.primaryInk : tile.hovered ? tile.tokens.controlLine : tile.tokens.line
        border.width: tile.visualFocus || tile.selected ? 2 : 1
        Behavior on color { enabled: tile.animate; ColorAnimation { duration: 130 } }
    }
    contentItem: Item {
        Rectangle {
            id: preview
            objectName: "settingsThemePreview_" + tile.theme
            width: parent.width
            height: tile.previewHeight
            radius: Math.max(6, tile.tokens.radiusInner - 4)
            color: sample.field
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0; color: Qt.tint(sample.field, sample.primaryTint) }
                GradientStop { position: 0.5; color: sample.field2 }
                GradientStop { position: 1; color: Qt.tint(sample.field, Qt.rgba(sample.lilac.r, sample.lilac.g, sample.lilac.b, 0.2)) }
            }
            // Paint only on exposure/resize, never on a frame timer.
            Canvas {
                id: rays
                anchors.fill: parent
                anchors.margins: 2
                onWidthChanged: requestPaint()
                onHeightChanged: requestPaint()
                onVisibleChanged: if (visible) requestPaint()
                onPaint: {
                    if (width <= 0 || height <= 0) return
                    const ctx = getContext("2d")
                    ctx.reset()
                    const ramp = ctx.createLinearGradient(0, 0, width, 0)
                    ramp.addColorStop(0, sample.primary.toString())
                    ramp.addColorStop(0.35, (sample.verdantTheme ? sample.amber : sample.mint).toString())
                    ramp.addColorStop(0.65, (sample.verdantTheme ? sample.primary : sample.cobalt).toString())
                    ramp.addColorStop(1, (sample.jubileeTheme ? sample.lilac : sample.aqua).toString())
                    ctx.strokeStyle = ramp
                    for (let k = -5; k <= 5; ++k) {
                        const t = k / 5
                        ctx.beginPath()
                        ctx.moveTo(0, height * (0.4 + t * 0.15))
                        ctx.bezierCurveTo(width * 0.33, height * (1.35 - t * 0.1),
                            width * 0.72, height * (-0.5 - t * 0.3), width, height * (0.57 + t * 0.22))
                        ctx.lineWidth = k === 0 ? 2 : 1
                        ctx.globalAlpha = k === 0 ? 0.92 : 0.42
                        ctx.stroke()
                    }
                }
            }
            Rectangle {
                x: 8; y: 8
                width: Math.round(parent.width * 0.23)
                height: parent.height - 16
                radius: 5
                color: sample.rail
                border.color: sample.lineStrong
                Column {
                    anchors.fill: parent
                    anchors.margins: 5
                    spacing: 5
                    Rectangle { width: parent.width; height: 5; radius: 2; color: sample.primary }
                    Rectangle { width: parent.width * 0.67; height: 3; radius: 1; color: sample.ink3; opacity: 0.6 }
                    Rectangle { width: parent.width * 0.83; height: 3; radius: 1; color: sample.ink3; opacity: 0.45 }
                }
            }
            Rectangle {
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                anchors.margins: 8
                width: parent.width * 0.55
                height: Math.round(parent.height * 0.32)
                radius: 5
                color: sample.surface3
                border.color: sample.lineStrong
                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    anchors.left: parent.left
                    anchors.leftMargin: 7
                    width: parent.width * 0.5; height: 3; radius: 1
                    color: sample.ink2; opacity: 0.8
                }
                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    anchors.right: parent.right
                    anchors.rightMargin: 6
                    width: 9; height: 9; radius: 5; color: sample.primary
                }
            }
        }
        Text {
            anchors.top: preview.bottom
            anchors.bottom: parent.bottom
            anchors.left: parent.left
            anchors.leftMargin: 5
            anchors.right: tick.left
            anchors.rightMargin: 3
            verticalAlignment: Text.AlignVCenter
            text: tile.text
            textFormat: Text.PlainText
            color: tile.selected ? (tile.tokens.light ? tile.tokens.primaryDeep : tile.tokens.primaryInk) : tile.tokens.ink
            font.family: tile.tokens.text
            font.pixelSize: Math.round(11.5 * tile.host.textScale)
            font.weight: Font.DemiBold
            elide: Text.ElideRight
        }
        Rectangle {
            id: tick
            anchors.top: preview.bottom
            anchors.topMargin: 8
            anchors.right: parent.right
            anchors.rightMargin: 5
            width: 16; height: 16; radius: 8
            color: tile.selected ? tile.tokens.primary : "transparent"
            border.color: tile.selected ? tile.tokens.primary : tile.tokens.ink3
            Text {
                anchors.centerIn: parent
                text: "✓"
                visible: tile.selected
                font.pixelSize: 12
                font.bold: true
                color: tile.tokens.actionInk
                Accessible.ignored: true
            }
        }
    }
}
