import QtQuick

// Waveform from an array of peak magnitudes in 0..1 (newest last). Redraws
// only when `samples` changes, never per frame.
Canvas {
    id: wave
    property var samples: []
    property color tone: Ps.primary
    property bool mirrored: true
    implicitWidth: 240
    implicitHeight: 56
    renderStrategy: Canvas.Cooperative
    Accessible.role: Accessible.Graphic
    Accessible.name: "Waveform"
    onSamplesChanged: requestPaint()
    onToneChanged: requestPaint()
    onWidthChanged: requestPaint()
    onPaint: {
        const ctx = getContext("2d")
        ctx.reset()
        const n = samples ? samples.length : 0
        if (!n) return
        const mid = mirrored ? height / 2 : height
        const step = width / n
        ctx.fillStyle = tone
        for (let i = 0; i < n; i++) {
            const v = Math.max(0, Math.min(1, Number(samples[i]) || 0))
            const h = Math.max(1, v * (mirrored ? height / 2 : height))
            ctx.fillRect(i * step, mirrored ? mid - h : mid - h, Math.max(1, step - 1), mirrored ? h * 2 : h)
        }
    }
}
