import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import QtQuick.Window
import "photonic/composition.js" as Composition
import "photonic/anatomy.js" as Anatomy

Item {
    id: root
    objectName: "agentNetworkPanel"

    property var host
    property string activeView: "graph"
    property string selectedAgentName: ""
    readonly property bool flowMotion: bridge.motionEnabled && host
        && host.jubileeVisualSettings.motion !== false
        && (!Window.window || Window.window.active)
    readonly property real flowPhase: flowMotion && host ? host.jubileeFieldPhase * 0.13 : 0
    readonly property var lifecycleMarks: bridge.jubileeActivity || []
    function markFor(name, now) {
        if (!host || host.jubileeVisualSettings.transfers === false
                || host.jubileeVisualSettings.neural === false) return null
        for (let i = 0; i < lifecycleMarks.length; i++) {
            const mark = lifecycleMarks[i]
            const age = now - Number(mark.timestamp)
            if (mark.name === name && age >= 0 && age < 1500)
                return { progress: flowMotion ? Math.min(1, age / 1050) : 0.85,
                    alpha: Math.min(1, (1500-age)/350), direction: mark.direction, failed: mark.failed }
        }
        return null
    }
    function hasRecentMark() {
        const now = Date.now()
        return lifecycleMarks.some(function(mark) {
            return now >= mark.timestamp && now - mark.timestamp < 1500
        })
    }
    property bool showConfiguredAgentsWhenIdle: false

    readonly property bool sculpted: !!host && host.sculptedAnatomy === true
    readonly property bool aurea: !!host && host.aureaComposition === true
    readonly property real densityScale: host ? host.densityScale : 1.0
    readonly property var participants: host ? host.contextActiveAgents : []
    readonly property var graphParticipants: root.showConfiguredAgentsWhenIdle
            && !bridge.running
            && root.participants.length === 0
        ? bridge.agents.filter(function(agent) { return agent.group !== "subagent" })
            .slice(0, root.width < 360 ? 3 : 6)
        : root.participants
    readonly property bool showingConfiguredAgents: root.graphParticipants.length > 0
        && root.participants.length === 0 && !bridge.running
    readonly property var runtimeEvents: {
        const events = bridge.events || []
        let commandIndex = -1
        for (let index = 0; index < events.length; index++) {
            const event = events[index] || ({})
            if (event.kind === "command" && ((event.data || {}).role === "user"))
                commandIndex = index
        }
        return events.slice(commandIndex + 1).filter(function(event) {
            return event.kind === "step" || event.kind === "tool" || event.kind === "error"
        }).slice(-10).reverse()
    }
    readonly property var planItems: {
        const events = bridge.events || []
        let commandIndex = -1
        for (let index = 0; index < events.length; index++) {
            const event = events[index] || ({})
            if (event.kind === "command" && ((event.data || {}).role === "user"))
                commandIndex = index
        }
        for (let index = events.length - 1; index > commandIndex; index--) {
            const event = events[index] || ({})
            const data = event.data || ({})
            if (event.kind === "step" && data.event === "pipeline.plan") {
                return (data.plan || []).map(function(step, stepIndex) {
                    return { label: String(step || "").trim(), index: stepIndex }
                }).filter(function(step) { return step.label.length > 0 }).slice(0, 14)
            }
        }
        return bridge.lastSteps.map(function(step, stepIndex) {
            const data = step || ({})
            return {
                label: String(data.label || data.title || data.node || data.stage || step || "").trim(),
                index: stepIndex
            }
        }).filter(function(step) { return step.label.length > 0 }).slice(0, 14)
    }

    function tr(ru, en) { return bridge.language === "en" ? en : ru }

    function pointFor(index, count, areaWidth, areaHeight) {
        if (root.aurea) {
            const p = Composition.graphPlan(areaWidth, areaHeight, count, root.densityScale).positions[index]
            if (p) return Qt.point(p[0],p[1])
        }
        let slot
        if (count <= 1) {
            slot = [0.50, 0.17]
        } else if (count === 2) {
            slot = index === 0 ? [0.24, 0.48] : [0.76, 0.48]
        } else if (count === 3) {
            slot = [[0.50, 0.16], [0.23, 0.76], [0.77, 0.76]][index]
        } else {
            slot = [[0.50, 0.14], [0.20, 0.39], [0.80, 0.39],
                    [0.20, 0.68], [0.80, 0.68], [0.50, 0.88]][index % 6]
        }
        return Qt.point(areaWidth * slot[0], areaHeight * slot[1])
    }

    function eventTitle(event) {
        const data = event.data || ({})
        return String(data.stage || data.node || data.name || data.event || event.kind || tr("Событие", "Event"))
    }

    ThemeTokens {
        id: tokens
        themeName: bridge.appearanceTheme
        light: bridge.isLightTheme
        compact: bridge.density === "compact"
        motion: bridge.motionEnabled
    }

    GlassCard {
        anchors.fill: parent
        inset: root.aurea ? root.host.compositionRhythm.gap : 13
        glass: true
        compositionRole: "graph"
        glassTint: tokens.aquaTint

        ColumnLayout {
            anchors.fill: parent
            spacing: 9 * root.densityScale

            RowLayout {
                objectName: "agentNetworkHeader"
                Layout.fillWidth: true
                spacing: 8 * root.densityScale
                SmartIcon {
                    kind: "subagents"
                    accent: tokens.aqua
                    selected: true
                    ring: tokens.lineSoft
                    Layout.preferredWidth: 27 * root.densityScale
                    Layout.preferredHeight: 27 * root.densityScale
                }
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 1
                    Text {
                        text: root.tr("Оркестрация агентов", "Agent orchestration")
                        color: tokens.ink
                        font.family: tokens.display
                        font.pixelSize: Math.round(13 * root.host.textScale)
                        font.bold: true
                        elide: Text.ElideRight
                        Layout.fillWidth: true
                    }
                    Text {
                        text: root.participants.length > 0
                            ? root.participants.length + root.tr(" участника runtime", " runtime participants")
                            : root.showingConfiguredAgents
                                ? root.graphParticipants.length + root.tr(" ролей в каталоге", " configured roles")
                                : root.tr("Подтверждённые участники появятся во время работы", "Verified participants appear during a run")
                        color: tokens.ink3
                        font.family: tokens.mono
                        font.pixelSize: Math.round(8 * root.host.textScale)
                        elide: Text.ElideRight
                        Layout.fillWidth: true
                    }
                }
                Item {
                    id: movePositionButton
                    objectName: "agentNetworkMovePositionButton"
                    Layout.preferredWidth: 27 * root.densityScale
                    Layout.preferredHeight: 27 * root.densityScale
                    property real pressX: 0
                    Accessible.name: root.host.tr(
                        bridge.agentNetworkPanelOnLeft
                            ? "Переместить граф направо" : "Переместить граф налево",
                        bridge.agentNetworkPanelOnLeft
                            ? "Move graph to the right" : "Move graph to the left")
                    Accessible.role: Accessible.Button
                    activeFocusOnTab: true
                    Keys.onSpacePressed: bridge.toggleAgentNetworkPanelPosition()
                    Keys.onReturnPressed: bridge.toggleAgentNetworkPanelPosition()
                    ToolTip.visible: movePositionHover.hovered
                    ToolTip.delay: 350
                    ToolTip.text: Accessible.name + root.tr(" · щёлкните или перетащите", " · click or drag")
                    HoverHandler {
                        id: movePositionHover
                        cursorShape: Qt.OpenHandCursor
                    }
                    Rectangle {
                        anchors.fill: parent
                        radius: width / 2
                        color: movePositionHover.hovered ? tokens.aquaTint : tokens.surface2
                        border.color: tokens.lineSoft
                    }
                    Text {
                        anchors.fill: parent
                        text: "↔"
                        color: tokens.aqua
                        font.pixelSize: Math.round(14 * root.host.textScale)
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                    }
                    MouseArea {
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor
                        onPressed: function(mouse) { movePositionButton.pressX = mouse.x }
                        onReleased: function(mouse) {
                            const delta = mouse.x - movePositionButton.pressX
                            if (Math.abs(delta) >= 36)
                                bridge.setAgentNetworkPanelPosition(delta < 0)
                            else
                                bridge.toggleAgentNetworkPanelPosition()
                        }
                    }
                }
                Button {
                    objectName: "agentNetworkOpenCatalog"
                    text: root.tr("Агенты", "Agents")
                    onClicked: root.host.navigateTo("agents", true)
                    background: Rectangle {
                        radius: tokens.radiusPill
                        color: parent.hovered ? tokens.surface3 : tokens.surface2
                        border.color: tokens.lineSoft
                    }
                    contentItem: Text {
                        text: parent.text
                        color: tokens.ink2
                        font.family: tokens.text
                        font.pixelSize: Math.round(9 * root.host.textScale)
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                        leftPadding: 9
                        rightPadding: 9
                    }
                }
            }

            RowLayout {
                objectName: "agentNetworkTabs"
                Layout.fillWidth: true
                spacing: 3 * root.densityScale
                Repeater {
                    model: [
                        { key: "graph", ru: "Граф", en: "Graph", icon: "\uE902" },
                        { key: "flow", ru: "Поток", en: "Flow", icon: "\uE9D9" },
                        { key: "tasks", ru: "Задачи", en: "Tasks", icon: "\uE9F5" }
                    ]
                    delegate: Button {
                        required property var modelData
                        objectName: "agentNetworkTab_" + modelData.key
                        Layout.fillWidth: true
                        Layout.preferredHeight: 29 * root.densityScale
                        padding: 5
                        onClicked: root.activeView = modelData.key
                        background: Rectangle {
                            radius: tokens.radiusPill
                            color: root.activeView === modelData.key
                                ? tokens.navActive : parent.hovered ? tokens.surface2 : "transparent"
                            border.color: root.activeView === modelData.key
                                ? tokens.lineStrong : "transparent"
                        }
                        contentItem: RowLayout {
                            spacing: 5
                            Text {
                                text: modelData.icon
                                color: root.activeView === modelData.key ? tokens.aqua : tokens.ink3
                                font.family: bridge.iconFontFamily
                                font.pixelSize: Math.round(11 * root.host.textScale)
                            }
                            Text {
                                text: root.tr(modelData.ru, modelData.en)
                                color: root.activeView === modelData.key ? tokens.ink : tokens.ink3
                                font.family: tokens.text
                                font.pixelSize: Math.round(9.5 * root.host.textScale)
                                horizontalAlignment: Text.AlignHCenter
                                Layout.fillWidth: true
                            }
                        }
                    }
                }
            }

            Item {
                id: networkArea
                readonly property var compositionPlan: Composition.graphPlan(width,height,Math.min(root.graphParticipants.length,6),root.densityScale)
                objectName: "agentNetworkGraph"
                visible: root.activeView === "graph"
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.minimumHeight: 200 * root.densityScale
                clip: true

                Canvas {
                    id: networkLinks
                    visible: !root.host || !root.host.photonicReferenceActive
                    anchors.fill: parent
                    onPaint: {
                        const ctx = getContext("2d")
                        ctx.reset()
                        if (root.graphParticipants.length === 0)
                            return
                        const cx = width * 0.5
                        const cy = height * 0.5
                        const orbitX = Math.min(width * 0.24, 142)
                        const orbitY = Math.min(height * 0.19, 96)
                        ctx.globalCompositeOperation = "lighter"
                        for (let orbit = 0; orbit < 2; orbit++) {
                            const tilt = orbit === 0 ? -0.24 : 0.34
                            const factor = orbit === 0 ? 0.82 : 1.08
                            const orbitGradient = ctx.createLinearGradient(
                                cx - orbitX * factor, cy,
                                cx + orbitX * factor, cy)
                            orbitGradient.addColorStop(0, tokens.aqua.toString())
                            orbitGradient.addColorStop(0.52, tokens.cobalt.toString())
                            orbitGradient.addColorStop(1, tokens.lilac.toString())
                            ctx.beginPath()
                            ctx.ellipse(cx, cy, orbitX * factor, orbitY * factor,
                                tilt, 0, Math.PI * 2)
                            ctx.globalAlpha = orbit === 0 ? 0.20 : 0.14
                            ctx.strokeStyle = orbitGradient
                            ctx.lineWidth = 1.1
                            ctx.stroke()

                            const angle = root.flowPhase * Math.PI * 2 + orbit * Math.PI
                            const localX = Math.cos(angle) * orbitX * factor
                            const localY = Math.sin(angle) * orbitY * factor
                            const sparkX = cx + localX * Math.cos(tilt) - localY * Math.sin(tilt)
                            const sparkY = cy + localX * Math.sin(tilt) + localY * Math.cos(tilt)
                            ctx.globalAlpha = 0.82
                            ctx.beginPath()
                            ctx.arc(sparkX, sparkY, 2.8, 0, Math.PI * 2)
                            ctx.fillStyle = orbit === 0 ? tokens.aqua.toString() : tokens.lilac.toString()
                            ctx.fill()
                        }

                        const now = Date.now()
                        for (let index = 0; index < root.graphParticipants.length && index < 6; index++) {
                            const agent = root.graphParticipants[index] || ({})
                            const point = root.pointFor(index, Math.min(root.graphParticipants.length, 6), width, height)
                            const deltaX = point.x - cx
                            const deltaY = point.y - cy
                            const distance = Math.max(1, Math.hypot(deltaX, deltaY))
                            const normalX = -deltaY / distance
                            const normalY = deltaX / distance
                            const gradient = ctx.createLinearGradient(cx, cy, point.x, point.y)
                            gradient.addColorStop(0, tokens.aqua.toString())
                            gradient.addColorStop(1, String(agent.statusColor || tokens.primary.toString()))
                            ctx.lineCap = "round"
                            const mark = root.markFor(String(agent.name || ""), now)
                            const energized = !!mark || (bridge.running && agent.status === "Работает")
                            const strandCount = root.host.jubileeVisualSettings.quality === "eco" ? 3 : 7
                            for (let strand = -strandCount; strand <= strandCount; strand++) {
                                const sway = Math.sin(root.flowPhase * Math.PI * 2
                                    + index * 0.83 + strand * 0.72) * 3.2
                                const lane = strand * 2.3 + sway
                                const c1x = cx + deltaX * 0.28 + normalX * lane
                                const c1y = cy + deltaY * 0.18 + normalY * lane
                                const c2x = cx + deltaX * 0.78 + normalX * lane * 0.72
                                const c2y = cy + deltaY * 0.82 + normalY * lane * 0.72
                                ctx.beginPath()
                                ctx.moveTo(cx, cy)
                                ctx.bezierCurveTo(c1x, c1y, c2x, c2y, point.x, point.y)
                                ctx.strokeStyle = gradient
                                const envelope = 1 - Math.abs(strand) / (strandCount + 1)
                                ctx.globalAlpha = (energized ? 0.64 : 0.25) * envelope
                                ctx.lineWidth = strand === 0 ? 1.25 : 0.62
                                ctx.stroke()
                            }

                            // A marker acknowledges start/finish received from the live bridge;
                            // its travel is a visual transition, not backend progress telemetry.
                            if (!mark) continue
                            const progress = mark.direction === "in" ? 1 - mark.progress : mark.progress
                            const inverse = 1 - progress
                            const pulseX = inverse * inverse * inverse * cx
                                + 3 * inverse * inverse * progress * (cx + deltaX * 0.28)
                                + 3 * inverse * progress * progress * (cx + deltaX * 0.78)
                                + progress * progress * progress * point.x
                            const pulseY = inverse * inverse * inverse * cy
                                + 3 * inverse * inverse * progress * (cy + deltaY * 0.18)
                                + 3 * inverse * progress * progress * (cy + deltaY * 0.82)
                                + progress * progress * progress * point.y
                            ctx.globalAlpha = 0.42 * mark.alpha
                            ctx.lineWidth = 1.1
                            ctx.beginPath()
                            ctx.arc(pulseX, pulseY, 7.2, 0, Math.PI * 2)
                            ctx.strokeStyle = mark.failed ? "#ff7189" : String(agent.statusColor || tokens.aqua.toString())
                            ctx.stroke()
                            ctx.globalAlpha = 0.92 * mark.alpha
                            ctx.beginPath()
                            ctx.arc(pulseX, pulseY, 2.8, 0, Math.PI * 2)
                            ctx.fillStyle = mark.failed ? "#ff7189" : String(agent.statusColor || tokens.aqua.toString())
                            ctx.fill()
                            ctx.globalAlpha = 1
                        }
                    }
                    Component.onCompleted: requestPaint()
                    onWidthChanged: requestPaint()
                    onHeightChanged: requestPaint()
                    Connections {
                        target: root
                        function onGraphParticipantsChanged() { networkLinks.requestPaint() }
                        function onLifecycleMarksChanged() { networkLinks.requestPaint(); if (root.hasRecentMark()) markExpiry.restart() }
                        function onFlowMotionChanged() { networkLinks.requestPaint() }
                        function onActiveViewChanged() { networkLinks.requestPaint() }
                    }
                    Connections {
                        target: bridge
                        function onEventsChanged() { networkLinks.requestPaint() }
                        function onStateChanged() { networkLinks.requestPaint() }
                    }
                }

                Timer {
                    interval: 48
                    repeat: true
                    running: networkLinks.visible && root.flowMotion && root.visible
                        && root.activeView === "graph" && root.graphParticipants.length > 0
                    onTriggered: networkLinks.requestPaint()
                }
                Timer {
                    id: markExpiry
                    interval: 1550
                    repeat: false
                    onTriggered: networkLinks.requestPaint()
                }

                LivingCore {
                    id: networkCore
                    objectName: "agentNetworkCore"
                    anchors.centerIn: parent
                    width: root.aurea ? networkArea.compositionPlan.coreSize : Math.min(118 * root.densityScale, parent.width * 0.28, parent.height * 0.38)
                    height: width
                    visible: root.graphParticipants.length > 0
                    active: bridge.running || root.graphParticipants.length > 0
                    energy: root.host.organismEnergy
                    visualEmphasis: root.host.coreEmphasis("graph")
                    organismState: root.host.organismState
                    motionEnabled: bridge.motionEnabled && root.host.jubileeVisualSettings.motion !== false
                    accent: root.host.coreAccent
                    secondary: root.host.organismSecondary
                }
                Column {
                    objectName: "agentNetworkCoreLabel"
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: parent.height * 0.5 + networkCore.height * 0.58
                    spacing: 1
                    visible: root.graphParticipants.length > 0
                    Text {
                        text: "GigaCore"
                        color: tokens.ink
                        font.family: tokens.display
                        font.pixelSize: Math.round(10 * root.host.textScale)
                        font.bold: true
                        horizontalAlignment: Text.AlignHCenter
                    }
                    Text {
                        visible: !root.aurea || !networkArea.compositionPlan.compact
                        text: root.host.organismStateLabel
                        color: tokens.ink3
                        font.family: tokens.mono
                        font.pixelSize: Math.round(7.5 * root.host.textScale)
                        horizontalAlignment: Text.AlignHCenter
                    }
                }

                Repeater {
                    model: root.graphParticipants.slice(0, 6)
                    delegate: Button {
                        required property var modelData
                        required property int index
                        id: agentNode
                        readonly property var identity: Anatomy.agentIdentity(modelData)
                        readonly property color agentAccent: modelData.statusColor || tokens.aqua
                        readonly property point point: root.pointFor(
                            index, Math.min(root.graphParticipants.length, 6), networkArea.width, networkArea.height)
                        objectName: "agentNetworkNode_" + index
                        width: root.aurea ? networkArea.compositionPlan.nodeWidth : Math.min(164 * root.densityScale, Math.max(112 * root.densityScale, networkArea.width * 0.36))
                        height: root.aurea ? networkArea.compositionPlan.nodeHeight : 45 * root.densityScale
                        x: Math.max(2, Math.min(networkArea.width - width - 2, point.x - width / 2))
                        y: Math.max(2, Math.min(networkArea.height - height - 2, point.y - height / 2))
                        Accessible.name: String(modelData.name || "Agent") + " · "
                            + String(modelData.role || "") + " · " + String(modelData.status || "")
                        ToolTip.visible: hovered
                        ToolTip.text: Accessible.name
                        ToolTip.delay: 300
                        onClicked: root.selectedAgentName = String(modelData.name || "")
                        background: Rectangle {
                            radius: tokens.radiusPill
                            color: parent.down ? tokens.surface3 : tokens.surface
                            border.color: root.selectedAgentName === String(modelData.name || "")
                                ? parent.agentAccent : tokens.lineStrong
                            border.width: root.selectedAgentName === String(modelData.name || "") ? 1.5 : 1
                            Behavior on border.color {
                                ColorAnimation { duration: bridge.motionEnabled ? 170 : 0; easing.type: Easing.OutCubic }
                            }
                        }
                        contentItem: RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 7 * root.densityScale
                            anchors.rightMargin: 7 * root.densityScale
                            spacing: 6 * root.densityScale
                            Rectangle {
                                Layout.preferredWidth: 25 * root.densityScale
                                Layout.preferredHeight: 25 * root.densityScale
                                radius: width / 2
                                readonly property color identityColor: root.sculpted ? Qt.color(agentNode.identity.color) : agentNode.agentAccent
                                color: Qt.rgba(identityColor.r, identityColor.g, identityColor.b, root.sculpted ? 0.13 : 0.15)
                                border.color: identityColor
                                AgentGlyph {
                                    anchors.fill: parent
                                    anchors.margins: 3
                                    visible: root.sculpted
                                    agent: agentNode.modelData
                                }
                                Text {
                                    anchors.centerIn: parent
                                    visible: !root.sculpted
                                    text: String(modelData.name || "?").slice(0, 1).toUpperCase()
                                    color: parent.parent.parent.agentAccent
                                    font.family: tokens.display
                                    font.pixelSize: Math.round(10 * root.host.textScale)
                                    font.bold: true
                                }
                            }
                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 0
                                Text {
                                    text: String(modelData.name || "Agent")
                                    color: tokens.ink
                                    font.family: tokens.text
                                    font.pixelSize: Math.round(9 * root.host.textScale)
                                    font.bold: true
                                    elide: Text.ElideRight
                                    Layout.fillWidth: true
                                }
                                Text {
                                    text: root.host.agentRoleLabel(modelData)
                                    color: tokens.ink3
                                    font.family: tokens.text
                                    font.pixelSize: Math.round(7.5 * root.host.textScale)
                                    elide: Text.ElideRight
                                    Layout.fillWidth: true
                                }
                            }
                            AgentGlyph {
                                visible: root.sculpted
                                Layout.preferredWidth: 11 * root.densityScale
                                Layout.preferredHeight: 11 * root.densityScale
                                agent: agentNode.modelData
                                statusMarker: true
                                statusColor: agentNode.agentAccent
                            }
                            Rectangle {
                                visible: !root.sculpted
                                Layout.preferredWidth: 5 * root.densityScale
                                Layout.preferredHeight: 5 * root.densityScale
                                radius: width / 2
                                color: parent.parent.agentAccent
                            }
                        }
                    }
                }

                ColumnLayout {
                    anchors.centerIn: parent
                    width: Math.min(parent.width - 28, 280)
                    spacing: 6 * root.densityScale
                    visible: root.graphParticipants.length === 0
                    Text {
                        text: bridge.running
                            ? root.tr("Runtime ещё не сообщил участников", "Runtime has not reported participants yet")
                            : root.tr("У этого запуска нет подтверждённых участников", "This run has no verified participants")
                        color: tokens.ink2
                        font.family: tokens.text
                        font.pixelSize: Math.round(10 * root.host.textScale)
                        wrapMode: Text.WordWrap
                        horizontalAlignment: Text.AlignHCenter
                        Layout.fillWidth: true
                    }
                    Text {
                        text: root.tr("Граф строится по событиям runtime; без запуска показываются только роли каталога.",
                                      "The graph follows runtime events; without a run, only catalog roles are shown.")
                        color: tokens.ink4
                        font.family: tokens.mono
                        font.pixelSize: Math.round(8 * root.host.textScale)
                        wrapMode: Text.WordWrap
                        horizontalAlignment: Text.AlignHCenter
                        Layout.fillWidth: true
                    }
                }
            }

            ListView {
                objectName: "agentNetworkFlow"
                visible: root.activeView === "flow"
                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true
                spacing: 4 * root.densityScale
                model: root.runtimeEvents
                ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }
                delegate: RowLayout {
                    required property var modelData
                    width: ListView.view.width
                    spacing: 7 * root.densityScale
                    Rectangle {
                        Layout.preferredWidth: 6 * root.densityScale
                        Layout.preferredHeight: 6 * root.densityScale
                        radius: width / 2
                        color: modelData.kind === "error" ? tokens.fail
                            : modelData.kind === "tool" ? tokens.aqua : tokens.mint
                    }
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 1
                        Text {
                            text: root.eventTitle(modelData)
                            color: tokens.ink2
                            font.family: tokens.mono
                            font.pixelSize: Math.round(8.5 * root.host.textScale)
                            elide: Text.ElideRight
                            Layout.fillWidth: true
                        }
                        Text {
                            text: String(modelData.text || "")
                            color: tokens.ink4
                            font.family: tokens.text
                            font.pixelSize: Math.round(8 * root.host.textScale)
                            elide: Text.ElideRight
                            Layout.fillWidth: true
                        }
                    }
                }
                ColumnLayout {
                    anchors.centerIn: parent
                    visible: root.runtimeEvents.length === 0
                    Text {
                        text: root.tr("В этом запуске ещё нет событий потока", "No runtime events in this run yet")
                        color: tokens.ink3
                        font.family: tokens.text
                        font.pixelSize: Math.round(9 * root.host.textScale)
                    }
                }
            }

            ListView {
                objectName: "agentNetworkTasks"
                visible: root.activeView === "tasks"
                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true
                spacing: 5 * root.densityScale
                model: root.planItems
                delegate: RowLayout {
                    required property var modelData
                    required property int index
                    width: ListView.view.width
                    spacing: 8 * root.densityScale
                    Rectangle {
                        Layout.preferredWidth: 22 * root.densityScale
                        Layout.preferredHeight: 22 * root.densityScale
                        radius: width / 2
                        color: tokens.surface2
                        border.color: tokens.lineSoft
                        Text {
                            anchors.centerIn: parent
                            text: ("0" + String(index + 1)).slice(-2)
                            color: tokens.ink3
                            font.family: tokens.mono
                            font.pixelSize: Math.round(7.5 * root.host.textScale)
                        }
                    }
                    Text {
                        text: modelData.label
                        color: tokens.ink2
                        font.family: tokens.text
                        font.pixelSize: Math.round(9 * root.host.textScale)
                        wrapMode: Text.WordWrap
                        Layout.fillWidth: true
                    }
                }
                ColumnLayout {
                    anchors.centerIn: parent
                    visible: root.planItems.length === 0
                    Text {
                        text: root.tr("План появится, когда его сообщит runtime", "The plan appears when runtime reports it")
                        color: tokens.ink3
                        font.family: tokens.text
                        font.pixelSize: Math.round(9 * root.host.textScale)
                    }
                }
            }

            Rectangle { Layout.fillWidth: true; height: 1; color: tokens.rule }
            RowLayout {
                Layout.fillWidth: true
                spacing: 7 * root.densityScale
                Rectangle {
                    Layout.preferredWidth: 6 * root.densityScale
                    Layout.preferredHeight: 6 * root.densityScale
                    radius: width / 2
                    color: bridge.running ? tokens.aqua
                        : root.participants.length > 0 ? tokens.mint
                        : root.showingConfiguredAgents ? tokens.cobalt : tokens.ink4
                }
                Text {
                    text: bridge.running
                        ? root.tr("Оркестрация выполняется", "Orchestration is running")
                        : root.participants.length > 0
                            ? root.tr("Последние подтверждённые участники", "Latest verified participants")
                            : root.showingConfiguredAgents
                                ? root.tr("Каталог ролей · нет активного запуска", "Configured roles · no active run")
                            : root.tr("Ожидание данных runtime", "Waiting for runtime data")
                    color: tokens.ink3
                    font.family: tokens.mono
                    font.pixelSize: Math.round(7.5 * root.host.textScale)
                    elide: Text.ElideRight
                    Layout.fillWidth: true
                }
                Text {
                    visible: root.selectedAgentName.length > 0
                    text: root.selectedAgentName
                    color: tokens.aqua
                    font.family: tokens.mono
                    font.pixelSize: Math.round(8 * root.host.textScale)
                    elide: Text.ElideRight
                }
            }
        }
    }
}
