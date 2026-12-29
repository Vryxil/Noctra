#include "theme.hpp"
#include "color.hpp"
#include "cursor.hpp"
#include <QProcess>
#include <QDBusConnection>
#include <QDBusMessage>
#include <QImageReader>
#include <QPainter>
#include <algorithm>
#include <cmath>
#include <csignal>
#include <stdexcept>
#include <unistd.h>

namespace noctra::theme {
namespace {

struct Flavor { double accentC, accentMin, neutralC, ansiC; };
Flavor flavorOf(const QString &name) {
    if (name == "vibrante") return {0.175, 0.11, 0.020, 0.135};
    if (name == "mineral") return {0.065, 0.035, 0.010, 0.080};
    if (name == "mono") return {0.012, 0.0, 0.004, 0.070};
    return {0.130, 0.070, 0.014, 0.110};   // "fiel"
}

struct Seeds { double accent, second, third, neutral; double chroma; bool mono; };

Seeds pickSeeds(const QVector<Swatch> &sw, const QString &manual) {
    Seeds s{215, 255, 175, 230, 0.03, true};
    if (!sw.isEmpty()) {
        double ax = 0, ay = 0, best = -1;
        auto score = [](const Swatch &w) {
            const double light = std::exp(-std::pow((w.lch.L - 0.66) / 0.30, 2));   // very dark or blown-out pixels make poor accents
            return std::pow(w.weight, 0.38) * std::min(w.lch.C, 0.20) * (0.35 + 0.65 * light);
        };
        for (const Swatch &w : sw) {
            const double r = w.lch.h * M_PI / 180, k = w.weight * w.lch.C * (1.2 - w.lch.L);
            ax += std::cos(r) * k;
            ay += std::sin(r) * k;
            if (w.lch.C >= 0.016 && score(w) > best) { best = score(w); s.accent = w.lch.h; s.chroma = w.lch.C; s.mono = false; }
        }
        s.neutral = std::fmod(std::atan2(ay, ax) * 180 / M_PI + 360, 360);
        if (s.mono) s.accent = s.neutral;
        auto far = [&](std::initializer_list<double> from, double fallback) {
            double b = -1, h = fallback;
            for (const Swatch &w : sw) {
                double d = 180;
                for (double f : from) d = std::min(d, hueDistance(w.lch.h, f));
                if (w.lch.C < 0.02 || d < 32) continue;
                if (const double v = score(w) * std::min(d, 90.0); v > b) { b = v; h = w.lch.h; }
            }
            return h;
        };
        s.second = far({s.accent}, std::fmod(s.accent + 48, 360));
        s.third = far({s.accent, s.second}, std::fmod(s.accent + 312, 360));
    }
    if (const QColor m(manual); !manual.isEmpty() && m.isValid()) {
        const Lch c = toLch(m);
        s.accent = c.h;
        s.chroma = c.C;
        s.mono = c.C < 0.02;
        if (sw.isEmpty()) s.neutral = c.h, s.second = std::fmod(c.h + 48, 360), s.third = std::fmod(c.h + 312, 360);
    }
    return s;
}

double harmonize(double hue, double toward, double max) {
    double d = std::fmod(toward - hue + 540, 360) - 180;
    return std::fmod(hue + std::clamp(d * 0.2, -max, max) + 360, 360);
}

struct Scheme { QJsonObject tokens; QJsonArray ansi, checks; };

Scheme build(const Seeds &s, const Flavor &f, bool dark, bool highContrast) {
    const double nC = s.mono ? f.neutralC * 0.5 : f.neutralC;
    auto N = [&](double L, double c = 1) { return fromLch({L, nC * c, s.neutral}); };
    const double C = std::clamp(s.mono ? 0.02 : s.chroma * 1.12, s.mono ? 0.0 : f.accentMin, f.accentC);
    QMap<QString, QColor> t;
    if (dark) {
        t["void"] = N(0.115); t["base"] = N(0.155); t["surface"] = N(0.198); t["raised"] = N(0.240); t["overlay"] = N(0.292);
        t["line"] = N(0.310); t["lineStrong"] = N(0.390); t["lineBright"] = N(0.610, 1.4);
        t["ink"] = N(0.958, 0.6); t["inkSoft"] = N(0.815, 0.9); t["inkMute"] = N(0.660);
        t["accent"] = fromLch({0.800, C, s.accent}); t["accentSoft"] = fromLch({0.885, C * 0.55, s.accent});
        t["accentDeep"] = fromLch({0.350, C * 0.62, s.accent}); t["accentInk"] = fromLch({0.170, C * 0.35, s.accent});
        t["second"] = fromLch({0.760, C * 0.85, s.second}); t["third"] = fromLch({0.780, C * 0.80, s.third});
        t["shadow"] = QColor(0, 0, 0);
    } else {
        t["void"] = N(0.875); t["base"] = N(0.915); t["surface"] = N(0.950); t["raised"] = N(0.972); t["overlay"] = N(0.990, 0.6);
        t["line"] = N(0.860); t["lineStrong"] = N(0.780); t["lineBright"] = N(0.620, 1.4);
        t["ink"] = N(0.215); t["inkSoft"] = N(0.370); t["inkMute"] = N(0.490);
        t["accent"] = fromLch({0.500, C, s.accent}); t["accentSoft"] = fromLch({0.420, C * 0.8, s.accent});
        t["accentDeep"] = fromLch({0.865, C * 0.45, s.accent}); t["accentInk"] = fromLch({0.985, C * 0.08, s.accent});
        t["second"] = fromLch({0.520, C * 0.85, s.second}); t["third"] = fromLch({0.510, C * 0.80, s.third});
        t["shadow"] = N(0.35);
    }
    const double sl = dark ? 0.775 : 0.505;
    t["ok"] = fromLch({sl, 0.120, harmonize(155, s.accent, 10)});
    t["warn"] = fromLch({dark ? 0.820 : 0.540, 0.125, harmonize(80, s.accent, 8)});
    t["crit"] = fromLch({dark ? 0.700 : 0.500, 0.175, harmonize(25, s.accent, 6)});

    // Legibility is enforced, not hoped for: text is measured against the
    // lightest surface it can sit on (darkest in light mode).
    struct Rule { const char *fg, *bg; double min; };
    const double boost = highContrast ? 1.45 : 1.0;
    const Rule rules[] = {
        {"ink", "overlay", 9.0}, {"inkSoft", "raised", 6.0}, {"inkMute", "raised", 4.5}, {"accent", "raised", 4.5},
        {"accentSoft", "raised", 6.0}, {"accentInk", "accent", 5.5}, {"accentSoft", "accentDeep", 4.5}, {"second", "raised", 4.5},
        {"third", "raised", 4.5}, {"ok", "raised", 4.5}, {"warn", "raised", 4.5}, {"crit", "raised", 4.5}};
    Scheme out;
    for (const Rule &r : rules) {
        const double want = std::min(r.min * boost, 16.0);
        t[r.fg] = ensureContrast(t[r.fg], t[r.bg], want);
    }
    for (const Rule &r : rules) {
        const double got = contrast(t[r.fg], t[r.bg]);
        out.checks.append(QJsonObject{{"fg", r.fg}, {"bg", r.bg}, {"ratio", std::round(got * 100) / 100}, {"min", r.min}, {"ok", got >= r.min - 0.01}});
    }
    for (auto it = t.cbegin(); it != t.cend(); ++it) out.tokens[it.key()] = it->name();

    // Terminal palette: canonical hues leaned toward the accent.
    const double hues[] = {25, 145, 88, 255, 328, 200};
    const QColor term = t["base"];
    auto ansi = [&](double L, double c, double h) { return ensureContrast(fromLch({L, c, h}), term, 4.5).name(); };
    QStringList normal{t["overlay"].name()}, bright{t["lineBright"].name()};
    for (double h : hues) {
        const double hh = harmonize(h, s.accent, 12);
        normal << ansi(dark ? 0.745 : 0.500, f.ansiC, hh);
        bright << ansi(dark ? 0.840 : 0.420, f.ansiC * 0.88, hh);
    }
    normal << t["inkSoft"].name();
    bright << t["ink"].name();
    for (const QString &c : normal + bright) out.ansi.append(c);
    return out;
}

QImage load(const QString &path, QSize *full = nullptr, int bound = 512) {
    QImageReader r(path);
    r.setAutoTransform(true);
    const QSize sz = r.size();
    if (full) *full = sz;
    if (sz.isValid() && std::max(sz.width(), sz.height()) > bound) r.setScaledSize(sz.scaled(bound, bound, Qt::KeepAspectRatio));
    const QImage img = r.read();
    if (img.isNull()) throw std::runtime_error(("no se pudo leer la imagen: " + r.errorString()).toStdString());
    if (full && !sz.isValid()) *full = img.size();
    return img;
}

// Separable box blur, three passes ~ gaussian. Runs on a ~400 px copy.
void blur(QImage &img, int radius) {
    img = img.convertToFormat(QImage::Format_RGB32);
    for (int pass = 0; pass < 3; ++pass)
        for (int axis = 0; axis < 2; ++axis) {
            const QImage src = img.copy();
            const int w = img.width(), h = img.height(), n = axis ? h : w, lines = axis ? w : h;
            for (int l = 0; l < lines; ++l) {
                auto at = [&](int i) { i = std::clamp(i, 0, n - 1);
                    return axis ? reinterpret_cast<const QRgb *>(src.constScanLine(i))[l] : reinterpret_cast<const QRgb *>(src.constScanLine(l))[i]; };
                int r = 0, g = 0, b = 0;
                for (int i = -radius; i <= radius; ++i) { const QRgb p = at(i); r += qRed(p); g += qGreen(p); b += qBlue(p); }
                const int d = 2 * radius + 1;
                for (int i = 0; i < n; ++i) {
                    const QRgb v = qRgb(r / d, g / d, b / d);
                    if (axis) reinterpret_cast<QRgb *>(img.scanLine(i))[l] = v;
                    else reinterpret_cast<QRgb *>(img.scanLine(l))[i] = v;
                    const QRgb out = at(i - radius), in = at(i + radius + 1);
                    r += qRed(in) - qRed(out); g += qGreen(in) - qGreen(out); b += qBlue(in) - qBlue(out);
                }
            }
        }
}

QString fingerprint(const QString &path) {
    const QFileInfo fi(path);
    return QCryptographicHash::hash((fi.absoluteFilePath() + QString::number(fi.lastModified().toMSecsSinceEpoch())).toUtf8(),
                                    QCryptographicHash::Sha1).toHex().left(16);
}

QString render(QString text, const QJsonObject &vars) {
    static const QRegularExpression re(R"(\{\{\s*([\w.]+)\s*(?:\|\s*(\w+)(?::([\w.]+))?)?\s*\}\})");
    QString out;
    int last = 0;
    for (auto it = re.globalMatch(text); it.hasNext();) {
        const auto m = it.next();
        out += QStringView(text).mid(last, m.capturedStart() - last);
        last = m.capturedEnd();
        const QJsonValue v = vars[m.captured(1)];
        if (v.isUndefined()) throw std::runtime_error(("token desconocido en plantilla: " + m.captured(1)).toStdString());
        const QString raw = v.isDouble() ? QString::number(v.toDouble()) : v.isBool() ? (v.toBool() ? "true" : "false") : v.toString();
        const QString f = m.captured(2), arg = m.captured(3);
        const QColor c(raw);
        if (f.isEmpty()) out += raw;
        else if (f == "strip") out += raw.mid(1);
        else if (f == "rgb") out += QString("%1,%2,%3").arg(c.red()).arg(c.green()).arg(c.blue());
        else if (f == "alpha") out += raw.mid(1) + arg;               // rrggbbaa
        else if (f == "mix") {                                         // toward the base surface
            const QColor b(vars["base"].toString());
            const double k = arg.toDouble() / 100;
            out += QColor(qRound(c.red() * k + b.red() * (1 - k)), qRound(c.green() * k + b.green() * (1 - k)), qRound(c.blue() * k + b.blue() * (1 - k))).name();
        } else throw std::runtime_error(("filtro desconocido: " + f).toStdString());
    }
    return out + QStringView(text).mid(last);
}

QString place(QString p, const QString &sddm) {
    const auto base = [](const char *e, const char *f) { return Paths::env(e, f); };
    return p.replace("{config}", base("XDG_CONFIG_HOME", "/.config")).replace("{data}", base("XDG_DATA_HOME", "/.local/share"))
        .replace("{state}", Paths::state()).replace("{sddm}", sddm).replace("{home}", QDir::homePath());
}

QByteArray slurp(const QString &path) {
    QFile f(path);
    if (!f.open(QIODevice::ReadOnly)) throw std::runtime_error(("no se pudo abrir " + path).toStdString());
    return f.readAll();
}

// Folder icons are drawn from one body plus an emblem, tinted from the palette.
void exportIcons(const QString &dir, const QString &dest, const QJsonObject &vars) {
    const QJsonObject spec = QJsonDocument::fromJson(slurp(dir + "/icons.json")).object();
    const QString body = QString::fromUtf8(slurp(dir + "/folder.svg.tpl"));
    const QJsonObject emblems = spec["emblems"].toObject();
    for (auto it = emblems.begin(); it != emblems.end(); ++it) {
        const QJsonObject e = it->toObject();
        QJsonObject v = vars;
        v["emblem"] = render(e["path"].toString(), vars);
        const QByteArray svg = render(body, v).toUtf8();
        for (const QJsonValue &name : e["names"].toArray()) writeFile(dest + "/places/" + name.toString() + ".svg", svg);
    }
    writeFile(dest + "/index.theme", render(spec["index"].toString(), vars).toUtf8());
    QFile::setPermissions(dest + "/index.theme", QFile::ReadOwner | QFile::WriteOwner | QFile::ReadGroup | QFile::ReadOther);
}

// The interface is lit from wherever the wallpaper is: the centroid of its
// brightest tenth, kept away from the very edges.
QJsonArray lightSource(const QImage &img) {
    if (img.isNull()) return {0.72, 0.18};
    const QImage s = img.scaled(48, 27, Qt::IgnoreAspectRatio, Qt::SmoothTransformation).convertToFormat(QImage::Format_RGB32);
    QVector<double> lum;
    for (int y = 0; y < s.height(); ++y) for (int x = 0; x < s.width(); ++x) lum << qGray(s.pixel(x, y)) / 255.0;
    QVector<double> sorted = lum;
    std::sort(sorted.begin(), sorted.end());
    const double cut = sorted[int(sorted.size() * 0.9)];
    double sx = 0, sy = 0, sw = 0;
    for (int i = 0; i < lum.size(); ++i) if (lum[i] >= cut) {
        const double w = std::pow(lum[i], 2) + 1e-6;
        sx += w * ((i % s.width()) + 0.5) / s.width(); sy += w * ((i / s.width()) + 0.5) / s.height(); sw += w;
    }
    auto r = [](double v) { return std::round(std::clamp(v, 0.08, 0.92) * 1000) / 1000; };
    return {r(sx / sw), r(sy / sw)};
}

QJsonObject compose(const QJsonObject &args, QImage *imageOut = nullptr, QSize *full = nullptr) {
    const QString path = expand(args["image"].toString());
    QImage img;
    QVector<Swatch> sw;
    if (!path.isEmpty()) {
        img = load(path, full);
        sw = quantize(img);
    }
    const QString flavor = args["flavor"].toString("fiel");
    const Seeds seeds = pickSeeds(sw, args["accent"].toString());
    const bool hc = args["highContrast"].toBool();
    const Scheme dark = build(seeds, flavorOf(flavor), true, hc), light = build(seeds, flavorOf(flavor), false, hc);
    const bool useLight = args["mode"].toString() == "light";
    const Scheme &active = useLight ? light : dark;
    QJsonArray swatches;
    for (const Swatch &s : sw) swatches.append(QJsonObject{{"color", fromLch(s.lch).name()}, {"weight", std::round(s.weight * 1000) / 1000}});
    if (imageOut) *imageOut = img;
    return {{"image", path}, {"mode", useLight ? "light" : "dark"}, {"flavor", flavor}, {"accentSource", args["accent"].toString()},
            {"tokens", active.tokens}, {"ansi", active.ansi}, {"checks", active.checks}, {"swatches", swatches}, {"source", lightSource(img)},
            {"dark", QJsonObject{{"tokens", dark.tokens}, {"ansi", dark.ansi}}}, {"light", QJsonObject{{"tokens", light.tokens}, {"ansi", light.ansi}}}};
}

} // namespace

// Workshop previews are often a few hundred pixels wide. Stretched they would look
// broken; softened they look like depth, and the colours stay true.
QString still(const QString &from, const QString &to) {
    QImage img = load(from, nullptr, 2560).convertToFormat(QImage::Format_RGB32);
    if (img.width() < 1200) {
        const QSize small(640, 360);
        img = img.scaled(small, Qt::KeepAspectRatioByExpanding, Qt::SmoothTransformation);
        img = img.copy((img.width() - small.width()) / 2, (img.height() - small.height()) / 2, small.width(), small.height());
        blur(img, 5);
        img = img.scaled(1920, 1080, Qt::IgnoreAspectRatio, Qt::SmoothTransformation);
    }
    QDir().mkpath(QFileInfo(to).path());
    if (!img.save(to, "JPG", 92)) throw std::runtime_error("no se pudo guardar la imagen fija");
    return to;
}

QJsonObject preview(const QJsonObject &args) { return compose(args); }

QString backdropOf(const QString &image) { return Paths::cache() + "/backdrop/" + fingerprint(image) + ".jpg"; }

QJsonObject generate(const QJsonObject &args) {
    QImage img;
    QSize full;
    QJsonObject pal = compose(args, &img, &full);

    // A saved palette overrides tokens but keeps the image-derived backdrop.
    if (const QJsonObject keep = args["palette"].toObject(); !keep.isEmpty()) {
        for (const char *k : {"tokens", "ansi", "dark", "light", "mode"})
            if (keep.contains(k)) pal[k] = keep[k];
        pal["locked"] = true;
    }

    const QString backdrop = backdropOf(pal["image"].toString());
    if (!img.isNull() && !QFile::exists(backdrop)) {
        QImage b = img.scaled(400, 400, Qt::KeepAspectRatio, Qt::SmoothTransformation);
        blur(b, std::max(3, b.width() / 34));
        QDir().mkpath(QFileInfo(backdrop).path());
        b.save(backdrop, "JPG", 94);
    }
    pal["backdrop"] = img.isNull() ? "" : backdrop;
    pal["stamp"] = QDateTime::currentMSecsSinceEpoch();

    // --- exports -----------------------------------------------------------
    QJsonObject vars = pal["tokens"].toObject();
    const QJsonArray ansi = pal["ansi"].toArray();
    for (int i = 0; i < ansi.size(); ++i) vars[QString("ansi%1").arg(i)] = ansi[i];
    const QJsonObject extra = args["vars"].toObject();
    for (auto it = extra.begin(); it != extra.end(); ++it) vars[it.key()] = it.value();
    vars["mode"] = pal["mode"];

    const QString sddm = args["sddmDir"].toString("/var/lib/noctra/sddm");
    const QJsonArray targets = args["targets"].toArray();
    QJsonArray written, problems;
    QStringList hooks;
    auto process = [&](const QString &dir, bool user) {
        if (!QFile::exists(dir + "/manifest.json")) return;
        const QJsonArray list = QJsonDocument::fromJson(slurp(dir + "/manifest.json")).array();
        for (const QJsonValue &v : list) {
            const QJsonObject e = v.toObject();
            if (!user && !targets.contains(e["target"])) continue;
            const QString out = place(e["output"].toString(), sddm);
            try {
                if (e["target"] == "sddm" && !QFileInfo(sddm).isWritable()) {
                    problems.append("SDDM: " + sddm + " no existe o no es escribible");
                    continue;
                }
                if (e["kind"] == "cursors") pal["pointer"] = cursor::write(out, vars);
                else if (e["kind"] == "icons") {
                    exportIcons(dir, out, vars);
                    // open KDE windows drop their cached folders
                    QDBusMessage m = QDBusMessage::createSignal("/KIconLoader", "org.kde.KIconLoader", "iconChanged");
                    m << 0;
                    QDBusConnection::sessionBus().send(m);
                }
                else if (!writeFile(out, render(QString::fromUtf8(slurp(dir + "/" + e["template"].toString())), vars).toUtf8()))
                    throw std::runtime_error("escritura fallida");
                written.append(out);
                if (const QString h = e["reload"].toString(); !h.isEmpty() && !hooks.contains(h)) hooks << h;
            } catch (const std::exception &ex) {
                problems.append(e["target"].toString() + ": " + out + ": " + ex.what());
            }
        }
    };
    vars["sddmDir"] = sddm;
    vars["backdropFile"] = sddm + "/backdrop.jpg";
    vars["backgroundFile"] = sddm + "/background.jpg";
    process(args["templates"].toString(Paths::data() + "/templates"), false);
    process(Paths::config() + "/templates", true);

    if (targets.contains("sddm") && !img.isNull() && QFileInfo(sddm).isWritable()) {
        QImage big = load(pal["image"].toString(), nullptr, 2560);
        big.convertToFormat(QImage::Format_RGB32).save(sddm + "/background.jpg", "JPG", 90);
        QFile::remove(sddm + "/backdrop.jpg");
        QFile::copy(backdrop, sddm + "/backdrop.jpg");
        for (const char *f : {"/background.jpg", "/backdrop.jpg"})
            QFile::setPermissions(sddm + f, QFile::ReadOwner | QFile::WriteOwner | QFile::ReadGroup | QFile::ReadOther);
    }
    pal["written"] = written;
    pal["problems"] = problems;
    pal["hooks"] = QJsonArray::fromStringList(hooks);
    if (!writeFile(Paths::state() + "/palette.json", QJsonDocument(pal).toJson()))
        throw std::runtime_error("no se pudo guardar palette.json");
    return pal;
}

// Browsers, GTK, Qt and Electron ask the desktop portal whether to be dark, and
// the portal reads this preference. GTK 3 only knows its theme by name, so the
// stock one changes sides too; a theme the user picked is left alone.
void announce(bool dark) {
    QProcess::startDetached("sh", {"-c",
        "k=org.gnome.desktop.interface\n"
        "[ \"$(gsettings get $k color-scheme)\" = \"'$1'\" ] || gsettings set $k color-scheme \"$1\"\n"
        "case $(gsettings get $k gtk-theme) in \"'$2'\") ;; \"'Adwaita'\"|\"'Adwaita-dark'\") gsettings set $k gtk-theme \"$2\";; esac",
        "sh", dark ? "prefer-dark" : "prefer-light", dark ? "Adwaita-dark" : "Adwaita"});
}

void poke(const QStringList &hooks) {
    if (hooks.contains("kitty")) {
        // kitty re-reads its config on SIGUSR1.
        const uint uid = getuid();
        for (const QString &pid : QDir("/proc").entryList(QDir::Dirs | QDir::NoDotAndDotDot)) {
            bool num;
            const int p = pid.toInt(&num);
            if (!num || QFileInfo("/proc/" + pid).ownerId() != uid) continue;
            QFile comm("/proc/" + pid + "/comm");
            if (comm.open(QIODevice::ReadOnly) && comm.readAll().trimmed() == "kitty") ::kill(p, SIGUSR1);
        }
    }
    if (hooks.contains("kde")) {
        auto bus = QDBusConnection::sessionBus();
        for (int type : {0, 4}) {   // PaletteChanged, IconChanged
            QDBusMessage m = QDBusMessage::createSignal("/KGlobalSettings", "org.kde.KGlobalSettings", "notifyChange");
            m << type << 0;
            bus.send(m);
        }
        QDBusMessage i = QDBusMessage::createSignal("/KIconLoader", "org.kde.KIconLoader", "iconChanged");
        i << 0;
        bus.send(i);
    }
}

} // namespace noctra::theme
