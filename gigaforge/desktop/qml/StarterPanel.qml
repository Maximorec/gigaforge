pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

// The split handle, not the top-level window, decides how much room is
// available to a template. Keep every choice reachable in a short pane.
Flickable {
    id: root
    objectName: "starterViewport"
    required property var host
    required property ThemeTokens tokens
    signal projectRequested()
    clip: true
    boundsBehavior: Flickable.StopAtBounds
    flickableDirection: Flickable.VerticalFlick
    contentWidth: width
    contentHeight: Math.max(height, body.implicitHeight + 24)
    readonly property bool compact: width < 580 || height < 360
    readonly property bool locked: host.hasDraft || bridge.running

    ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }

    function reveal(item) {
        const y = item.mapToItem(contentItem, 0, 0).y
        contentY = Math.max(0, Math.min(contentHeight - height,
            Math.max(y + item.height + 8 - height, Math.min(y - 8, contentY))))
    }

    ColumnLayout {
        id: body
        width: Math.min(780, Math.max(0, root.width - (root.compact ? 24 : 44)))
        x: Math.round((root.width - width) / 2)
        y: Math.max(12, Math.round((root.height - implicitHeight) / 2))
        spacing: root.compact ? 9 : 15
        RowLayout {
            objectName: "chatWelcomeHero"
            Layout.fillWidth: true
            spacing: 10
            Text {
                Layout.fillWidth: true
                text: root.host.tr("Черновики по шаблону", "Start with a template")
                color: root.tokens.ink
                font.family: root.tokens.display
                font.pixelSize: Math.round((root.compact ? 15 : 18) * root.host.textScale)
                font.bold: true
                wrapMode: Text.Wrap
            }
            Button {
                id: project
                objectName: "welcomeSwitchProjectButton"
                Layout.maximumWidth: Math.max(86, body.width * 0.4)
                visible: body.width >= 370
                enabled: !root.locked && !bridge.attachments.length
                text: bridge.projectName + "  ›"
                Accessible.name: root.host.tr("Сменить проект: ", "Switch project: ") + bridge.projectName
                onClicked: root.projectRequested()
                background: Rectangle {
                    radius: root.tokens.radiusControl
                    color: project.hovered ? root.tokens.primaryTint : root.tokens.surface
                    border.color: project.visualFocus ? root.tokens.primaryInk : root.tokens.line
                }
                contentItem: Text {
                    text: project.text
                    textFormat: Text.PlainText
                    color: project.enabled ? root.tokens.primaryInk : root.tokens.ink3
                    font.family: root.tokens.text
                    font.pixelSize: Math.round(10 * root.host.textScale)
                    elide: Text.ElideMiddle
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                }
            }
        }
        Text {
            objectName: "starterHint"
            Layout.fillWidth: true
            text: root.host.hasDraft
                ? root.host.tr("Текст оставлен в поле ввода. Очистите его, чтобы выбрать другой шаблон.",
                               "Your draft is still in the composer. Clear it to choose another template.")
                : root.host.tr("Выберите пример, отредактируйте текст и отправьте его сами.",
                               "Choose an example and edit the draft. Nothing is sent automatically.")
            color: root.host.hasDraft ? root.tokens.primaryInk : root.tokens.ink2
            font.family: root.tokens.text
            font.pixelSize: Math.round(11 * root.host.textScale)
            wrapMode: Text.Wrap
        }
        GridLayout {
            id: grid
            objectName: "forgeStarterGrid"
            Layout.fillWidth: true
            columns: body.width >= 470 ? 2 : 1
            columnSpacing: 10
            rowSpacing: 9
            Repeater {
                objectName: "forgeStarterRepeater"
                model: root.host.forgeStarters
                delegate: Button {
                    id: templateCard
                    required property int index
                    required property var modelData
                    objectName: "forgeStarterButton_" + index
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    Layout.preferredWidth: 1
                    Layout.preferredHeight: Math.max(root.compact ? 72 : 90, caption.implicitHeight + 20)
                    Layout.columnSpan: grid.columns === 2 && index === 2 && root.host.forgeStarters.length === 3 ? 2 : 1
                    enabled: !root.locked
                    padding: 10
                    Accessible.name: modelData.title
                    Accessible.description: modelData.detail + ". " + root.host.tr("Вставить черновик", "Insert draft")
                    onClicked: root.host.prepareSuggestedTask(modelData.prompt)
                    Keys.onReturnPressed: click()
                    onActiveFocusChanged: if (activeFocus) root.reveal(templateCard)
                    background: Rectangle {
                        radius: root.tokens.radiusControl
                        color: templateCard.hovered && templateCard.enabled ? root.tokens.primaryTint : root.tokens.surface2
                        border.color: templateCard.visualFocus ? root.tokens.primaryInk
                            : templateCard.hovered && templateCard.enabled ? root.tokens.lineStrong : root.tokens.line
                        border.width: templateCard.visualFocus ? 2 : 1
                    }
                    contentItem: RowLayout {
                        spacing: 10
                        SmartIcon {
                            Layout.preferredWidth: 30
                            Layout.preferredHeight: 30
                            selected: templateCard.enabled
                            kind: ({inspect:"search", quality:"plan", create:"agent"})[templateCard.modelData.icon]
                                || templateCard.modelData.icon
                            accent: templateCard.enabled ? root.tokens.primaryInk : root.tokens.ink3
                            ring: "transparent"
                        }
                        ColumnLayout {
                            id: caption
                            spacing: 4
                            Layout.fillWidth: true
                            Layout.minimumWidth: 0
                            Text {
                                Layout.fillWidth: true
                                text: templateCard.modelData.title
                                color: templateCard.enabled ? root.tokens.ink : root.tokens.ink3
                                font.family: root.tokens.text
                                font.pixelSize: Math.round(12 * root.host.textScale)
                                font.bold: true
                                wrapMode: Text.Wrap
                            }
                            Text {
                                Layout.fillWidth: true
                                text: templateCard.modelData.detail
                                color: root.tokens.ink2
                                font.family: root.tokens.text
                                font.pixelSize: Math.round(10 * root.host.textScale)
                                wrapMode: Text.Wrap
                            }
                        }
                    }
                }
            }
        }
    }
}
