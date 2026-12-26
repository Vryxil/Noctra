import QtQuick
import qs.design

// Text with three tones: 0 primary, 1 secondary, 2 quiet.
Text {
    property int size: Type.body
    property int weight: size >= Type.title ? 560 : 440
    property int tone: 0
    color: tone === 0 ? Theme.ink : tone === 1 ? Theme.inkSoft : Theme.inkMute
    font.family: size >= Type.title ? Type.display : Type.text
    font.pixelSize: size
    font.weight: weight
    font.letterSpacing: size >= Type.head ? -size * 0.028 : size >= Type.title ? -size * 0.014 : 0
    renderType: size >= 60 ? Text.CurveRendering : Text.QtRendering
    textFormat: Text.PlainText
    elide: Text.ElideRight
    verticalAlignment: Text.AlignVCenter
}
