#include "shot.hpp"
#include <QBuffer>
#include <QImage>
#include <QImageReader>
#include <QImageWriter>
#include <cmath>

namespace noctra::shot {

static void roundOff(QImage &img, double r, double power) {
    if (r < 1) return;
    r = std::min({r, img.width() / 2.0, img.height() / 2.0});
    img = img.convertToFormat(QImage::Format_ARGB32);
    const int n = int(std::ceil(r));
    for (int y = 0; y < n; ++y)
        for (int x = 0; x < n; ++x) {
            const double dx = r - (x + .5), dy = r - (y + .5);
            if (dx <= 0 || dy <= 0) continue;
            const double d = std::pow(std::pow(dx, power) + std::pow(dy, power), 1 / power);
            const double keep = std::clamp(r - d + .5, 0.0, 1.0);
            if (keep >= 1) continue;
            for (const auto [px, py] : {std::pair{x, y}, {img.width() - 1 - x, y}, {x, img.height() - 1 - y}, {img.width() - 1 - x, img.height() - 1 - y}}) {
                QRgb &p = reinterpret_cast<QRgb *>(img.scanLine(py))[px];
                p = qRgba(qRed(p), qGreen(p), qBlue(p), int(std::lround(255 * keep)));
            }
        }
}

Result cut(const QJsonObject &a) {
    QImageReader in(a["frame"].toString());
    QImage frame = in.read();
    if (frame.isNull()) throw std::runtime_error("no se pudo leer la pantalla capturada");
    const QJsonArray area = a["area"].toArray(), stage = a["stage"].toArray();
    const double kx = frame.width() / std::max(1.0, stage[0].toDouble()), ky = frame.height() / std::max(1.0, stage[1].toDouble());
    const int x0 = int(std::lround(area[0].toDouble() * kx)), y0 = int(std::lround(area[1].toDouble() * ky));
    const int x1 = int(std::lround((area[0].toDouble() + area[2].toDouble()) * kx)), y1 = int(std::lround((area[1].toDouble() + area[3].toDouble()) * ky));
    const QRect r = QRect(QPoint(x0, y0), QPoint(x1 - 1, y1 - 1)).intersected(frame.rect());
    if (r.width() < 1 || r.height() < 1) throw std::runtime_error("ahí no hay nada que capturar");
    if (r != frame.rect()) frame = frame.copy(r);
    // Only corners that belong to the window: one hanging off the screen was cut straight.
    if (a["whole"].toBool(true)) roundOff(frame, a["radius"].toDouble() * kx, std::max(1.0, a["power"].toDouble(2)));

    Result out;
    out.size = frame.size();
    QBuffer buf(&out.png);
    buf.open(QIODevice::WriteOnly);
    QImageWriter w(&buf, "png");
    w.setQuality(70);                       // light compression: 4K has to be ready while the hand is still on the key
    if (!w.write(frame)) throw std::runtime_error(w.errorString().toStdString());

    const QString dir = a["dir"].toString();
    if (dir.isEmpty()) return out;
    if (!QDir().mkpath(dir)) { out.trouble = "no se pudo crear " + dir; return out; }
    const QString base = dir + "/Captura " + QDateTime::currentDateTime().toString("yyyy-MM-dd HH.mm.ss");
    for (int i = 1; i < 1000; ++i) {
        QFile f(base + (i > 1 ? QString(" (%1)").arg(i) : QString()) + ".png");
        if (!f.open(QIODevice::WriteOnly | QIODevice::NewOnly)) {
            if (f.exists()) continue;
            out.trouble = "no se pudo escribir en " + dir + ": " + f.errorString();
            return out;
        }
        if (f.write(out.png) != out.png.size() || !f.flush()) { out.trouble = "no se pudo guardar: " + f.errorString(); f.remove(); return out; }
        out.path = f.fileName();
        break;
    }
    return out;
}

} // namespace noctra::shot
