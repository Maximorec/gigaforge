import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

Item {
    id: root

    property string mode: "chat"
    property string language: "ru"
    property real textScale: 1
    property real densityScale: 1
    property string objectNamePrefix: "modeSelector_"
    readonly property bool canChangeMode: enabled && !bridge.running
    readonly property bool showLabels: width >= 132 * Math.max(densityScale, textScale)
    readonly property bool showIcons: !showLabels || width >= 152 * Math.max(densityScale, textScale)
    signal modeSelected(string value)

    Accessible.role: Accessible.Grouping
    Accessible.name: tr("Режим работы", "Work mode")

    function moveFocus(index) {
        const count = modeButtons.count
        if (!canChangeMode || count === 0)
            return
        const destination = modeButtons.itemAt((index + count) % count)
        if (destination)
            destination.forceActiveFocus(Qt.TabFocusReason)
    }

    implicitWidth: 156 * densityScale
    implicitHeight: 34 * densityScale

    readonly property var modes: [
        {
            key: "chat", ru: "Чат", en: "Chat", icon: "chat",
            detailRu: "Диалог и ответы на вопросы", detailEn: "Conversation and answers"
        },
        {
            key: "agent", ru: "Агент", en: "Agent", icon: "subagents",
            detailRu: "Одна задача, с проверкой результата", detailEn: "One task with result verification"
        },
        {
            key: "goal", ru: "Цель", en: "Goal", icon: "target",
            detailRu: "Работа в несколько циклов с заданными лимитами", detailEn: "Multi-cycle work within configured limits"
        }
    ]

    ThemeTokens {
        id: themeTokens
        themeName: bridge.appearanceTheme
        light: bridge.isLightTheme
        compact: bridge.density === "compact"
    }

    RowLayout {
        anchors.fill: parent
        spacing: 2 * root.densityScale

        Repeater {
            id: modeButtons
            model: root.modes

            delegate: Button {
                id: modeButton
                required property var modelData
                required property int index
                objectName: root.objectNamePrefix + modelData.key
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                Layout.fillHeight: true
                leftPadding: 3 * root.densityScale
                rightPadding: 3 * root.densityScale
                topPadding: 2
                bottomPadding: 2
                enabled: root.canChangeMode
                readonly property bool selectedMode: root.mode === modelData.key
                focusPolicy: selectedMode ? Qt.StrongFocus : Qt.ClickFocus
                readonly property color modeAccent: modelData.key === "chat"
                    ? themeTokens.aqua : modelData.key === "agent"
                        ? themeTokens.cobalt : themeTokens.mint
                readonly property string modeLabel: root.language === "en" ? modelData.en : modelData.ru
                readonly property string modeDescription: root.language === "en" ? modelData.detailEn : modelData.detailRu
                Accessible.role: Accessible.RadioButton
                Accessible.name: modeLabel
                Accessible.description: modeDescription
                Accessible.checkable: true
                Accessible.checked: selectedMode
                ToolTip.visible: hovered || activeFocus
                ToolTip.delay: activeFocus ? 800 : 450
                ToolTip.text: modeLabel + " · " + modeDescription
                onClicked: if (!selectedMode) root.modeSelected(modelData.key)
                Keys.onPressed: function(event) {
                    if (event.modifiers & (Qt.ControlModifier | Qt.AltModifier | Qt.MetaModifier))
                        return
                    if (event.key === Qt.Key_Left || event.key === Qt.Key_Right) {
                        root.moveFocus(index + (event.key === Qt.Key_Left ? -1 : 1))
                    } else if (event.key === Qt.Key_Home) {
                        root.moveFocus(0)
                    } else if (event.key === Qt.Key_End) {
                        root.moveFocus(root.modes.length - 1)
                    } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                        if (!event.isAutoRepeat && !selectedMode)
                            root.modeSelected(modelData.key)
                    } else {
                        return
                    }
                    event.accepted = true
                }

                background: Rectangle {
                    radius: themeTokens.radiusPill
                    color: modeButton.selectedMode
                        ? Qt.rgba(modeButton.modeAccent.r, modeButton.modeAccent.g,
                            modeButton.modeAccent.b, 0.16)
                        : parent.hovered ? themeTokens.surface2 : "transparent"
                    border.color: modeButton.selectedMode
                        ? modeButton.modeAccent
                        : parent.activeFocus ? themeTokens.lineStrong : "transparent"
                    border.width: modeButton.selectedMode || parent.activeFocus ? 1 : 0
                }

                contentItem: RowLayout {
                    spacing: 2 * root.densityScale
                    SmartIcon {
                        visible: root.showIcons
                        Layout.alignment: Qt.AlignCenter
                        Layout.preferredWidth: 14 * root.densityScale
                        Layout.preferredHeight: 14 * root.densityScale
                        kind: modelData.icon
                        accent: modeButton.selectedMode ? modeButton.modeAccent : themeTokens.ink3
                        selected: modeButton.selectedMode
                        ring: "transparent"
                    }
                    Text {
                        visible: root.showLabels
                        text: modeButton.modeLabel
                        color: modeButton.selectedMode ? modeButton.modeAccent : themeTokens.ink2
                        font.family: themeTokens.text
                        font.pixelSize: Math.round(9.5 * root.textScale)
                        font.bold: root.mode === modelData.key
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                        elide: Text.ElideRight
                        Layout.fillWidth: true
                    }
                }
            }
        }
    }

    function tr(ru, en) {
        return root.language === "en" ? en : ru
    }
}
