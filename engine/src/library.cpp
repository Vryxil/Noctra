#include "library.hpp"
#include "color.hpp"
#include "theme.hpp"
#include <QImageReader>
#include <cmath>

namespace noctra {
namespace {

constexpr int kThumb = 720, kMaxItems = 4000, kMaxDepth = 6;

QString keyFor(const QFileInfo &fi) {
    return QCryptographicHash::hash((fi.absoluteFilePath() + '|' + QString::number(fi.size()) + '|' +
                                     QString::number(fi.lastModified().toSecsSinceEpoch())).toUtf8(), QCryptographicHash::Sha1).toHex().left(20);
}

QJsonObject measure(const QFileInfo &fi, const QString &key) {
    const QString thumb = Paths::cache() + "/thumbs/" + key + ".jpg";
    QImageReader r(fi.absoluteFilePath());
    r.setAutoTransform(true);
    const QSize sz = r.size();
    if (sz.isValid() && sz.width() > kThumb) r.setScaledSize(sz.scaled(kThumb, kThumb, Qt::KeepAspectRatio));
    QImage img = r.read();
    if (img.isNull()) return {};
    if (img.width() > kThumb) img = img.scaledToWidth(kThumb, Qt::SmoothTransformation);
    const QSize full = sz.isValid() ? sz : img.size();
    if (!QFile::exists(thumb)) img.convertToFormat(QImage::Format_RGB32).save(thumb, "JPG", 86);
    double L = 0, C = 0, x = 0, y = 0;
    QJsonArray colors;
    const auto sw = quantize(img, 8);
    for (const Swatch &s : sw) {
        L += s.lch.L * s.weight; C += s.lch.C * s.weight;
        x += std::cos(s.lch.h * M_PI / 180) * s.lch.C * s.weight;
        y += std::sin(s.lch.h * M_PI / 180) * s.lch.C * s.weight;
        if (colors.size() < 5) colors.append(fromLch(s.lch).name());
    }
    return {{"key", key}, {"path", fi.absoluteFilePath()}, {"name", fi.completeBaseName()}, {"folder", fi.absolutePath()},
            {"thumb", thumb}, {"w", full.width()}, {"h", full.height()}, {"bytes", fi.size()}, {"mtime", fi.lastModified().toSecsSinceEpoch()},
            {"lum", std::round(L * 1000) / 1000}, {"chroma", std::round(C * 1000) / 1000},
            {"hue", std::round(std::fmod(std::atan2(y, x) * 180 / M_PI + 360, 360))}, {"colors", colors}};
}

const QStringList &kinds() {
    static const QStringList l{"*.jpg", "*.jpeg", "*.png", "*.webp", "*.avif", "*.jxl", "*.bmp", "*.tiff"};
    return l;
}

void walk(const QString &dir, int depth, QFileInfoList &files, QStringList &dirs) {
    if (depth > kMaxDepth || dirs.size() > 256) return;
    dirs << dir;
    QDir d(dir);
    files += d.entryInfoList(kinds(), QDir::Files | QDir::Readable, QDir::Name);
    for (const QFileInfo &s : d.entryInfoList(QDir::Dirs | QDir::NoDotAndDotDot | QDir::NoSymLinks)) walk(s.absoluteFilePath(), depth + 1, files, dirs);
}

} // namespace

Library::Library(QObject *parent) : QObject(parent) {
    m_debounce.setSingleShot(true);
    m_debounce.setInterval(600);
    connect(&m_debounce, &QTimer::timeout, this, &Library::launch);
    connect(&m_watch, &QFileSystemWatcher::directoryChanged, &m_debounce, qOverload<>(&QTimer::start));
}

void Library::scan(const QStringList &dirs, Reply reply) {
    m_dirs.clear();
    for (const QString &d : dirs) if (const QString e = expand(d); QFileInfo(e).isDir()) m_dirs << QFileInfo(e).absoluteFilePath();
    m_dirs.removeDuplicates();
    reply(QJsonObject{{"dirs", QJsonArray::fromStringList(m_dirs)}});
    launch();
}

void Library::launch() {
    const int gen = ++m_generation;
    QThreadPool::globalInstance()->start([this, gen, roots = m_dirs] {
        QDir().mkpath(Paths::cache() + "/thumbs");
        const QString indexPath = Paths::cache() + "/library.json";
        QJsonObject known;
        if (QFile f(indexPath); f.open(QIODevice::ReadOnly)) known = QJsonDocument::fromJson(f.readAll()).object();
        QFileInfoList files;
        QStringList dirs;
        for (const QString &r : roots) walk(r, 0, files, dirs);
        QMetaObject::invokeMethod(this, [this, dirs] {
            if (!m_watch.directories().isEmpty()) m_watch.removePaths(m_watch.directories());
            if (!dirs.isEmpty()) m_watch.addPaths(dirs);
        });
        if (files.size() > kMaxItems) files.resize(kMaxItems);

        QJsonArray items;
        QJsonObject index;
        QSet<QString> seen;
        auto flush = [&](bool done) {
            const QJsonObject payload{{"items", items}, {"total", files.size()}, {"done", done}};
            QMetaObject::invokeMethod(this, [this, gen, payload] { if (gen == m_generation) emitEvent("library", payload); });
        };
        int fresh = 0;
        for (const QFileInfo &fi : std::as_const(files)) {
            if (gen != m_generation) return;
            const QString key = keyFor(fi);
            if (seen.contains(fi.absoluteFilePath())) continue;
            seen.insert(fi.absoluteFilePath());
            QJsonObject it = known[key].toObject();
            if (it.isEmpty() || !QFile::exists(it["thumb"].toString())) { it = measure(fi, key); ++fresh; }
            else it["path"] = fi.absoluteFilePath();
            if (it.isEmpty()) continue;
            index[key] = it;
            items.append(it);
            if (fresh && fresh % 12 == 0) flush(false);
        }
        writeFile(indexPath, QJsonDocument(index).toJson(QJsonDocument::Compact));
        flush(true);
        // Drop thumbnails that no longer back any indexed image.
        for (const QFileInfo &t : QDir(Paths::cache() + "/thumbs").entryInfoList({"*.jpg"}, QDir::Files))
            if (!index.contains(t.completeBaseName()) && t.lastModified().daysTo(QDateTime::currentDateTime()) > 30) QFile::remove(t.absoluteFilePath());
    });
}

QJsonArray Library::import(const QStringList &files, const QString &destRaw) {
    const QString dest = expand(destRaw);
    QDir().mkpath(dest);
    QJsonArray done;
    for (const QString &raw : files) {
        const QFileInfo fi(expand(raw));
        if (!fi.isFile() || QImageReader::imageFormat(fi.absoluteFilePath()).isEmpty()) continue;
        QString target = dest + "/" + fi.fileName();
        for (int n = 2; QFile::exists(target); ++n) target = QString("%1/%2-%3.%4").arg(dest, fi.completeBaseName()).arg(n).arg(fi.suffix());
        if (QFile::copy(fi.absoluteFilePath(), target)) done.append(target);
    }
    return done;
}

// Only what the gallery can show: a picture inside the folders it looks in, and
// never one of NOCTRA's own, however the path got here. A link goes, not what it points to.
bool Library::erase(const QString &path, const QStringList &roots, const QString &own) {
    const QFileInfo fi(path);
    const auto under = [](const QString &p, const QString &d) { return !d.isEmpty() && (p + '/').startsWith(d + '/'); };
    const QString folder = QFileInfo(fi.absolutePath()).canonicalFilePath();
    const bool ours = under(folder, QFileInfo(own).canonicalFilePath());
    const bool listed = std::any_of(roots.begin(), roots.end(), [&](const QString &r) { return under(folder, QFileInfo(r).canonicalFilePath()); });
    if (folder.isEmpty() || ours || !listed || !QDir::match(kinds(), fi.fileName()) || (!fi.isFile() && !fi.isSymLink()))
        throw std::runtime_error("ese fondo ya no está en la biblioteca");
    // Its small copies go with it.
    const QStringList copies{Paths::cache() + "/thumbs/" + keyFor(fi) + ".jpg", theme::backdropOf(fi.absoluteFilePath())};
    if (!QFile::remove(fi.absoluteFilePath()))
        throw std::runtime_error(QFileInfo(folder).isWritable() ? "no se pudo eliminar el archivo" : "no tienes permiso para eliminar en esa carpeta");
    for (const QString &c : copies) QFile::remove(c);
    return true;
}

} // namespace noctra
