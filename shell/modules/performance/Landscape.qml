import QtQuick
import QtQuick3D
import QtQuick3D.Helpers
import qs.core
import qs.design
import qs.services

// Every core, over time, as one lit surface. Across: the last minute. In
// depth: the cores. Height: how busy each one was.
Item {
    id: l
    readonly property int span: 56
    readonly property int sub: 3                       // rows drawn per core, eased between neighbours
    property var rows: []                              // [sample][core], oldest first
    function _take() {
        const c = Perf.now.cpu.cores
        if (!c.length) return
        // More than 24 threads become unreadable: neighbours share a row.
        const g = Math.ceil(c.length / 24), v = []
        for (let i = 0; i < c.length; i += g) { let s = 0, n = 0; for (let j = i; j < Math.min(c.length, i + g); j++) { s += c[j]; n++ } v.push(s / n) }
        if (rows.length && rows[0].length !== v.length) rows = []
        rows = [...rows, v].slice(-span)
        _build()
        if (Theme.deep && !Motion.still) glide.restart()
    }
    readonly property int shown: Math.max(14, rows.length)
    function _build() {
        const n = rows[0].length, S = shown, tsub = Math.max(2, Math.ceil(110 / S)), R = (n - 1) * sub + 1 + 2 * sub, C = (S - 1) * tsub + 1, W = 1700, D = 660, H = 250
        const ease = t => t * t * (3 - 2 * t), none = rows[0].map(() => 0), miss = S - rows.length
        const h = (c, r) => {
            const q = c / tsub, s0 = Math.floor(q), s1 = Math.min(S - 1, s0 + 1), u = ease(q - s0)
            const f = r / sub - 1, a = Math.max(0, Math.min(n - 1, Math.floor(f))), b = Math.max(0, Math.min(n - 1, a + 1)), e = ease(Math.max(0, Math.min(1, f - a)))
            const A = rows[s0 - miss] ?? none, B = rows[s1 - miss] ?? none          // not measured yet: flat
            const edge = f < 0 ? 1 + f : f > n - 1 ? n - f : 1
            return ((A[a] * (1 - e) + A[b] * e) * (1 - u) + (B[a] * (1 - e) + B[b] * e) * u) * ease(Math.max(0, edge))
        }
        const P = [], N = [], K = [], I = [], z = []
        for (let c = 0; c < C; c++) for (let r = 0; r < R; r++) z.push(h(c, r))
        const lo = Theme.dark ? Theme.mix(Theme.surface, Theme.accentDeep, 0.7) : Theme.mix(Theme.accent, Theme.overlay, 0.68), hi = Theme.accent, dx = W / (C - 1), dz = D / (R - 1)
        for (let c = 0; c < C; c++) for (let r = 0; r < R; r++) {
            const v = z[c * R + r], l0 = z[Math.max(0, c - 1) * R + r], l1 = z[Math.min(C - 1, c + 1) * R + r], r0 = z[c * R + Math.max(0, r - 1)], r1 = z[c * R + Math.min(R - 1, r + 1)]
            P.push(Qt.vector3d(c * dx - W / 2, v * H, r * dz - D / 2))
            N.push(Qt.vector3d((l0 - l1) * H / (2 * dx), 1, (r0 - r1) * H / (2 * dz)).normalized())
            const e = Math.pow(v, 0.9), a = ease(Math.min(1, c / (C * 0.34))) * Math.min(1, r / sub) * Math.min(1, (R - 1 - r) / sub)
            K.push(Qt.vector4d(lo.r + (hi.r - lo.r) * e, lo.g + (hi.g - lo.g) * e, lo.b + (hi.b - lo.b) * e, a))
            if (c < C - 1 && r < R - 1) { const i = c * R + r; I.push(i, i + 1, i + R, i + 1, i + R + 1, i + R) }
        }
        mesh.positions = P; mesh.normals = N; mesh.colors = K; mesh.indexes = I
    }
    Component.onCompleted: _take()
    Connections { target: Perf; function onSampled() { l._take() } }
    View3D {
        anchors.fill: parent
        environment: SceneEnvironment { backgroundMode: SceneEnvironment.Transparent; antialiasingMode: SceneEnvironment.MSAA; antialiasingQuality: SceneEnvironment.High }
        PerspectiveCamera { position: Qt.vector3d(40 + Shell.pointer.x * 24, 560 - Shell.pointer.y * 14, 860); eulerRotation: Qt.vector3d(-31, 2, 0); fieldOfView: 40 }
        DirectionalLight { eulerRotation: Qt.vector3d(-28 - 34 * (1 - Theme.light.y), (0.5 - Theme.light.x) * 150, 0); brightness: Theme.dark ? 1.15 : 0.85; color: Theme.dark ? Theme.mix(Theme.ink, Theme.accentSoft, 0.4) : Qt.rgba(1, 1, 1, 1) }
        DirectionalLight { eulerRotation: Qt.vector3d(-70, 160, 0); brightness: Theme.dark ? 0.35 : 0.3; color: Theme.dark ? Theme.second : Qt.rgba(1, 1, 1, 1) }
        Node {
            id: strip
            NumberAnimation { id: glide; target: strip; property: "x"; from: rowsFull ? 1700 / (l.span - 1) : 0; readonly property bool rowsFull: l.rows.length >= l.span; to: 0; duration: Config.perf.interval }
            Model {
                geometry: ProceduralMesh { id: mesh }
                materials: PrincipledMaterial { baseColor: "white"; vertexColorsEnabled: true; roughness: 0.62; metalness: 0; alphaMode: PrincipledMaterial.Blend; cullMode: Material.NoCulling; depthDrawMode: Material.AlwaysDepthDraw }
            }
        }
    }
}
