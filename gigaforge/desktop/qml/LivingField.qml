import QtQuick
import QtQuick.Window

import "JubileeReference.js" as JubileeReference

Item {
    id: root
    objectName: "livingField"

    property string themeName: "pearl"
    property bool motionEnabled: true
    property bool active: true
    property var visualSettings: ({})
    property real energyLevel: 0.18
    property color stateColor: "#28E8C5"
    property real phase: 0
    property int loadPressure: 0
    property int qualityWindowSamples: 0
    property int recoveryWindows: 0
    property int overloadSamples: 0
    property int stableSamples: 0
    property real lastFrameAt: 0
    property real pointerX: 0.5
    property real pointerY: 0.48
    property real pointerStrength: 0
    property real memoryGlow: 0
    property real previousEnergyLevel: 0
    property var sceneTargets: ({})
    property var interactions: []
    property int sceneGeometryRevision: 0
    property string gpuMaskGeometryKey: ""
    readonly property int sceneInteractionCount: interactions.length

    readonly property var resolvedPalette: JubileeReference.paletteFor(visualSettings)
    readonly property color energyColor: Qt.color(String(resolvedPalette[0]))
    readonly property color secondaryEnergyColor: Qt.color(String(
        resolvedPalette[Math.min(1, resolvedPalette.length - 1)]))
    readonly property color tertiaryEnergyColor: Qt.color(String(
        resolvedPalette[Math.min(2, resolvedPalette.length - 1)]))
    readonly property color fourthEnergyColor: Qt.color(String(
        resolvedPalette[Math.min(3, resolvedPalette.length - 1)]))
    readonly property color fifthEnergyColor: Qt.color(String(
        resolvedPalette[Math.min(4, resolvedPalette.length - 1)]))

    function setting(key, fallback) {
        const value = visualSettings ? visualSettings[key] : undefined
        if (value === undefined || value === null)
            return fallback
        const numeric = Number(value)
        return typeof fallback === "number" && Number.isNaN(numeric) ? fallback : value
    }

    function collectSceneTargets(item, targets) {
        if (!item)
            return
        const names = ["chatHistoryPanel", "mainWorkspacePane", "contextPane",
            "contextTabs", "topbarNavigationRow", "sidebarPrimaryNavigation",
            "sidebarProjectNavigation", "chatHistoryList", "pageHeading", "overviewLivingCore",
            "conversationLivingCore", "taskComposerPanel", "taskComposer",
            "forgeChatPane", "chatTranscript", "forgeWorkspaceTabs",
            "forgeTaskProgressStrip", "forgeAgentNetwork"]
        const name = String(item.objectName || "")
        if (names.indexOf(name) >= 0
                && (!targets[name] || (!targets[name].visible && item.visible)))
            targets[name] = item
        const children = item.children || []
        for (let index = 0; index < children.length; index++)
            collectSceneTargets(children[index], targets)
    }

    function refreshSceneTargets() {
        const currentWindow = Window.window
        if (!currentWindow || !currentWindow.contentItem)
            return
        const targets = ({})
        collectSceneTargets(currentWindow.contentItem, targets)
        sceneTargets = targets
        canvasField.requestPaint()
        requestGpuMaskPaint()
    }

    function requestGpuMaskPaint() {
        const names = ["pageHeading", "forgeChatPane", "forgeAgentNetwork",
            "contextPane", "taskComposerPanel", "topbarNavigationRow",
            "sidebarPrimaryNavigation", "sidebarProjectNavigation",
            "chatHistoryList", "chatHistoryPanel", "contextTabs",
            "chatTranscript", "forgeWorkspaceTabs", "forgeTaskProgressStrip",
            "taskComposer"]
        const parts = [gpuMaskCanvas.width, gpuMaskCanvas.height, renderScale]
        for (let index = 0; index < names.length; index++) {
            const rect = sceneRect(names[index])
            parts.push(names[index], rect
                ? [rect.x, rect.y, rect.width, rect.height]
                    .map(function(value) { return Math.round(value * 100) / 100 })
                    .join(",")
                : "-")
        }
        const nextKey = parts.join("|")
        if (nextKey === gpuMaskGeometryKey)
            return
        gpuMaskGeometryKey = nextKey
        gpuMaskCanvas.requestPaint()
    }

    function sceneRect(name) {
        const item = sceneTargets[name]
        if (!item || !item.visible || item.width <= 0 || item.height <= 0)
            return null
        const topLeft = item.mapToItem(canvasField, 0, 0)
        const bottomRight = item.mapToItem(canvasField, item.width, item.height)
        return {
            x: topLeft.x,
            y: topLeft.y,
            width: bottomRight.x - topLeft.x,
            height: bottomRight.y - topLeft.y,
            right: bottomRight.x,
            bottom: bottomRight.y,
            centerX: (topLeft.x + bottomRight.x) * 0.5,
            centerY: (topLeft.y + bottomRight.y) * 0.5
        }
    }

    function drawRoundedMaskRect(ctx, rect, radius) {
        const x = rect.x
        const y = rect.y
        const width = rect.width
        const height = rect.height
        const r = Math.max(0, Math.min(radius, width * 0.5, height * 0.5))
        ctx.beginPath()
        ctx.moveTo(x + r, y)
        ctx.lineTo(x + width - r, y)
        ctx.quadraticCurveTo(x + width, y, x + width, y + r)
        ctx.lineTo(x + width, y + height - r)
        ctx.quadraticCurveTo(x + width, y + height, x + width - r, y + height)
        ctx.lineTo(x + r, y + height)
        ctx.quadraticCurveTo(x, y + height, x, y + height - r)
        ctx.lineTo(x, y + r)
        ctx.quadraticCurveTo(x, y, x + r, y)
        ctx.closePath()
    }

    function drawGpuReferenceMask(ctx) {
        ctx.clearRect(0, 0, gpuMaskCanvas.width, gpuMaskCanvas.height)
        ctx.save()

        const panelNames = ["pageHeading", "forgeChatPane", "forgeAgentNetwork",
            "contextPane", "taskComposerPanel"]
        ctx.strokeStyle = "rgba(0,255,0,1)"
        ctx.lineWidth = 12 * renderScale
        for (let index = 0; index < panelNames.length; index++) {
            const panel = sceneRect(panelNames[index])
            if (!panel)
                continue
            drawRoundedMaskRect(ctx, panel, 18 * renderScale)
            ctx.stroke()
        }

        const protectedNames = ["topbarNavigationRow", "pageHeading",
            "sidebarPrimaryNavigation", "sidebarProjectNavigation",
            "chatHistoryList", "chatHistoryPanel", "contextTabs",
            "contextPane", "chatTranscript", "forgeWorkspaceTabs",
            "forgeTaskProgressStrip", "taskComposer"]
        ctx.fillStyle = "rgba(255,0,0,1)"
        ctx.shadowColor = "rgba(255,0,0,1)"
        ctx.shadowBlur = 5 * renderScale
        for (let index = 0; index < protectedNames.length; index++) {
            const bounds = sceneRect(protectedNames[index])
            if (!bounds)
                continue
            const inset = protectedNames[index] === "chatHistoryPanel" ? -4 : 2
            const rect = {
                x: bounds.x - inset * renderScale,
                y: bounds.y - inset * renderScale,
                width: Math.max(1, bounds.width + inset * 2 * renderScale),
                height: Math.max(1, bounds.height + inset * 2 * renderScale)
            }
            drawRoundedMaskRect(ctx, rect, 8 * renderScale)
            ctx.fill()
        }
        ctx.restore()
    }

    function sceneItemRect(name) {
        const revision = sceneGeometryRevision
        const item = sceneTargets[name]
        if (!item || !item.visible || item.width <= 0 || item.height <= 0)
            return null
        const topLeft = item.mapToItem(root, 0, 0)
        const bottomRight = item.mapToItem(root, item.width, item.height)
        return {
            x: topLeft.x,
            y: topLeft.y,
            width: bottomRight.x - topLeft.x,
            height: bottomRight.y - topLeft.y,
            right: bottomRight.x,
            bottom: bottomRight.y,
            centerX: (topLeft.x + bottomRight.x) * 0.5,
            centerY: (topLeft.y + bottomRight.y) * 0.5,
            revision: revision
        }
    }

    function sceneFocusRect() {
        const revision = sceneGeometryRevision
        const currentWindow = Window.window
        const item = currentWindow ? currentWindow.activeFocusItem : null
        if (!item || item === root || item === currentWindow.contentItem || !item.visible
                || item.width <= 0 || item.height <= 0)
            return null
        const topLeft = item.mapToItem(root, 0, 0)
        const bottomRight = item.mapToItem(root, item.width, item.height)
        const itemWidth = bottomRight.x - topLeft.x
        const itemHeight = bottomRight.y - topLeft.y
        return {
            centerX: (topLeft.x + bottomRight.x) * 0.5,
            centerY: (topLeft.y + bottomRight.y) * 0.5,
            radius: Math.max(66, Math.min(145, Math.max(itemWidth, itemHeight) * 0.72 + 36)),
            revision: revision
        }
    }

    function sceneFocusWell() {
        const focus = sceneFocusRect()
        if (!focus || !effectiveMotionEnabled || !setting("interactive", true)
                || !setting("magnetic", true))
            return Qt.vector4d(0, 0, 0, 0)
        return Qt.vector4d(focus.centerX / Math.max(1, width),
            focus.centerY / Math.max(1, height), focus.radius / Math.max(1, height), 1)
    }

    function addSceneInteraction(x, y) {
        if (!effectiveMotionEnabled || !setting("interactive", true))
            return
        const next = interactions.slice()
        next.push({
            x: Math.max(0, Math.min(width, x)),
            y: Math.max(0, Math.min(height, y)),
            radius: Math.max(45, Math.min(155, Math.min(width, height) * 0.14)),
            life: 1.35,
            boost: 1
        })
        if (next.length > 8)
            next.splice(0, next.length - 8)
        interactions = next
        canvasField.requestPaint()
    }

    function sceneInteraction(index) {
        const interactionIndex = interactions.length - 1 - index
        if (interactionIndex < 0)
            return Qt.vector4d(0, 0, 0, 0)
        const interaction = interactions[interactionIndex]
        return Qt.vector4d(interaction.x / Math.max(1, width),
            interaction.y / Math.max(1, height),
            interaction.radius / Math.max(1, height),
            interaction.life * interaction.boost)
    }

    function sceneRouteEnabled(kind) {
        if (kind === "header")
            return !!sceneItemRect("mainWorkspacePane") && !!sceneItemRect("pageHeading")
        if (kind === "composer")
            return !!sceneItemRect("taskComposerPanel")
        if (kind === "network")
            return !!sceneItemRect("forgeChatPane") && !!sceneItemRect("forgeAgentNetwork")
        if (kind === "context")
            return !!sceneItemRect("contextPane")
                && (!!sceneItemRect("forgeChatPane") || !!sceneItemRect("forgeAgentNetwork"))
        return false
    }

    function sceneRouteControlPoints(kind, axis) {
        const workspace = sceneItemRect("mainWorkspacePane")
        const heading = sceneItemRect("pageHeading")
        const context = sceneItemRect("contextPane")
        const chat = sceneItemRect("forgeChatPane")
        const network = sceneItemRect("forgeAgentNetwork")
        let points = []
        if (kind === "header" && workspace && heading) {
            const core = sceneItemRect("overviewLivingCore")
                || sceneItemRect("conversationLivingCore")
            const x0 = workspace.x
            const x3 = context ? context.x - 8 : workspace.right
            const span = Math.max(1, x3 - x0)
            const centerY = heading.y + heading.height * 0.52
            const amplitude = Math.min(heading.height * 0.36,
                core ? core.height * 0.32 : heading.height * 0.24)
            points = [
                [x0, centerY],
                [x0 + span * 0.28, centerY - amplitude],
                [x0 + span * 0.72, centerY + amplitude],
                [x3, centerY]
            ]
        } else if (kind === "composer") {
            const composer = sceneItemRect("taskComposerPanel")
            if (composer) {
                const x3 = context ? Math.min(composer.right, context.x - 8) : composer.right
                const span = Math.max(1, x3 - composer.x)
                const centerY = composer.y + composer.height * 0.28
                const amplitude = Math.min(18, composer.height * 0.18)
                points = [
                    [composer.x, centerY],
                    [composer.x + span * 0.30, centerY - amplitude],
                    [composer.x + span * 0.70, centerY + amplitude],
                    [x3, centerY]
                ]
            }
        } else if (kind === "network" && chat && network) {
            const left = chat.centerX < network.centerX ? chat : network
            const right = chat.centerX < network.centerX ? network : chat
            const leftY = left.y + left.height * 0.12
            const rightY = right.y + right.height * 0.12
            points = [
                [left.x + left.width * 0.08, leftY],
                [left.x + left.width * 0.42, leftY - 18],
                [right.x + right.width * 0.20, rightY + 16],
                [right.x + right.width * 0.62, rightY]
            ]
        } else if (kind === "context" && context && (chat || network)) {
            const source = chat || network
            const x0 = source.right - 12
            const x3 = context.x + 12
            const span = Math.max(1, x3 - x0)
            points = [
                [x0, source.centerY],
                [x0 + span * 0.34, source.centerY - 18],
                [x0 + span * 0.68, context.y + context.height * 0.28],
                [x3, context.y + context.height * 0.58]
            ]
        }
        if (points.length !== 4)
            return Qt.vector4d(0, 0, 0, 0)
        const dimension = axis === 0 ? Math.max(1, root.width) : Math.max(1, root.height)
        return Qt.vector4d(points[0][axis] / dimension, points[1][axis] / dimension,
            points[2][axis] / dimension, points[3][axis] / dimension)
    }

    function catmullPoint(points, t) {
        const segments = points.length - 1
        const scaled = Math.max(0, Math.min(1, t)) * segments
        const segment = Math.min(segments - 1, Math.floor(scaled))
        const u = scaled - segment
        const p0 = points[Math.max(0, segment - 1)]
        const p1 = points[segment]
        const p2 = points[segment + 1]
        const p3 = points[Math.min(segments, segment + 2)]
        const point = []
        for (let axis = 0; axis < 2; axis++) {
            point[axis] = 0.5 * (2 * p1[axis]
                + (-p0[axis] + p2[axis]) * u
                + (2 * p0[axis] - 5 * p1[axis] + 4 * p2[axis] - p3[axis]) * u * u
                + (-p0[axis] + 3 * p1[axis] - 3 * p2[axis] + p3[axis]) * u * u * u)
        }
        return point
    }

    function sceneRouteSteps(points, routeWidth) {
        const maximum = Math.min(256, qualityProfile.steps)
        const minimum = Math.min(maximum, 24)
        let length = 0
        let turn = 0
        let previousAngle = 0
        for (let index = 1; index <= 256; index++) {
            const before = catmullPoint(points, (index - 1) / 256)
            const after = catmullPoint(points, index / 256)
            const dx = after[0] - before[0]
            const dy = after[1] - before[1]
            length += Math.sqrt(dx * dx + dy * dy)
            const angle = Math.atan2(dy, dx)
            if (index > 1)
                turn += Math.abs(Math.atan2(Math.sin(angle - previousAngle),
                    Math.cos(angle - previousAngle)))
            previousAngle = angle
        }
        const needed = Math.min(maximum, Math.max(minimum,
            Math.ceil(length / 13 + turn * 3 + routeWidth * 0.22)))
        const tessellation = Number(setting("tessellation", 100)) / 100
        return tessellation <= 0 ? maximum
            : Math.max(minimum, Math.round(maximum + (needed - maximum) * tessellation))
    }

    function sampleSceneRoute(points, u, across, seed, routeWidth, layer) {
        const point = catmullPoint(points, u)
        const previous = catmullPoint(points, Math.max(0, u - 0.004))
        const next = catmullPoint(points, Math.min(1, u + 0.004))
        const dx = next[0] - previous[0]
        const dy = next[1] - previous[1]
        const length = Math.max(0.001, Math.sqrt(dx * dx + dy * dy))
        const normalX = -dy / length
        const normalY = dx / length
        const time = phase
        const env = 0.22 + 0.92 * Math.pow(Math.max(0, Math.sin(Math.PI * u)), 0.82)
        const curvature = Number(setting("curvature", 100)) / 100
        const turbulence = Number(setting("turbulence", 100)) / 100
        const pulse = energyLevel
        const twist = 0.28 + 1.05 * curvature
            * Math.cos(u * Math.PI * (2.8 + (Math.abs(seed) % 3) * 0.42)
                + seed * 0.37 + time * (0.19 + pulse * 0.04) + layer * 0.38)
        const ripple = Math.sin(u * (10.6 + turbulence * 0.7)
                + time * (0.44 + pulse * 0.08) + seed * 0.91)
                * (0.24 + 0.10 * curvature)
            + Math.sin(u * (19.7 + turbulence * 1.2) - time * 0.31 + seed)
                * (0.11 + 0.05 * Number(setting("branching", 95)) / 100)
            + Math.sin(u * (31 + turbulence * 1.4)
                + time * (0.18 + pulse * 0.04) + seed * 0.33)
                * (0.04 + 0.04 * Number(setting("branching", 95)) / 100)
        const width = routeWidth * Number(setting("flowWidth", 100)) / 100
            * (1.04 + 0.34 * Math.sin(u * 8 + seed + time * 0.13))
            * (1 + Number(setting("branching", 95)) / 100 * 0.08)
        const harmonic = Number(setting("harmony", 85)) / 150 * Math.sin(Math.PI * u)
            * (0.55 * Math.sin(u * 12 - time * 0.40 + across * 2.4)
                + 0.24 * Math.sin(u * 23 + time * 0.28 + across * 4))
        const aether = Number(setting("aetherFlow", 85)) / 150
        const fold = aether * Math.pow(Math.sin(Math.PI * u), 2)
            * (0.34 * Math.sin(u * 7.5 - time * 0.32 + seed * 0.45)
                + 0.25 * across * Math.cos(u * 11.5 + time * 0.24 + seed * 0.19))
        let offset = width * env * (across * twist + fold + 0.24 * harmonic
            + curvature * (ripple
                + 0.18 * Math.sin(across * (6.1 + turbulence * 0.35)
                    + u * (19 + turbulence * 2) + time * (0.62 + pulse * 0.1))
                + 0.06 * Math.cos(across * 9.6 - u * (23 + turbulence) + time * 0.37)))
        const force = canvasField.fieldForceAt(point[0], point[1])
        offset += width * force.amp
            * (0.1 * Math.sin(u * 16 + time * 1.1 + force.spin)
                + 0.07 * Math.cos(u * 24 - time * 0.7 + force.spin))
        if (setting("signatures", true)) {
            offset = offset * Math.sin(Math.PI * u)
                + width * env * Math.sin(Math.PI * u)
                    * (0.12 * Math.sin(u * 23 + time * (0.78 + pulse * 0.16)
                        + across * 1.8)
                        + 0.05 * Math.cos(u * 37 - time * 0.5 + seed))
        }
        const depth = Number(setting("depth", 85)) / 100 * width
            * Math.sin(Math.PI * u)
            * (across * Math.sin(u * 13.4 - time * 0.61 + seed * 0.57)
                + 0.21 * Math.cos(u * 21 + time * 0.42 + seed))
        const perspective = 420 / Math.max(250, 420 - depth)
        const projectEnvelope = Math.sin(Math.PI * u)
        const x = point[0] * 0.008
        const y = point[1] * 0.008
        const fluidA = x + y * 0.73 - time * 0.32
        const fluidB = y - x * 0.61 + time * 0.24
        const fluid = Number(setting("fluid", 70)) / 100 * projectEnvelope * 8
        const fluidX = fluid * (Math.cos(fluidA) * 0.73 + Math.cos(fluidB) * 0.68)
        const fluidY = fluid * (-Math.cos(fluidA) + Math.cos(fluidB) * 0.61 * 0.68)
        return [
            point[0] + normalX * (offset * perspective - depth * 0.1)
                + fluidX + force.mx,
            point[1] + normalY * (offset * perspective - depth * 0.1)
                + fluidY + force.my
        ]
    }

    function drawSceneRoute(ctx, points, seed, lineWidth, alpha, palette) {
        if (points.length < 4)
            return
        const routeWidth = lineWidth
        const samples = sceneRouteSteps(points, routeWidth)
        const strokeWidth = Math.max(0.45, routeWidth * 0.045)
        for (let strand = -1; strand <= 1; strand++) {
            ctx.beginPath()
            for (let sample = 0; sample <= samples; sample++) {
                const u = sample / samples
                const point = sampleSceneRoute(points, u, strand * 0.72,
                    seed, routeWidth, strand * 0.38)
                if (sample === 0)
                    ctx.moveTo(point[0], point[1])
                else
                    ctx.lineTo(point[0], point[1])
            }
            ctx.strokeStyle = palette
            ctx.lineCap = "round"
            ctx.lineJoin = "round"
            ctx.globalAlpha = alpha * (strand === 0 ? 1 : 0.58)
            ctx.shadowColor = String(energyColor)
            ctx.shadowBlur = strokeWidth * 2.8
            ctx.lineWidth = strand === 0 ? strokeWidth * 1.7 : strokeWidth * 2.4
            ctx.stroke()
            ctx.shadowBlur = 0
            ctx.globalAlpha *= 0.72
            ctx.lineWidth = Math.max(0.35, strokeWidth * 0.56)
            ctx.stroke()
        }
        ctx.globalAlpha = 1
    }

    function drawSceneCaustics(ctx) {
        const causticLevel = Number(setting("caustics", 75)) / 100
        const profileScale = setting("profile", "living") === "focus" ? 0.4 : 1
        const gain = fieldIntensity * opticsBudget * causticLevel * profileScale
        if (gain < 0.01)
            return

        const panelNames = ["pageHeading", "chatHistoryPanel", "forgeChatPane",
            "forgeAgentNetwork", "contextPane", "taskComposerPanel"]
        const colour = secondaryEnergyColor
        for (let panelIndex = 0; panelIndex < panelNames.length; panelIndex++) {
            const panel = sceneRect(panelNames[panelIndex])
            if (!panel || panel.width < 45 * renderScale || panel.height < 35 * renderScale)
                continue
            const inset = Math.min(18 * renderScale, panel.height * 0.22)
            const edges = [
                [panel.x + inset, panel.y + 1, panel.right - inset, panel.y + 1],
                [panel.right - 1, panel.y + inset, panel.right - 1, panel.bottom - inset],
                [panel.x + inset, panel.bottom - 1, panel.right - inset, panel.bottom - 1],
                [panel.x + 1, panel.y + inset, panel.x + 1, panel.bottom - inset]
            ]
            for (let edgeIndex = 0; edgeIndex < edges.length; edgeIndex++) {
                const edge = edges[edgeIndex]
                const edgeLength = Math.sqrt(Math.pow(edge[2] - edge[0], 2)
                    + Math.pow(edge[3] - edge[1], 2))
                if (edgeLength < 12 * renderScale)
                    continue
                for (let highlight = 0; highlight < 2; highlight++) {
                    const progress = 0.12 + 0.76 * (0.5 + 0.5 * Math.sin(
                        phase * 0.32 + panel.centerX * 0.011
                            + edgeIndex * 2 + highlight * 3.6))
                    const halfSpan = Math.min(0.19, 42 * renderScale / edgeLength)
                    const start = Math.max(0, progress - halfSpan)
                    const end = Math.min(1, progress + halfSpan)
                    const x1 = edge[0] + (edge[2] - edge[0]) * start
                    const y1 = edge[1] + (edge[3] - edge[1]) * start
                    const x2 = edge[0] + (edge[2] - edge[0]) * end
                    const y2 = edge[1] + (edge[3] - edge[1]) * end
                    const gradient = ctx.createLinearGradient(x1, y1, x2, y2)
                    gradient.addColorStop(0, canvasField.rgba(colour, 0))
                    gradient.addColorStop(0.36,
                        canvasField.rgba(colour, gain * 0.38))
                    gradient.addColorStop(0.52,
                        canvasField.rgba(Qt.rgba(0.92, 1, 1, 1), gain * 0.82))
                    gradient.addColorStop(0.70,
                        canvasField.rgba(colour, gain * 0.44))
                    gradient.addColorStop(1, canvasField.rgba(colour, 0))
                    ctx.strokeStyle = gradient
                    ctx.lineCap = "round"
                    ctx.beginPath()
                    ctx.moveTo(x1, y1)
                    ctx.lineTo(x2, y2)
                    ctx.globalAlpha = Math.min(0.38, gain * 0.13)
                    ctx.lineWidth = 5 * renderScale
                    ctx.stroke()
                    ctx.globalAlpha = Math.min(0.76, gain * 0.42)
                    ctx.lineWidth = 1.1 * renderScale
                    ctx.stroke()
                }
            }
        }
        ctx.globalAlpha = 1
    }

    function drawSceneFocusWell(ctx) {
        const focus = sceneFocusRect()
        if (!focus || !effectiveMotionEnabled || !setting("interactive", true)
                || !setting("magnetic", true))
            return
        const centerX = focus.centerX * renderScale
        const centerY = focus.centerY * renderScale
        const radius = focus.radius * renderScale
        const alpha = Math.min(0.22, fieldIntensity * opticsBudget
            * Number(setting("magnet", 85)) / 100 * 0.14)
        if (alpha < 0.005)
            return
        ctx.save()
        ctx.globalCompositeOperation = "lighter"
        ctx.globalAlpha = alpha
        ctx.strokeStyle = canvasField.rgba(stateColor, 0.72)
        ctx.lineWidth = Math.max(0.8, 0.8 * renderScale)
        for (let ring = 0; ring < 3; ring++) {
            ctx.beginPath()
            ctx.ellipse(centerX, centerY, radius * (0.55 + ring * 0.15),
                radius * (0.38 + ring * 0.13), phase * 0.12 + ring * 0.55,
                0.3 + ring * 0.5, Math.PI * 1.65 + ring * 0.45)
            ctx.stroke()
        }
        ctx.restore()
    }

    function drawSceneInteractions(ctx) {
        if (!setting("interactive", true) || interactions.length === 0)
            return
        ctx.save()
        ctx.globalCompositeOperation = "screen"
        for (let index = 0; index < interactions.length; index++) {
            const interaction = interactions[index]
            const x = interaction.x * renderScale
            const y = interaction.y * renderScale
            const radius = interaction.radius * renderScale
            const strength = interaction.life * interaction.boost
            const halo = ctx.createRadialGradient(x, y, 0, x, y, radius)
            halo.addColorStop(0, canvasField.rgba(stateColor, strength * 0.20))
            halo.addColorStop(0.24, canvasField.rgba(stateColor, strength * 0.09))
            halo.addColorStop(0.68, canvasField.rgba(stateColor, strength * 0.035))
            halo.addColorStop(1, "rgba(0,0,0,0)")
            ctx.globalAlpha = fieldIntensity * 0.08 * strength
            ctx.fillStyle = halo
            ctx.fillRect(x - radius, y - radius, radius * 2, radius * 2)
            ctx.strokeStyle = canvasField.rgba(stateColor, 0.72)
            ctx.lineWidth = Math.max(0.7, 1.2 * renderScale)
            ctx.globalAlpha = fieldIntensity * 0.10 * strength
            for (let ring = 0; ring < 3; ring++) {
                const ringRadius = radius * (0.24 + ring * 0.13)
                    + Math.sin(phase * 1.2 + ring + interaction.x * 0.01) * 4 * renderScale
                ctx.beginPath()
                ctx.arc(x, y, Math.max(0, ringRadius),
                    Math.PI * (0.10 + ring * 0.14) + phase * 0.05,
                    Math.PI * (1.08 + ring * 0.20) + phase * 0.07)
                ctx.stroke()
            }
        }
        ctx.restore()
    }

    function drawSceneRoutes(ctx, palette) {
        const sidebar = sceneRect("chatHistoryPanel")
        const workspace = sceneRect("mainWorkspacePane")
        const context = sceneRect("contextPane")
        const heading = sceneRect("pageHeading")
        const core = sceneRect("overviewLivingCore") || sceneRect("conversationLivingCore")
        const composer = sceneRect("taskComposerPanel")
        const chat = sceneRect("forgeChatPane")
        const network = sceneRect("forgeAgentNetwork")
        const routeWidth = Math.max(10, Math.min(26, Math.min(width, height) * 0.024))
            * renderScale
        const rightEdge = context ? context.x - 8 : workspace ? workspace.right : width

        if (workspace && heading && core) {
            const centerY = heading.y + heading.height * 0.52
            const amplitude = Math.min(heading.height * 0.38, 20 * renderScale)
            const points = []
            for (let index = 0; index <= 12; index++) {
                const u = index / 12
                points.push([
                    workspace.x - 12 + (rightEdge - workspace.x + 24) * u,
                    centerY + Math.sin(u * Math.PI * 5 + phase * 0.22) * amplitude
                        + Math.sin(u * Math.PI * 2) * 4 * renderScale
                ])
            }
            drawSceneRoute(ctx, points, 1, routeWidth * 1.35, 0.16, palette)
            drawSceneRoute(ctx, points, 9, routeWidth * 1.05, 0.11, palette)
        }

        if (sidebar && workspace && heading) {
            const edge = sidebar.right
            const points = [
                [edge - 12, heading.y - 8],
                [edge + 5, heading.y + heading.height * 0.35],
                [edge - 4, heading.bottom + 12],
                [edge + 8, workspace.y + workspace.height * 0.36],
                [edge - 8, workspace.y + workspace.height * 0.63],
                [edge + 7, composer ? composer.y - 12 : workspace.bottom - 42],
                [edge - 18, composer ? composer.centerY : workspace.bottom - 12]
            ]
            drawSceneRoute(ctx, points, 20, routeWidth * 1.15, 0.14, palette)
        }

        if (composer && composer.visible) {
            const y = composer.y + 3
            const points = [
                [composer.x - 8, y + 14],
                [composer.x + composer.width * 0.12, y - 5],
                [composer.x + composer.width * 0.31, y + 9],
                [composer.x + composer.width * 0.5, y - 8],
                [composer.x + composer.width * 0.7, y + 8],
                [composer.x + composer.width * 0.88, y - 4],
                [Math.min(rightEdge, composer.right + 8), y + 5]
            ]
            drawSceneRoute(ctx, points, 42, routeWidth * 1.1, 0.15, palette)
        }

        if (context && (chat || network)) {
            const source = chat || network
            const points = [
                [source.right - 12, source.centerY],
                [context.x - 18, source.centerY - 18],
                [context.x - 7, context.y + context.height * 0.28],
                [context.x + 4, context.y + context.height * 0.58],
                [context.x - 10, context.bottom - 18]
            ]
            drawSceneRoute(ctx, points, 58, routeWidth, 0.10, palette)
        }

        if (chat && network) {
            const left = chat.centerX < network.centerX ? chat : network
            const right = chat.centerX < network.centerX ? network : chat
            const leftY = left.y + left.height * 0.12
            const rightY = right.y + right.height * 0.12
            const points = [
                [left.x + left.width * 0.08, leftY],
                [left.x + left.width * 0.42, leftY - 18 * renderScale],
                [right.x + right.width * 0.20, rightY + 16 * renderScale],
                [right.x + right.width * 0.62, rightY]
            ]
            drawSceneRoute(ctx, points, 101, routeWidth * 0.95, 0.10, palette)
        }
    }

    readonly property var qualityProfile: JubileeReference.qualities[
        String(setting("quality", "balanced"))
    ] || JubileeReference.qualities.balanced
    readonly property bool effectiveMotionEnabled: motionEnabled
        && setting("motion", true) !== false

    readonly property bool hardwareRendering: GraphicsInfo.api !== GraphicsInfo.Software
        && GraphicsInfo.api !== GraphicsInfo.Null
        && GraphicsInfo.api !== GraphicsInfo.Unknown
    // Native multi-window RHI scenes can draw a valid QSB while Qt keeps the
    // status at Uncompiled. Fall back only for an explicit shader error.
    readonly property bool useGpuField: hardwareRendering
        && setting("renderer", "auto") !== "canvas"
        && gpuField.status !== ShaderEffect.Error
    readonly property vector4d gpuShaderStatusCodes: Qt.vector4d(
        gpuField.status, bloomBlurHorizontal.status,
        bloomBlurVertical.status, gpuFieldComposite.status)
    readonly property string rendererName: useGpuField ? "Qt Quick GPU · QSB"
        : hardwareRendering && gpuField.status === ShaderEffect.Error
            ? "Canvas 2D · QSB fallback" : "Canvas 2D"
    readonly property real deviceScale: Window.window ? Math.max(1, Window.window.devicePixelRatio) : 1
    readonly property real estimatedPixels: Math.max(1, width * height * deviceScale * deviceScale)
    readonly property real qualityScale: setting("adaptive", "auto") === "off" ? 1.0
        : setting("adaptive", "auto") === "calm" ? 0.82
        : loadPressure === 0 ? 1.0 : loadPressure === 1 ? 0.90 : 0.78
    readonly property real renderPixelBudget: useGpuField ? 2800000 : 1250000
    readonly property real renderScale: Math.min(1, qualityProfile.dpr / deviceScale,
        Math.sqrt(renderPixelBudget / estimatedPixels)) * qualityScale
    readonly property size gpuFieldTextureSize: Qt.size(
        Math.max(1, Math.round(width * deviceScale * renderScale)),
        Math.max(1, Math.round(height * deviceScale * renderScale)))
    readonly property size gpuForceTextureSize: Qt.size(
        257, Math.max(1, Math.round(257 * height / Math.max(1, width))))
    readonly property size gpuRouteBaseTextureSize: Qt.size(257, 4)
    readonly property size gpuBloomTextureSize: Qt.size(
        Math.max(1, Math.round(gpuFieldTextureSize.width * 0.5)),
        Math.max(1, Math.round(gpuFieldTextureSize.height * 0.5)))
    readonly property bool gpuBloomEnabled: Number(setting("bloom", 95)) > 0
        && opticsBudget > 0.18
    readonly property real pressureFiberBudget: loadPressure === 0 ? 1.0
        : loadPressure === 1 ? 0.92 : 0.82
    readonly property real pressureParticleBudget: loadPressure === 0 ? 1.0
        : loadPressure === 1 ? 0.78 : 0.55
    readonly property real pressureOpticsBudget: loadPressure === 0 ? 1.0
        : loadPressure === 1 ? 0.82 : 0.60
    readonly property real pressureAnatomyBudget: loadPressure === 0 ? 1.0
        : loadPressure === 1 ? 0.88 : 0.72
    readonly property real fiberBudget: qualityProfile.fibers / 96 * pressureFiberBudget
    readonly property real particleBudget: qualityProfile.particles / 88 * pressureParticleBudget
    readonly property real opticsBudget: Math.sqrt(qualityProfile.fibers / 96)
        * pressureOpticsBudget * Number(setting("optics", 85)) / 85
        * Math.max(0, Math.min(1, Number(setting("frameBudget", 100)) / 100))
    readonly property real anatomyBudget: qualityProfile.fibers / 96 * pressureAnatomyBudget
    readonly property real detailLevel: Math.max(0.34,
        (estimatedPixels > 2200000 ? 0.48 : estimatedPixels > 1050000 ? 0.72 : 1.0)
        * qualityProfile.steps / 170
        * (loadPressure === 0 ? 1.0 : loadPressure === 1 ? 0.92 : 0.84))
    readonly property int baseFrameInterval: Math.round(1000 / qualityProfile.fps)
    readonly property int frameInterval: Math.round(baseFrameInterval
        * (loadPressure === 0 ? 1.0 : loadPressure === 1 ? 1.25 : 1.55))
    readonly property string qualityState: loadPressure === 0 ? "full"
        : loadPressure === 1 ? "reduced" : "economy"
    readonly property real fieldIntensity: (themeName === "jubilee" ? 1.0
        : themeName === "graphite" ? 0.86
        : themeName === "verdant" ? 0.72 : 0.55)
        * Math.max(0, Math.min(1.5, Number(setting("intensity", 100)) / 100))
    readonly property bool windowActive: !Window.window || Window.window.active
    readonly property bool shouldAnimate: effectiveMotionEnabled && active && visible && windowActive

    function resetAdaptiveSampler() {
        lastFrameAt = 0
        qualityWindowSamples = 0
        recoveryWindows = 0
        overloadSamples = 0
        stableSamples = 0
    }

    clip: true
    Component.onCompleted: Qt.callLater(root.refreshSceneTargets)
    ShaderEffect {
        id: gpuRouteBase
        objectName: "livingFieldRouteBase"
        anchors.fill: parent
        visible: false
        blending: false
        fragmentShader: "shaders/living_field_base.frag.qsb"

        property real aspect: width / Math.max(1, height)
        property vector4d routeHeaderX: root.sceneRouteControlPoints("header", 0)
        property vector4d routeHeaderY: root.sceneRouteControlPoints("header", 1)
        property vector4d routeComposerX: root.sceneRouteControlPoints("composer", 0)
        property vector4d routeComposerY: root.sceneRouteControlPoints("composer", 1)
        property vector4d routeNetworkX: root.sceneRouteControlPoints("network", 0)
        property vector4d routeNetworkY: root.sceneRouteControlPoints("network", 1)
        property vector4d routeContextX: root.sceneRouteControlPoints("context", 0)
        property vector4d routeContextY: root.sceneRouteControlPoints("context", 1)

        layer.enabled: root.useGpuField
        layer.smooth: true
        layer.textureSize: root.gpuRouteBaseTextureSize
    }

    ShaderEffectSource {
        id: gpuRouteBaseTexture
        objectName: "livingFieldRouteBaseTexture"
        anchors.fill: parent
        sourceItem: gpuRouteBase
        hideSource: root.useGpuField
        live: root.useGpuField
        smooth: true
        textureSize: root.gpuRouteBaseTextureSize
        opacity: 0
    }

    ShaderEffect {
        id: gpuForceMap
        objectName: "livingFieldForceMap"
        anchors.fill: parent
        // ShaderEffectSource consumes this texture; its encoded data is not UI.
        visible: false
        blending: false
        fragmentShader: "shaders/living_field_force.frag.qsb"

        property real phase: root.phase
        property real aspect: width / Math.max(1, height)
        property vector2d viewportSize: Qt.vector2d(root.width, root.height)
        property vector2d pointer: Qt.vector2d(root.pointerX, root.pointerY)
        property real pointerStrength: root.pointerStrength
        property real pointerRadius: 104 / Math.max(1, root.height)
        property real magnetStrength: Number(root.setting("magnet", 85)) / 100
        property vector4d visualFlow: Qt.vector4d(0, 0, 0,
            Number(root.setting("turbulence", 100)) / 100)
        property vector4d visualAttention: Qt.vector4d(0, 0, 0,
            Number(root.setting("attention", 85)) / 100)
        property vector4d visualSystem: Qt.vector4d(0, 0, 0,
            root.setting("magnetic", true) ? 1 : 0)
        property vector4d focusWell: root.sceneFocusWell()
        property vector4d interaction0: root.sceneInteraction(0)
        property vector4d interaction1: root.sceneInteraction(1)
        property vector4d interaction2: root.sceneInteraction(2)
        property vector4d interaction3: root.sceneInteraction(3)
        property vector4d interaction4: root.sceneInteraction(4)
        property vector4d interaction5: root.sceneInteraction(5)
        property vector4d interaction6: root.sceneInteraction(6)
        property vector4d interaction7: root.sceneInteraction(7)

        layer.enabled: visible
        layer.smooth: true
        layer.textureSize: root.gpuForceTextureSize
    }

    ShaderEffectSource {
        id: gpuForceTexture
        objectName: "livingFieldForceTexture"
        anchors.fill: parent
        sourceItem: gpuForceMap
        hideSource: root.useGpuField
        live: root.useGpuField
        smooth: true
        textureSize: root.gpuForceTextureSize
        opacity: 0
    }

    ShaderEffect {
        id: gpuField
        objectName: "livingFieldGpu"
        anchors.fill: parent
        visible: root.useGpuField
        blending: true
        fragmentShader: "shaders/living_field.frag.qsb"

        property real phase: root.phase
        property real energy: root.energyLevel
        property real fieldIntensity: root.fieldIntensity
        property variant forceTexture: gpuForceTexture
        property variant routeBaseTexture: gpuRouteBaseTexture
        property real detailLevel: root.detailLevel
        property vector4d renderBudget: Qt.vector4d(root.fiberBudget,
            root.particleBudget, root.opticsBudget, root.anatomyBudget)
        property vector4d visualFlow: Qt.vector4d(
            Number(root.setting("flowWidth", 100)) / 100,
            Number(root.setting("curvature", 100)) / 100,
            Number(root.setting("flowDensity", 100)) / 100,
            Number(root.setting("turbulence", 100)) / 100)
        property vector4d visualLight: Qt.vector4d(
            Number(root.setting("aura", 100)) / 100,
            Number(root.setting("bloom", 95)) / 100,
            Number(root.setting("depth", 85)) / 100,
            Number(root.setting("fluid", 70)) / 100)
        property vector4d visualStructure: Qt.vector4d(
            Number(root.setting("branching", 95)) / 100,
            Number(root.setting("silkFolds", 95)) / 100,
            Number(root.setting("chromatic", 35)) / 100,
            Number(root.setting("emissive", 85)) / 100)
        property vector4d visualResponse: Qt.vector4d(
            Number(root.setting("harmony", 85)) / 100,
            Number(root.setting("resonance", 75)) / 100,
            Number(root.setting("reflection", 85)) / 100,
            Number(root.setting("scatter", 65)) / 100)
        property vector4d visualAttention: Qt.vector4d(
            Number(root.setting("attention", 85)) / 100,
            Number(root.setting("memory", 90)) / 100,
            Number(root.setting("readingCalm", 85)) / 100,
            root.setting("interactive", true) ? 1 : 0)
        property vector4d visualAnatomy: Qt.vector4d(
            Number(root.setting("routing", 85)) / 100,
            Number(root.setting("morph", 75)) / 100,
            Number(root.setting("membrane", 85)) / 100,
            Number(root.setting("topologyMorph", 100)) / 100)
        property vector4d visualAether: Qt.vector4d(
            Number(root.setting("aetherFlow", 85)) / 100,
            Number(root.setting("coreMorph", 80)) / 100,
            Number(root.setting("lightFocus", 85)) / 100,
            Number(root.setting("aetherGlass", 85)) / 100)
        property vector4d visualSystem: Qt.vector4d(
            root.setting("stateReactive", true) ? 1 : 0,
            root.setting("transfers", true) ? 1 : 0,
            root.setting("contextPhysics", true) ? 1 : 0,
            root.setting("magnetic", true) ? 1 : 0)
        property vector4d visualSculpt: Qt.vector4d(
            Number(root.setting("plasticity", 90)) / 100,
            Number(root.setting("densityMode", 0)) / 100,
            Number(root.setting("tessellation", 100)) / 100,
            Number(root.setting("frameBudget", 100)) / 100)
        property vector4d visualAdvanced: Qt.vector4d(
            Number(root.setting("circulation", 70)) / 100,
            Number(root.setting("microstructure", 80)) / 100,
            Number(root.setting("glassDepth", 90)) / 100,
            Number(root.setting("coreEvolution", 85)) / 100)
        property vector4d visualFiber: Qt.vector4d(
            Number(root.setting("fiberSilk", 90)) / 100,
            Number(root.setting("hierarchy", 85)) / 100, 0, 0)
        property vector4d featureFlags: Qt.vector4d(
            root.setting("strata", true) ? 1 : 0,
            root.setting("signatures", true) ? 1 : 0,
            root.setting("core3d", true) ? 1 : 0,
            root.setting("neural", true) ? 1 : 0)
        property vector2d profileSettings: Qt.vector2d(
            root.setting("profile", "living") === "focus" ? 0.0
                : root.setting("profile", "living") === "immersive" ? 2.0 : 1.0,
            root.setting("spectrum", "symbiotic") === "kinetic" ? 1.0 : 0.0)
        property real caustics: Number(root.setting("caustics", 75)) / 100
        property real lightScale: Number(root.setting("lightScale", 100)) / 100
        property real spectralBalance: Number(root.setting("spectralBalance", 60)) / 100
        property real choreographyEnabled: root.setting("choreography", true) ? 1 : 0
        property real magnetStrength: Number(root.setting("magnet", 85)) / 100
        property real visualThemeMode: root.setting("theme", "symbiotic") === "photon" ? 1
            : root.setting("theme", "symbiotic") === "obsidian" ? -1 : 0
        property real topologyMode: root.setting("topology", "adaptive") === "ring" ? 1
            : root.setting("topology", "adaptive") === "star" ? 2 : 0
        property real aspect: width / Math.max(1, height)
        property vector2d viewportSize: Qt.vector2d(root.width, root.height)
        property color energyColor: root.energyColor
        property color secondaryColor: root.secondaryEnergyColor
        property color tertiaryColor: root.tertiaryEnergyColor
        property color fourthColor: root.fourthEnergyColor
        property color fifthColor: root.fifthEnergyColor
        property color stateColor: root.stateColor
        property vector2d pointer: Qt.vector2d(root.pointerX, root.pointerY)
        property real pointerStrength: root.pointerStrength
        property vector4d focusWell: root.sceneFocusWell()
        property vector4d interaction0: root.sceneInteraction(0)
        property vector4d interaction1: root.sceneInteraction(1)
        property vector4d interaction2: root.sceneInteraction(2)
        property vector4d routeHeaderX: root.sceneRouteControlPoints("header", 0)
        property vector4d routeComposerX: root.sceneRouteControlPoints("composer", 0)
        property vector4d routeNetworkX: root.sceneRouteControlPoints("network", 0)
        property vector4d routeContextX: root.sceneRouteControlPoints("context", 0)
        property vector4d routeEnabled: Qt.vector4d(
            root.sceneRouteEnabled("header") ? 1 : 0,
            root.sceneRouteEnabled("composer") ? 1 : 0,
            root.sceneRouteEnabled("network") ? 1 : 0,
            root.sceneRouteEnabled("context") ? 1 : 0)

        layer.enabled: visible
        layer.smooth: true
        layer.textureSize: root.gpuFieldTextureSize
    }

    ShaderEffectSource {
        id: gpuSceneTexture
        objectName: "livingFieldSceneTexture"
        anchors.fill: parent
        sourceItem: gpuField
        hideSource: root.useGpuField
        live: root.useGpuField
        smooth: true
        textureSize: root.gpuFieldTextureSize
        opacity: 0
    }

    ShaderEffect {
        id: bloomBlurHorizontal
        objectName: "livingFieldBloomBlurHorizontal"
        anchors.fill: parent
        visible: root.useGpuField && root.gpuBloomEnabled
        fragmentShader: "shaders/living_field_blur.frag.qsb"
        property variant source: gpuSceneTexture
        property vector2d texelStep: Qt.vector2d(
            2.4 / root.gpuFieldTextureSize.width, 0)
        property real extractHighlights: 1
        layer.enabled: visible
        layer.textureSize: root.gpuBloomTextureSize
    }

    ShaderEffectSource {
        id: bloomHorizontalTexture
        anchors.fill: parent
        sourceItem: bloomBlurHorizontal
        hideSource: root.useGpuField && root.gpuBloomEnabled
        live: root.useGpuField && root.gpuBloomEnabled
        smooth: true
        textureSize: root.gpuBloomTextureSize
        opacity: 0
    }

    ShaderEffect {
        id: bloomBlurVertical
        objectName: "livingFieldBloomBlurVertical"
        anchors.fill: parent
        visible: root.useGpuField && root.gpuBloomEnabled
        fragmentShader: "shaders/living_field_blur.frag.qsb"
        property variant source: bloomHorizontalTexture
        property vector2d texelStep: Qt.vector2d(
            0, 1.7 / root.gpuBloomTextureSize.height)
        property real extractHighlights: 0
        layer.enabled: visible
        layer.textureSize: root.gpuBloomTextureSize
    }

    ShaderEffectSource {
        id: bloomBlurTextureSource
        anchors.fill: parent
        sourceItem: bloomBlurVertical
        hideSource: root.useGpuField && root.gpuBloomEnabled
        live: root.useGpuField && root.gpuBloomEnabled
        smooth: true
        textureSize: root.gpuBloomTextureSize
        opacity: 0
    }

    Canvas {
        id: gpuMaskCanvas
        objectName: "livingFieldMaskCanvas"
        width: canvasField.width
        height: canvasField.height
        scale: canvasField.scale
        transformOrigin: Item.TopLeft
        visible: root.useGpuField
        z: 1
        renderStrategy: Canvas.Cooperative
        contextType: "2d"

        onPaint: root.drawGpuReferenceMask(getContext("2d"))
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()
        onVisibleChanged: if (visible) requestPaint()
    }

    ShaderEffectSource {
        id: gpuMaskTexture
        objectName: "livingFieldMaskTexture"
        anchors.fill: parent
        sourceItem: gpuMaskCanvas
        hideSource: root.useGpuField
        live: root.useGpuField
        smooth: true
        textureSize: root.gpuFieldTextureSize
        opacity: 0
    }

    ShaderEffect {
        id: gpuFieldComposite
        objectName: "livingFieldComposite"
        anchors.fill: parent
        visible: root.useGpuField
        blending: true
        fragmentShader: "shaders/living_field_composite.frag.qsb"
        property variant sceneTexture: gpuSceneTexture
        property variant bloomTexture: bloomBlurTextureSource
        property variant maskTexture: gpuMaskTexture
        property vector2d texelStep: Qt.vector2d(
            1 / root.gpuFieldTextureSize.width,
            1 / root.gpuFieldTextureSize.height)
        property real glow: root.gpuBloomEnabled
            ? Number(root.setting("bloom", 95)) / 100 * 0.75 * root.opticsBudget : 0
        property real glass: Number(root.setting("optics", 100)) / 100
        property real lightTheme: root.setting("theme", "symbiotic") === "photon" ? 1 : 0
        property real time: root.phase
    }

    Canvas {
        id: canvasField
        objectName: "livingFieldCanvasFallback"
        width: Math.max(1, root.width * root.renderScale)
        height: Math.max(1, root.height * root.renderScale)
        scale: root.renderScale > 0 ? 1 / root.renderScale : 1
        transformOrigin: Item.TopLeft
        visible: !root.useGpuField
        z: 2
        renderStrategy: Canvas.Cooperative
        antialiasing: true
        contextType: "2d"

        function rgba(colour, alpha) {
            return "rgba(" + Math.round(colour.r * 255) + ","
                + Math.round(colour.g * 255) + ","
                + Math.round(colour.b * 255) + "," + alpha + ")"
        }

        function fieldForceAt(x, y) {
            if (!root.setting("interactive", true) || !root.effectiveMotionEnabled)
                return { amp: 0, spin: 0, mx: 0, my: 0 }
            let amplitude = 0
            let spin = 0
            let mx = 0
            let my = 0
            if (root.pointerStrength > 0) {
                const dx = x - root.pointerX * width
                const dy = y - root.pointerY * height
                const radius = 104 * root.renderScale
                const distanceSquared = dx * dx + dy * dy
                if (distanceSquared < radius * radius) {
                    const distance = Math.sqrt(distanceSquared)
                    const falloff = 1 - distance / radius
                    const weight = 0.50 + root.pointerStrength * 0.65
                    amplitude = falloff * falloff * weight
                        * Number(root.setting("turbulence", 100)) / 100
                    spin = Math.sin(distance / Math.max(0.001, root.renderScale) * 0.075
                        + root.phase * 0.7) * falloff * weight
                }
            }
            for (let index = 0; index < root.interactions.length; index++) {
                const interaction = root.interactions[index]
                const dx = x - interaction.x * root.renderScale
                const dy = y - interaction.y * root.renderScale
                const radius = interaction.radius * root.renderScale
                const distanceSquared = dx * dx + dy * dy
                if (distanceSquared >= radius * radius)
                    continue
                const distance = Math.sqrt(distanceSquared)
                const falloff = 1 - distance / radius
                amplitude += falloff * falloff * interaction.boost * interaction.life
                spin += Math.sin(distance / Math.max(0.001, root.renderScale) * 0.075
                    + root.phase * 0.7) * falloff * interaction.boost * interaction.life
            }
            if (root.setting("magnetic", true)) {
                const focus = root.sceneFocusRect()
                if (focus) {
                    const dx = focus.centerX * root.renderScale - x
                    const dy = focus.centerY * root.renderScale - y
                    const radius = focus.radius * root.renderScale
                    const distanceSquared = dx * dx + dy * dy
                    if (distanceSquared < radius * radius) {
                        const falloff = 1 - distanceSquared / (radius * radius)
                        const force = falloff * falloff
                            * Number(root.setting("magnet", 85)) / 100 * 0.8 * 0.28
                        const maxDisplacement = 22 * root.renderScale
                        mx = Math.max(-maxDisplacement, Math.min(maxDisplacement, dx * force))
                        my = Math.max(-maxDisplacement, Math.min(maxDisplacement, dy * force))
                    }
                }
            }
            return {
                amp: Math.min(1.65, amplitude),
                spin: spin,
                mx: mx,
                my: my
            }
        }

        function glow(ctx, x, y, radius, colour, strength) {
            const gradient = ctx.createRadialGradient(x, y, 0, x, y, radius)
            gradient.addColorStop(0, rgba(colour, strength))
            gradient.addColorStop(1, "rgba(0,0,0,0)")
            ctx.fillStyle = gradient
            ctx.fillRect(x - radius, y - radius, radius * 2, radius * 2)
        }

        function ribbon(ctx, startX, endX, centerY, amplitude, offset, gradient, lineWidth, alpha) {
            const span = Math.max(1, endX - startX)
            ctx.beginPath()
            const motion = root.phase
            ctx.moveTo(startX, centerY + offset + Math.sin(motion * 0.21) * amplitude * 0.08)
            ctx.bezierCurveTo(startX + span * 0.15,
                centerY - amplitude + offset + Math.sin(motion * 0.34 + 0.7) * amplitude * 0.24,
                startX + span * 0.31,
                centerY + amplitude * 0.78 + offset + Math.cos(motion * 0.29 + 1.4) * amplitude * 0.28,
                startX + span * 0.49,
                centerY - amplitude * 0.12 + offset + Math.sin(motion * 0.32 + 2.8) * amplitude * 0.24)
            ctx.bezierCurveTo(startX + span * 0.66,
                centerY - amplitude * 0.95 + offset + Math.cos(motion * 0.31 + 3.4) * amplitude * 0.24,
                startX + span * 0.83,
                centerY + amplitude * 0.9 + offset + Math.sin(motion * 0.27 + 4.9) * amplitude * 0.28,
                endX, centerY + offset * 0.18 + Math.cos(motion * 0.2 + 5.7) * amplitude * 0.08)
            ctx.strokeStyle = gradient
            ctx.lineCap = "round"
            ctx.lineJoin = "round"
            ctx.globalAlpha = alpha * (0.84 + root.energyLevel * 0.16)
            ctx.shadowColor = rgba(root.energyColor, 0.72)
            ctx.shadowBlur = Math.max(8, lineWidth * 3.8)
            ctx.lineWidth = lineWidth * 4.2
            ctx.stroke()
            ctx.shadowBlur = Math.max(4, lineWidth * 1.5)
            ctx.globalAlpha *= 0.76
            ctx.lineWidth = lineWidth
            ctx.stroke()
            ctx.shadowBlur = 0
            ctx.globalAlpha = 1
        }

        function flowFiber(ctx, startX, endX, centerY, amplitude, offset,
                           phaseOffset, gradient, lineWidth, alpha) {
            const span = Math.max(1, endX - startX)
            const fiberSilk = Math.max(0.45, Math.min(1.35,
                Number(root.setting("fiberSilk", 90)) / 100))
            const samples = Math.max(24, Math.round(root.qualityProfile.steps
                * root.renderScale))
            ctx.beginPath()
            ctx.moveTo(startX, flowY(startX, startX, endX, centerY,
                amplitude, offset, phaseOffset))
            for (let index = 1; index <= samples; index++) {
                const x = startX + span * index / samples
                ctx.lineTo(x, flowY(x, startX, endX, centerY,
                    amplitude, offset, phaseOffset))
            }
            ctx.strokeStyle = gradient
            ctx.lineCap = "round"
            ctx.lineJoin = "round"
            ctx.globalAlpha = alpha * (0.82 + root.energyLevel * 0.18) * fiberSilk
            ctx.shadowColor = rgba(root.energyColor, 0.62)
            ctx.shadowBlur = Math.max(2, lineWidth * 2.8)
            ctx.lineWidth = lineWidth * 2.7 * fiberSilk
            ctx.stroke()
            ctx.shadowBlur = 0
            ctx.globalAlpha *= 0.86
            ctx.lineWidth = lineWidth * 0.72 * fiberSilk
            ctx.stroke()
            ctx.globalAlpha = 1
        }

        function liquidSilkBand(ctx, startX, endX, centerY, amplitude,
                                offsetA, offsetB, phaseA, phaseB, gradient) {
            const samples = Math.min(52, Math.max(24,
                Math.round(root.qualityProfile.steps * 0.48)))
            const silk = Math.max(0, Math.min(1, Number(root.setting("fiberSilk", 90)) / 150))
            if (silk <= 0)
                return

            ctx.beginPath()
            for (let index = 0; index <= samples; index++) {
                const x = startX + (endX - startX) * index / samples
                const y = flowY(x, startX, endX, centerY, amplitude, offsetA, phaseA)
                if (index === 0)
                    ctx.moveTo(x, y)
                else
                    ctx.lineTo(x, y)
            }
            for (let index = samples; index >= 0; index--) {
                const x = startX + (endX - startX) * index / samples
                ctx.lineTo(x, flowY(x, startX, endX, centerY,
                    amplitude, offsetB, phaseB))
            }
            ctx.closePath()
            ctx.fillStyle = gradient
            ctx.globalAlpha = Math.min(0.16, root.fieldIntensity * silk * 0.15)
            ctx.fill()

            ctx.beginPath()
            for (let index = 0; index <= samples; index++) {
                const x = startX + (endX - startX) * index / samples
                const y = flowY(x, startX, endX, centerY, amplitude, offsetB, phaseB)
                if (index === 0)
                    ctx.moveTo(x, y)
                else
                    ctx.lineTo(x, y)
            }
            ctx.strokeStyle = gradient
            ctx.globalAlpha = Math.min(0.24, root.fieldIntensity * silk * 0.20)
            ctx.lineWidth = Math.max(0.5,
                Number(root.setting("silkFolds", 95)) / 150 * 0.9)
            ctx.stroke()
            ctx.globalAlpha = 1
        }

        function flowY(x, startX, endX, centerY, amplitude, offset, phaseOffset) {
            const span = Math.max(1, endX - startX)
            const u = Math.max(0, Math.min(1, (x - startX) / span))
            const time = root.phase
            const lane = offset / Math.max(1, height * 0.008)
            const across = Math.max(-1, Math.min(1, lane * 0.24))
            const seed = lane
            const widthScale = Number(root.setting("flowWidth", 100)) / 100
            const curvature = Number(root.setting("curvature", 100)) / 100
            const turbulence = Number(root.setting("turbulence", 100)) / 100
            const harmony = Number(root.setting("harmony", 85)) / 150
            const aether = Number(root.setting("aetherFlow", 85)) / 150
            const choreography = root.setting("choreography", true) ? 1 : 0.55
            const env = 0.20 + 0.91 * Math.pow(Math.max(0, Math.sin(Math.PI * u)), 0.82)
            const twist = 0.23 + 1.05 * curvature
                * Math.cos(u * Math.PI * (2.65 + (Math.abs(seed) % 3) * 0.39)
                    + seed * 0.37 + time * (0.19 + root.energyLevel * 0.04) * choreography
                    + phaseOffset * 0.38)
            const ripple = Math.sin(u * (10.6 + turbulence * 0.7)
                    + time * 0.52 * choreography + seed * 0.91) * 0.30
                + Math.sin(u * 20 - time * 0.31 + seed) * 0.13
                + Math.sin(u * 31 + time * 0.2) * 0.06
            const harmonic = harmony * Math.sin(Math.PI * u)
                * (0.55 * Math.sin(u * 12 - time * 0.40 + across * 2.4)
                    + 0.24 * Math.sin(u * 23 + time * 0.28 + across * 4))
            const fold = aether * Math.pow(Math.sin(Math.PI * u), 2)
                * (0.34 * Math.sin(u * 7.5 - time * 0.32 + seed * 0.45)
                    + 0.25 * across * Math.cos(u * 11.5 + time * 0.24 + seed * 0.19))
            const bend = curvature * (ripple
                + 0.15 * Math.sin(across * 6.1 + u * 19 + time * 0.72
                    + phaseOffset * 0.65)
                + 0.06 * Math.cos(across * 9.6 - u * (23 + turbulence) + time * 0.37))
            const width = 0.28 * widthScale
                * (1.02 + 0.29 * Math.sin(u * 8 + seed + time * 0.13))
                * (0.78 + 0.22 * choreography)
            const offsetField = width * env * (across * twist + fold
                + 0.24 * harmonic + bend)
            const topology = String(root.setting("topology", "adaptive"))
            const topologyPhase = topology === "ring" ? u * Math.PI * 2
                : topology === "star" ? u * Math.PI * 4 : 0
            const topologyBend = topology === "adaptive" ? 0
                : Math.sin(topologyPhase + phaseOffset + time * 0.12)
                    * Number(root.setting("topologyMorph", 100)) / 100 * height * 0.008
            const signature = root.setting("signatures", true)
                ? width * env * Math.sin(Math.PI * u) * 0.12
                    * Math.sin(u * 23 + time * (0.78 + root.energyLevel * 0.16)
                        + across * (1.8 + Number(root.setting("readingCalm", 85)) * 0.0001))
                : 0
            const depth = Number(root.setting("depth", 85)) / 100 * width
                * Math.sin(Math.PI * u)
                * (across * Math.sin(u * 13.4 - time * 0.61 + seed * 0.57)
                    + 0.21 * Math.cos(u * 21 + time * 0.42 + seed))
            const perspective = 420 / Math.max(250, 420 - depth * 700)
            const fluid = Number(root.setting("fluid", 70)) / 100
                * Math.sin(Math.PI * u) * 0.008
                * (Math.cos(u * 6 - time * 0.32) * 0.73
                    + Math.cos(u * 4 + time * 0.24) * 0.68)
            const pointY = centerY + offset
                + amplitude * (offsetField * perspective + signature - depth * 0.1)
                + height * fluid
            const force = fieldForceAt(x, pointY)
            const pointerOffset = width * force.amp
                * (0.1 * Math.sin(u * 16 + time * 1.1 + force.spin)
                    + 0.07 * Math.cos(u * 24 - time * 0.7 + force.spin))
            return pointY + force.my + pointerOffset + topologyBend
        }

        function edgeFiber(ctx, side, lane, gradient, lineWidth, alpha) {
            const inward = side === 0 ? 1 : -1
            const spread = lane - 2
            const motion = root.phase + lane * 0.47 + side * 1.3
            const startX = side === 0 ? width * 0.012 : width * 0.988
            const endX = side === 0
                ? width * (0.19 + lane * 0.018)
                : width * (0.81 - lane * 0.018)
            const startY = height * (0.63 + lane * 0.018)
            const endY = height * (0.965 + Math.sin(motion * 0.21) * 0.012)
            const bend = Math.sin(motion * 0.28) * height * 0.025

            ctx.beginPath()
            ctx.moveTo(startX, startY)
            ctx.bezierCurveTo(
                startX + inward * width * (0.025 + lane * 0.004),
                height * (0.76 + spread * 0.012),
                startX + inward * width * (0.15 + lane * 0.01),
                height * 0.92 + bend,
                endX, endY)
            ctx.strokeStyle = gradient
            ctx.lineCap = "round"
            ctx.lineJoin = "round"
            ctx.globalAlpha = alpha * (0.72 + 0.28 * Math.sin(motion * 0.18 + lane))
            ctx.lineWidth = lineWidth * 3.0
            ctx.stroke()
            ctx.globalAlpha *= 0.72
            ctx.lineWidth *= 0.48
            ctx.stroke()
            ctx.globalAlpha = 1
        }

        function orbitalCurrent(ctx, cx, cy, rx, ry, rotation,
                                colour, lineWidth, alpha) {
            ctx.save()
            ctx.globalCompositeOperation = "lighter"
            ctx.globalAlpha = alpha
            ctx.strokeStyle = rgba(colour, 0.74)
            ctx.lineWidth = lineWidth * 2.8
            ctx.lineCap = "round"
            ctx.beginPath()
            ctx.ellipse(cx, cy, rx, ry, rotation, 0, Math.PI * 2)
            ctx.stroke()
            ctx.globalAlpha *= 0.62
            ctx.strokeStyle = rgba(colour, 0.86)
            ctx.lineWidth = Math.max(0.45, lineWidth * 0.58)
            ctx.stroke()
            ctx.restore()
        }

        function photon(ctx, x, y, radius, colour, strength) {
            const halo = ctx.createRadialGradient(x, y, 0, x, y, radius * 3.8)
            halo.addColorStop(0, rgba(colour, strength * 0.48))
            halo.addColorStop(0.34, rgba(colour, strength * 0.20))
            halo.addColorStop(1, "rgba(0,0,0,0)")

            ctx.save()
            ctx.globalCompositeOperation = "lighter"
            ctx.globalAlpha = 1
            ctx.fillStyle = halo
            ctx.fillRect(x - radius * 3.8, y - radius * 3.8,
                radius * 7.6, radius * 7.6)

            const trail = ctx.createLinearGradient(x - radius * 7, y, x, y)
            trail.addColorStop(0, "rgba(0,0,0,0)")
            trail.addColorStop(0.66, rgba(colour, strength * 0.10))
            trail.addColorStop(1, rgba(colour, strength * 0.42))
            ctx.strokeStyle = trail
            ctx.lineWidth = Math.max(0.7, radius * 0.24)
            ctx.beginPath()
            ctx.moveTo(x - radius * 7, y)
            ctx.lineTo(x, y)
            ctx.stroke()

            ctx.fillStyle = "rgba(235,255,255," + Math.min(1, strength * 0.85) + ")"
            ctx.beginPath()
            ctx.arc(x, y, Math.max(0.8, radius * 0.34), 0, Math.PI * 2)
            ctx.fill()
            ctx.restore()
        }

        onPaint: {
            const ctx = getContext("2d")
            ctx.reset()
            ctx.globalCompositeOperation = "lighter"

            const palette = ctx.createLinearGradient(0, 0, width, 0)
            palette.addColorStop(0, rgba(root.energyColor, 0))
            palette.addColorStop(0.22, rgba(root.energyColor, 0.78))
            palette.addColorStop(0.42, rgba(root.secondaryEnergyColor, 0.82))
            palette.addColorStop(0.62, rgba(root.tertiaryEnergyColor, 0.82))
            palette.addColorStop(0.80, rgba(root.fourthEnergyColor, 0.84))
            palette.addColorStop(0.93, rgba(root.fifthEnergyColor, 0.72))
            palette.addColorStop(1, rgba(root.energyColor, 0))

            const phase = root.phase
            if (root.setting("strata", true)) {
                ctx.save()
                ctx.globalAlpha = root.fieldIntensity * 0.045
                ctx.strokeStyle = palette
                ctx.lineWidth = Math.max(0.45, width * 0.00042)
                for (let layer = 0; layer < 3; layer++) {
                    ctx.beginPath()
                    for (let sample = 0; sample <= 32; sample++) {
                        const u = sample / 32
                        const x = width * u
                        const y = height * (0.17 + layer * 0.25)
                            + Math.sin(u * 6.2 + phase * 0.22 + layer * 1.7)
                                * height * 0.012
                        if (sample === 0)
                            ctx.moveTo(x, y)
                        else
                            ctx.lineTo(x, y)
                    }
                    ctx.stroke()
                }
                ctx.restore()
            }
            const textClearStart = width * 0.48
            const topY = height * (0.16 + Math.sin(phase * 0.24) * 0.014)
            const amplitude = Math.min(height * 0.082, 70)
            ribbon(ctx, textClearStart, width, topY, amplitude * 0.76, 0, palette,
                Math.max(0.9, width * 0.00125), root.fieldIntensity * 0.58)
            const hierarchy = Math.max(0.3, Math.min(1.5,
                Number(root.setting("hierarchy", 85)) / 100))
            const density = Math.max(0.3, Math.min(1.5,
                Number(root.setting("flowDensity", 100)) / 100))
            const upperBaseCount = Math.max(3, Math.round(
                root.qualityProfile.fibers / 6 * hierarchy * density))
            const upperCount = Math.max(3,
                Math.round(upperBaseCount * root.pressureFiberBudget))
            for (let lane = 0; lane < upperCount; lane++) {
                const spread = lane - (upperCount - 1) * 0.5
                flowFiber(ctx, width * 0.46, width, topY, amplitude * 0.72,
                    spread * height * 0.008, spread * 0.12, palette,
                    Math.max(0.68, width * 0.00068), root.fieldIntensity * 0.42)
            }
            if (root.opticsBudget > 0.32) {
                const bandCount = Math.min(upperCount - 1, 8)
                for (let band = 0; band < bandCount; band++) {
                    const lowerLane = band - (upperCount - 1) * 0.5
                    const upperLane = lowerLane + 1
                    liquidSilkBand(ctx, width * 0.46, width, topY, amplitude * 0.72,
                        lowerLane * height * 0.008, upperLane * height * 0.008,
                        lowerLane * 0.12, upperLane * 0.12, palette)
                }
            }

            const photonCount = root.setting("transfers", true)
                && root.setting("neural", true)
                ? Math.max(1, Math.round(
                    root.qualityProfile.particles * root.pressureParticleBudget / 4)) : 0
            for (let index = 0; index < photonCount; index++) {
                const progress = 0.5 + ((phase * 0.055 + index * 0.193) % 0.5)
                const x = width * progress
                const lane = index % upperCount
                const spread = lane - (upperCount - 1) * 0.5
                const y = flowY(x, width * 0.46, width, topY, amplitude * 0.72,
                    spread * height * 0.008, spread * 0.12)
                const colour = progress > 0.76 ? root.tertiaryEnergyColor : root.secondaryEnergyColor
                photon(ctx, x, y, Math.max(2.2, Math.min(width, height) * 0.0048),
                    colour, root.fieldIntensity * root.particleBudget
                        * (0.58 + root.energyLevel * 0.24))
            }

            const midY = height * (0.50 + Math.sin(phase * 0.18) * 0.022)
            if (root.detailLevel > 0.56) {
                for (let lane = 0; lane < 4; lane++) {
                    const spread = lane - 1.5
                    flowFiber(ctx, width * 0.12, width * 0.94, midY,
                        Math.min(height * 0.054, 44), spread * height * 0.006,
                        1.2 + spread * 0.12, palette,
                        Math.max(0.56, width * 0.00056),
                        root.fieldIntensity * root.fiberBudget * 0.22)
                }
            }

            // Orbiting currents frame the living core; paired edge braids add
            // depth without sending bright strands through the text column.
            const coreX = width * 0.77
            const coreY = height * 0.19
            const coreMorph = Number(root.setting("coreMorph", 80)) / 100
            const coreEvolution = Number(root.setting("coreEvolution", 85)) / 100
            const orbitBaseX = Math.min(width * 0.12, height * 0.22)
                * (0.78 + coreMorph * 0.22)
            const orbitBaseY = Math.min(height * 0.09, width * 0.07)
                * (0.84 + Number(root.setting("glassDepth", 90)) / 500)
            if (root.setting("core3d", true)) {
                const orbitCount = Math.max(1, Math.ceil(3 * root.opticsBudget
                    * Number(root.setting("circulation", 70)) / 100))
                for (let orbit = 0; orbit < orbitCount; orbit++) {
                    const factor = 0.72 + orbit * 0.22
                    const orbitColour = orbit === 1
                        ? root.tertiaryEnergyColor : root.secondaryEnergyColor
                    orbitalCurrent(ctx, coreX, coreY, orbitBaseX * factor,
                        orbitBaseY * (1.16 - orbit * 0.06),
                        Math.sin(phase * 0.11 * coreEvolution + orbit) * 0.16
                            + (orbit - 1) * 0.18,
                        orbitColour, Math.max(0.58, width * 0.00048),
                        root.fieldIntensity * root.opticsBudget
                            * Number(root.setting("aetherGlass", 85)) / 100
                            * (0.14 - orbit * 0.018))
                }
                const orbitAngle = phase * 0.21 * (0.65 + coreEvolution * 0.35)
                ctx.beginPath()
                ctx.fillStyle = rgba(root.secondaryEnergyColor, 0.92)
                ctx.arc(coreX + Math.cos(orbitAngle) * orbitBaseX * 0.92,
                    coreY + Math.sin(orbitAngle) * orbitBaseY * 1.08,
                    Math.max(1.15, Math.min(width, height) * 0.0024), 0, Math.PI * 2)
                ctx.fill()
                if (root.detailLevel > 0.48 && root.opticsBudget > 0.55) {
                    ctx.beginPath()
                    ctx.fillStyle = rgba(root.tertiaryEnergyColor, 0.84)
                    ctx.arc(coreX + Math.cos(orbitAngle + Math.PI) * orbitBaseX * 0.92,
                        coreY + Math.sin(orbitAngle + Math.PI) * orbitBaseY * 1.08,
                        Math.max(0.95, Math.min(width, height) * 0.0019), 0, Math.PI * 2)
                    ctx.fill()
                }
            }

            const lowerY = height * (0.985 + Math.sin(phase * 0.19) * 0.008)
            ribbon(ctx, width * 0.04, width, lowerY, Math.min(height * 0.034, 32),
                -height * 0.01, palette, Math.max(0.75, width * 0.0010),
                root.fieldIntensity * root.fiberBudget * 0.41)
            const lowerBaseCount = Math.max(3, Math.round(root.qualityProfile.fibers / 8))
            const lowerCount = Math.max(3,
                Math.round(lowerBaseCount * root.pressureFiberBudget))
            for (let lane = 0; lane < lowerCount; lane++) {
                const spread = lane - (lowerCount - 1) * 0.5
                flowFiber(ctx, 0, width, lowerY, Math.min(height * 0.042, 38),
                    spread * height * 0.008, 2.3 + spread * 0.12, palette,
                    Math.max(0.68, width * 0.00068),
                    root.fieldIntensity * root.fiberBudget * 0.36)
            }

            const edgeBaseCount = Math.max(2, Math.round(
                root.qualityProfile.fibers / 20 * hierarchy
                    * Number(root.setting("branching", 95)) / 100
                    * Number(root.setting("microstructure", 80)) / 100))
            const edgeCount = Math.max(2,
                Math.round(edgeBaseCount * root.pressureAnatomyBudget))
            for (let lane = 0; lane < edgeCount; lane++) {
                edgeFiber(ctx, 0, lane, palette,
                    Math.max(0.62, width * 0.00062),
                    root.fieldIntensity * root.anatomyBudget * 0.29)
                edgeFiber(ctx, 1, lane, palette,
                    Math.max(0.62, width * 0.00062),
                    root.fieldIntensity * root.anatomyBudget * 0.25)
            }

            if (root.setting("core3d", true)) {
                const lightFocus = Number(root.setting("lightFocus", 85)) / 100
                glow(ctx, width * 0.76, height * 0.2, Math.min(width, height)
                    * (0.18 + lightFocus * 0.07), root.energyColor,
                    root.fieldIntensity * root.opticsBudget
                        * (0.045 + root.energyLevel * 0.045))
            }
            glow(ctx, width * 0.82, height * 0.18, Math.min(width, height) * 0.12,
                root.stateColor, root.fieldIntensity * root.opticsBudget
                    * (root.setting("stateReactive", true) ? 0.025 : 0))
            if (root.memoryGlow > 0.01 && Number(root.setting("memory", 90)) > 0) {
                glow(ctx, width * 0.76, height * 0.2, Math.min(width, height) * 0.18,
                    root.stateColor, root.memoryGlow * root.fieldIntensity
                        * Number(root.setting("memory", 90)) / 100 * 0.06)
            }
            glow(ctx, width * 0.68, height * 0.17, Math.min(width, height) * 0.17,
                root.tertiaryEnergyColor, root.fieldIntensity * root.opticsBudget * 0.085)
            if (root.detailLevel > 0.5 && root.opticsBudget > 0.5) {
                glow(ctx, width * 0.93, height * 0.72, Math.min(width, height) * 0.2,
                    root.secondaryEnergyColor, root.fieldIntensity * root.opticsBudget * 0.045)
            }
            const pulseX = width * (0.48 + ((phase * 0.055) % 1) * 0.5)
            const pulseY = topY + Math.sin(phase * 0.58) * amplitude * 0.55
            const pulseColor = pulseX > width * 0.64
                ? root.tertiaryEnergyColor : root.secondaryEnergyColor
            glow(ctx, pulseX, pulseY, Math.min(width, height) * 0.055,
                pulseColor, root.fieldIntensity * root.opticsBudget
                    * (0.13 + root.energyLevel * 0.12))
            if (root.pointerStrength > 0.01) {
                glow(ctx, root.pointerX * width, root.pointerY * height,
                    Math.min(width, height) * 0.18,
                    root.secondaryEnergyColor,
                    root.fieldIntensity * root.pointerStrength * 0.18)
                if (root.setting("magnetic", true)) {
                    const radius = Math.min(width, height) * 0.1
                        * (0.75 + Number(root.setting("magnet", 85)) / 150)
                    ctx.save()
                    ctx.globalAlpha = root.pointerStrength * root.opticsBudget
                        * Number(root.setting("magnet", 85)) / 150 * 0.14
                    ctx.strokeStyle = rgba(root.secondaryEnergyColor, 0.72)
                    ctx.lineWidth = Math.max(0.55, width * 0.0007)
                    for (let ring = 0; ring < 3; ring++) {
                        ctx.beginPath()
                        ctx.ellipse(root.pointerX * width, root.pointerY * height,
                            radius * (0.55 + ring * 0.15),
                            radius * (0.38 + ring * 0.13),
                            phase * 0.12 + ring * 0.55,
                            0.3 + ring * 0.5, Math.PI * 1.65 + ring * 0.45)
                        ctx.stroke()
                    }
                    ctx.restore()
                }
            }

            root.drawSceneFocusWell(ctx)
            root.drawSceneInteractions(ctx)
            root.drawSceneRoutes(ctx, palette)
            root.drawSceneCaustics(ctx)
            ctx.globalCompositeOperation = "source-over"
        }

        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()
        onVisibleChanged: if (visible) requestPaint()
    }

    Timer {
        id: pointerFade
        interval: 35
        repeat: true
        running: root.effectiveMotionEnabled && root.active && root.pointerStrength > 0
        onTriggered: root.pointerStrength = Math.max(0, root.pointerStrength - 0.04)
    }

    Timer {
        interval: 40
        repeat: true
        running: root.active && root.effectiveMotionEnabled && root.interactions.length > 0
        onTriggered: {
            const next = []
            for (let index = 0; index < root.interactions.length; index++) {
                const interaction = root.interactions[index]
                const life = interaction.life - interval / 1350
                if (life > 0)
                    next.push(Object.assign({}, interaction, { life: life }))
            }
            root.interactions = next
            canvasField.requestPaint()
        }
    }

    Timer {
        interval: 180
        repeat: true
        running: root.active
        onTriggered: root.sceneGeometryRevision++
    }

    Timer {
        interval: 40
        repeat: true
        running: root.active && root.memoryGlow > 0
            && Number(root.setting("memory", 90)) > 0
        onTriggered: root.memoryGlow = Math.max(0, root.memoryGlow
            - interval / (2500 + Number(root.setting("memory", 90)) * 75))
    }

    HoverHandler {
        enabled: root.effectiveMotionEnabled && root.active
            && root.setting("interactive", true)
        onPointChanged: {
            if (!hovered)
                return
            root.pointerX = Math.max(0, Math.min(1, point.position.x / Math.max(1, root.width)))
            root.pointerY = Math.max(0, Math.min(1, point.position.y / Math.max(1, root.height)))
            root.pointerStrength = 1
        }
        onHoveredChanged: if (!hovered) root.pointerStrength = 0
    }

    Timer {
        interval: root.frameInterval
        repeat: true
        running: root.shouldAnimate
        onTriggered: {
            const now = Date.now()
            const expected = root.frameInterval
            const elapsed = root.lastFrameAt > 0 ? Math.max(0, now - root.lastFrameAt) : expected
            root.lastFrameAt = now

            // Adapt after repeated stalls. Recover when at least 36 of the last
            // 48 samples fit the budget, tolerating occasional scheduler jitter.
            root.qualityWindowSamples += 1
            if (elapsed > expected * 4) {
                // One long pause can be a resize or app switch; repeated long
                // pauses count as severe pressure without overreacting once.
                root.overloadSamples = Math.min(3, root.overloadSamples + 2)
            } else if (elapsed > expected * 1.55) {
                root.overloadSamples += 1
            } else {
                root.overloadSamples = 0
            }
            if (elapsed < expected * 1.38)
                root.stableSamples += 1

            if (root.overloadSamples >= 3) {
                if (root.loadPressure < 2) {
                    root.loadPressure += 1
                    root.qualityWindowSamples = 0
                    root.stableSamples = 0
                    root.recoveryWindows = 0
                }
                root.overloadSamples = 0
            } else if (root.qualityWindowSamples >= 48) {
                if (root.stableSamples >= 36 && root.loadPressure > 0) {
                    if (root.loadPressure > 1) {
                        root.loadPressure -= 1
                        root.recoveryWindows = 0
                    } else {
                        root.recoveryWindows += 1
                        if (root.recoveryWindows >= 2) {
                            root.loadPressure = 0
                            root.recoveryWindows = 0
                        }
                    }
                } else {
                    root.recoveryWindows = 0
                }
                root.qualityWindowSamples = 0
                root.stableSamples = 0
            }

            root.phase = (root.phase + Math.min(elapsed, 250) / 1000
                * Number(root.setting("speed", 100)) / 100) % 4096
        }
    }

    Connections {
        target: root
        function onSceneGeometryRevisionChanged() { root.requestGpuMaskPaint() }
        function onVisualSettingsChanged() {
            canvasField.requestPaint()
            root.requestGpuMaskPaint()
            root.resetAdaptiveSampler()
        }
        function onEnergyLevelChanged() {
            const increase = root.energyLevel - root.previousEnergyLevel
            if (increase > 0.01)
                root.memoryGlow = Math.min(1, root.memoryGlow + increase)
            root.previousEnergyLevel = root.energyLevel
            canvasField.requestPaint()
        }
        function onEnergyColorChanged() { canvasField.requestPaint() }
        function onSecondaryEnergyColorChanged() { canvasField.requestPaint() }
        function onTertiaryEnergyColorChanged() { canvasField.requestPaint() }
        function onStateColorChanged() { canvasField.requestPaint() }
        function onThemeNameChanged() { canvasField.requestPaint() }
        function onPointerStrengthChanged() { canvasField.requestPaint() }
        function onPhaseChanged() {
            if (!root.useGpuField)
                canvasField.requestPaint()
        }
    }

    Connections {
        target: gpuField
        function onStatusChanged() { canvasField.requestPaint() }
    }

    onMotionEnabledChanged: {
        if (!motionEnabled)
            phase = 0
        if (!motionEnabled) {
            pointerStrength = 0
            loadPressure = 0
            recoveryWindows = 0
        }
        resetAdaptiveSampler()
    }
    onEffectiveMotionEnabledChanged: {
        if (!effectiveMotionEnabled) {
            phase = 0
            pointerStrength = 0
            interactions = []
        }
    }
    onActiveChanged: {
        resetAdaptiveSampler()
        if (!active)
            pointerStrength = 0
    }
    onVisibleChanged: resetAdaptiveSampler()
    onWindowActiveChanged: resetAdaptiveSampler()
    onWidthChanged: resetAdaptiveSampler()
    onHeightChanged: resetAdaptiveSampler()
}
