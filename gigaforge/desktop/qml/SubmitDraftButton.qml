pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

Button {
    id: root
    required property var host
    required property ThemeTokens tokens
    required property var field
    readonly property bool preparing: host.needsGoalSetup
    readonly property bool setup: host.needsProvider || preparing

    function submitFromField() {
        // Enter on a draft is not permission to install optional packages.
        // Move to the explicit setup action before anything can download.
        if (!enabled) return
        if (preparing) forceActiveFocus(Qt.TabFocusReason)
        else click()
    }

    text: bridge.running ? host.tr("В работе", "Running")
        : host.needsProvider ? host.tr("Настроить", "Set up")
        : preparing ? (bridge.goalRuntimeRunning ? host.tr("Подготовка", "Preparing") : host.tr("Подготовить", "Prepare"))
        : bridge.mode === "chat" ? host.tr("Отправить", "Send") : host.tr("Запустить", "Run")
    enabled: !bridge.running && !bridge.credentialBusy && !(preparing && bridge.goalRuntimeRunning)
        && (setup || field.text.trim().length > 0 || bridge.attachments.length > 0)
    Accessible.name: host.needsProvider ? host.tr("Выбрать провайдера", "Choose provider")
        : preparing ? host.tr("Подготовить среду Goal", "Prepare Goal environment") : text
    Accessible.description: preparing ? host.connectionHint : setup
        ? host.tr("Черновик не будет отправлен.", "Your draft will not be sent.")
        : host.tr("Enter для отправки, Shift+Enter для переноса строки.", "Enter to send, Shift+Enter for a new line.")
    Keys.onReturnPressed: click()
    Layout.preferredWidth: 122 * host.densityScale
    Layout.preferredHeight: 34 * host.densityScale
    background: Rectangle {
        radius: root.tokens.radiusControl
        color: !root.enabled ? root.tokens.surface3
            : root.setup ? root.tokens.primaryTint : root.hovered ? root.tokens.primaryDeep : root.tokens.primary
        border.color: root.visualFocus ? root.tokens.ink : root.setup ? root.tokens.primaryInk : root.tokens.line
        border.width: root.visualFocus ? 2 : 1
    }
    contentItem: Text {
        text: root.text + (!root.setup && !bridge.running ? "  ↑" : "")
        color: !root.enabled ? root.tokens.ink4 : root.setup ? root.tokens.primaryInk : root.tokens.actionInk
        font.family: root.tokens.text
        font.pixelSize: Math.round(11 * root.host.textScale)
        font.bold: true
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
        elide: Text.ElideRight
    }
}
