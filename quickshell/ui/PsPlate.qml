import QtQuick

// Translucent panel surface (nixos-update-glass plate): layer1→layer2
// gradient, 22px radius, primary hairline. Opaque when blur is off.
Rectangle {
    radius: Ps.radiusPlate
    clip: true
    gradient: Gradient {
        GradientStop { position: 0; color: Qt.alpha(Ps.layer1, Ps.blur ? 0.72 : 1) }
        GradientStop { position: 1; color: Qt.alpha(Ps.layer2, Ps.blur ? 0.88 : 1) }
    }
    border.color: Qt.alpha(Ps.primary, 0.48)
    border.width: 1
}
