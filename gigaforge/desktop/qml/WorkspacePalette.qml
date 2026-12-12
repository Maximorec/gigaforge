import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "GeniusNavigation.js" as Genius

// Metadata-only navigation. The shell handles all opens through the same
// project, chat and editor guards as their corresponding workspace controls.
Popup {
    id: root
    required property var host
    required property ThemeTokens tokens
    required property bool staged
    required property bool dirty
    signal chosen(var row)

    modal: true
    focus: true
    closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutside
    // Anchor the input, not the result list. Short searches and empty states
    // collapse below the input without moving it under the pointer.
    readonly property real heightLimit: Math.min(host.height * 0.74, 628)
    x: Math.round((host.width - width) / 2)
    y: Math.round((host.height - heightLimit) / 2)
    width: Math.min(host.width * 0.65, 760)
    height: Math.min(heightLimit, 2 * padding + header.height + filters.height
        + 4 * contentItem.spacing + 1 + status.implicitHeight + Math.max(72, Math.ceil(list.contentHeight)))
    padding: 16
    Overlay.modal: Rectangle { color: "#92041118" }
    background: Rectangle {
        radius: root.tokens.radius
        color: root.tokens.field
        border.color: root.tokens.lineStrong
    }

    readonly property var commandItems: [
        { id: "overview", ru: "Обзор", en: "Overview", key: "Ctrl+1" },
        { id: "forge", ru: "Чат · история диалогов", en: "Chat · conversation history", key: "Ctrl+2" },
        { id: "explore", ru: "Explore · глубокое исследование", en: "Explore · deep research", key: "Ctrl+3" },
        { id: "orchestrate", ru: "Orchestrate · ход запуска", en: "Orchestrate · run timeline", key: "Ctrl+4", aliases: "оркестрация orchestration" },
        { id: "files", ru: "Файлы и редактор", en: "Files and editor", key: "Ctrl+5" },
        { id: "agents", ru: "Агенты", en: "Agents", key: "Ctrl+6", aliases: "роли roles" },
        { id: "monitoring", ru: "Мониторинг", en: "Monitoring", key: "Ctrl+7" },
        { id: "settings", ru: "Настройки", en: "Settings", key: "Ctrl+8", aliases: "параметры preferences" },
        { id: "focusTask", ru: "Перейти к вводу задачи", en: "Focus task composer", key: "Ctrl+L" },
        { id: "newChat", ru: "Новый чат", en: "New chat", key: "Ctrl+N", disabled: staged || bridge.running },
        { id: "toggleChat", ru: "Открыть плавающий чат", en: "Open floating chat", key: "Ctrl+Shift+C" },
        { id: "chatGraph", ru: "Показать или скрыть граф агентов в чате", en: "Toggle the agent graph in chat",
            key: "Ctrl+Shift+G", disabled: !host.chatSurface },
        { id: "toggleTerminal", ru: "Открыть консоль проекта", en: "Open project terminal", key: "Ctrl+Shift+J" },
        { id: "providerSetup", ru: "Провайдер и модель", en: "Provider and model", key: "",
          aliases: "base url api endpoint подключения сервер openai anthropic ollama" },
        { id: "theme", ru: "Сменить тему", en: "Cycle theme", key: "" },
        { id: "safeGraphics", ru: "Включить безопасную графику", en: "Enable safe graphics", key: "Ctrl+Shift+F12",
          aliases: "фон мерцание артефакты gpu black screen flicker static" },
        { id: "help", ru: "Сочетания клавиш", en: "Keyboard shortcuts", key: "Ctrl+/" }
    ]

    readonly property var scopes: [
        { key: "all", prefix: "", label: host.tr("Все", "All") },
        { key: "command", prefix: ">", label: host.tr("Команды", "Commands") },
        { key: "file", prefix: "/", label: host.tr("Файлы", "Files") },
        { key: "chat", prefix: "@", label: host.tr("Чаты", "Chats") },
        { key: "agent", prefix: "#", label: host.tr("Роли", "Roles") }
    ]
    readonly property var catalog: {
        if (!visible) return []
        const entries = Genius.index(commandItems, bridge.files, bridge.chatSessions, bridge.agents,
            [], [], bridge.running, host.lang,
            {page: host.activePage, running: bridge.running, staged: staged, dirty: dirty, openPath: bridge.openPath})
        // Even reopening the current chat would reload its transcript.
        if (bridge.running)
            entries.forEach(row => { if (row.kind === "chat") row.disabled = true })
        return entries
    }
    readonly property var results: Genius.search(catalog, query.text, 60, scopes.map(scope => scope.key))
    readonly property var rows: results.rows
    // Keep an explicit selection by identity across refreshes. If it disappears
    // Enter must not activate a different item at that same list position.
    property string selectedId: ""
    property var lastQuery: null
    onRowsChanged: {
        if (!visible) {
            lastQuery = null
            selectedId = ""
        } else if (lastQuery !== query.text) {
            lastQuery = query.text
            const first = Genius.nextEnabled(rows, -1, 1)
            selectedId = first < 0 ? "" : rows[first].id
        }
    }
    readonly property int selectedIndex: rows.findIndex(row => row.id === selectedId && !row.disabled)
    readonly property var selected: rows[selectedIndex] || null
    property string failure: ""
    readonly property string instructions: host.tr(
        "↑ ↓  Выбрать     Enter  Открыть     Esc  Закрыть",
        "↑ ↓  Select     Enter  Open     Esc  Close")

    function kindLabel(row) {
        const kind = row.kind
        if (kind === "command" && /^Ctrl\+[1-8]$/.test(row.detail)) return host.tr("Раздел", "Page")
        if (kind === "file") return host.tr("Файл", "File")
        if (kind === "chat") return host.tr("Чат", "Chat")
        if (kind === "agent") return host.tr("Роль", "Role")
        return host.tr("Команда", "Command")
    }

    function detail(row) {
        if (row.disabled) {
            if (row.kind === "file")
                return row.detail + host.tr("   ·   Сначала сохраните правки", "   ·   Save your edits first")
            return bridge.running
                ? host.tr("Дождитесь завершения задачи.", "Wait for the task to finish.")
                : host.tr("Сначала сохраните черновики и уберите вложения.", "Save drafts and remove attachments first.")
        }
        if (row.kind === "command") return ""
        if (row.kind === "chat")
            return (row.active ? host.tr("Открыт   ·   ", "Open   ·   ") : "")
                + Qt.formatDateTime(new Date(row.updated * 1000), "dd.MM.yyyy   hh:mm")
        return row.detail
    }

    function setScope(prefix) {
        const input = query.text.replace(/^\s*[>/@#]\s*/, "")
        query.text = prefix + input
        query.cursorPosition = query.length
        query.forceActiveFocus(Qt.ShortcutFocusReason)
    }

    function move(step) {
        failure = ""
        const next = Genius.nextEnabled(rows, selectedIndex, step)
        selectedId = next < 0 ? "" : rows[next].id
    }

    function reveal() {
        if (visible && selectedIndex >= 0)
            list.positionViewAtIndex(selectedIndex, ListView.Contain)
    }

    function reject(message) {
        failure = message
        query.forceActiveFocus(Qt.ShortcutFocusReason)
    }

    onSelectedIndexChanged: Qt.callLater(root.reveal)
    onClosed: query.clear()
    onOpened: {
        failure = ""
        query.forceActiveFocus(Qt.PopupFocusReason)
        list.positionViewAtBeginning()
    }

    contentItem: ColumnLayout {
        spacing: 10
        RowLayout {
            id: header
            Layout.fillWidth: true
            spacing: 8
            TextField {
                id: query
                objectName: "commandSearch"
                Layout.fillWidth: true
                Layout.preferredHeight: 46
                placeholderText: root.host.tr("Раздел, файл, название чата или роль…", "Page, file, chat title or role…")
                Accessible.name: root.host.tr("Быстрый переход по проекту", "Quick workspace navigation")
                Accessible.description: status.text + ". " + count.text + (root.selected
                    ? ". " + root.selected.title + " " + root.detail(root.selected)
                    : root.rows.length && root.rows[0].disabled ? ". " + root.detail(root.rows[0]) : "")
                selectByMouse: true
                color: root.tokens.ink
                placeholderTextColor: root.tokens.ink3
                leftPadding: 42
                font.family: root.tokens.text
                font.pixelSize: Math.round(13 * root.host.textScale)
                background: Rectangle {
                    radius: root.tokens.radiusControl
                    color: root.tokens.surface
                    border.color: query.activeFocus ? root.tokens.primaryInk : root.tokens.controlLine
                    border.width: query.activeFocus ? 2 : 1
                }
                SmartIcon {
                    anchors.verticalCenter: parent.verticalCenter
                    x: 10
                    width: 24
                    height: 24
                    kind: "search"
                    ring: "transparent"
                    accent: root.tokens.primaryInk
                }
                onTextChanged: {
                    root.failure = ""
                    list.positionViewAtBeginning()
                }
                onAccepted: if (root.selected) root.chosen(root.selected)
                Keys.onPressed: function(event) {
                    if (inputMethodComposing || event.modifiers !== Qt.NoModifier) return
                    if (event.key !== Qt.Key_Down && event.key !== Qt.Key_Up) return
                    root.move(event.key === Qt.Key_Down ? 1 : -1)
                    event.accepted = true
                }
            }
            Button {
                objectName: "closeCommandPalette"
                Layout.preferredWidth: 42
                Layout.preferredHeight: 42
                Accessible.name: root.host.tr("Закрыть поиск", "Close search")
                onClicked: root.close()
                background: Rectangle {
                    radius: root.tokens.radiusControl
                    color: parent.hovered ? root.tokens.surface2 : "transparent"
                    border.color: parent.visualFocus ? root.tokens.primaryInk : "transparent"
                }
                contentItem: Text {
                    text: "×"
                    color: root.tokens.ink2
                    font.pixelSize: 24
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                }
            }
        }
        RowLayout {
            id: filters
            Layout.fillWidth: true
            spacing: 6
            Repeater {
                model: root.scopes
                delegate: Button {
                    id: scope
                    required property var modelData
                    readonly property bool current: root.results.scope === modelData.key
                    objectName: "navigationScope_" + modelData.key
                    Layout.preferredHeight: 34
                    Layout.preferredWidth: caption.implicitWidth + 26
                    padding: 0
                    Accessible.name: caption.text
                    Accessible.selected: current
                    onClicked: root.setScope(modelData.prefix)
                    Keys.onReturnPressed: click()
                    background: Rectangle {
                        radius: root.tokens.radiusControl
                        color: scope.current ? root.tokens.primaryTint : scope.hovered ? root.tokens.surface2 : "transparent"
                        border.color: scope.visualFocus ? root.tokens.primaryInk
                            : scope.current ? root.tokens.lineStrong : root.tokens.line
                        border.width: scope.visualFocus ? 2 : 1
                    }
                    contentItem: Text {
                        id: caption
                        text: (modelData.prefix ? modelData.prefix + "  " : "") + modelData.label
                        color: scope.current ? root.tokens.primaryInk : root.tokens.ink2
                        font.family: root.tokens.text
                        font.bold: scope.current
                        font.pixelSize: Math.round(11 * root.host.textScale)
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                    }
                }
            }
            Item { Layout.fillWidth: true }
            Text {
                id: count
                objectName: "navigationCount"
                text: root.rows.length < root.results.total
                    ? root.rows.length + root.host.tr(" из ", " of ") + root.results.total
                    : root.host.tr("Найдено: ", "Matches: ") + root.results.total
                color: root.tokens.ink2
                font.family: root.tokens.mono
                font.pixelSize: Math.round(10 * root.host.textScale)
            }
        }
        ListView {
            id: list
            objectName: "commandResults"
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            spacing: 3
            currentIndex: -1
            model: root.rows
            ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }
            onHeightChanged: Qt.callLater(root.reveal)
            delegate: Button {
                id: result
                required property var modelData
                required property int index
                readonly property bool current: root.selectedIndex === index
                readonly property string description: root.detail(modelData)
                width: list.width - 14
                height: Math.round((description ? 49 : 37) * root.host.textScale)
                padding: 0
                enabled: !modelData.disabled
                focusPolicy: Qt.NoFocus
                Accessible.name: root.kindLabel(modelData) + ": " + modelData.title
                Accessible.description: description + (modelData.kind === "command" ? " " + modelData.detail : "")
                Accessible.selected: current
                onClicked: root.chosen(modelData)
                background: Rectangle {
                    radius: root.tokens.radiusControl
                    color: result.current ? root.tokens.primaryTint : result.hovered ? root.tokens.surface2 : "transparent"
                    border.color: result.current ? root.tokens.primaryInk : "transparent"
                }
                contentItem: RowLayout {
                    spacing: 12
                    Text {
                        Layout.leftMargin: 12
                        Layout.preferredWidth: Math.round(67 * root.host.textScale)
                        text: root.kindLabel(modelData)
                        color: result.current ? root.tokens.primaryInk : root.tokens.ink3
                        font.family: root.tokens.text
                        font.pixelSize: Math.round(10 * root.host.textScale)
                    }
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 2
                        Text {
                            Layout.fillWidth: true
                            text: modelData.title
                            textFormat: Text.PlainText
                            color: result.enabled ? root.tokens.ink : root.tokens.ink2
                            font.family: root.tokens.text
                            font.pixelSize: Math.round(12 * root.host.textScale)
                            font.bold: result.current
                            elide: Text.ElideRight
                        }
                        Text {
                            Layout.fillWidth: true
                            visible: !!result.description
                            text: result.description
                            textFormat: Text.PlainText
                            color: result.enabled ? root.tokens.ink2 : root.tokens.amberInk
                            font.family: modelData.kind === "file" && result.enabled ? root.tokens.mono : root.tokens.text
                            font.pixelSize: Math.round(10.5 * root.host.textScale)
                            elide: Text.ElideMiddle
                        }
                    }
                    Text {
                        Layout.rightMargin: 14
                        text: modelData.kind === "command" ? modelData.detail : result.current ? "↵" : ""
                        color: result.current ? root.tokens.primaryInk : root.tokens.ink3
                        font.family: root.tokens.mono
                        font.pixelSize: Math.round((modelData.kind === "command" ? 10.5 : 15) * root.host.textScale)
                    }
                }
            }
            Text {
                objectName: "navigationEmptyState"
                anchors.centerIn: parent
                visible: !root.rows.length
                text: root.host.tr("Совпадений нет. Измените запрос или выберите «Все».",
                                   "No results. Try a different query or select All.")
                color: root.tokens.ink2
                font.family: root.tokens.text
                font.pixelSize: Math.round(12 * root.host.textScale)
            }
        }
        Rectangle { Layout.fillWidth: true; height: 1; color: root.tokens.line }
        Text {
            id: status
            objectName: "navigationStatus"
            Layout.fillWidth: true
            text: root.failure || (root.rows.length && !root.selected
                ? root.host.tr("Выберите другой результат или уточните запрос.", "Choose another result or refine the search.")
                : root.instructions)
            color: root.failure || !root.selected && root.rows.length ? root.tokens.amberInk : root.tokens.ink2
            font.family: root.tokens.text
            font.pixelSize: Math.round(11 * root.host.textScale)
        }
    }
}
