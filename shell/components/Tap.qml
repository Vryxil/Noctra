import QtQuick
import qs.design

// Pointer behaviour shared by everything pressable.
MouseArea {
    hoverEnabled: true
    cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
    acceptedButtons: Qt.LeftButton
}
