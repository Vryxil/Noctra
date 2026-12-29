#include "cursor.hpp"
#include <QImage>
#include <QPainter>
#include <QPainterPath>
#include <QPainterPathStroker>
#include <algorithm>
#include <atomic>
#include <cmath>
#include <stdexcept>
#include <thread>
#include <vector>

// Everything is drawn on a sheet of 32 units, which is one pixel each at the
// usual size of 24. One light, from the upper left: the body is clear there and
// falls into the accent. A dark rim keeps it readable over anything.
namespace noctra::cursor {
namespace {

constexpr double Sheet = 32, Rim = 1.15, Pen = 2.5;
constexpr int Sizes[] = {24, 32, 48, 64, 72, 96};
constexpr int Frames = 20, Delay = 50;
const char *Version = "2";                            // goes up when the drawing changes

struct Tones { QColor ink, rim, accent, accentInk, crit, critInk; };
struct Layer { QPainterPath path; QBrush fill; bool rim = true; };
struct Shape { QPointF hot; QVector<Layer> layers; QVector<Layer> turns = {}; };     // turns: the one thing that moves, frame by frame

QPainterPath rounded(const QVector<QPointF> &p, const QVector<double> &r) {
    QPainterPath out;
    const int n = p.size();
    for (int i = 0; i < n; ++i) {
        const QPointF a = p[(i + n - 1) % n] - p[i], b = p[(i + 1) % n] - p[i];
        const QPointF in = p[i] + a * (r[i] / std::hypot(a.x(), a.y())), to = p[i] + b * (r[i] / std::hypot(b.x(), b.y()));
        if (i) out.lineTo(in); else out.moveTo(in);
        out.quadTo(p[i], to);
    }
    out.closeSubpath();
    return out;
}

QPainterPath stroke(const QPainterPath &p, double w) {
    QPainterPathStroker s;
    s.setCapStyle(Qt::RoundCap); s.setJoinStyle(Qt::RoundJoin); s.setCurveThreshold(0.01);
    // Worked out large: at a few units across, curves would come out as polygons.
    s.setWidth(w * 16);
    return QTransform::fromScale(1 / 16.0, 1 / 16.0).map(s.createStroke(QTransform::fromScale(16, 16).map(p)).simplified());
}
QPainterPath poly(std::initializer_list<QPointF> l) {
    QPainterPath p;
    for (const QPointF &q : l) if (p.elementCount()) p.lineTo(q); else p.moveTo(q);
    return p;
}
QPainterPath line(double x1, double y1, double x2, double y2, double w) { return stroke(poly({{x1, y1}, {x2, y2}}), w); }
QPainterPath disc(QPointF c, double r) { QPainterPath p; p.addEllipse(c, r, r); return p; }
QPainterPath turned(const QPainterPath &p, double deg) {
    return QTransform().translate(16, 16).rotate(deg).translate(-16, -16).map(p);
}

QBrush lit(const Tones &t, QPointF from = {7, 5}, QPointF to = {23, 27}) {
    QLinearGradient g(from, to);
    g.setColorAt(0, t.ink); g.setColorAt(0.3, t.ink); g.setColorAt(1, t.accent);
    return g;
}

Layer arrow(const Tones &t) {
    return {rounded({{5, 4}, {21.6, 12.6}, {13.6, 15.1}, {10.2, 22.8}}, {1.1, 1.7, 1.5, 1.7}), lit(t, {5, 4}, {16.5, 19}), true};
}

// Two heads on one stem, lying down; `gap` opens it around a bar.
QPainterPath stretch(double gap = 0) {
    QPainterPath p;
    for (int s : {-1, 1}) {
        p.moveTo(16 + s * gap, 16); p.lineTo(16 + s * 9.5, 16);
        p.moveTo(16 + s * 5.9, 12.4); p.lineTo(16 + s * 9.5, 16); p.lineTo(16 + s * 5.9, 19.6);
    }
    return p;
}

QPainterPath finger(double x, double top, double bottom) { return line(x, top, x, bottom, 3.7); }

Shape hand(const Tones &t, const double (&tops)[4], const QPainterPath &thumb, QPointF hot) {
    const double x[] = {12, 15.5, 19, 22.4};
    QPainterPath palm, folds;
    palm.addRoundedRect(QRectF(10.15, 16, 14.1, 11), 5, 5);
    palm = palm.united(thumb);
    for (int i = 0; i < 4; ++i) palm = palm.united(finger(x[i], tops[i], 20));
    for (int i = 0; i < 3; ++i) folds.addPath(line(x[i] + 1.75, std::max(tops[i], tops[i + 1]) + 1, x[i] + 1.75, 18.4, 0.9));
    QColor soft = t.rim; soft.setAlphaF(0.55);
    return {hot, {{palm.simplified(), lit(t, {9, 6}, {22, 28}), true}, {folds, soft, false}}};
}

const QPointF Mark(23, 23);                            // where an arrow carries what it is about to do
void badge(Shape &s, const QPainterPath &glyph, const QColor &back, const QColor &ink) {
    s.layers << Layer{disc(Mark, 5), back, true} << Layer{glyph, ink, false};
}

void spinner(Shape &s, const Tones &t, QPointF c, double r, double w) {
    QPainterPath ring;
    const QRectF box(c.x() - r, c.y() - r, 2 * r, 2 * r);
    ring.addEllipse(box);
    QColor track = t.ink; track.setAlphaF(0.3);
    s.layers << Layer{stroke(ring, w + 2 * Rim), t.rim, false} << Layer{stroke(ring, w), track, false};
    for (int f = 0; f < Frames; ++f) {
        QPainterPath arc;
        const double at = 90 - 360.0 * f / Frames;
        arc.arcMoveTo(box, at); arc.arcTo(box, at, -105);
        s.turns << Layer{stroke(arc, w), t.accent, false};
    }
}

Shape draw(const QString &name, const Tones &t) {
    auto pen = [&](const QPainterPath &p, double w = Pen) { return Shape{{16, 16}, {{stroke(p, w), lit(t), true}}}; };
    if (name == "pointer") return hand(t, {6.2, 13.2, 13.9, 15}, line(12, 22, 7.8, 17.6, 3.7), {12, 4.8});
    if (name == "grab") return hand(t, {8.6, 6.4, 7.2, 9.8}, line(12, 22, 7.2, 17, 3.7), {16, 16});
    if (name == "grabbing") return hand(t, {14, 13.2, 13.6, 14.6}, line(12, 21.5, 9.2, 18.6, 3.7), {16, 16});
    if (name == "text" || name == "vertical-text") {
        QPainterPath p = poly({{16, 8.6}, {16, 23.4}});
        for (int s : {-1, 1}) for (int e : {-1, 1}) { p.moveTo(16, 16 + e * 7.4); p.quadTo(16, 16 + e * 9.4, 16 + s * 3, 16 + e * 9.4); }
        return pen(name == "text" ? p : turned(p, 90), 1.9);
    }
    if (name == "crosshair") {
        QPainterPath p;
        for (int a = 0; a < 4; ++a) p.addPath(turned(poly({{16, 5.5}, {16, 11.5}}), a * 90));
        Shape s = pen(p, 1.9);
        s.layers << Layer{disc({16, 16}, 1.4), t.accent, true};
        return s;
    }
    if (name == "cell") { QPainterPath p = poly({{16, 9}, {16, 23}}); p.addPath(turned(p, 90)); return pen(p, 3.6); }
    if (name == "ew-resize") return pen(stretch());
    if (name == "ns-resize") return pen(turned(stretch(), 90));
    if (name == "nwse-resize") return pen(turned(stretch(), 45));
    if (name == "nesw-resize") return pen(turned(stretch(), -45));
    if (name == "col-resize" || name == "row-resize") {
        QPainterPath p = stretch(4.4);
        p.addPath(poly({{16, 8}, {16, 24}}));
        return pen(name == "col-resize" ? p : turned(p, 90));
    }
    if (name == "move") { QPainterPath p = stretch(); p.addPath(turned(p, 90)); return pen(p); }
    if (name == "zoom-in" || name == "zoom-out") {
        QPainterPath p, g = poly({{11.4, 14}, {16.6, 14}});
        p.addEllipse(QPointF(14, 14), 7, 7); p.moveTo(19.2, 19.2); p.lineTo(24.4, 24.4);
        if (name == "zoom-in") g.addPath(poly({{14, 11.4}, {14, 16.6}}));
        Shape s = pen(p);
        s.hot = {14, 14};
        s.layers.prepend({disc({14, 14}, 7), QColor(t.rim.red(), t.rim.green(), t.rim.blue(), 110), false});
        s.layers << Layer{stroke(g, 1.9), t.ink, false};
        return s;
    }
    if (name == "not-allowed") {
        QPainterPath p;
        p.addEllipse(QPointF(16, 16), 8, 8); p.addPath(poly({{10.4, 10.4}, {21.6, 21.6}}));
        return {{16, 16}, {{stroke(p, 3), t.crit, true}}};
    }
    if (name == "wait") { Shape s{{16, 16}, {}}; spinner(s, t, {16, 16}, 8, 3.2); return s; }

    Shape s{{5, 4}, {arrow(t)}};
    const double x = Mark.x(), y = Mark.y();
    if (name == "progress") spinner(s, t, Mark, 4.2, 2);
    else if (name == "copy") badge(s, stroke([&] { QPainterPath p = poly({{x - 2.4, y}, {x + 2.4, y}}); p.addPath(poly({{x, y - 2.4}, {x, y + 2.4}})); return p; }(), 1.5), t.accent, t.accentInk);
    else if (name == "alias") badge(s, stroke([&] { QPainterPath p = poly({{x - 2, y + 2}, {x + 2, y - 2}}); p.addPath(poly({{x - 1.1, y - 2}, {x + 2, y - 2}, {x + 2, y + 1.1}})); return p; }(), 1.4), t.accent, t.accentInk);
    else if (name == "context-menu") badge(s, stroke([&] { QPainterPath p; for (int i : {-1, 0, 1}) p.addPath(poly({{x - 2.1, y + i * 2.1}, {x + 2.1, y + i * 2.1}})); return p; }(), 1.1), t.accent, t.accentInk);
    else if (name == "no-drop") badge(s, line(x - 2.4, y, x + 2.4, y, 1.7), t.crit, t.critInk);
    else if (name == "help") {
        QPainterPath p;
        p.moveTo(x - 1.7, y - 1.4); p.cubicTo(x - 1.7, y - 3.5, x + 1.8, y - 3.5, x + 1.8, y - 1.3); p.cubicTo(x + 1.8, y - 0.1, x, y - 0.1, x, y + 1);
        badge(s, stroke(p, 1.3).united(disc({x, y + 2.9}, 0.85)), t.accent, t.accentInk);
    }
    return s;
}

void lay(QPainter &p, const Layer &l, const Tones &t) {
    if (l.rim) p.strokePath(l.path, QPen(t.rim, 2 * Rim, Qt::SolidLine, Qt::RoundCap, Qt::RoundJoin));
    p.fillPath(l.path, l.fill);
}

QImage paint(const Shape &s, const Tones &t, int px) {
    const double k = px / Sheet;
    QImage body(px, px, QImage::Format_ARGB32_Premultiplied);
    body.fill(Qt::transparent);
    {
        QPainter p(&body);
        p.setRenderHint(QPainter::Antialiasing);
        p.scale(k, k);
        for (const Layer &l : s.layers) lay(p, l, t);
    }
    // A soft shadow straight below: three passes of a box over the silhouette,
    // each a running sum, so its cost does not grow with its reach.
    std::vector<float> a(px * px), b(px * px);
    for (int y = 0; y < px; ++y) for (int x = 0; x < px; ++x) a[y * px + x] = qAlpha(reinterpret_cast<const QRgb *>(body.constScanLine(y))[x]);
    const int r = std::max(1, qRound(k));
    const float part = 1.0f / (2 * r + 1);
    std::vector<float> sum(px);
    for (int pass = 0; pass < 3; ++pass) {
        for (int y = 0; y < px; ++y) {
            const float *in = &a[y * px];
            float v = 0, *out = &b[y * px];
            for (int x = 0; x < r; ++x) v += in[x];
            for (int x = 0; x < px; ++x) { if (x + r < px) v += in[x + r]; if (x > r) v -= in[x - r - 1]; out[x] = v * part; }
        }
        std::fill(sum.begin(), sum.end(), 0.0f);
        for (int y = 0; y < r; ++y) for (int x = 0; x < px; ++x) sum[x] += b[y * px + x];
        for (int y = 0; y < px; ++y) {
            if (y + r < px) for (int x = 0; x < px; ++x) sum[x] += b[(y + r) * px + x];
            if (y > r) for (int x = 0; x < px; ++x) sum[x] -= b[(y - r - 1) * px + x];
            for (int x = 0; x < px; ++x) a[y * px + x] = sum[x] * part;
        }
    }
    QImage out(px, px, QImage::Format_ARGB32_Premultiplied);
    const int drop = qRound(1.3 * k);
    for (int y = 0; y < px; ++y) for (int x = 0; x < px; ++x)
        reinterpret_cast<QRgb *>(out.scanLine(y))[x] = qRgba(0, 0, 0, y >= drop ? std::max(0, int(a[(y - drop) * px + x] * 0.38f + 0.001f)) : 0);
    QPainter p(&out);
    p.drawImage(0, 0, body);
    return out;
}

// Only the part with something in it is kept: less to read, to hold and to move.
// Sides stay whole multiples of the scales a size is used at, as Wayland demands.
QRect trim(const QImage &img, int size) {
    int x1 = img.width(), y1 = img.height(), x2 = -1, y2 = -1;
    for (int y = 0; y < img.height(); ++y) {
        const QRgb *l = reinterpret_cast<const QRgb *>(img.constScanLine(y));
        for (int x = 0; x < img.width(); ++x) if (qAlpha(l[x])) { x1 = std::min(x1, x); x2 = std::max(x2, x); y1 = std::min(y1, y); y2 = std::max(y2, y); }
    }
    const int m = size == 96 ? 12 : size == 72 ? 3 : size >= 48 ? 2 : 1;
    x1 -= x1 % m; y1 -= y1 % m;
    return {x1, y1, (x2 - x1 + m) / m * m, (y2 - y1 + m) / m * m};
}

QByteArray encode(const QString &name, const Tones &t) {
    const Shape s = draw(name, t);
    const int frames = std::max<int>(1, s.turns.size());
    QByteArray toc, chunks;
    auto put = [](QByteArray &to, std::initializer_list<quint32> l) { for (quint32 v : l) { v = qToLittleEndian(v); to.append(reinterpret_cast<const char *>(&v), 4); } };
    const quint32 count = std::size(Sizes) * frames, start = 16 + 12 * count;
    for (const int size : Sizes) {
        const int px = qRound(size * Sheet / 24);
        const QImage still = paint(s, t, px);
        const QRect box = trim(still, size);           // what turns does so inside its own ring
        for (int f = 0; f < frames; ++f) {
            QImage img = still.copy(box);              // beyond the sheet it is clear
            if (!s.turns.isEmpty()) {
                QPainter p(&img);
                p.setRenderHint(QPainter::Antialiasing);
                p.translate(-box.topLeft());
                p.scale(px / Sheet, px / Sheet);
                lay(p, s.turns[f], t);
            }
            put(toc, {0xfffd0002u, quint32(size), quint32(start + chunks.size())});
            put(chunks, {36, 0xfffd0002u, quint32(size), 1, quint32(box.width()), quint32(box.height()),
                         quint32(int(s.hot.x() * px / Sheet) - box.x()), quint32(int(s.hot.y() * px / Sheet) - box.y()), quint32(frames > 1 ? Delay : 0)});
            const qsizetype at = chunks.size();
            chunks.resize(at + 4 * box.width() * box.height());
            for (int y = 0; y < box.height(); ++y) qToLittleEndian<quint32>(img.constScanLine(y), box.width(), chunks.data() + at + 4 * y * box.width());
        }
    }
    QByteArray head("Xcur");
    put(head, {16, 0x10000, count});
    return head + toc + chunks;
}

// The names of CSS, and behind each the ones older programs still ask for.
const QVector<QPair<const char *, const char *>> Names = {
    {"default", "left_ptr arrow top_left_arrow left-arrow X_cursor x-cursor center_ptr right_ptr draft_large draft_small"},
    {"pointer", "hand hand1 hand2 pointing_hand 9d800788f1b08800ae810202380a0822 e29285e634086352946a0e7090d73106"},
    {"text", "xterm ibeam"}, {"vertical-text", ""},
    {"wait", "watch"}, {"progress", "left_ptr_watch half-busy 00000000000000020006000e7e9ffc3f 08e8e1c95fe2fc01f976f1e063a24ccd 3ecb610c1bf2410f44200f48c40d3599"},
    {"help", "question_arrow whats_this left_ptr_help 5c6cd98b3f3ebcb1f9c7f1c204630408 d9ce0ab605698f320427677b458ad60b"},
    {"context-menu", ""}, {"crosshair", "cross cross_reverse diamond_cross tcross color-picker pencil target"}, {"cell", "plus"},
    {"copy", "dnd-copy 1081e37283d90000800003c07f3ef6bf 6407b0e94181790501fd1e167b474872 b66166c04f8c3109214a4fbd64a50fc8"},
    {"alias", "dnd-link link 3085a0e285430894940527032f8b26df 640fb0e74195791501fd1ed57b41487f a2a266d0498c3104214a47bd64ab0fc8"},
    {"no-drop", "dnd-no-drop dnd-none"}, {"not-allowed", "crossed_circle forbidden circle pirate 03b6e0fcb3499374a867c041f52298f0"},
    {"grab", "openhand hand-open"}, {"grabbing", "closedhand dnd-move dnd-ask fcf21c00b30f7e3f83fe0dfd12e71cff"},
    {"move", "all-scroll fleur size_all all-resize 4498f0e0c1937ffe01fd06f973665830 9081237383d90e509aa00f00170e968f"},
    {"ew-resize", "e-resize w-resize left_side right_side sb_h_double_arrow h_double_arrow size_hor size-hor left-side 028006030e0e7ebffc7f7070c0600140"},
    {"ns-resize", "n-resize s-resize top_side bottom_side sb_v_double_arrow v_double_arrow double_arrow size_ver size-ver sb_up_arrow sb_down_arrow 00008160000006810000408080010102"},
    {"nwse-resize", "nw-resize se-resize top_left_corner bottom_right_corner bd_double_arrow size_fdiag size-fdiag ul_angle lr_angle c7088f0f3e6c8088236ef8e1e3e70000"},
    {"nesw-resize", "ne-resize sw-resize top_right_corner bottom_left_corner fd_double_arrow size_bdiag size-bdiag ur_angle ll_angle fcf1c3c7cd4491d801f1e1c78f100000"},
    {"col-resize", "split_h 14fef782d02440884392942c11205230"}, {"row-resize", "split_v 2870a09082c103050810ffdffffe0204"},
    {"zoom-in", "zoom_in"}, {"zoom-out", "zoom_out"}};

} // namespace

QString write(const QString &dest, const QJsonObject &k) {
    auto c = [&](const char *n) { return QColor(k[n].toString()); };
    // The rim is whatever lies furthest from the ink: the void by night, the clearest sheet by day.
    const bool dark = c("ink").lightnessF() > 0.5;
    const Tones t{c("ink"), c(dark ? "void" : "overlay"), c("accent"), c("accentInk"), c("crit"), c(dark ? "void" : "overlay")};
    QStringList l{Version};
    for (const QColor &x : {t.ink, t.rim, t.accent, t.accentInk, t.crit}) l << x.name();
    const QString mark = l.join(' ');
    QFile was(dest + "/tones");
    if (was.open(QIODevice::ReadOnly) && QString::fromUtf8(was.readAll()) == mark) return mark;

    auto keep = [](const QString &path, const QByteArray &data) { if (!writeFile(path, data)) throw std::runtime_error("escritura fallida"); };
    QFile::remove(dest + "/tones");                    // half a theme must not pass for a whole one
    std::atomic<int> next = 0;
    std::atomic<bool> good = true;
    auto work = [&] { for (int i; (i = next++) < Names.size();) if (!writeFile(dest + "/cursors/" + Names[i].first, encode(Names[i].first, t))) good = false; };
    {
        std::vector<std::jthread> hands;
        for (int i = std::clamp<int>(std::thread::hardware_concurrency() / 2, 1, 4); --i > 0;) hands.emplace_back(work);
        work();
    }
    if (!good) throw std::runtime_error("escritura fallida");
    for (const auto &[name, more] : Names) {
        for (const QString &n : QString(more).split(' ', Qt::SkipEmptyParts)) {
            const QString link = dest + "/cursors/" + n;
            if (QFile(link).symLinkTarget().isEmpty()) QFile::link(name, link);
        }
    }
    // One shape alone, under another name: how Hyprland is made to read the rest again.
    QDir().mkpath(dest + "/swap/cursors");
    if (QFile(dest + "/swap/cursors/left_ptr").symLinkTarget().isEmpty()) QFile::link("../../cursors/default", dest + "/swap/cursors/left_ptr");
    // Nothing to inherit: Hyprland would take the shapes of whichever folder sorts first.
    keep(dest + "/index.theme", "[Icon Theme]\nName=NOCTRA\nComment=Pointer drawn from the wallpaper\n");
    keep(dest + "/tones", mark.toUtf8());
    return mark;
}

} // namespace noctra::cursor
