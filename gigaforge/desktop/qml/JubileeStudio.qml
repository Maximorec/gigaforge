pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

import "JubileeReference.js" as JubileeReference

Item {
    id: root

    property var host
    property var visualSettings: ({})
    property string activeSection: "appearance"
    property string searchText: ""
    signal visualSettingsEdited(var values)

    readonly property var section: {
        for (let index = 0; index < JubileeReference.sections.length; index++) {
            if (JubileeReference.sections[index].key === activeSection)
                return JubileeReference.sections[index]
        }
        return JubileeReference.sections[0]
    }
    readonly property var visibleSettingKeys: {
        const query = searchText.trim().toLocaleLowerCase()
        if (!query)
            return section.keys
        return JubileeReference.studioKeys.filter(function(key) {
            return root.labelFor(key).toLocaleLowerCase().indexOf(query) >= 0
                || key.toLocaleLowerCase().indexOf(query) >= 0
        })
    }

    function setValue(key, value) {
        const next = Object.assign({}, visualSettings)
        next[key] = value
        visualSettingsEdited(next)
    }

    function applyPreset(preset) {
        if (!preset || !preset.values)
            return
        const next = JubileeReference.applyProfile(visualSettings, preset.values)
        visualSettingsEdited(next)
    }

    function labelFor(key) {
        const labels = {
            theme: ["Световая среда", "Lighting environment"],
            spectrum: ["Спектр", "Spectrum"],
            profile: ["Профиль", "Profile"],
            quality: ["Качество", "Quality"],
            adaptive: ["Адаптация", "Adaptive quality"],
            renderer: ["Рендерер", "Renderer"],
            semanticChoreography: ["Семантический свет", "Semantic lighting"],
            aureaComposition: ["Композиция Aurea", "Aurea composition"],
            smartComposition: ["Адаптивное внимание", "Adaptive attention"],
            sculptedAnatomy: ["Пластика Anima", "Anima anatomy"],
            materialDesign: ["Материалы Materia", "Materia surfaces"],
            spatialMorph: ["Морфинг Morphos", "Morphos continuity"],
            luxOptics: ["Оптика Lux", "Lux optics"],
            harmonia: ["Гармония света", "Light harmony"],
            palette: ["Палитра", "Palette"],
            colorA: ["Цвет A", "Color A"],
            colorB: ["Цвет B", "Color B"],
            colorC: ["Цвет C", "Color C"],
            colorD: ["Цвет D", "Color D"],
            colorE: ["Цвет E", "Color E"],
            motion: ["Анимация", "Motion"],
            stateReactive: ["Реакция на состояние", "State reactive"],
            contextPhysics: ["Физика контекста", "Context physics"],
            readingCalm: ["Спокойствие чтения", "Reading calm"],
            densityMode: ["Плотность", "Density"],
            fiberSilk: ["Шёлковые волокна", "Silk fibers"],
            silkFolds: ["Складки шёлка", "Silk folds"],
            core3d: ["Объёмное ядро", "3D core"],
            coreMorph: ["Морфинг ядра", "Core morph"],
            coreEvolution: ["Эволюция ядра", "Core evolution"],
            lightFocus: ["Фокус света", "Light focus"],
            aetherGlass: ["Эфирное стекло", "Aether glass"],
            glassDepth: ["Глубина стекла", "Glass depth"],
            frameBudget: ["Бюджет кадров", "Frame budget"]
        }
        const translated = labels[key]
        if (translated)
            return root.host.lang === "en" ? translated[1] : translated[0]
        return key.replace(/([a-z])([A-Z])/g, "$1 $2")
            .replace(/^./, function(value) { return value.toUpperCase() })
    }

    ThemeTokens {
        id: tokens
        themeName: bridge.appearanceTheme
        light: bridge.isLightTheme
        compact: bridge.density === "compact"
        motion: bridge.motionEnabled
    }

    ColumnLayout {
        anchors.fill: parent
        spacing: 8 * root.host.densityScale

        RowLayout {
            Layout.fillWidth: true
            Text {
                text: "JUBILEE · " + root.host.tr("ВИЗУАЛЬНАЯ СРЕДА", "VISUAL ENVIRONMENT")
                color: tokens.primary
                font.family: tokens.mono
                font.pixelSize: Math.round(9 * root.host.textScale)
                font.bold: true
                font.letterSpacing: 1.1
                Layout.fillWidth: true
            }
            TextField {
                id: studioSearch
                Layout.preferredWidth: 170 * root.host.densityScale
                Layout.preferredHeight: 28 * root.host.densityScale
                placeholderText: root.host.tr("Найти настройку…", "Find a setting…")
                selectByMouse: true
                color: tokens.ink2
                font.family: tokens.text
                font.pixelSize: Math.round(8.5 * root.host.textScale)
                onTextChanged: root.searchText = text
                background: Rectangle {
                    radius: tokens.radiusControl
                    color: tokens.surface2
                    border.color: studioSearch.activeFocus ? tokens.primary : tokens.controlLine
                }
            }
            Text {
                text: String(JubileeReference.studioKeys.length)
                    + root.host.tr(" параметров", " controls")
                color: tokens.ink3
                font.family: tokens.mono
                font.pixelSize: Math.round(8.5 * root.host.textScale)
            }
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 5 * root.host.densityScale
            Repeater {
                model: [
                    { preset: "Jubilee Focus", label: "Focus" },
                    { preset: "Harmonia · Unified Atelier", label: "Harmonia" },
                    { preset: "Jubilee Living", label: "Living" },
                    { preset: "Jubilee Prism", label: "Prism" }
                ]
                delegate: Button {
                    id: presetButton
                    required property var modelData
                    Layout.fillWidth: true
                    Layout.preferredHeight: 30 * root.host.densityScale
                    text: modelData.label
                    onClicked: {
                        for (let index = 0; index < JubileeReference.studioPresets.length; index++) {
                            const preset = JubileeReference.studioPresets[index]
                            if (preset.name === modelData.preset) {
                                root.applyPreset(preset)
                                break
                            }
                        }
                    }
                    background: Rectangle {
                        radius: tokens.radiusControl
                        color: presetButton.hovered ? tokens.primaryTint : tokens.surface
                        border.color: presetButton.hovered ? tokens.lineStrong : tokens.line
                    }
                    contentItem: Text {
                        text: presetButton.text
                        color: tokens.ink2
                        font.family: tokens.text
                        font.pixelSize: Math.round(9 * root.host.textScale)
                        font.bold: true
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                    }
                }
            }
            Button {
                id: resetButton
                Layout.preferredHeight: 30 * root.host.densityScale
                text: root.host.tr("Сброс", "Reset")
                onClicked: root.visualSettingsEdited(JubileeReference.applyProfile(root.visualSettings, JubileeReference.factoryVisual()))
                background: Rectangle {
                    radius: tokens.radiusControl
                    color: resetButton.hovered ? tokens.surface2 : "transparent"
                    border.color: tokens.line
                }
                contentItem: Text {
                    text: resetButton.text
                    color: tokens.ink3
                    font.family: tokens.text
                    font.pixelSize: Math.round(8.5 * root.host.textScale)
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                    leftPadding: 8
                    rightPadding: 8
                }
            }
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 3 * root.host.densityScale
            Repeater {
                model: JubileeReference.sections
                delegate: Button {
                    id: sectionButton
                    required property var modelData
                    Layout.fillWidth: true
                    Layout.preferredHeight: 29 * root.host.densityScale
                    padding: 3
                    onClicked: root.activeSection = modelData.key
                    background: Rectangle {
                        radius: tokens.radiusControl
                        color: root.activeSection === sectionButton.modelData.key
                            ? tokens.primaryTint : sectionButton.hovered ? tokens.surface2 : "transparent"
                        border.color: root.activeSection === sectionButton.modelData.key
                            ? tokens.lineStrong : "transparent"
                    }
                    contentItem: Text {
                        text: root.host.lang === "en" ? sectionButton.modelData.en : sectionButton.modelData.ru
                        color: root.activeSection === sectionButton.modelData.key ? tokens.ink : tokens.ink3
                        font.family: tokens.text
                        font.pixelSize: Math.round(8 * root.host.textScale)
                        font.bold: root.activeSection === sectionButton.modelData.key
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                        elide: Text.ElideRight
                    }
                }
            }
        }

        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 1
            color: tokens.line
        }

        ScrollView {
            id: settingsScroll
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            contentWidth: availableWidth
            ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }

            ColumnLayout {
                width: settingsScroll.availableWidth
                spacing: 5 * root.host.densityScale

                Text {
                    visible: root.activeSection === "workspace"
                    text: root.host.tr(
                        "Выберите один из встроенных профилей Jubilee. Настройки не изменяют разрешения runtime.",
                        "Choose a built-in Jubilee profile. Visual presets do not change runtime permissions."
                    )
                    color: tokens.ink3
                    font.family: tokens.text
                    font.pixelSize: Math.round(9 * root.host.textScale)
                    wrapMode: Text.WordWrap
                    Layout.fillWidth: true
                }

                GridLayout {
                    visible: root.activeSection === "workspace"
                    Layout.fillWidth: true
                    columns: 2
                    columnSpacing: 6 * root.host.densityScale
                    rowSpacing: 5 * root.host.densityScale
                    Repeater {
                        model: JubileeReference.studioPresets
                        delegate: Button {
                            id: workspacePresetButton
                            required property var modelData
                            Layout.fillWidth: true
                            Layout.preferredHeight: 34 * root.host.densityScale
                            text: modelData.name
                            onClicked: root.applyPreset(modelData)
                            background: Rectangle {
                                radius: tokens.radiusControl
                                color: workspacePresetButton.hovered ? tokens.primaryTint : tokens.surface
                                border.color: workspacePresetButton.hovered ? tokens.lineStrong : tokens.line
                            }
                            contentItem: Text {
                                text: workspacePresetButton.text
                                color: tokens.ink2
                                font.family: tokens.text
                                font.pixelSize: Math.round(8.5 * root.host.textScale)
                                horizontalAlignment: Text.AlignHCenter
                                verticalAlignment: Text.AlignVCenter
                                elide: Text.ElideRight
                            }
                        }
                    }
                }

                Repeater {
                    model: root.activeSection === "workspace" && !root.searchText.trim()
                        ? [] : root.visibleSettingKeys
                    delegate: Rectangle {
                        id: settingRow
                        required property string modelData
                        property string settingKey: modelData
                        readonly property var settingOptions: JubileeReference.optionValues(settingKey)
                        readonly property var settingRange: JubileeReference.ranges[settingKey]
                            || [0, 150]
                        Layout.fillWidth: true
                        Layout.preferredHeight: settingKey.indexOf("color") === 0
                            ? 44 * root.host.densityScale : 48 * root.host.densityScale
                        radius: tokens.radiusInner
                        color: tokens.surface
                        border.color: tokens.lineSoft

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 9 * root.host.densityScale
                            anchors.rightMargin: 9 * root.host.densityScale
                            spacing: 8 * root.host.densityScale

                            ColumnLayout {
                                Layout.preferredWidth: 116 * root.host.densityScale
                                spacing: 1
                                Text {
                                    text: root.labelFor(settingRow.settingKey)
                                    color: tokens.ink2
                                    font.family: tokens.text
                                    font.pixelSize: Math.round(8.5 * root.host.textScale)
                                    elide: Text.ElideRight
                                    Layout.fillWidth: true
                                }
                                Text {
                                    visible: settingRow.settingOptions.length === 0
                                        && typeof root.visualSettings[settingRow.settingKey] === "number"
                                    text: Number(root.visualSettings[settingRow.settingKey]).toFixed(0) + "%"
                                    color: tokens.ink4
                                    font.family: tokens.mono
                                    font.pixelSize: Math.round(7.5 * root.host.textScale)
                                }
                            }

                            Slider {
                                visible: typeof root.visualSettings[settingRow.settingKey] === "number"
                                Layout.fillWidth: true
                                from: settingRow.settingRange[0]
                                to: settingRow.settingRange[1]
                                stepSize: 1
                                value: Number(root.visualSettings[settingRow.settingKey])
                                onMoved: root.setValue(settingRow.settingKey, Math.round(value))
                            }

                            ComboBox {
                                id: settingChoice
                                visible: settingRow.settingOptions.length > 0
                                Layout.fillWidth: true
                                Layout.preferredHeight: 30 * root.host.densityScale
                                model: settingRow.settingOptions
                                currentIndex: Math.max(0, settingRow.settingOptions.indexOf(
                                    root.visualSettings[settingRow.settingKey]))
                                onActivated: function(index) {
                                    root.setValue(settingRow.settingKey, settingRow.settingOptions[index])
                                }
                                font.family: tokens.text
                                font.pixelSize: Math.round(8.5 * root.host.textScale)
                                background: Rectangle {
                                    radius: tokens.radiusControl
                                    color: tokens.surface2
                                    border.color: settingChoice.activeFocus ? tokens.primary : tokens.controlLine
                                }
                                contentItem: Text {
                                    leftPadding: 8
                                    rightPadding: settingChoice.indicator.width + 8
                                    text: settingChoice.displayText
                                    color: tokens.ink2
                                    font: settingChoice.font
                                    verticalAlignment: Text.AlignVCenter
                                    elide: Text.ElideRight
                                }
                                indicator: Text {
                                    x: settingChoice.width - width - 8
                                    y: (settingChoice.height - height) / 2
                                    text: "⌄"
                                    color: tokens.ink3
                                    font.pixelSize: Math.round(12 * root.host.textScale)
                                }
                                delegate: ItemDelegate {
                                    id: optionDelegate
                                    required property int index
                                    required property string modelData
                                    width: settingChoice.width
                                    highlighted: settingChoice.highlightedIndex === index
                                    contentItem: Text {
                                        text: optionDelegate.modelData
                                        color: tokens.ink2
                                        font: settingChoice.font
                                        verticalAlignment: Text.AlignVCenter
                                    }
                                    background: Rectangle {
                                        color: optionDelegate.highlighted
                                            ? tokens.primaryTint : tokens.surface2
                                    }
                                }
                                popup.background: Rectangle {
                                    radius: tokens.radiusControl
                                    color: tokens.surface2
                                    border.color: tokens.lineStrong
                                }
                            }

                            TextField {
                                visible: settingRow.settingKey.indexOf("color") === 0
                                Layout.fillWidth: true
                                Layout.preferredHeight: 30 * root.host.densityScale
                                text: String(root.visualSettings[settingRow.settingKey] || "#000000")
                                selectByMouse: true
                                maximumLength: 9
                                color: tokens.ink2
                                font.family: tokens.mono
                                font.pixelSize: Math.round(8.5 * root.host.textScale)
                                onEditingFinished: {
                                    if (/^#[0-9a-fA-F]{6}([0-9a-fA-F]{2})?$/.test(text))
                                        root.setValue(settingRow.settingKey, text)
                                }
                                background: Rectangle {
                                    radius: tokens.radiusControl
                                    color: tokens.surface2
                                    border.color: parent.activeFocus ? tokens.primary : tokens.controlLine
                                }
                            }

                            Switch {
                                visible: typeof root.visualSettings[settingRow.settingKey] === "boolean"
                                checked: !!root.visualSettings[settingRow.settingKey]
                                onToggled: root.setValue(settingRow.settingKey, checked)
                            }
                        }
                    }
                }
            }
        }
    }
}
