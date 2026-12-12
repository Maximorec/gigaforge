import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "photonic/tempo.js" as Tempo

Item {
    id: root
    property var host
    readonly property color ink: root.host.ink
    readonly property color inkSoft: root.host.inkSoft
    readonly property color ocean: root.host.ocean
    readonly property color mint: root.host.mint
    readonly property string activeWorkspaceTab: root.host.activeWorkspaceTab
    readonly property var transcriptScope: Tempo.scope(root.host.chatTranscriptEvents)
    readonly property int latestTaskReportIndex: transcriptScope.report
    readonly property int arrivalRevision: bridge.tempoReportRevision
    readonly property int taskRevision: bridge.tempoTaskRevision
    readonly property string sessionIdentity: bridge.projectPath + "|" + bridge.activeSessionId
    readonly property string chatTitle: {
        if (bridge.mode !== "chat" || !bridge.activeSessionId) return ""
        const row = bridge.chatSessions.find(chat => chat.id === bridge.activeSessionId)
        return row ? row.title : ""
    }
    property bool tempoReady: false
    property bool resultArrivalPending: false
    property real arrivalAccent: 0
    function clearArrival() {
        resultArrivalPending = false
        if (arrivalFade) arrivalFade.stop()
        arrivalAccent = 0
    }
    onTaskRevisionChanged: clearArrival()
    onSessionIdentityChanged: {
        clearArrival()
        if (findBar && findBar.opened) closeFind(false)
    }
    onArrivalRevisionChanged: {
        // The bridge only increments on a live completion event, not history
        // restoration or scrolling. It is independent of the 250-row buffer.
        if (!tempoReady || !root.host.temporalDesign || !visible) return
        resultArrivalPending = !transcript.followTail
        if (root.host.tempoMotion) arrivalFade.restart()
    }
    NumberAnimation {
        id: arrivalFade
        target: root; property: "arrivalAccent"; from: 1; to: 0; duration: 720
        easing.type: Easing.OutCubic
    }
    Connections {
        target: root.host
        function onTempoMotionChanged() { if (!root.host.tempoMotion) { arrivalFade.stop(); root.arrivalAccent = 0 } }
        function onTemporalDesignChanged() { if (!root.host.temporalDesign) root.clearArrival() }
    }
    readonly property var latestTaskReportData: latestTaskReportIndex >= 0
        ? ((root.host.chatTranscriptEvents[latestTaskReportIndex] || {}).data || ({})) : ({})
    readonly property bool hasTaskArtifacts: (latestTaskReportData.files || []).length > 0 || (root.host.contextTaskArtifacts || []).length > 0
    readonly property real networkPanelMinimumWorkspaceWidth:
        ((bridge.mode === "chat" ? 300 : 390) + 12 + 24) * root.host.densityScale
            + (bridge.mode === "chat" ? 260 : 340)
    readonly property real headerCoreSize: Math.round(
        Math.max(52, Math.min(96, root.width * 0.105)) * root.host.densityScale
    )
    readonly property bool readingTranscript: visible && transcript.visible && (transcript.moving || transcriptBar.pressed || (!transcript.followTail && !transcript.atYEnd))
    signal projectFolderRequested()

    readonly property bool canFind: visible && bridge.mode === "chat" && !bridge.running && transcript.count > 0
    property Item findReturnFocus: null
    property var findAnchor: null
    onCanFindChanged: if (!canFind && findBar && findBar.opened) closeFind(false)

    function openFind() {
        if (!canFind) return
        if (!findBar.opened) {
            transcript.cancelFlick()
            const y = transcript.contentY
            let row = transcript.indexAt(1, y + 1)
            if (row < 0) row = transcript.indexAt(1, y + transcript.spacing + 1)
            const item = transcript.itemAtIndex(row)
            findAnchor = { row: row, offset: item ? y - item.y : 0,
                           follow: transcript.followTail && transcript.atYEnd, session: sessionIdentity }
            findReturnFocus = root.host.activeFocusItem
            transcript.followTail = false
        }
        findBar.open()
    }

    function closeFind(restore) {
        const anchor = findAnchor
        const previous = findReturnFocus
        findAnchor = null
        findReturnFocus = null
        findBar.reset()
        transcript.followTail = !restore || anchor.follow
        if (!restore) return
        if (previous && previous.visible && previous.enabled) previous.forceActiveFocus(Qt.ShortcutFocusReason)
        else findButton.forceActiveFocus(Qt.ShortcutFocusReason)
        if (anchor.follow) scrollToLatest()
        else if (anchor.row >= 0) Qt.callLater(function() {
            if (findBar.opened || sessionIdentity !== anchor.session || anchor.row >= transcript.count) return
            transcript.forceLayout()
            transcript.positionViewAtIndex(anchor.row, ListView.Beginning)
            const item = transcript.itemAtIndex(anchor.row)
            if (item) transcript.place(item.y + anchor.offset)
        })
    }

    function scrollToLatest() {
        resultArrivalPending = false
        transcript.followTail = true
        Qt.callLater(function() {
            if (!transcript.followTail) return
            if (transcript.count > 0)
                transcript.positionViewAtEnd()
            Qt.callLater(function() {
                if (!transcript.followTail) return
                const origin = Number(transcript.originY) || 0
                const end = origin + transcript.contentHeight - transcript.height
                transcript.contentY = Math.max(origin, end)
                transcript.returnToBounds()
            })
        })
    }

    function activateWorkspaceTab(key) {
        if (key === "dialog") {
            root.host.activeWorkspaceTab = "dialog"
            root.host.navigateTo("forge", false)
            root.scrollToLatest()
        } else if (key === "plan") {
            root.host.activeWorkspaceTab = "plan"
            root.host.navigateTo("orchestrate", false)
        } else if (key === "code") {
            root.host.activeWorkspaceTab = "code"
            const reportFiles = root.latestTaskReportData.files || []
            const files = reportFiles.length > 0 ? reportFiles : root.host.contextTaskArtifacts || []
            const changedFile = files.length > 0 ? String(files[0].path || "") : ""
            if (changedFile.length > 0)
                root.host.openProjectFile(changedFile)
            else
                root.host.navigateTo("files", false)
        } else if (key === "results") {
            root.resultArrivalPending = false
            root.host.activeWorkspaceTab = "results"
            root.host.navigateTo("forge", false)
            if (root.latestTaskReportIndex < 0) {
                root.scrollToLatest()
                return
            }
            transcript.followTail = false
            Qt.callLater(function() {
                if (root.latestTaskReportIndex >= 0)
                    transcript.positionViewAtIndex(root.latestTaskReportIndex, ListView.Contain)
            })
        } else if (key === "artifacts" && root.hasTaskArtifacts) {
            root.host.activeWorkspaceTab = "artifacts"
            if (root.host.width >= root.host.contextMinimumWindowWidth) {
                root.host.navigateTo("forge", false)
                root.host.openContextTab(0)
            } else {
                const reportFiles = root.latestTaskReportData.files || []
                const files = reportFiles.length > 0 ? reportFiles : root.host.contextTaskArtifacts || []
                const firstArtifact = files.length > 0 ? String(files[0].path || "") : ""
                if (firstArtifact.length > 0)
                    root.host.openProjectFile(firstArtifact)
                else
                    root.host.navigateTo("files", false)
            }
        }
    }

    function syncAgentNetworkPanelOrder() {
        if (!taskWorkspaceBody || taskWorkspaceBody.count < 2)
            return
        let networkIndex = -1
        let networkLastIndex = -1
        for (let index = 0; index < taskWorkspaceBody.count; index++) {
            const item = taskWorkspaceBody.itemAt(index)
            if (item === agentNetworkPanel) {
                networkIndex = index
                networkLastIndex = bridge.agentNetworkPanelOnLeft ? 0 : taskWorkspaceBody.count - 1
                break
            }
        }
        if (networkIndex >= 0 && networkIndex !== networkLastIndex)
            taskWorkspaceBody.moveItem(networkIndex, networkLastIndex)
    }

    ThemeTokens {
        id: themeTokens
        themeName: bridge.appearanceTheme
        light: bridge.isLightTheme
        compact: bridge.density === "compact"
        motion: bridge.motionEnabled
    }
    GlassCard {
        anchors.fill: parent
        surface: themeTokens.jubileeTheme ? "#48091A27" : "transparent"
        inset: bridge.mode === "chat" ? 16 : 6
        ColumnLayout {
            anchors.fill: parent
            spacing: (bridge.mode === "chat" ? 10 : 6) * root.host.densityScale
            TranscriptFind {
                id: findBar
                events: root.host.chatTranscriptEvents
                language: root.host.lang
                textScale: root.host.textScale
                tokens: themeTokens
                Layout.fillWidth: true
                Layout.preferredHeight: Math.max(root.headerCoreSize, implicitHeight)
                onDismiss: root.closeFind(true)
                onReveal: transcript.revealMatch()
            }
            RowLayout {
                objectName: "forgeConversationHeader"
                visible: bridge.mode === "chat" && !findBar.opened
                Layout.fillWidth: true
                spacing: 9 * root.host.densityScale
                LivingCore {
                    objectName: "conversationLivingCore"
                    Layout.preferredWidth: root.headerCoreSize
                    Layout.preferredHeight: root.headerCoreSize
                    active: root.host.activePage === "forge"
                    energy: root.host.organismEnergy
                    visualEmphasis: root.host.coreEmphasis("chat")
                    organismState: root.host.organismState
                    motionEnabled: bridge.motionEnabled && root.host.jubileeVisualSettings.motion !== false
                    accent: root.host.coreAccent
                    secondary: root.host.organismSecondary
                    Accessible.name: root.host.tr("GigaCore · ", "GigaCore · ")
                        + root.host.organismStateLabel
                }
                ColumnLayout {
                    spacing: 1 * root.host.densityScale
                    Text {
                        text: bridge.mode === "chat"
                            ? root.host.tr("ДИАЛОГ", "CONVERSATION")
                            : bridge.mode === "agent"
                                ? root.host.tr("ЗАДАЧА АГЕНТА", "AGENT TASK")
                                : root.host.tr("ДОЛГОСРОЧНАЯ ЦЕЛЬ", "LONG-LIVED GOAL")
                        color: ink
                        font.pixelSize: Math.round(14 * root.host.textScale)
                        font.bold: true
                    }
                    RowLayout {
                        objectName: "conversationOrganismStatus"
                        spacing: 5 * root.host.densityScale
                        Rectangle {
                            Layout.preferredWidth: 6 * root.host.densityScale
                            Layout.preferredHeight: 6 * root.host.densityScale
                            radius: width / 2
                            color: root.host.organismAccent
                            Behavior on color {
                                ColorAnimation {
                                    duration: bridge.motionEnabled ? 260 : 0
                                    easing.type: Easing.OutCubic
                                }
                            }
                        }
                        Text {
                            text: root.host.organismStateLabel
                            color: inkSoft
                            font.family: themeTokens.mono
                            font.pixelSize: Math.round(8 * root.host.textScale)
                            font.letterSpacing: 0.45
                        }
                        Text {
                            visible: bridge.running && String(root.host.displayStatusText || "").length > 0
                            text: "· " + root.host.displayStatusText
                            color: inkSoft
                            font.pixelSize: Math.round(8.5 * root.host.textScale)
                            elide: Text.ElideRight
                            Layout.fillWidth: true
                        }
                    }
                    Text {
                        objectName: "conversationTitle"
                        textFormat: Text.PlainText
                        text: bridge.running ? root.host.displayStatusText
                            : bridge.mode === "chat"
                                ? root.chatTitle || root.host.tr("История проекта и новый диалог", "Project history and new conversations")
                                : bridge.mode === "agent"
                                    ? root.host.tr("Один проверяемый цикл разработки", "One verifiable development cycle")
                                    : root.host.tr("Цикл продолжается до подтверждённого результата", "The loop continues to a verified outcome")
                        color: inkSoft
                        font.pixelSize: Math.round(10.5 * root.host.textScale)
                        elide: Text.ElideRight
                        Layout.fillWidth: true
                    }
                }
                Item { Layout.fillWidth: true }
                Text {
    font.family: themeTokens.text
    visible: bridge.mode !== "chat"
    text: bridge.approvalMode === "ask"
        ? root.host.tr("Ask · подтверждение правок", "Ask · approve edits")
        : root.host.tr("Always allow · автоприменение", "Always allow · apply edits")
                    color: inkSoft
                    font.pixelSize: Math.round(9.5 * root.host.textScale) }
                Button {
                    objectName: "tempoNewResultButton"
                    visible: root.host.temporalDesign && root.resultArrivalPending && root.latestTaskReportIndex >= 0
                    Layout.preferredHeight: 30 * root.host.densityScale
                    text: root.width < 600 ? "◇" : root.host.tr("Новый результат", "New result")
                    Accessible.name: root.host.tr("Новый результат", "New result")
                    ToolTip.visible: hovered
                    ToolTip.text: Accessible.name
                    onClicked: root.activateWorkspaceTab("results")
                    background: Rectangle {
                        radius: themeTokens.radiusPill
                        color: parent.hovered ? themeTokens.mintTint : themeTokens.surface2
                        border.color: parent.activeFocus ? themeTokens.aqua : themeTokens.lineStrong
                    }
                    contentItem: Text {
                        text: parent.text
                        color: themeTokens.ink
                        font.family: themeTokens.text
                        font.pixelSize: Math.round(9 * root.host.textScale)
                        verticalAlignment: Text.AlignVCenter
                        horizontalAlignment: Text.AlignHCenter
                    }
                }
                Button {
                    id: findButton
                    objectName: "openTranscriptFind"
                    visible: root.canFind
                    Layout.preferredWidth: root.width < 600 ? 34 : 92
                    Layout.preferredHeight: 34
                    padding: 0
                    Accessible.name: root.host.tr("Найти в чате", "Find in chat") + " · Ctrl+F"
                    ToolTip.visible: hovered
                    ToolTip.text: Accessible.name
                    onClicked: root.openFind()
                    background: Rectangle {
                        radius: themeTokens.radiusControl
                        color: findButton.hovered ? themeTokens.primaryTint : themeTokens.surface2
                        border.width: findButton.visualFocus ? 2 : 1
                        border.color: findButton.visualFocus ? themeTokens.primaryInk : themeTokens.controlLine
                    }
                    contentItem: Item {
                        Row {
                            anchors.centerIn: parent
                            spacing: 4
                            SmartIcon {
                                width: 24
                                height: 24
                                kind: "search"
                                accent: themeTokens.primaryInk
                                ring: "transparent"
                            }
                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                visible: root.width >= 600
                                text: "Ctrl+F"
                                font.family: themeTokens.mono
                                font.pixelSize: 11
                                color: themeTokens.ink2
                            }
                        }
                    }
                }
                Button {
                    objectName: "headerScrollToLatestButton"
                    visible: transcript.count > 0 && !transcript.atYEnd
                    Layout.preferredWidth: visible ? 30 * root.host.densityScale : 0
                    Layout.preferredHeight: 30 * root.host.densityScale
                    Accessible.name: root.host.tr("Прокрутить к последнему сообщению", "Scroll to latest message")
                    onClicked: root.scrollToLatest()
                    background: Rectangle {
                        radius: themeTokens.radiusPill
                        color: parent.hovered ? themeTokens.aquaTint : themeTokens.surface2
                        border.color: themeTokens.lineStrong
                    }
                    contentItem: Text {
                        text: "↓"
                        color: themeTokens.primaryDeep
                        font.pixelSize: Math.round(15 * root.host.textScale)
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                    }
                }
            }
            TaskWorkspaceTabs {
                objectName: "forgeWorkspaceTabs"
                visible: bridge.mode !== "chat"
                Layout.fillWidth: true
                Layout.preferredHeight: visible ? 38 * root.host.densityScale : 0
                host: root.host
                networkToggleVisible: root.width >= root.networkPanelMinimumWorkspaceWidth
                onActivated: root.activateWorkspaceTab(key)
            }
            TaskProgressStrip {
                objectName: "forgeTaskProgressStrip"
                visible: bridge.mode !== "chat" && root.host.hasCurrentTask
                Layout.fillWidth: true
                Layout.preferredHeight: visible ? 30 * root.host.densityScale : 0
                host: root.host
            }
            Rectangle {
                Layout.fillWidth: true
                height: 1
                color: themeTokens.rule
                Rectangle {
                    anchors.fill: parent
                    color: themeTokens.aqua
                    opacity: root.host.temporalDesign ? root.arrivalAccent : 0
                }
            }
            SplitView {
                id: taskWorkspaceBody
                objectName: "forgeTaskSplit"
                Layout.fillWidth: true
                Layout.fillHeight: true
                orientation: Qt.Horizontal
                spacing: 4 * root.host.densityScale
                handle: Rectangle {
                    objectName: "forgeTaskSplitHandle"
                    implicitWidth: root.host.aureaComposition ? root.host.compositionRhythm.gap : 8 * root.host.densityScale
                    implicitHeight: 28 * root.host.densityScale
                    radius: width / 2
                    color: "transparent"
                    Rectangle {
                        anchors.centerIn: parent
                        width: taskWorkspaceBody.resizing ? 3 : 2
                        height: taskWorkspaceBody.resizing ? 42 : 28
                        radius: width / 2
                        color: taskWorkspaceBody.resizing ? themeTokens.aqua : themeTokens.lineStrong
                        Behavior on height {
                            NumberAnimation {
                                duration: bridge.motionEnabled ? 150 : 0
                                easing.type: Easing.OutCubic
                            }
                        }
                    }
                }
                onResizingChanged: {
                    if (!resizing && agentNetworkPanel.visible)
                        bridge.saveAgentNetworkPanelWidth(agentNetworkPanel.width)
                }

                Item {
                    id: chatPane
                    objectName: "forgeChatPane"
                    SplitView.fillWidth: true
                    SplitView.fillHeight: true
                    SplitView.minimumWidth: (bridge.mode === "chat" ? 300 : 390)
                        * root.host.densityScale

                    GlassCard {
                        anchors.fill: parent
                        inset: 0
                        glass: true
                        glassTint: themeTokens.aquaTint
                        compositionRole: "chat"
                    }

                    ListView {
                id: transcript
                objectName: "chatTranscript"
                anchors.fill: parent
                anchors.margins: root.host.aureaComposition ? root.host.compositionRhythm.inset : 10 * root.host.densityScale
                clip: true
                spacing: root.host.aureaComposition ? root.host.compositionRhythm.gap : 9 * root.host.densityScale
                model: root.host.chatTranscriptEvents
                boundsBehavior: Flickable.StopAtBounds
                property bool followTail: true
                function place(y) {
                    const last = originY + Math.max(0, contentHeight - height)
                    contentY = Math.max(originY, Math.min(last, y))
                }
                function revealMatch() {
                    if (!findBar.opened || !findBar.hit) return
                    positionViewAtIndex(findBar.hit.row, ListView.Beginning)
                    // Delegates may not exist until the jump. Resolve the
                    // current hit on the next layout, never a captured row.
                    Qt.callLater(transcript.centerMatch)
                }
                function centerMatch() {
                    if (!findBar.opened || !findBar.hit) return
                    forceLayout()
                    const item = itemAtIndex(findBar.hit.row)
                    if (item) item.centerSelection()
                }
                onWidthChanged: if (findBar.opened) Qt.callLater(transcript.revealMatch)
                onHeightChanged: if (findBar.opened) Qt.callLater(transcript.revealMatch)
                onMovementStarted: if (root.host.smartComposition || root.host.temporalDesign) followTail = false
                onMovementEnded: { followTail = !findBar.opened && atYEnd; if (followTail) root.resultArrivalPending = false }
                onCountChanged: if (followTail) root.scrollToLatest()
                ScrollBar.vertical: ScrollBar {
                    id: transcriptBar
                    policy: ScrollBar.AsNeeded
                    onPressedChanged: if (root.host.smartComposition || root.host.temporalDesign) transcript.followTail = !pressed && transcript.atYEnd
                }
                delegate: Item {
                    id: messageRow
                    required property var modelData
                    required property int index
                    readonly property bool isMatch: !!findBar.hit && findBar.hit.row === index

                    function centerSelection() {
                        const editor = selectedBody.item
                        if (!isMatch || !editor) return
                        editor.select(findBar.hit.start, findBar.hit.end)
                        const glyph = editor.positionToRectangle(findBar.hit.start)
                        const point = editor.mapToItem(transcript.contentItem, glyph.x, glyph.y)
                        transcript.place(point.y - (transcript.height - glyph.height) / 2)
                    }
                    property bool fromUser: (modelData.data || {}).role === "user"
                    property bool toolGroup: modelData.kind === "toolGroup"
                    property bool activityMetaOnly: toolGroup && modelData.activityMetaOnly === true
                    property bool toolGroupExpanded: toolGroup
                        && (modelData.singleAction === true
                            || root.host.expandedToolGroups[String(modelData.groupId)] === true)
                    property var eventData: modelData.data || ({})
                    property var sources: eventData.sources || []
                    property var metrics: eventData.metrics || ({})
                    property string firstAttachmentName: (eventData.attachments || []).length > 0
                        ? String(eventData.attachments[0].name || "") : ""
                    width: transcript.width
                    height: toolGroup
                        ? actionContent.height + 6 : messageBubble.height + 6
                    Behavior on height {
                        enabled: !findBar.opened
                        NumberAnimation {
                            duration: bridge.motionEnabled && (!root.host.temporalDesign || (root.host.tempoMotion && transcript.followTail)) ? 170 : 0
                            easing.type: Easing.OutCubic
                        }
                    }
                    Rectangle {
                        id: messageBubble
                        visible: !messageRow.toolGroup
                        x: messageRow.fromUser ? messageRow.width - width : 0
                        y: messageRow.fromUser ? 4 : 0
                        width: messageRow.fromUser
                            ? Math.min(messageRow.width * 0.76, Math.max(
                                180, bodyText.implicitWidth + 28,
                                messageRow.firstAttachmentName.length * 6.2 + 48
                            ))
                            : Math.min(messageRow.width * 0.94, 900)
                        height: messageColumn.implicitHeight + (messageRow.fromUser ? 26 : 2)
                        radius: messageRow.fromUser ? 20 : 0
                        color: messageRow.fromUser ? themeTokens.emberTint : "transparent"
                        gradient: messageRow.fromUser ? userMessageGradient : null
                        border.color: messageRow.fromUser ? themeTokens.lineStrong : "transparent"
                        Gradient {
                            id: userMessageGradient
                            GradientStop { position: 0.0; color: themeTokens.aquaTint }
                            GradientStop { position: 1.0; color: themeTokens.mintTint }
                        }
                        ColumnLayout {
                            id: messageColumn
                            anchors.fill: parent
                            anchors.margins: messageRow.fromUser ? 13 : 0
                            spacing: 5 * root.host.densityScale
                            Text {
                                font.family: themeTokens.text
                                visible: messageRow.fromUser || modelData.kind === "error"
                                text: messageRow.fromUser
                                    ? root.host.tr("Вы", "You") : root.host.tr("Ошибка", "Error")
                                color: modelData.kind === "error" ? themeTokens.fail : themeTokens.ember
                                font.pixelSize: Math.round(9 * root.host.textScale)
                                font.bold: messageRow.fromUser || modelData.kind === "error"
                                Layout.fillWidth: true
                                elide: Text.ElideRight
                            }
                            Text {
                                visible: modelData.kind === "say"
                                text: "GigaForge"
                                color: themeTokens.ink3
                                font.family: themeTokens.text
                                font.pixelSize: Math.round(8.5 * root.host.textScale)
                                font.letterSpacing: 0.25
                                Layout.fillWidth: true
                            }
                            Text {
                                id: bodyText
                                font.family: themeTokens.text
                                visible: !messageRow.isMatch && !!modelData.text
                                         && modelData.kind !== "snapshot"
                                         && modelData.kind !== "step"
                                         && modelData.kind !== "tool"
                                         && modelData.kind !== "toolGroup"
                                text: String(modelData.text || "")
                                color: modelData.kind === "error" ? themeTokens.fail
                                     : messageRow.fromUser ? ink : inkSoft
                                font.pixelSize: Math.round((root.host.materialDesign ? 13 : root.host.temporalDesign ? 12 : messageRow.fromUser ? 11.5 : 11) * root.host.textScale)
                                lineHeight: root.host.materialDesign ? 1.32 : root.host.temporalDesign ? 1.24 : 1.0
                                lineHeightMode: Text.ProportionalHeight
                                font.bold: messageRow.fromUser
                                wrapMode: Text.Wrap
                                textFormat: Text.PlainText
                                Layout.fillWidth: true
                            }
                            // Only the active hit needs a selectable document.
                            // Keep message data plain, including strings like
                            // "<b>" or "&", and never mutate the original Text.
                            Loader {
                                id: selectedBody
                                active: messageRow.isMatch
                                visible: active
                                Layout.fillWidth: true
                                Layout.minimumWidth: 0
                                // A user may scroll off this row and back. Restore
                                // the highlight without hijacking their scroll.
                                onLoaded: if (findBar.hit) item.select(findBar.hit.start, findBar.hit.end)
                                sourceComponent: TextEdit {
                                    objectName: "transcriptMatchText"
                                    readOnly: true
                                    activeFocusOnPress: false
                                    activeFocusOnTab: false
                                    persistentSelection: true
                                    textFormat: TextEdit.PlainText
                                    wrapMode: TextEdit.Wrap
                                    text: bodyText.text
                                    font: bodyText.font
                                    color: bodyText.color
                                    selectionColor: themeTokens.primaryInk
                                    selectedTextColor: themeTokens.actionInk
                                }
                            }
                            Button {
                                visible: modelData.kind === "say" && bodyText.text.trim().length > 0 && bodyText.text.length <= 6000
                                enabled: !bridge.running
                                text: root.host.tr("В SYNAPSE", "Use in SYNAPSE")
                                Accessible.name: root.host.tr("Использовать ответ как цитату новой задачи", "Use the answer as a quoted draft reference")
                                onClicked: root.host.openSynapseAnswer(bodyText.text)
                            }
                            Flow {
                                id: sentAttachmentsFlow
                                visible: messageRow.fromUser && (messageRow.eventData.attachments || []).length > 0
                                Layout.fillWidth: true
                                spacing: 4 * root.host.densityScale
                                Repeater {
                                    model: messageRow.eventData.attachments || []
                                    delegate: Rectangle {
                                        required property var modelData
                                        property string attachmentName: String(modelData.name || "")
                                        width: Math.min(
                                            220 * root.host.densityScale,
                                            Math.max(92 * root.host.densityScale,
                                                sentAttachmentName.implicitWidth + 34 * root.host.densityScale)
                                        )
                                        height: 23 * root.host.densityScale
                                        radius: themeTokens.radiusPill
                                        color: themeTokens.surface2
                                        border.color: themeTokens.lineSoft
                                        Accessible.name: root.host.tr("Прикреплённый файл: ", "Attached file: ")
                                            + attachmentName
                                        RowLayout {
                                            anchors.fill: parent
                                            anchors.leftMargin: 7 * root.host.densityScale
                                            anchors.rightMargin: 7 * root.host.densityScale
                                            spacing: 5 * root.host.densityScale
                                            FileTypeIcon {
                                                path: sentAttachmentRow.attachmentName
                                                size: Math.round(15 * root.host.densityScale)
                                            }
                                            Text {
                                                id: sentAttachmentName
                                                text: sentAttachmentRow.attachmentName
                                                color: themeTokens.ink2
                                                font.family: themeTokens.mono
                                                font.pixelSize: Math.round(8 * root.host.textScale)
                                                elide: Text.ElideMiddle
                                                Layout.fillWidth: true
                                            }
                                        }
                                        id: sentAttachmentRow
                                    }
                                }
                            }
                            TaskResultCard {
                                visible: root.host.isTaskReport(messageRow.eventData)
                                Layout.fillWidth: true
                                host: root.host
                                reportData: messageRow.eventData
                                reportId: String(messageRow.modelData.reportId || "")
                                arrivalEmphasis: root.host.temporalDesign && root.latestTaskReportIndex >= 0
                                    && reportId === String((root.host.chatTranscriptEvents[root.latestTaskReportIndex] || {}).reportId || "")
                                    ? root.arrivalAccent : 0
                            }
                            Label {
                                Layout.fillWidth: true
                                visible: ["completed", "no_results", "failed", "unavailable"].includes(String(messageRow.eventData.search_status || ""))
                                text: ({completed:root.host.tr("Веб-поиск выполнен", "Web search completed"),no_results:root.host.tr("Веб-поиск: нет результатов", "Web search: no results"),failed:root.host.tr("Веб-поиск не подтверждён", "Web search not confirmed"),unavailable:root.host.tr("Веб-поиск недоступен", "Web search unavailable")})[messageRow.eventData.search_status] || ""
                                color: root.inkSoft; font.pixelSize: 11; wrapMode: Text.Wrap
                                textFormat: Text.PlainText
                            }
                            Flow {
                                visible: messageRow.sources.length > 0
                                Layout.fillWidth: true
                                spacing: 5 * root.host.densityScale
                                Repeater {
                                    model: messageRow.sources
                                    delegate: SourceChip {
                                        required property var modelData
                                        host: root.host
                                        sourceData: modelData
                                    }
                                }
                            }
                        }
                    }
                    Item {
                        id: actionContent
                        visible: messageRow.toolGroup
                        x: 0
                        y: 0
                        width: Math.min(messageRow.width * 0.88, 820)
                        height: actionColumn.implicitHeight
                        ColumnLayout {
                            id: actionColumn
                            width: parent.width
                            spacing: 3 * root.host.densityScale
                            RowLayout {
                                visible: messageRow.activityMetaOnly
                                Layout.fillWidth: true
                                Layout.preferredHeight: 21 * root.host.densityScale
                                spacing: 9
                                Text {
                                    text: root.host.chatActivityDuration(messageRow.metrics)
                                    visible: text.length > 0
                                    color: themeTokens.ink3
                                    font.family: themeTokens.text
                                    font.pixelSize: Math.round(9 * root.host.textScale)
                                }
                                Text {
                                    text: root.host.chatActivityRate(messageRow.metrics)
                                    visible: text.length > 0
                                    color: themeTokens.ink4
                                    font.family: themeTokens.mono
                                    font.pixelSize: Math.round(8.5 * root.host.textScale)
                                }
                            }
                            Button {
                                objectName: "toggleToolCallsGroup_" + messageRow.modelData.groupId
                                visible: messageRow.modelData.singleAction !== true && !messageRow.activityMetaOnly
                                Accessible.name: root.host.tr("Показать или скрыть действия агента", "Show or hide agent actions")
                                Layout.fillWidth: true
                                Layout.preferredHeight: 23 * root.host.densityScale
                                onClicked: root.host.toggleToolGroup(messageRow.modelData.groupId)
                                background: Item {}
                                contentItem: RowLayout {
                                    spacing: 6
                                    Text {
                                        text: root.host.chatActivityDuration(messageRow.metrics)
                                        color: themeTokens.ink3
                                        font.family: themeTokens.text
                                        font.pixelSize: Math.round(9.5 * root.host.textScale)
                                        visible: text.length > 0
                                    }
                                    Text {
                                        text: root.host.chatActivityRate(messageRow.metrics)
                                        color: themeTokens.ink4
                                        font.family: themeTokens.mono
                                        font.pixelSize: Math.round(8.5 * root.host.textScale)
                                        visible: text.length > 0
                                    }
                                    Text {
                                        text: root.host.tr("Действия агента · ", "Agent actions · ")
                                            + (messageRow.modelData.toolEvents || []).length
                                        color: themeTokens.ink3
                                        font.family: themeTokens.text
                                        font.pixelSize: Math.round(9 * root.host.textScale)
                                        visible: root.host.chatActivityDuration(messageRow.metrics).length === 0
                                            && root.host.chatActivityRate(messageRow.metrics).length === 0
                                    }
                                    Text {
                                        text: "· " + (messageRow.modelData.toolEvents || []).length
                                            + root.host.tr(" действий", " actions")
                                        color: themeTokens.ink4
                                        font.family: themeTokens.text
                                        font.pixelSize: Math.round(8 * root.host.textScale)
                                        visible: root.host.chatActivityDuration(messageRow.metrics).length > 0
                                            || root.host.chatActivityRate(messageRow.metrics).length > 0
                                        Layout.fillWidth: true
                                    }
                                    Text {
                                        text: "›"
                                        rotation: messageRow.toolGroupExpanded ? 270 : 90
                                        color: themeTokens.ink4
                                        font.pixelSize: Math.round(10 * root.host.textScale)
                                    }
                                }
                            }
                            Repeater {
                                model: messageRow.modelData.toolEvents || []
                                delegate: ColumnLayout {
                                    id: actionRow
                                    required property var modelData
                                    required property int index
                                    property var actionData: modelData.data || ({})
                                    property bool codeDetails: ["file_edit", "terminal"].indexOf(
                                        String(actionData.action_type || "").toLowerCase()) >= 0
                                    property bool detailsOpen: root.host.expandedActionDetails[
                                        String(messageRow.modelData.groupId) + ":" + String(index)] === true
                                    visible: messageRow.toolGroupExpanded
                                    Layout.fillWidth: true
                                    spacing: 1
                                    Button {
                                        Layout.fillWidth: true
                                        Layout.preferredHeight: 23 * root.host.densityScale
                                        onClicked: root.host.toggleActionDetails(messageRow.modelData.groupId, index)
                                        background: Item {}
                                        contentItem: RowLayout {
                                            spacing: 6
                                            FileTypeIcon {
                                                path: String(actionRow.actionData.path || "")
                                                kind: {
                                                    const type = String(actionRow.actionData.action_type || "")
                                                    const action = String(actionRow.actionData.action || actionRow.actionData.name || "")
                                                    if (type === "tool" && action === "web_search") return "search"
                                                    if (type === "tool" && action === "browser") return "browser"
                                                    return type
                                                }
                                                size: Math.round(18 * root.host.densityScale)
                                            }
                                            Text {
                                                text: root.host.chatActionTitle(actionRow.modelData)
                                                color: themeTokens.aquaInk
                                                font.family: themeTokens.text
                                                font.pixelSize: Math.round(9 * root.host.textScale)
                                                elide: Text.ElideRight
                                                Layout.fillWidth: true
                                            }
                                            Text {
                                                text: actionRow.actionData.status === "succeeded"
                                                    ? root.host.tr("Готово", "Done")
                                                    : actionRow.actionData.status === "failed"
                                                        ? root.host.tr("Ошибка", "Failed")
                                                        : String(actionRow.actionData.status || "")
                                                color: actionRow.actionData.status === "failed"
                                                    ? themeTokens.fail : themeTokens.ink4
                                                font.family: themeTokens.text
                                                font.pixelSize: Math.round(8.5 * root.host.textScale)
                                            }
                                            RowLayout {
                                                spacing: 3
                                                visible: Number(actionRow.actionData.added) > 0
                                                    || Number(actionRow.actionData.removed) > 0
                                                Text {
                                                    visible: Number(actionRow.actionData.added) > 0
                                                    text: "+" + Number(actionRow.actionData.added)
                                                    color: themeTokens.mint
                                                    font.family: themeTokens.mono
                                                    font.pixelSize: Math.round(8 * root.host.textScale)
                                                }
                                                Text {
                                                    visible: Number(actionRow.actionData.removed) > 0
                                                    text: "−" + Number(actionRow.actionData.removed)
                                                    color: themeTokens.fail
                                                    font.family: themeTokens.mono
                                                    font.pixelSize: Math.round(8 * root.host.textScale)
                                                }
                                            }
                                            Text {
                                                text: "›"
                                                rotation: actionRow.detailsOpen ? 270 : 0
                                                color: themeTokens.ink4
                                                font.pixelSize: Math.round(10 * root.host.textScale)
                                            }
                                        }
                                    }
                                    Text {
                                        visible: actionRow.detailsOpen
                                            && root.host.formatChatActionDetails(actionRow.modelData).length > 0
                                        text: root.host.formatChatActionDetails(actionRow.modelData)
                                        color: themeTokens.ink4
                                        font.family: actionRow.codeDetails ? themeTokens.mono : themeTokens.text
                                        font.pixelSize: Math.round(8.5 * root.host.textScale)
                                        wrapMode: Text.Wrap
                                        textFormat: Text.PlainText
                                        Layout.fillWidth: true
                                        Layout.leftMargin: 15
                                    }
                                }
                            }
                        }
                    }
                }
                Button {
                    objectName: "scrollToLatestButton"
                    visible: bridge.mode !== "chat" && transcript.count > 0 && !transcript.atYEnd
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    anchors.rightMargin: 18 * root.host.densityScale
                    anchors.bottomMargin: 16 * root.host.densityScale
                    z: 20
                    width: 34 * root.host.densityScale
                    height: width
                    Accessible.name: root.host.tr("Прокрутить к последнему сообщению", "Scroll to latest message")
                    onClicked: root.scrollToLatest()
                    background: Rectangle {
                        radius: themeTokens.radiusPill
                        color: parent.hovered ? themeTokens.aqua : themeTokens.surface3
                        border.color: themeTokens.lineStrong
                    }
                    contentItem: Text {
                        text: "↓"
                        color: themeTokens.primaryDeep
                        font.pixelSize: Math.round(15 * root.host.textScale)
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                    }
                }
                ColumnLayout {
                    anchors.centerIn: parent
                    width: Math.min(parent.width - 40, 820)
                    spacing: (root.host.width < 1320 ? 8 : 12) * root.host.densityScale
                    visible: bridge.events.length === 0

                    RowLayout {
                        objectName: "chatWelcomeHero"
                        Layout.fillWidth: true
                        spacing: (root.host.width < 1320 ? 14 : 22) * root.host.densityScale
                        Rectangle {
                            Layout.preferredWidth: root.host.width < 1320
                                ? 84 * root.host.densityScale : 132 * root.host.densityScale
                            Layout.preferredHeight: Layout.preferredWidth
                            radius: width / 2
                            color: themeTokens.surface2
                            border.color: themeTokens.lineStrong
                            gradient: Gradient {
                                GradientStop { position: 0.0; color: themeTokens.aquaTint }
                                GradientStop { position: 1.0; color: themeTokens.mintTint }
                            }
                            LivingCore {
                                anchors.fill: parent
                                anchors.margins: 5 * root.host.densityScale
                                energy: 0.2
                                accent: themeTokens.aqua
                                secondary: themeTokens.cobalt
                                active: bridge.motionEnabled
                                motionEnabled: bridge.motionEnabled && root.host.jubileeVisualSettings.motion !== false
                            }
                        }
                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 7 * root.host.densityScale
                            RowLayout {
                                spacing: 6
                                Rectangle {
                                    width: 6
                                    height: 6
                                    radius: 3
                                    color: bridge.running ? themeTokens.aqua : themeTokens.mint
                                }
                                Text {
                                    text: root.host.tr("GIGAFORGE · ГОТОВ К РАБОТЕ", "GIGAFORGE · READY TO WORK")
                                    color: themeTokens.ink3
                                    font.family: themeTokens.mono
                                    font.pixelSize: Math.round(8 * root.host.textScale)
                                    font.letterSpacing: 0.9
                                }
                            }
                            Text {
                                text: bridge.mode === "chat"
                                    ? root.host.tr("Чем займёмся?", "What can we work on?")
                                    : root.host.tr("Начните с одной задачи", "Start with one task")
                                color: ink
                                font.family: themeTokens.display
                                font.pixelSize: Math.round((root.host.width < 1320 ? 24 : 29) * root.host.textScale)
                                font.bold: true
                                Layout.fillWidth: true
                                wrapMode: Text.WordWrap
                            }
                            Text {
                                text: bridge.mode === "chat"
                                    ? root.host.tr("Идеи, проект и исследования — в одном живом рабочем пространстве.",
                                                "Ideas, project work and research — together in one live workspace.")
                                    : bridge.mode === "agent"
                                        ? root.host.tr("Опишите задачу для одного цикла работы и проверки.",
                                                    "Describe a task for one focused cycle of work and verification.")
                                        : root.host.tr("Задайте измеримый результат — Goal будет проверять каждый цикл.",
                                                    "Define an outcome for Goal to verify after each cycle.")
                                color: inkSoft
                                font.family: themeTokens.text
                                font.pixelSize: Math.round(10.5 * root.host.textScale)
                                Layout.fillWidth: true
                                Layout.maximumWidth: 560
                                wrapMode: Text.WordWrap
                            }
                            RowLayout {
                                Layout.topMargin: 2 * root.host.densityScale
                                spacing: 6 * root.host.densityScale
                                Rectangle {
                                    Layout.preferredWidth: 22
                                    Layout.preferredHeight: 22
                                    radius: 11
                                    color: themeTokens.aquaTint
                                    Text {
                                        anchors.centerIn: parent
                                        text: "▣"
                                        color: themeTokens.aquaInk
                                        font.pixelSize: 10
                                    }
                                }
                                Text {
                                    text: bridge.projectName
                                    color: themeTokens.ink
                                    font.family: themeTokens.text
                                    font.pixelSize: Math.round(9.5 * root.host.textScale)
                                    font.bold: true
                                    elide: Text.ElideRight
                                }
                                Text {
                                    text: "· " + bridge.files.length + root.host.tr(" файлов в контексте", " project files in context")
                                    color: themeTokens.ink3
                                    font.family: themeTokens.text
                                    font.pixelSize: Math.round(8.5 * root.host.textScale)
                                    elide: Text.ElideRight
                                    Layout.fillWidth: true
                                }
                                Button {
                                    objectName: "welcomeSwitchProjectButton"
                                    text: root.host.tr("Сменить", "Switch")
                                    Accessible.name: root.host.tr("Сменить текущий проект", "Switch the current project")
                                    onClicked: root.projectFolderRequested()
                                    background: Rectangle {
                                        radius: themeTokens.radiusPill
                                        color: parent.hovered ? themeTokens.mintTint : "transparent"
                                    }
                                    contentItem: Text {
                                        text: parent.text
                                        color: themeTokens.primaryDeep
                                        font.family: themeTokens.text
                                        font.pixelSize: Math.round(8.5 * root.host.textScale)
                                        font.bold: true
                                        horizontalAlignment: Text.AlignHCenter
                                        verticalAlignment: Text.AlignVCenter
                                        leftPadding: 8
                                        rightPadding: 8
                                    }
                                }
                            }
                        }
                    }
                    GridLayout {
                        objectName: "forgeStarterGrid"
                        Layout.fillWidth: true
                        columns: width < 560 ? 1 : 2
                        columnSpacing: 10 * root.host.densityScale
                        rowSpacing: (root.host.width < 1320 ? 6 : 10) * root.host.densityScale
                        Repeater {
                            objectName: "forgeStarterRepeater"
                            model: root.host.forgeStarters
                            delegate: Button {
                                required property int index
                                required property var modelData
                                objectName: "forgeStarterButton_" + index
                                Layout.fillWidth: true
                                Layout.preferredHeight: (root.host.width < 1320 ? 78 : 96) * root.host.densityScale
                                padding: 0
                                Accessible.name: modelData.title + ". " + modelData.detail
                                onClicked: {
                                    composer.text = modelData.prompt
                                    composer.forceActiveFocus()
                                }

                                background: Rectangle {
                                    radius: themeTokens.radiusControl
                                    color: parent.down ? themeTokens.emberTint
                                         : parent.hovered
                                             ? Qt.rgba(modelData.tint.r, modelData.tint.g, modelData.tint.b, 0.34)
                                             : themeTokens.surface2
                                    border.color: parent.activeFocus ? ocean
                                                 : parent.down ? themeTokens.ember
                                                 : parent.hovered ? themeTokens.lineStrong : themeTokens.lineSoft
                                    border.width: parent.activeFocus ? 2 : 1
                                    Behavior on color { ColorAnimation { duration: bridge.motionEnabled ? 140 : 0 } }
                                    Behavior on border.color { ColorAnimation { duration: bridge.motionEnabled ? 140 : 0 } }
                                }

                                contentItem: RowLayout {
                                    anchors.fill: parent
                                    anchors.margins: 13 * root.host.densityScale
                                    spacing: 11 * root.host.densityScale
                                    Rectangle {
                                        Layout.preferredWidth: 34 * root.host.densityScale
                                        Layout.preferredHeight: 34 * root.host.densityScale
                                        radius: themeTokens.radius
                                        color: modelData.tint
                                        Item {
                                            anchors.centerIn: parent
                                            width: 20
                                            height: 20
                                            visible: modelData.icon === "inspect"
                                            Rectangle {
                                                x: 2
                                                y: 2
                                                width: 11
                                                height: 11
                                                radius: 6
                                                color: "transparent"
                                                border.color: ocean
                                                border.width: 2
                                            }
                                            Rectangle {
                                                x: 12
                                                y: 12
                                                width: 6
                                                height: 2
                                                radius: 1
                                                rotation: 45
                                                color: ocean
                                            }
                                        }
                                        Item {
                                            anchors.centerIn: parent
                                            width: 20
                                            height: 20
                                            visible: modelData.icon === "create"
                                            Rectangle {
                                                anchors.centerIn: parent
                                                width: 2
                                                height: 13
                                                radius: 1
                                                color: ocean
                                            }
                                            Rectangle {
                                                anchors.centerIn: parent
                                                width: 13
                                                height: 2
                                                radius: 1
                                                color: ocean
                                            }
                                        }
                                        Item {
                                            anchors.centerIn: parent
                                            width: 20
                                            height: 20
                                            visible: modelData.icon === "quality"
                                            Rectangle {
                                                x: 2
                                                y: 9
                                                width: 7
                                                height: 2
                                                radius: 1
                                                rotation: 45
                                                color: ocean
                                            }
                                            Rectangle {
                                                x: 6
                                                y: 9
                                                width: 12
                                                height: 2
                                                radius: 1
                                                rotation: -45
                                                color: ocean
                                            }
                                        }
                                    }
                                    ColumnLayout {
                                        Layout.fillWidth: true
                                        spacing: 4 * root.host.densityScale
                                        Text {
                                            text: modelData.title
                                            color: ink
                                            font.family: themeTokens.text
                                            font.pixelSize: Math.round(12 * root.host.textScale)
                                            font.bold: true
                                        }
                                        Text {
                                            text: modelData.detail
                                            color: inkSoft
                                            font.family: themeTokens.text
                                            font.pixelSize: Math.round(10 * root.host.textScale)
                                            wrapMode: Text.WordWrap
                                            elide: Text.ElideRight
                                            Layout.fillWidth: true
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
                }

                AgentNetworkPanel {
                    id: agentNetworkPanel
                    objectName: "forgeAgentNetwork"
                    host: root.host
                    showConfiguredAgentsWhenIdle: bridge.mode === "chat"
                    // In a short or focused conversation, give the transcript
                    // the full pane instead of squeezing in an idle diagram.
                    visible: root.width >= root.networkPanelMinimumWorkspaceWidth
                        && (bridge.mode === "chat"
                            ? bridge.running || (!root.host.focusWorkspace && taskWorkspaceBody.height >= 320 * root.host.densityScale)
                            : bridge.agentNetworkPanelVisible)
                    SplitView.preferredWidth: visible
                        ? Math.min(bridge.agentNetworkPanelWidth,
                            Math.max(bridge.mode === "chat" ? 260 : 340,
                                root.width * 0.43)) : 0
                    SplitView.minimumWidth: visible
                        ? (bridge.mode === "chat" ? 260 : 340) : 0
                    SplitView.maximumWidth: 760
                    SplitView.fillHeight: true
                }
            }
            Connections {
                target: bridge
                function onAgentNetworkPanelPositionChanged() {
                    Qt.callLater(root.syncAgentNetworkPanelOrder)
                }
            }
            RowLayout {
                Layout.fillWidth: true
                spacing: 10 * root.host.densityScale
                Rectangle {
                    Layout.fillWidth: true
                    height: 2
                    color: themeTokens.recess
                    Rectangle {
                        objectName: "forgeProgressFill"
                        width: parent.width * root.host.displayProgressPercent / 100
                        height: 2
                        color: themeTokens.ember
                        Behavior on width { NumberAnimation { duration: bridge.motionEnabled ? 250 : 0 } }
                    }
                }
                Text {
                    text: root.host.displayProgress
                    color: themeTokens.mist
                    font.family: themeTokens.mono
                    font.pixelSize: Math.round(9.5 * root.host.textScale)
                    Layout.preferredWidth: 90
                    horizontalAlignment: Text.AlignRight
                }
            }
        }
    }

    Component.onCompleted: {
        tempoReady = true
        Qt.callLater(root.syncAgentNetworkPanelOrder)
    }
}
