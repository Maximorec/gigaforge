pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import QtQuick.Dialogs
import QtCore

import "JubileeReference.js" as JubileeReference

Item {
    id: root

    property var host
    property var visualSettings: ({})
    property string activeSection: "appearance"
    property string searchText: ""
    signal visualSettingsEdited(var values)
    property string profileNotice: ""
    readonly property var userProfiles: {
        try {
            const parsed = JSON.parse(profileStore.entries)
            if (!Array.isArray(parsed)) return []
            return parsed.slice(0, 24).map(function(item) {
                return JubileeReference.decodeProfile(JSON.stringify({schema:"gigaforge.visual-preset",version:1,name:item.name,values:item.values}))
            }).filter(function(item) { return item !== null })
        } catch (error) { return [] }
    }
    function storeProfile(profile) {
        const next = userProfiles.slice()
        const index = next.findIndex(function(item) { return item.name === profile.name })
        if (index >= 0) next[index] = profile
        else if (next.length < 24) next.push(profile)
        else { profileNotice = host.tr("Лимит: 24 профиля", "Limit: 24 profiles"); return false }
        profileStore.entries = JSON.stringify(next)
        profileNotice = host.tr("Профиль сохранён · ", "Profile saved · ") + profile.name
        return true
    }
    Settings { id: profileStore; category: "JubileeProfiles"; property string entries: "[]" }
    FileDialog {
        id: importProfileDialog
        title: root.host.tr("Импорт визуального профиля", "Import visual profile")
        fileMode: FileDialog.OpenFile
        nameFilters: ["Jubilee profile (*.json)"]
        onAccepted: {
            const profile = JubileeReference.decodeProfile(bridge.readJubileePreset(String(selectedFile)))
            if (!profile) { root.profileNotice = root.host.tr("Не удалось прочитать профиль", "Invalid or unreadable profile"); return }
            if (root.storeProfile(profile)) root.applyPreset(profile)
        }
    }
    FileDialog {
        id: exportProfileDialog
        title: root.host.tr("Экспорт визуального профиля", "Export visual profile")
        fileMode: FileDialog.SaveFile
        defaultSuffix: "json"
        nameFilters: ["Jubilee profile (*.json)"]
        onAccepted: {
            const name = profileName.text.trim().slice(0,80) || "Jubilee"
            const payload = JSON.stringify({schema:"gigaforge.visual-preset",version:1,name:name,
                values:JubileeReference.visualSnapshot(root.visualSettings)})
            root.profileNotice = bridge.writeJubileePreset(String(selectedFile), payload)
                ? root.host.tr("Профиль экспортирован", "Profile exported")
                : root.host.tr("Не удалось записать профиль", "Could not write profile")
        }
    }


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
        return JubileeReference.visualKeys.filter(function(key) {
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
        visualSettingsEdited(JubileeReference.applyProfile(visualSettings, preset.values))
    }

    function labelFor(key) {
        const labels = {
            theme: ["Световая среда", "Lighting environment"],
            spectrum: ["Спектр", "Spectrum"],
            profile: ["Профиль", "Profile"],
            quality: ["Качество", "Quality"],
            adaptive: ["Адаптация", "Adaptive quality"],
            renderer: ["Рендерер", "Renderer"],
            palette: ["Палитра", "Palette"],
            colorA: ["Цвет A", "Color A"],
            colorB: ["Цвет B", "Color B"],
            colorC: ["Цвет C", "Color C"],
            colorD: ["Цвет D", "Color D"],
            colorE: ["Цвет E", "Color E"],
            motion: ["Анимация", "Motion"],
            aureaComposition: ["Композиция Aurea", "Aurea composition"],
            harmonia: ["Единая композиция Harmonia", "Harmonia unified composition"],
            luxOptics: ["Оптика Lux", "Lux spectral optics"],
            spatialMorph: ["Морфогенез пространства", "Spatial morphogenesis"],
            materialDesign: ["Материалы Materia", "Materia optical materials"],
            temporalDesign: ["Режиссура Tempo", "Tempo living sequence"],
            sculptedAnatomy: ["Пластика Anima", "Anima sculpted anatomy"],
            smartComposition: ["Адаптивная композиция Forma", "Forma adaptive composition"],
            semanticChoreography: ["Семантическая хореография", "Semantic choreography"],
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

    component StudioAction: Button {
        id: action
        implicitHeight: 30 * root.host.densityScale
        background: Rectangle {
            radius: tokens.radiusControl
            color: action.down ? tokens.surface3 : action.hovered ? tokens.primaryTint : tokens.surface2
            border.color: action.activeFocus || action.hovered ? tokens.primary : tokens.line
            opacity: action.enabled ? 1 : 0.55
        }
        contentItem: Text {
            text: action.text
            color: action.enabled ? tokens.ink : tokens.ink3
            font.family: tokens.text
            font.pixelSize: Math.round(9 * root.host.textScale)
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
            elide: Text.ElideRight
        }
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
                text: String(JubileeReference.visualKeys.length)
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
                    { preset: "Tempo · Living Sequence", label: "Tempo" },
                    { preset: "Anima · Sculpted Intelligence", label: "Anima" },
                    { preset: "Forma · Adaptive Atelier", label: "Forma" },
                    { preset: "Jubilee Focus", label: "Focus" },
                    { preset: "Apotheosis Aurora", label: "Aurora" },
                    { preset: "Apotheosis Prism", label: "Prism" }
                ]
                delegate: Button {
                    id: presetButton
                    required property var modelData
                    Layout.fillWidth: true
                    Layout.preferredHeight: 30 * root.host.densityScale
                    text: modelData.label
                    onClicked: {
                        for (let index = 0; index < JubileeReference.builtPresets.length; index++) {
                            const preset = JubileeReference.builtPresets[index]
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
                onClicked: root.visualSettingsEdited(JubileeReference.applyProfile(root.visualSettings, {}))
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

                // Compact still-life preview: no extra animation or GPU passes.
                Canvas {
                    id: profilePreview
                    visible: root.activeSection === "workspace"
                    Layout.fillWidth: true
                    Layout.preferredHeight: 76 * root.host.densityScale
                    onPaint: {
                        const ctx = getContext("2d")
                        ctx.reset(); ctx.clearRect(0,0,width,height)
                        ctx.fillStyle = "#07131f"; ctx.fillRect(0,0,width,height)
                        const colours = JubileeReference.paletteFor(root.visualSettings)
                        const gradient = ctx.createLinearGradient(0,0,width,0)
                        for (let i=0;i<colours.length;i++) gradient.addColorStop(i/Math.max(1,colours.length-1),colours[i])
                        ctx.strokeStyle = gradient
                        for (let strand=-10;strand<=10;strand++) {
                            ctx.beginPath(); ctx.globalAlpha = 0.18 + 0.56*(1-Math.abs(strand)/11)
                            ctx.lineWidth = strand===0 ? 1.8 : 0.65
                            for (let i=0;i<=100;i++) {
                                const u=i/100, x=width*u
                                const y=height*(0.47+0.15*Math.sin(u*11-1.3)+0.05*Math.cos(u*23))
                                    + strand*height*0.024*(0.1+0.9*Math.sin(Math.PI*u)**2)*Math.cos(u*7+0.4)
                                if (i===0) ctx.moveTo(x,y); else ctx.lineTo(x,y)
                            }
                            ctx.stroke()
                        }
                        ctx.globalAlpha=1
                        const bar=width/colours.length
                        for (let i=0;i<colours.length;i++) {ctx.fillStyle=colours[i];ctx.fillRect(i*bar,height-4,bar+1,4)}
                    }
                    onWidthChanged: requestPaint()
                    onHeightChanged: requestPaint()
                    onVisibleChanged: if (visible) requestPaint()
                    Connections { target: root; function onVisualSettingsChanged() { profilePreview.requestPaint() } }
                }
                RowLayout {
                    visible: root.activeSection === "workspace"
                    Layout.fillWidth: true
                    TextField {
                        id: profileName
                        Layout.fillWidth: true
                        maximumLength: 80
                        placeholderText: root.host.tr("Имя профиля", "Profile name")
                        color: tokens.ink
                        placeholderTextColor: tokens.ink3
                        selectByMouse: true
                        font.family: tokens.text
                        font.pixelSize: Math.round(9 * root.host.textScale)
                        background: Rectangle {
                            radius: tokens.radiusControl
                            color: tokens.surface2
                            border.color: profileName.activeFocus ? tokens.primary : tokens.line
                        }
                    }
                    StudioAction {
                        text: root.host.tr("Сохранить", "Save")
                        enabled: profileName.text.trim().length > 0
                        onClicked: root.storeProfile({name:profileName.text.trim(),values:JubileeReference.visualSnapshot(root.visualSettings)})
                    }
                }
                RowLayout {
                    visible: root.activeSection === "workspace"
                    Layout.fillWidth: true
                    ComboBox {
                        id: savedProfiles
                        Layout.fillWidth: true
                        model: root.userProfiles.map(function(item) { return item.name })
                        enabled: count > 0
                        displayText: count ? currentText : root.host.tr("Нет своих профилей", "No saved profiles")
                    }
                    StudioAction {
                        text: root.host.tr("Применить", "Apply")
                        enabled: savedProfiles.currentIndex >= 0 && savedProfiles.count > 0
                        onClicked: root.applyPreset(root.userProfiles[savedProfiles.currentIndex])
                    }
                    StudioAction {
                        text: root.host.tr("Удалить", "Delete")
                        enabled: savedProfiles.currentIndex >= 0 && savedProfiles.count > 0
                        onClicked: {
                            const next=root.userProfiles.slice(); next.splice(savedProfiles.currentIndex,1)
                            profileStore.entries=JSON.stringify(next)
                        }
                    }
                }
                RowLayout {
                    visible: root.activeSection === "workspace"
                    Layout.fillWidth: true
                    StudioAction { Layout.fillWidth: true; text: root.host.tr("Импорт JSON", "Import JSON"); onClicked: importProfileDialog.open() }
                    StudioAction { Layout.fillWidth: true; text: root.host.tr("Экспорт JSON", "Export JSON"); onClicked: exportProfileDialog.open() }
                }
                Text {
                    visible: root.activeSection === "workspace" && root.profileNotice.length > 0
                    Layout.fillWidth: true
                    text: root.profileNotice
                    color: tokens.ink2
                    wrapMode: Text.WordWrap
                    font.pixelSize: Math.round(9 * root.host.textScale)
                }
                Text {
                    visible: root.activeSection === "system"
                    Layout.fillWidth: true
                    color: tokens.ink2
                    wrapMode: Text.WordWrap
                    font.pixelSize: Math.round(9 * root.host.textScale)
                    text: root.host.graphicsRenderer + " · " + root.host.graphicsQualityState + "\n"
                        + (root.host.sculptedAnatomy ? "ANIMA · depth-sorted Canvas core\n" : "")
                        + (root.host.smartComposition ? "FORMA · " + root.host.compositionMode + " / " + root.host.compositionFocus + "\n" : "")
                        + (root.host.harmoniaEnabled ? (root.host.harmoniaStats
                            ? "HARMONIA · " + Number(root.host.harmoniaStats.allocated).toFixed(2) + " / " + Number(root.host.harmoniaStats.cap).toFixed(2) + " · " + root.host.tr("бюджет маршрутов", "route budget") + "\n"
                            : "HARMONIA · " + root.host.tr("бюджет не подтверждён рендерером", "budget not reported by renderer") + "\n") : "")
                        + root.host.organismStateLabel + " · " + root.host.semanticActivity.family + " / " + root.host.semanticActivity.activity + "\n" + root.host.tr(
                        "auto — точный WebGL2-движок референса в Jubilee; reference-canvas — его оригинальный Canvas 2D; qml / canvas / native — прежние движки. При ошибке используется штатный рендерер.",
                        "auto — original reference WebGL2 in Jubilee; reference-canvas — original Canvas 2D; qml / canvas / native — previous engines. Standard renderer on failure.")
                }

                GridLayout {
                    visible: root.activeSection === "workspace"
                    Layout.fillWidth: true
                    columns: 2
                    columnSpacing: 6 * root.host.densityScale
                    rowSpacing: 5 * root.host.densityScale
                    Repeater {
                        model: JubileeReference.builtPresets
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
