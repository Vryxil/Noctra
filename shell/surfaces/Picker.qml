import QtQuick
import QtQuick.Dialogs
import qs.core
import qs.services

// File choosing happens on the desktop, not on the stage: the module steps
// aside and comes back with the result.
Item {
    property string back: ""
    Connections {
        target: Shell
        function onPick(kind) { back = Shell.active; Shell.close(); kind === "folder" ? dir.open() : img.open() }
    }
    FileDialog {
        id: img
        title: "Añadir fondos a NOCTRA"; fileMode: FileDialog.OpenFiles
        nameFilters: ["Imágenes (*.jpg *.jpeg *.png *.webp *.avif *.jxl *.bmp *.tiff)"]
        onAccepted: { Walls.importFiles(selectedFiles.map(f => decodeURIComponent(String(f).replace("file://", "")))); Shell.open(back || "wallpapers") }
        onRejected: if (back) Shell.open(back)
    }
    FolderDialog {
        id: dir
        title: "Carpeta de fondos"
        onAccepted: { const p = Paths.pretty(decodeURIComponent(String(selectedFolder).replace("file://", ""))); if (!Config.wallpaper.dirs.includes(p)) Config.wallpaper.dirs = [...Config.wallpaper.dirs, p]; Shell.open(back || "wallpapers", { page: "fondos" }) }
        onRejected: if (back) Shell.open(back, { page: "fondos" })
    }
}
