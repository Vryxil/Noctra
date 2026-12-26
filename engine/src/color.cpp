#include "color.hpp"
#include <algorithm>
#include <cmath>

namespace noctra {

static double lin(double v) { return v <= 0.04045 ? v / 12.92 : std::pow((v + 0.055) / 1.055, 2.4); }
static double gam(double v) { return v <= 0.0031308 ? v * 12.92 : 1.055 * std::pow(v, 1 / 2.4) - 0.055; }

static Lab linToLab(double r, double g, double b) {
    const double l = std::cbrt(0.4122214708 * r + 0.5363325363 * g + 0.0514459929 * b);
    const double m = std::cbrt(0.2119034982 * r + 0.6806995451 * g + 0.1073969566 * b);
    const double s = std::cbrt(0.0883024619 * r + 0.2817188376 * g + 0.6299787005 * b);
    return {0.2104542553 * l + 0.7936177850 * m - 0.0040720468 * s,
            1.9779984951 * l - 2.4285922050 * m + 0.4505937099 * s,
            0.0259040371 * l + 0.7827717662 * m - 0.8086757660 * s};
}

Lab toLab(const QColor &c) { return linToLab(lin(c.redF()), lin(c.greenF()), lin(c.blueF())); }

Lch toLch(const Lab &c) {
    double h = std::atan2(c.b, c.a) * 180 / M_PI;
    return {c.L, std::hypot(c.a, c.b), h < 0 ? h + 360 : h};
}
Lch toLch(const QColor &c) { return toLch(toLab(c)); }

static bool labToRgb(const Lch &c, double out[3]) {
    const double a = c.C * std::cos(c.h * M_PI / 180), b = c.C * std::sin(c.h * M_PI / 180);
    const double l = std::pow(c.L + 0.3963377774 * a + 0.2158037573 * b, 3);
    const double m = std::pow(c.L - 0.1055613458 * a - 0.0638541728 * b, 3);
    const double s = std::pow(c.L - 0.0894841775 * a - 1.2914855480 * b, 3);
    out[0] = 4.0767416621 * l - 3.3077115913 * m + 0.2309699292 * s;
    out[1] = -1.2684380046 * l + 2.6097574011 * m - 0.3413193965 * s;
    out[2] = -0.0041960863 * l - 0.7034186147 * m + 1.7076147010 * s;
    for (int i = 0; i < 3; ++i)
        if (out[i] < -0.0005 || out[i] > 1.0005) return false;
    return true;
}

QColor fromLch(Lch c) {
    c.L = std::clamp(c.L, 0.0, 1.0);
    double rgb[3];
    if (!labToRgb(c, rgb)) {
        double lo = 0, hi = c.C;
        for (int i = 0; i < 18; ++i) {
            c.C = (lo + hi) / 2;
            (labToRgb(c, rgb) ? lo : hi) = c.C;
        }
        c.C = lo;
        labToRgb(c, rgb);
    }
    auto q = [](double v) { return std::clamp(gam(std::clamp(v, 0.0, 1.0)), 0.0, 1.0); };
    // Round to 8 bits so contrast checks see what will actually be exported.
    return QColor(qRound(q(rgb[0]) * 255), qRound(q(rgb[1]) * 255), qRound(q(rgb[2]) * 255));
}

static double luminance(const QColor &c) {
    return 0.2126 * lin(c.redF()) + 0.7152 * lin(c.greenF()) + 0.0722 * lin(c.blueF());
}
double contrast(const QColor &a, const QColor &b) {
    double x = luminance(a), y = luminance(b);
    if (x < y) std::swap(x, y);
    return (x + 0.05) / (y + 0.05);
}
double hueDistance(double a, double b) {
    const double d = std::fmod(std::abs(a - b), 360);
    return d > 180 ? 360 - d : d;
}
QColor ensureContrast(QColor fg, const QColor &bg, double ratio) {
    if (contrast(fg, bg) >= ratio) return fg;
    const bool up = luminance(bg) < 0.18;
    Lch c = toLch(fg);
    for (int i = 0; i < 100 && contrast(fg, bg) < ratio; ++i) {
        c.L += up ? 0.01 : -0.01;
        if (c.L <= 0 || c.L >= 1) return up ? Qt::white : Qt::black;
        fg = fromLch(c);
    }
    return fg;
}

static double dist2(const Lab &a, const Lab &b) {
    const double dl = (a.L - b.L) * 0.7, da = a.a - b.a, db = a.b - b.b;   // chroma matters more than lightness
    return dl * dl + da * da + db * db;
}

QVector<Swatch> quantize(const QImage &src, int k) {
    const QImage img = src.scaled(144, 144, Qt::KeepAspectRatio, Qt::SmoothTransformation)
                           .convertToFormat(QImage::Format_RGB888);
    QVector<Lab> px;
    px.reserve(img.width() * img.height());
    static double table[256];
    static const bool ready = [] { for (int i = 0; i < 256; ++i) table[i] = lin(i / 255.0); return true; }();
    Q_UNUSED(ready)
    for (int y = 0; y < img.height(); ++y) {
        const uchar *p = img.constScanLine(y);
        for (int x = 0; x < img.width(); ++x, p += 3) px.append(linToLab(table[p[0]], table[p[1]], table[p[2]]));
    }
    if (px.isEmpty()) return {};

    // Farthest-point seeding: deterministic, and keeps small vivid accents alive.
    QVector<Lab> centers{px[px.size() / 2]};
    QVector<double> nearest(px.size(), 1e9);
    while (centers.size() < k) {
        int best = 0;
        for (int i = 0; i < px.size(); ++i) {
            nearest[i] = std::min(nearest[i], dist2(px[i], centers.last()));
            if (nearest[i] > nearest[best]) best = i;
        }
        if (nearest[best] < 1e-4) break;
        centers.append(px[best]);
    }
    QVector<Swatch> sw(centers.size());
    for (int iter = 0; iter < 14; ++iter) {
        QVector<Lab> sum(centers.size());
        QVector<int> count(centers.size(), 0);
        for (const Lab &p : px) {
            int best = 0;
            double bd = 1e9;
            for (int c = 0; c < centers.size(); ++c)
                if (const double d = dist2(p, centers[c]); d < bd) { bd = d; best = c; }
            sum[best].L += p.L; sum[best].a += p.a; sum[best].b += p.b;
            ++count[best];
        }
        for (int c = 0; c < centers.size(); ++c) {
            if (count[c]) centers[c] = {sum[c].L / count[c], sum[c].a / count[c], sum[c].b / count[c]};
            sw[c] = {centers[c], toLch(centers[c]), double(count[c]) / px.size()};
        }
    }
    std::sort(sw.begin(), sw.end(), [](auto &a, auto &b) { return a.weight > b.weight; });
    QVector<Swatch> merged;
    for (const Swatch &s : sw) {
        if (s.weight <= 0) continue;
        auto it = std::find_if(merged.begin(), merged.end(), [&](const Swatch &m) { return dist2(m.lab, s.lab) < 0.0022; });
        if (it == merged.end()) { merged.append(s); continue; }
        const double w = it->weight + s.weight;
        it->lab = {(it->lab.L * it->weight + s.lab.L * s.weight) / w, (it->lab.a * it->weight + s.lab.a * s.weight) / w,
                   (it->lab.b * it->weight + s.lab.b * s.weight) / w};
        it->lch = toLch(it->lab);
        it->weight = w;
    }
    return merged;
}

} // namespace noctra
