#include "files.hpp"
#include <QCryptographicHash>
#include <QDBusArgument>
#include <QDBusMetaType>
#include <QMimeDatabase>
#include <QStorageInfo>

namespace noctra {

static QDBusArgument &operator<<(QDBusArgument &a, const FileRule &r) { a.beginStructure(); a << r.kind << r.text; a.endStructure(); return a; }
static const QDBusArgument &operator>>(const QDBusArgument &a, FileRule &r) { a.beginStructure(); a >> r.kind >> r.text; a.endStructure(); return a; }
static QDBusArgument &operator<<(QDBusArgument &a, const FileFilter &f) { a.beginStructure(); a << f.name << f.rules; a.endStructure(); return a; }
static const QDBusArgument &operator>>(const QDBusArgument &a, FileFilter &f) { a.beginStructure(); a >> f.name >> f.rules; a.endStructure(); return a; }
static QDBusArgument &operator<<(QDBusArgument &a, const FileChoice &c) { a.beginStructure(); a << c.id << c.value; a.endStructure(); return a; }
static const QDBusArgument &operator>>(const QDBusArgument &a, FileChoice &c) { a.beginStructure(); a >> c.id >> c.value; a.endStructure(); return a; }

static constexpr auto kService = "org.freedesktop.impl.portal.desktop.noctra";
static constexpr auto kPath = "/org/freedesktop/portal/desktop";

// Portal paths arrive as NUL-terminated byte strings.
static QString bytesPath(const QVariant &v) { QByteArray b = v.toByteArray(); while (b.endsWith('\0')) b.chop(1); return QFile::decodeName(b); }

FilePortal::FilePortal(QObject *parent) : QObject(parent) {
    qDBusRegisterMetaType<FileRule>(); qDBusRegisterMetaType<QList<FileRule>>();
    qDBusRegisterMetaType<FileFilter>(); qDBusRegisterMetaType<QList<FileFilter>>();
    qDBusRegisterMetaType<FileChoice>(); qDBusRegisterMetaType<QList<FileChoice>>();
}

void FilePortal::start() {
    if (qEnvironmentVariableIsSet("NOCTRA_ONESHOT")) return;
    auto bus = QDBusConnection::sessionBus();
    if (!bus.isConnected()) return;
    bus.registerObject(kPath, this, QDBusConnection::ExportAllSlots);
    if (!bus.registerService(kService)) fprintf(stderr, "otro proceso ya atiende los diálogos de archivos\n");
}

uint FilePortal::OpenFile(const QDBusObjectPath &h, const QString &app, const QString &, const QString &title, const QVariantMap &o, QVariantMap &) {
    return ask(o["directory"].toBool() ? "folder" : "open", h, app, title, o);
}
uint FilePortal::SaveFile(const QDBusObjectPath &h, const QString &app, const QString &, const QString &title, const QVariantMap &o, QVariantMap &) { return ask("save", h, app, title, o); }
uint FilePortal::SaveFiles(const QDBusObjectPath &h, const QString &app, const QString &, const QString &title, const QVariantMap &o, QVariantMap &) { return ask("saveMany", h, app, title, o); }

uint FilePortal::ask(const QString &mode, const QDBusObjectPath &handle, const QString &app, const QString &title, const QVariantMap &o) {
    setDelayedReply(true);
    Ask a{message(), qdbus_cast<QList<FileFilter>>(o["filters"]), nullptr};
    int chosen = 0;
    if (o.contains("current_filter")) {
        const auto c = qdbus_cast<FileFilter>(o["current_filter"]);
        chosen = -1;
        for (int i = 0; i < a.filters.size(); ++i) if (a.filters[i].name == c.name) chosen = i;
        if (chosen < 0) { a.filters.prepend(c); chosen = 0; }
    }
    QJsonArray filters;
    for (const auto &f : std::as_const(a.filters)) {
        QJsonArray globs, mimes;
        for (const auto &r : f.rules) (r.kind == 1 ? mimes : globs).append(r.text);
        filters.append(QJsonObject{{"name", f.name}, {"globs", globs}, {"mimes", mimes}});
    }
    // choices: a(ssa(ss)s)
    QJsonArray choices;
    if (o["choices"].canConvert<QDBusArgument>()) {
        const auto arg = o["choices"].value<QDBusArgument>();
        arg.beginArray();
        while (!arg.atEnd()) {
            QString id, label, def;
            QList<FileChoice> opts;
            arg.beginStructure(); arg >> id >> label >> opts >> def; arg.endStructure();
            QJsonArray list;
            for (const auto &c : std::as_const(opts)) list.append(QJsonObject{{"id", c.id}, {"text", c.value}});
            choices.append(QJsonObject{{"id", id}, {"label", label}, {"options", list}, {"value", def}});
        }
        arg.endArray();
    }
    QString folder = bytesPath(o["current_folder"]), name = o["current_name"].toString();
    if (const QString f = bytesPath(o["current_file"]); !f.isEmpty()) { folder = QFileInfo(f).path(); name = QFileInfo(f).fileName(); }
    QJsonArray files;
    if (mode == "saveMany" && o["files"].canConvert<QDBusArgument>())
        for (const QByteArray &b : qdbus_cast<QList<QByteArray>>(o["files"])) files.append(QFileInfo(bytesPath(b)).fileName());

    auto *req = new FileRequest(this, handle.path());
    QDBusConnection::sessionBus().registerObject(handle.path(), req, QDBusConnection::ExportAllSlots);
    a.request = req;
    m_open.insert(handle.path(), a);
    emitEvent("files.ask", QJsonObject{{"id", handle.path()}, {"mode", mode}, {"app", app}, {"title", title}, {"accept", o["accept_label"].toString().remove('_')}, {"multiple", o["multiple"].toBool()},
        {"filters", filters}, {"filter", chosen}, {"choices", choices}, {"folder", folder}, {"name", name}, {"files", files}});
    return 2;
}

void FilePortal::finish(const QString &handle, uint response, const QVariantMap &results) {
    const Ask a = m_open.take(handle);
    if (!a.request) return;
    QDBusConnection::sessionBus().send(a.message.createReply({response, results}));
    QDBusConnection::sessionBus().unregisterObject(handle);
    a.request->deleteLater();
}
void FilePortal::withdraw(const QString &handle) { finish(handle, 2, {}); emitEvent("files.gone", handle); }

void FilePortal::answer(const QJsonObject &a) {
    const QString id = a["id"].toString();
    if (!m_open.contains(id)) return;
    if (a["cancel"].toBool()) { finish(id, 1, {}); return; }
    QStringList uris;
    for (const auto &p : a["paths"].toArray()) uris << QString::fromUtf8(QUrl::fromLocalFile(p.toString()).toEncoded());
    QVariantMap r{{"uris", uris}, {"writable", true}};
    const auto &filters = m_open[id].filters;
    if (const int i = a["filter"].toInt(-1); i >= 0 && i < filters.size()) r["current_filter"] = QVariant::fromValue(filters[i]);
    QList<FileChoice> choices;
    const QJsonObject c = a["choices"].toObject();
    for (auto it = c.begin(); it != c.end(); ++it) choices << FileChoice{it.key(), it.value().toString()};
    if (!choices.isEmpty()) r["choices"] = QVariant::fromValue(choices);
    finish(id, 0, r);
}

// --- disk -----------------------------------------------------------------------------------------
static QJsonObject entry(const QFileInfo &f, const QMimeType &m) {
    const bool dir = f.isDir(), img = !dir && m.name().startsWith("image/");
    QJsonObject o{{"name", f.fileName()}, {"path", f.absoluteFilePath()}, {"dir", dir}, {"mtime", double(f.lastModified().toMSecsSinceEpoch())}};
    if (!dir) {
        o["size"] = double(f.size()); o["icon"] = m.iconName(); o["generic"] = m.genericIconName(); o["kind"] = m.comment(); o["image"] = img && f.size() < 60'000'000;
        // Any thumbnail another program already made (videos, PDF…).
        if (!img && (m.name().startsWith("video/") || m.name() == "application/pdf")) {
            const QByteArray h = QCryptographicHash::hash(QUrl::fromLocalFile(f.absoluteFilePath()).toEncoded(), QCryptographicHash::Md5).toHex();
            for (const char *s : {"x-large", "large", "normal"})
                if (const QString t = QStandardPaths::writableLocation(QStandardPaths::GenericCacheLocation) + "/thumbnails/" + s + "/" + h + ".png"; QFile::exists(t)) { o["thumb"] = t; break; }
        }
    }
    return o;
}

struct Sieve {
    QList<QRegularExpression> globs; QStringList mimes; bool dirs = false; QMimeDatabase db;
    explicit Sieve(const QJsonObject &a) : dirs(a["dirsOnly"].toBool()) {
        for (const auto &g : a["globs"].toArray()) globs << QRegularExpression(QRegularExpression::wildcardToRegularExpression(g.toString(), QRegularExpression::NonPathWildcardConversion), QRegularExpression::CaseInsensitiveOption);
        for (const auto &m : a["mimes"].toArray()) mimes << m.toString();
    }
    bool pass(const QFileInfo &f, const QMimeType &m) const {
        if (f.isDir()) return true;
        if (dirs) return false;
        if (globs.isEmpty() && mimes.isEmpty()) return true;
        for (const auto &g : globs) if (g.match(f.fileName()).hasMatch()) return true;
        for (const QString &x : mimes) if (x == "*/*" || (x.endsWith("/*") && m.name().startsWith(x.chopped(1))) || m.inherits(x)) return true;
        return false;
    }
};

QJsonValue FilePortal::list(const QJsonObject &a) {
    const QString path = QDir::cleanPath(expand(a["path"].toString()));
    const QDir d(path);
    if (!d.exists()) throw std::runtime_error("la carpeta no existe");
    if (!QFileInfo(path).isReadable()) throw std::runtime_error("no tienes permiso para ver esta carpeta");
    Sieve s(a);
    QJsonArray items;
    int hiddenByFilter = 0;
    for (const QFileInfo &f : d.entryInfoList(QDir::AllEntries | QDir::NoDotAndDotDot | (a["hidden"].toBool() ? QDir::Hidden : QDir::Filter(0)), QDir::NoSort)) {
        const QMimeType m = f.isDir() ? QMimeType() : s.db.mimeTypeForFile(f, QMimeDatabase::MatchExtension);
        if (!s.pass(f, m)) { ++hiddenByFilter; continue; }
        items.append(entry(f, m));
        if (items.size() >= 6000) break;
    }
    return QJsonObject{{"path", path}, {"writable", QFileInfo(path).isWritable()}, {"items", items}, {"filtered", hiddenByFilter}};
}

QJsonValue FilePortal::recent(const QJsonObject &a) {
    QFile f(QStandardPaths::writableLocation(QStandardPaths::GenericDataLocation) + "/recently-used.xbel");
    QList<std::pair<QString, QString>> all;
    if (f.open(QIODevice::ReadOnly)) {
        QXmlStreamReader x(&f);
        while (!x.atEnd()) if (x.readNext() == QXmlStreamReader::StartElement && x.name() == QLatin1String("bookmark")) all << std::pair(x.attributes().value("modified").toString(), QUrl(x.attributes().value("href").toString()).toLocalFile());
    }
    // Downloads count as recent even when no program wrote them down.
    for (const QFileInfo &i : QDir(QStandardPaths::writableLocation(QStandardPaths::DownloadLocation)).entryInfoList(QDir::Files, QDir::Time).mid(0, 40)) all << std::pair(i.lastModified().toUTC().toString(Qt::ISODate), i.absoluteFilePath());
    std::ranges::sort(all, [](const auto &l, const auto &r) { return l.first > r.first; });
    Sieve s(a);
    QJsonArray items; QSet<QString> seen;
    for (const auto &[when, p] : std::as_const(all)) {
        const QFileInfo i(p);
        if (p.isEmpty() || seen.contains(p) || !i.exists() || i.isDir()) continue;
        seen << p;
        const QMimeType m = s.db.mimeTypeForFile(i, QMimeDatabase::MatchExtension);
        if (!s.pass(i, m)) continue;
        QJsonObject o = entry(i, m); o["mtime"] = double(QDateTime::fromString(when, Qt::ISODate).toMSecsSinceEpoch()); items.append(o);
        if (items.size() >= 120) break;
    }
    return QJsonObject{{"path", ""}, {"writable", false}, {"items", items}, {"filtered", 0}};
}

QJsonValue FilePortal::places() {
    QJsonArray r;
    QSet<QString> seen;
    const auto add = [&](const QString &name, const QString &path, const QString &group) {
        if (path.isEmpty() || seen.contains(path) || !QFileInfo(path).isDir()) return;
        seen << path; r.append(QJsonObject{{"name", name}, {"path", path}, {"group", group}});
    };
    add("Inicio", QDir::homePath(), "");
    using S = QStandardPaths;
    // user-dirs.dirs when it exists; otherwise the names people actually use.
    const std::pair<S::StandardLocation, QStringList> dirs[] = {{S::DownloadLocation, {"Descargas", "Downloads"}}, {S::DocumentsLocation, {"Documentos", "Documents"}}, {S::PicturesLocation, {"Imágenes", "Pictures"}},
        {S::MusicLocation, {"Música", "Music"}}, {S::MoviesLocation, {"Vídeos", "Videos"}}, {S::DesktopLocation, {"Escritorio", "Desktop"}}};
    for (const auto &[l, names] : dirs) {
        QString p = S::writableLocation(l);
        for (int i = 0; !QFileInfo(p).isDir() && i < names.size(); ++i) p = QDir::homePath() + "/" + names[i];
        if (p != QDir::homePath()) add(QFileInfo(p).fileName(), p, "");
    }
    QFile b(S::writableLocation(S::GenericConfigLocation) + "/gtk-3.0/bookmarks");
    if (b.open(QIODevice::ReadOnly))
        for (const QByteArray &line : b.readAll().split('\n')) {
            const qsizetype sp = line.indexOf(' ');
            const QString p = QUrl(QString::fromUtf8(sp < 0 ? line : line.left(sp))).toLocalFile();
            add(sp < 0 ? QFileInfo(p).fileName() : QString::fromUtf8(line.mid(sp + 1)).trimmed(), p, "Marcadores");
        }
    for (const QStorageInfo &v : QStorageInfo::mountedVolumes()) {
        const QString p = v.rootPath();
        if (p.startsWith("/run/media/") || p.startsWith("/media/") || p.startsWith("/mnt/")) add(v.name().isEmpty() ? QFileInfo(p).fileName() : v.name(), p, "Discos");
    }
    return r;
}

QJsonValue FilePortal::check(const QString &path) {
    const QFileInfo f(expand(path));
    return QJsonObject{{"path", QDir::cleanPath(f.absoluteFilePath())}, {"exists", f.exists()}, {"dir", f.isDir()}, {"writable", f.exists() ? f.isWritable() : QFileInfo(f.path()).isWritable()}};
}
QJsonValue FilePortal::mkdir(const QString &path) {
    const QString p = QDir::cleanPath(expand(path));
    if (QFileInfo::exists(p)) throw std::runtime_error("ya existe algo con ese nombre");
    if (!QDir().mkdir(p)) throw std::runtime_error("no se puede crear la carpeta aquí");
    return p;
}

} // namespace noctra
