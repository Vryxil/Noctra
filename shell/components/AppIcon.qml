import QtQuick
import Quickshell
import qs.design

Item {
    id: i
    property var entry
    property string name: entry?.icon ?? ""
    property real size: 32 * Theme.k
    readonly property string path: !name ? "" : name.startsWith("/") || name.startsWith("file:") || name.startsWith("image:") ? name : Quickshell.iconPath(name, true)
    implicitWidth: size; implicitHeight: size
    Image { anchors.fill: parent; source: i.path; sourceSize: Qt.size(Math.ceil(i.size * 2), Math.ceil(i.size * 2)); asynchronous: true; smooth: true; mipmap: true; visible: status === Image.Ready }
    Rectangle { anchors.fill: parent; radius: width * 0.28; color: Theme.washHover; visible: i.path === ""
        Txt { anchors.centerIn: parent; text: (i.entry?.name ?? "?")[0].toUpperCase(); size: i.size * 0.5; weight: 600; tone: 1 } }
}
