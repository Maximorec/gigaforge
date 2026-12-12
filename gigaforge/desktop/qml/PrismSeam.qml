import QtQuick

// A small background-only interference ribbon in the rail gutter. Keep the
// gradient and strand geometry on one fixed-size surface; animate only its
// transform and opacity from the existing field phase. No extra frame timer.
Item {
    id: root
    objectName: "prismSeam"
    required property color startInk
    required property color endInk
    required property real phase
    required property real intensity
    enabled: false
    clip: true
    opacity: Math.min(0.82, intensity * (0.86 + 0.13 * Math.cos(phase * 0.53)))
    Accessible.ignored: true

    Canvas {
        id: weave
        objectName: "prismWeave"
        width: 32
        height: 512
        x: root.width * 0.04 * Math.sin(root.phase * 0.35)
        y: root.height * 0.042 * Math.sin(root.phase * 0.21)
        transform: Scale {
            xScale: root.width / weave.width
            yScale: root.height / weave.height
        }
        antialiasing: true
        renderStrategy: Canvas.Cooperative
        onPaint: {
            const ctx = getContext("2d")
            ctx.reset()
            ctx.clearRect(0, 0, width, height)
            const gradient = ctx.createLinearGradient(0, 0, 0, height)
            function stop(position, ink, alpha) {
                gradient.addColorStop(position, Qt.rgba(ink.r, ink.g, ink.b, alpha))
            }
            stop(0, root.startInk, 0)
            stop(0.15, root.startInk, 0.82)
            stop(0.26, root.endInk, 0.60)
            stop(0.46, root.endInk, 0)
            stop(0.56, root.startInk, 0)
            stop(0.71, root.startInk, 0.49)
            stop(0.82, root.endInk, 0.90)
            stop(1, root.endInk, 0)
            ctx.strokeStyle = gradient
            for (let lane = -2; lane <= 2; lane++) {
                ctx.beginPath()
                ctx.moveTo(6 + lane * 2, 0)
                ctx.bezierCurveTo(26 + lane * 3, 37, 22 - lane * 8, 64, 13 + lane, 105)
                ctx.bezierCurveTo(5 + lane * 5, 151, 3 - lane, 193, 13 + lane, 250)
                ctx.bezierCurveTo(25 + lane * 3, 325, 29 - lane * 6, 356, 12 + lane, 411)
                ctx.bezierCurveTo(5 + lane * 3, 439, 3 - lane, 481, 21, 512)
                if (lane === 0) {
                    ctx.lineWidth = 12
                    ctx.globalAlpha = 0.16
                    ctx.stroke()
                }
                ctx.lineWidth = lane === 0 ? 2 : 1.2
                ctx.globalAlpha = lane === 0 ? 1 : 0.52
                ctx.stroke()
            }
        }
        onVisibleChanged: if (visible) requestPaint()
    }

    onStartInkChanged: weave.requestPaint()
    onEndInkChanged: weave.requestPaint()
}
