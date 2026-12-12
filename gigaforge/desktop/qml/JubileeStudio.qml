pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "JubileeReference.js" as JubileeReference

Item {
    id: root
    property var host
    property var visualSettings: ({})
    signal visualSettingsEdited(var values)
    implicitHeight: controls.implicitHeight
    readonly property bool safe: visualSettings.safeGraphics === true
    readonly property bool moving: !safe && bridge.motionEnabled && visualSettings.motion !== false

    function setValue(key, value) {
        const next = Object.assign({}, visualSettings)
        next[key] = value
        visualSettingsEdited(JubileeReference.unifiedVisual(next))
    }
    function tr(ru, en) { return host.tr(ru, en) }

    ThemeTokens {
        id: theme
        themeName: bridge.appearanceTheme
        light: bridge.isLightTheme
        compact: bridge.density === "compact"
        motion: bridge.motionEnabled
    }

    component Group: SettingsGroup {
        host: root.host
        tokens: theme
        Layout.fillWidth: true
        Layout.fillHeight: true
        Layout.minimumWidth: 0
        Layout.preferredWidth: 1
        Layout.alignment: Qt.AlignTop
    }
    component Hint: Text {
        Layout.fillWidth: true
        Layout.minimumWidth: 0
        textFormat: Text.PlainText
        color: theme.ink2
        font.family: theme.text
        font.pixelSize: Math.round(11 * root.host.textScale)
        lineHeight: 1.15
        wrapMode: Text.Wrap
    }

    component Quality: SettingsAction {
        required property string quality
        objectName: "settingsQuality_" + quality
        host: root.host
        tokens: theme
        accent: theme.lilacInk
        enabled: !root.safe
        selected: root.visualSettings.quality === quality
        onClicked: root.setValue("quality", quality)
        Layout.fillWidth: true
        Layout.minimumWidth: 0
        Layout.preferredWidth: 1
    }

    component LightLevel: ColumnLayout {
        id: level
        required property string key
        required property string title
        required property color tint
        required property int maximum
        Layout.fillWidth: true
        spacing: 0
        RowLayout {
            Layout.fillWidth: true
            Hint {
                text: level.title
                color: level.enabled ? theme.ink : theme.ink3
                font.weight: Font.Medium
            }
            Hint {
                text: Math.round(track.value) + "%"
                color: level.enabled ? level.tint : theme.ink3
                font.family: theme.mono
                Layout.fillWidth: false
            }
        }
        Slider {
            id: track
            objectName: "settingsLevel_" + level.key
            Accessible.name: level.title
            Layout.fillWidth: true
            implicitHeight: 38
            horizontalPadding: 1
            from: 0
            to: level.maximum
            stepSize: 1
            value: Number(root.visualSettings[level.key] || 0)
            onMoved: root.setValue(level.key, Math.round(value))
            background: Rectangle {
                x: track.leftPadding
                y: (track.height - height) / 2
                width: track.availableWidth
                height: 6
                radius: 3
                color: theme.field
                border.color: theme.lineStrong
                Rectangle {
                    width: track.visualPosition * parent.width
                    height: parent.height
                    radius: parent.radius
                    gradient: Gradient {
                        orientation: Gradient.Horizontal
                        GradientStop { position: 0; color: track.enabled ? theme.primary : theme.line }
                        GradientStop { position: 1; color: track.enabled ? level.tint : theme.lineStrong }
                    }
                }
            }
            handle: Rectangle {
                x: track.leftPadding + track.visualPosition * (track.availableWidth - width)
                y: (track.height - height) / 2
                implicitWidth: 21
                implicitHeight: 21
                radius: 11
                color: track.enabled ? level.tint : theme.ink3
                border.color: track.visualFocus ? theme.ink : theme.field2
                border.width: track.visualFocus ? 3 : 2
                scale: root.moving && track.pressed ? 1.18 : 1
                Behavior on scale {
                    enabled: root.moving
                    NumberAnimation { duration: 95 }
                }
            }
        }
    }

    GridLayout {
        id: controls
        width: parent.width
        columns: width < 670 ? 1 : 2
        columnSpacing: 12
        rowSpacing: 12

        Group {
            title: root.tr("Световые волны", "Light waves")
            note: "Jubilee"
            SettingsToggle {
                objectName: "settingsLightMotion"
                host: root.host
                tokens: theme
                Layout.fillWidth: true
                enabled: !root.safe
                checked: root.visualSettings.motion !== false
                onToggled: root.setValue("motion", checked)
                text: root.tr("Анимация света", "Animate lighting")
                Accessible.description: root.tr("Общая настройка движения также действует.", "The global motion setting also applies.")
            }
            LightLevel {
                key: "intensity"
                title: root.tr("Яркость", "Intensity")
                tint: theme.amberInk
                maximum: 100
                enabled: !root.safe
            }
            LightLevel {
                key: "speed"
                title: root.tr("Скорость", "Speed")
                tint: theme.lilacInk
                maximum: 200
                enabled: !root.safe
            }
            Hint {
                text: root.safe
                    ? root.tr("Световые эффекты отключены в безопасном режиме.", "Safe graphics disables lighting effects.")
                    : !bridge.motionEnabled
                    ? root.tr("Анимация приостановлена. Включите «Плавные переходы» на вкладке «Стиль».",
                              "Animation paused. Enable Motion effects in Style.")
                    : root.tr("Яркость и скорость меняются сразу. Для статичного света выключите анимацию.",
                              "Adjustments apply immediately. Turn off animation for a still background.")
            }
        }

        Group {
            title: root.tr("Качество графики", "Render quality")
            accent: theme.lilacInk
            RowLayout {
                Layout.fillWidth: true
                spacing: 6
                Quality { quality: "eco"; text: root.tr("Эконом", "Eco") }
                Quality { quality: "balanced"; text: root.tr("Баланс", "Balanced") }
                Quality { quality: "high"; text: root.tr("Высокое", "High") }
            }
            Hint {
                text: root.visualSettings.quality === "eco"
                    ? root.tr("Меньше деталей, чтобы снизить нагрузку на устройство.", "Fewer details to reduce device load.")
                    : root.visualSettings.quality === "high"
                    ? root.tr("Больше световых нитей, если позволяет производительность.", "More light strands when performance permits.")
                    : root.tr("Детализация подстраивается под нагрузку.", "Detail adapts to the current load.")
            }
            Rectangle { Layout.fillWidth: true; implicitHeight: 1; color: theme.line }
            SettingsToggle {
                objectName: "safeGraphicsPreference"
                host: root.host
                tokens: theme
                Layout.fillWidth: true
                enabled: !root.host.graphicsForced
                checked: root.safe
                onToggled: root.setValue("safeGraphics", checked)
                text: root.tr("Безопасная графика", "Safe graphics")
                Accessible.description: safetyNote.text
            }
            Hint {
                id: safetyNote
                text: root.host.graphicsForced
                    ? root.tr("Временный режим. Чтобы вернуть обычную графику, перезапустите без GIGAFORGE_SAFE_GRAPHICS=1.",
                              "Temporary override. To restore normal graphics, restart without GIGAFORGE_SAFE_GRAPHICS=1.")
                    : root.tr("Статический фон без WebEngine и световых шейдеров.",
                              "Static background without WebEngine or light shaders.")
            }
        }

        Group {
            Layout.columnSpan: controls.columns
            title: root.tr("Рендеринг", "Renderer")
            accent: root.host.graphicsQualityPressure === 0 ? theme.mintInk
                : root.host.graphicsQualityPressure === 1 ? theme.aquaInk : theme.amberInk
            note: "LOD " + Math.round(root.host.graphicsRenderScale * 100) + "%  ·  "
                + Math.round(root.host.graphicsRenderedPixels / 100000) / 10 + " MP"
            Hint {
                objectName: "settingsRendererStatus"
                text: root.host.graphicsRenderer
                font.family: theme.mono
                color: root.host.photonicReferenceActive ? theme.primaryInk : theme.ink2
            }
            Hint {
                visible: root.host.graphicsRenderer.indexOf(root.host.graphicsReferenceStatus) < 0
                    && ["ready", "inactive-theme", "safe-graphics", "light-off"].indexOf(root.host.graphicsReferenceStatus) < 0
                text: root.tr("Статус светового движка: ", "Light engine status: ") + root.host.graphicsReferenceStatus
            }
            RowLayout {
                Layout.fillWidth: true
                Hint {
                    text: root.host.jubileeDesignRevision
                    color: theme.ink3
                    font.family: theme.mono
                    font.pixelSize: Math.round(10 * root.host.textScale)
                }
                SettingsAction {
                    objectName: "settingsLightingReset"
                    host: root.host
                    tokens: theme
                    text: root.tr("Сбросить свет", "Reset lighting")
                    Accessible.description: root.tr("Сохраняет выбор анимации и безопасной графики.", "Keeps animation and safe graphics preferences.")
                    onClicked: root.visualSettingsEdited(JubileeReference.resetUnifiedVisual(root.visualSettings))
                }
            }
        }
    }
}
