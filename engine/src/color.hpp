#pragma once
#include <QColor>
#include <QImage>
#include <QVector>

namespace noctra {

struct Lab { double L = 0, a = 0, b = 0; };
struct Lch { double L = 0, C = 0, h = 0; };   // h in degrees

Lab toLab(const QColor &c);
Lch toLch(const Lab &c);
Lch toLch(const QColor &c);
// Maps to sRGB reducing chroma (never hue) until the colour fits the gamut.
QColor fromLch(Lch c);
double contrast(const QColor &a, const QColor &b);   // WCAG 2.x ratio
double hueDistance(double a, double b);              // 0..180
// Moves lightness away from the background until the ratio is met.
QColor ensureContrast(QColor fg, const QColor &bg, double ratio);

struct Swatch { Lab lab; Lch lch; double weight = 0; };
// Deterministic k-means in OKLab, merged and sorted by weight.
QVector<Swatch> quantize(const QImage &image, int k = 12);

} // namespace noctra
