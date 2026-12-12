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

    function setValue(key, value) {
        const next = Object.assign({}, visualSettings)
        next[key] = value
        visualSettingsEdited(JubileeReference.unifiedVisual(next))
    }
    function tr(ru, en) { return host.tr(ru, en) }

    ThemeTokens {
        id: tokens
        themeName: bridge.appearanceTheme
        light: bridge.isLightTheme
        compact: bridge.density === "compact"
        motion: bridge.motionEnabled
    }

    ColumnLayout {
        id: controls
        anchors.fill: parent
        spacing: 10 * root.host.densityScale
        Text {
            text: "JUBILEE · " + root.tr("ЕДИНАЯ АДАПТИВНАЯ СРЕДА", "UNIFIED ADAPTIVE ENVIRONMENT")
            color: tokens.primary
            font.family: tokens.display
            font.pixelSize: Math.round(12 * root.host.textScale)
            font.bold: true
            wrapMode: Text.WordWrap
            Layout.fillWidth: true
        }
        Text {
            text: root.tr("Свет, форма, материалы и внимание адаптируются к текущей деятельности. Художественные подсистемы работают вместе, без выбора пресетов.",
                          "Light, form, materials and attention adapt to the current activity. Artistic subsystems work together without presets.")
            color: tokens.ink2
            font.family: tokens.text
            font.pixelSize: Math.round(11 * root.host.textScale)
            wrapMode: Text.WordWrap
            Layout.fillWidth: true
        }
        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 1
            color: tokens.line
        }
        CheckBox {
            text: root.tr("Анимация света", "Light animation")
            enabled: root.visualSettings.safeGraphics !== true
            checked: root.visualSettings.motion !== false
            onToggled: root.setValue("motion", checked)
            Accessible.description: root.tr("Системная настройка уменьшенного движения также действует.", "The global reduced-motion setting still applies.")
        }
        Repeater {
            model: [{key:"intensity",ru:"Интенсивность света",en:"Light intensity",max:100},
                    {key:"speed",ru:"Скорость движения",en:"Motion speed",max:200}]
            delegate: RowLayout {
                required property var modelData
                Layout.fillWidth: true
                Text {
                    text: root.tr(modelData.ru, modelData.en)
                    color: tokens.ink2
                    font.pixelSize: Math.round(11 * root.host.textScale)
                    Layout.preferredWidth: 140 * root.host.densityScale
                    elide: Text.ElideRight
                }
                Slider {
                    enabled: root.visualSettings.safeGraphics !== true
                    Layout.fillWidth: true
                    from: 0
                    to: modelData.max
                    stepSize: 1
                    value: Number(root.visualSettings[modelData.key] || 0)
                    Accessible.name: root.tr(modelData.ru, modelData.en)
                    onMoved: root.setValue(modelData.key, Math.round(value))
                }
                Text {
                    text: Math.round(Number(root.visualSettings[modelData.key] || 0)) + "%"
                    color: tokens.ink2
                    font.family: tokens.mono
                    font.pixelSize: Math.round(10 * root.host.textScale)
                    Layout.preferredWidth: 38 * root.host.densityScale
                }
            }
        }
        RowLayout {
            Layout.fillWidth: true
            Text {
                text: root.tr("Режим", "Mode")
                color: tokens.ink2
                font.pixelSize: Math.round(11 * root.host.textScale)
                Layout.fillWidth: true
            }
            ComboBox {
                enabled: root.visualSettings.safeGraphics !== true
                textRole: "label"
                valueRole: "key"
                model: [
                    { key:"eco", label:root.tr("Быстрый", "Performance") },
                    { key:"balanced", label:root.tr("Адаптивный", "Adaptive") },
                    { key:"high", label:root.tr("Детальный", "Detailed") }
                ]
                currentIndex: Math.max(0, ["eco","balanced","high"].indexOf(root.visualSettings.quality))
                Accessible.name: root.tr("Режим производительности", "Performance mode")
                onActivated: root.setValue("quality", currentValue)
            }
        }
        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 1
            color: tokens.line
        }
        Text {
            text: root.tr("Быстрый — минимум нагрузки. Адаптивный — баланс. Детальный — больше волокон при достаточной производительности. Все режимы сохраняют одну композицию.", "Performance — lowest load. Adaptive — balance. Detailed — more fibers when performance permits. All modes share one composition.")
            color: tokens.ink2
            font.pixelSize: Math.round(10 * root.host.textScale)
            wrapMode: Text.WordWrap
            Layout.fillWidth: true
        }
        CheckBox {
            objectName: "safeGraphicsPreference"
            enabled: !root.host.graphicsForced
            text: root.tr("Безопасная графика", "Safe graphics")
            checked: root.visualSettings.safeGraphics === true
            onToggled: root.setValue("safeGraphics", checked)
            Accessible.description: root.tr("Статический фон без WebEngine и световых шейдеров.", "Static background without WebEngine or light shaders.")
        }
        Text {
            visible: root.visualSettings.safeGraphics === true
            text: root.host.graphicsForced
                ? root.tr("Временный режим запуска. Чтобы вернуть обычную графику, перезапустите без GIGAFORGE_SAFE_GRAPHICS=1.",
                          "Temporary startup override. To restore normal graphics, restart without GIGAFORGE_SAFE_GRAPHICS=1.")
                : root.tr("Статический фон. Снимите флажок, чтобы вернуть световые эффекты.",
                          "Static background. Uncheck to restore lighting effects.")
            color: tokens.ink2
            font.pixelSize: Math.round(10 * root.host.textScale)
            wrapMode: Text.WordWrap
            Layout.fillWidth: true
        }
        Text {
            text: root.tr("Рендерер: ", "Renderer: ") + root.host.graphicsRenderer
            color: root.host.photonicReferenceActive ? tokens.primary : tokens.ink2
            font.family: tokens.mono
            font.pixelSize: Math.round(10 * root.host.textScale)
            wrapMode: Text.WrapAnywhere
            Layout.fillWidth: true
            Accessible.name: text
        }
        Text {
            visible: root.host.graphicsReferenceStatus !== "ready"
                && root.host.graphicsReferenceStatus !== "inactive-theme"
                && root.host.graphicsReferenceStatus !== "safe-graphics"
                && root.host.graphicsReferenceStatus !== "light-off"
            text: root.tr("Оригинальный световой движок пока не подтверждён: ", "Original light engine not yet confirmed: ")
                + root.host.graphicsReferenceStatus
            color: tokens.ink2
            font.pixelSize: Math.round(10 * root.host.textScale)
            wrapMode: Text.WrapAnywhere
            Layout.fillWidth: true
        }
        RowLayout {
            Layout.fillWidth: true
            Text {
                text: root.host.jubileeDesignRevision
                color: tokens.ink3
                font.family: tokens.mono
                font.pixelSize: Math.round(9 * root.host.textScale)
                Layout.fillWidth: true
            }
            Button {
                text: root.tr("Восстановить параметры", "Reset preferences")
                onClicked: root.visualSettingsEdited(JubileeReference.resetUnifiedVisual(root.visualSettings))
            }
        }
    }
}
