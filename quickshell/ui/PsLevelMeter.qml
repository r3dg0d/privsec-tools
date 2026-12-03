import QtQuick

// Audio level meter. `level` and `peak` are dBFS (e.g. -60..0). Zones turn
// warning above `warnDb` and error above `clipDb`. `active: false` dims it
// (no signal / device unavailable) instead of showing a fake level.
Item {
    id: meter
    property real level: -90
    property real peak: -90
    property real floorDb: -60
    property real warnDb: -12
    property real clipDb: -3
    property bool active: true
    property string label: "Level"
    property bool vertical: false
    implicitWidth: vertical ? 8 : 160
    implicitHeight: vertical ? 120 : 8
    Accessible.role: Accessible.Indicator
    Accessible.name: label + (active ? ": " + Math.round(level) + " dB" : ": inactive")
    function frac(db) { return Math.max(0, Math.min(1, (db - floorDb) / -floorDb)) }
    readonly property color tone: level >= clipDb ? Ps.error : level >= warnDb ? Ps.warning : Ps.success
    Rectangle {
        anchors.fill: parent
        radius: Math.min(width, height) / 2
        color: Qt.alpha(Ps.ink, 0.08)
        opacity: meter.active ? 1 : 0.4
        Rectangle {
            radius: parent.radius
            color: meter.tone
            visible: meter.active
            width: meter.vertical ? parent.width : parent.width * meter.frac(meter.level)
            height: meter.vertical ? parent.height * meter.frac(meter.level) : parent.height
            anchors.bottom: meter.vertical ? parent.bottom : undefined
            Behavior on width { NumberAnimation { duration: 60 } }
            Behavior on height { NumberAnimation { duration: 60 } }
        }
        Rectangle {
            visible: meter.active && meter.peak > meter.floorDb
            color: meter.peak >= meter.clipDb ? Ps.error : Ps.ink
            width: meter.vertical ? parent.width : 2
            height: meter.vertical ? 2 : parent.height
            x: meter.vertical ? 0 : (parent.width - 2) * meter.frac(meter.peak)
            y: meter.vertical ? (parent.height - 2) * (1 - meter.frac(meter.peak)) : 0
        }
    }
}
