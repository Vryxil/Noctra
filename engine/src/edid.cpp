#include "edid.hpp"
#include <QDir>
#include <QFile>
#include <QJsonObject>

static QJsonObject parse(const QByteArray &d) {
    const auto b = [&](int i) { return i < d.size() ? int(quint8(d[i])) : 0; };
    QJsonObject o;
    const int id = b(8) << 8 | b(9);
    o["maker"] = QString("%1%2%3").arg(QChar('@' + (id >> 10 & 31))).arg(QChar('@' + (id >> 5 & 31))).arg(QChar('@' + (id & 31)));
    if (b(17)) o["year"] = 1990 + b(17);
    o["wcm"] = b(21); o["hcm"] = b(22);
    // Byte 20: digital input, bits 6-4 hold the panel's colour depth when declared.
    static const int depth[8] = {0, 6, 8, 10, 12, 14, 16, 0};
    int bits = b(20) & 0x80 ? depth[b(20) >> 4 & 7] : 0;
    int vmin = 0, vmax = 0;
    for (int i = 54; i + 18 <= 126; i += 18) {
        if (b(i) || b(i + 1)) continue;
        if (b(i + 3) == 0xFC) o["model"] = QString::fromLatin1(d.mid(i + 5, 13)).section('\n', 0, 0).trimmed();
        if (b(i + 3) == 0xFD) { vmin = b(i + 5) + (b(i + 4) & 1 ? 255 : 0); vmax = b(i + 6) + (b(i + 4) & 2 ? 255 : 0); }
    }
    bool vrr = false, hdr = false;
    const bool continuous = b(24) & 1;      // "continuous frequency": the range above is usable
    for (int ext = 128; ext + 128 <= d.size(); ext += 128) {
        if (b(ext) != 0x02) continue;
        const int stop = ext + qBound(4, b(ext + 2), 127);
        for (int i = ext + 4; i < stop;) {
            const int tag = b(i) >> 5, len = b(i) & 31;
            const quint32 oui = b(i + 1) | b(i + 2) << 8 | b(i + 3) << 16;
            if (tag == 3 && oui == 0x00001A) {                    // AMD FreeSync
                vrr = true;
                if (len >= 7 && b(i + 6)) { vmin = b(i + 6); vmax = b(i + 7); }
            } else if (tag == 3 && oui == 0x000C03 && len >= 6) { // HDMI 1.4: deep colour flags
                if (b(i + 6) & 0x20) bits = qMax(bits, 12); else if (b(i + 6) & 0x10) bits = qMax(bits, 10);
            } else if (tag == 3 && oui == 0xC45DD8) {             // HDMI Forum: VRR range and deep colour
                if (len >= 10) { const int lo = b(i + 9) & 63, hi = (b(i + 9) & 192) << 2 | b(i + 10); if (lo) { vrr = true; vmin = lo; if (hi) vmax = hi; } }
                if (len >= 7 && b(i + 7) & 2) bits = qMax(bits, 12); else if (len >= 7 && b(i + 7) & 1) bits = qMax(bits, 10);
            } else if (tag == 7 && b(i + 1) == 6 && len >= 2 && b(i + 2) & 0x0C) hdr = true;
            i += len + 1;
        }
    }
    if (continuous && vmax - vmin >= 20) vrr = true;
    o["bits"] = bits;
    o["vrr"] = vrr;
    if (vrr && vmax > vmin) { o["vmin"] = vmin; o["vmax"] = vmax; }
    o["hdr"] = hdr;
    return o;
}

QJsonArray displayCapabilities() {
    QJsonArray out;
    const QString base = qEnvironmentVariable("NOCTRA_DRM", "/sys/class/drm");
    for (const QString &c : QDir(base).entryList({"card*-*"}, QDir::Dirs)) {
        QFile f(base + "/" + c + "/edid");
        if (!f.open(QIODevice::ReadOnly)) continue;
        const QByteArray d = f.readAll();
        if (d.size() < 128 || !d.startsWith(QByteArray::fromHex("00ffffffffffff00"))) continue;
        QJsonObject o = parse(d);
        o["name"] = c.section('-', 1);
        out.append(o);
    }
    return out;
}
