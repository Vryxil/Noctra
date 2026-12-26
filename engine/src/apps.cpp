#include "apps.hpp"
#include <QDirIterator>
#include <QStandardPaths>

namespace noctra::apps {
namespace {

struct App { QString id, name, icon, plain, program; QStringList types, categories; int weight = 1; bool hidden = false, side = false; };   // side: another door into a visible program
struct Role { const char *id, *text; QStringList types; };

// The first type decides who the options are and what counts as chosen.
const QList<Role> &book() {
    static const QList<Role> b{
        {"web", "Navegador", {"x-scheme-handler/https", "x-scheme-handler/http", "text/html", "application/xhtml+xml", "x-scheme-handler/about", "x-scheme-handler/unknown"}},
        {"mail", "Correo", {"x-scheme-handler/mailto"}},
        {"files", "Archivos", {"inode/directory"}},
        {"terminal", "Terminal", {}},
        {"text", "Texto", {"text/plain", "text/markdown", "application/json", "application/xml", "text/xml", "text/css", "text/csv", "text/x-log", "text/x-readme", "text/x-csrc", "text/x-c++src",
                           "text/x-chdr", "text/x-python", "text/x-python3", "text/x-lua", "text/rust", "text/x-java", "application/x-shellscript", "application/toml", "application/yaml", "application/x-yaml",
                           "text/javascript", "application/javascript", "application/x-zerosize"}},
        {"image", "Imágenes", {"image/png", "image/jpeg", "image/webp", "image/gif", "image/svg+xml", "image/bmp", "image/tiff", "image/avif", "image/heif", "image/heic", "image/jxl", "image/x-icon", "image/qoi"}},
        {"video", "Vídeo", {"video/mp4", "video/x-matroska", "video/webm", "video/quicktime", "video/x-msvideo", "video/mpeg", "video/ogg", "video/x-flv", "video/3gpp", "video/mp2t", "video/x-m4v", "video/x-ms-wmv"}},
        {"audio", "Música", {"audio/mpeg", "audio/flac", "audio/ogg", "audio/x-vorbis+ogg", "audio/x-opus+ogg", "audio/mp4", "audio/aac", "audio/x-wav", "audio/vnd.wave", "audio/x-ms-wma", "audio/webm", "audio/x-aiff"}},
        {"pdf", "PDF", {"application/pdf"}},
        {"archive", "Comprimidos", {"application/zip", "application/x-tar", "application/x-compressed-tar", "application/x-bzip2-compressed-tar", "application/x-xz-compressed-tar", "application/x-zstd-compressed-tar",
                                    "application/x-7z-compressed", "application/vnd.rar", "application/x-rar", "application/gzip", "application/zstd"}},
    };
    return b;
}

QString configHome() { return Paths::env("XDG_CONFIG_HOME", "/.config"); }
QStringList list(const char *var, const QString &fallback) { const QString v = qEnvironmentVariable(var); return (v.isEmpty() ? fallback : v).split(':', Qt::SkipEmptyParts); }
QStringList dataDirs() { return QStringList{Paths::env("XDG_DATA_HOME", "/.local/share")} + list("XDG_DATA_DIRS", "/usr/local/share:/usr/share"); }
QString slurp(const QString &p) { QFile f(p); return f.open(QIODevice::ReadOnly) ? QString::fromUtf8(f.readAll()) : QString(); }

QMap<QString, App> scan() {
    QMap<QString, App> all;
    const QString full = QLocale::system().name(), lang = full.section('_', 0, 0);
    for (const QString &d : dataDirs()) {
        const QString root = d + "/applications/";
        QDirIterator it(root, {"*.desktop"}, QDir::Files, QDirIterator::Subdirectories | QDirIterator::FollowSymlinks);
        while (it.hasNext()) {
            const QString path = it.next(), id = path.mid(root.size()).replace('/', '-');
            if (all.contains(id)) continue;                     // the user's copy comes first
            App a; a.id = id;
            QString plain, near, exact, tryExec; bool inside = false, app = false, gone = false;
            for (const QString &raw : slurp(path).split('\n')) {
                const QString l = raw.trimmed();
                if (l.startsWith('[')) { inside = l == "[Desktop Entry]"; continue; }
                if (!inside || l.startsWith('#')) continue;
                const QString k = l.section('=', 0, 0).trimmed(), v = l.section('=', 1).trimmed();
                if (k == "Name") plain = v;
                else if (k == "Name[" + lang + "]") near = v;
                else if (k == "Name[" + full + "]") exact = v;
                else if (k == "Icon") a.icon = v;
                else if (k == "Exec") a.program = v.section(' ', 0, 0, QString::SectionSkipEmpty).remove('"').section('/', -1);
                else if (k == "InitialPreference") a.weight = v.toInt();
                else if (k == "MimeType") a.types = v.split(';', Qt::SkipEmptyParts);
                else if (k == "Categories") a.categories = v.split(';', Qt::SkipEmptyParts);
                else if (k == "Type") app = v == "Application";
                else if (k == "NoDisplay") a.hidden = v == "true";
                else if (k == "Hidden") gone = v == "true";
                else if (k == "TryExec") tryExec = v;
            }
            if (!app || gone || (!tryExec.isEmpty() && QStandardPaths::findExecutable(tryExec).isEmpty())) continue;
            a.name = !exact.isEmpty() ? exact : !near.isEmpty() ? near : plain;
            a.plain = plain;
            all.insert(id, a);
        }
    }
    // Okular and Zathura keep each format in a hidden entry of its own, with the name and
    // the program of the one in the menu. Helpers such as kitty's link opener have neither.
    QSet<QString> seen;
    for (const App &a : std::as_const(all)) if (!a.hidden) seen << a.plain + '\n' + a.program;
    for (App &a : all) if (a.hidden && seen.contains(a.plain + '\n' + a.program)) { a.hidden = false; a.side = true; }
    return all;
}

// mimeapps.list files, most important first; the per-desktop ones win in each directory.
QStringList chain() {
    QStringList out, names;
    for (const QString &d : list("XDG_CURRENT_DESKTOP", "")) names << d.toLower() + "-mimeapps.list";
    names << "mimeapps.list";
    QStringList dirs = QStringList{configHome()} + list("XDG_CONFIG_DIRS", "/etc/xdg");
    for (const QString &d : dataDirs()) dirs << d + "/applications";
    for (const QString &d : dirs) for (const QString &n : names) if (QFile::exists(d + "/" + n)) out << d + "/" + n;
    return out;
}

QHash<QString, QString> values(const QString &file, const QString &name) {
    QHash<QString, QString> r; bool in = false;
    for (const QString &raw : slurp(file).split('\n')) {
        const QString l = raw.trimmed();
        if (l.startsWith('[')) in = l == "[" + name + "]";
        else if (in && l.contains('=')) r[l.section('=', 0, 0).trimmed()] = l.section('=', 1).trimmed();
    }
    return r;
}
QHash<QString, QStringList> section(const QString &file, const QString &name) {
    QHash<QString, QStringList> r; const auto v = values(file, name);
    for (auto k = v.begin(); k != v.end(); ++k) r[k.key()] = k.value().split(';', Qt::SkipEmptyParts);
    return r;
}

struct Desk {
    QMap<QString, App> apps = scan();
    QList<QHash<QString, QStringList>> chosen, added, cached;
    Desk() {
        for (const QString &f : chain()) { chosen << section(f, "Default Applications"); added << section(f, "Added Associations"); }
        for (const QString &d : dataDirs()) cached << section(d + "/applications/mimeinfo.cache", "MIME Cache");
    }
    QString opens(const QString &type) const {
        for (const auto *set : {&chosen, &added, &cached})
            for (const auto &m : *set) for (const QString &id : m.value(type)) if (apps.contains(id)) return id;
        return {};
    }
    // What the user decided; failing that, an application one would recognise in a menu.
    QString meant(const QString &type) const {
        for (const auto &m : chosen) for (const QString &id : m.value(type)) if (apps.contains(id)) return id;
        for (const auto *set : {&added, &cached})
            for (const auto &m : *set) for (const QString &id : m.value(type)) if (apps.contains(id) && !apps[id].hidden) return id;
        return {};
    }
    QString terminal() const {
        for (const QString &raw : slurp(configHome() + "/xdg-terminals.list").split('\n')) {
            const QString id = raw.trimmed().section(':', 0, 0);
            if (!id.startsWith('#') && apps.contains(id)) return id;
        }
        return apps.contains("kitty.desktop") ? "kitty.desktop" : "";
    }
};

// Rewrites keys in place; comments, order and everything else stay as they were.
// An empty value takes the key out.
QString edited(const QString &text, const QMap<QString, QString> &keys) {
    QStringList out; QSet<QString> done; bool in = false, seen = false;
    auto rest = [&] {
        qsizetype at = out.size();
        while (at > 0 && out[at - 1].trimmed().isEmpty()) --at;
        for (auto k = keys.begin(); k != keys.end(); ++k) if (!done.contains(k.key()) && !k.value().isEmpty()) out.insert(at++, k.key() + "=" + k.value());
        for (const QString &k : keys.keys()) done << k;
    };
    QStringList lines = text.split('\n');
    if (!lines.isEmpty() && lines.last().isEmpty()) lines.removeLast();
    for (const QString &raw : lines) {
        const QString l = raw.trimmed();
        if (l.startsWith('[')) { if (in) rest(); in = l == "[Default Applications]"; seen |= in; }
        else if (in && !l.startsWith('#') && l.contains('=')) {
            const QString k = l.section('=', 0, 0).trimmed();
            if (keys.contains(k)) { if (!done.contains(k) && !keys[k].isEmpty()) out << k + "=" + keys[k]; done << k; continue; }
        }
        out << raw;
    }
    if (in) rest();
    if (!seen) { if (!out.isEmpty()) out << ""; out << "[Default Applications]"; rest(); }
    return out.join('\n') + "\n";
}

} // namespace

QString current(const QString &type) { return type == "terminal" ? Desk().terminal() : Desk().meant(type); }

QJsonArray roles() {
    const Desk d; QJsonArray all;
    for (const Role &r : book()) {
        const bool term = r.types.isEmpty();
        const QString now = term ? d.terminal() : d.opens(r.types.first());
        QList<const App *> able;
        for (const App &a : d.apps)
            if (a.id == now || (!a.hidden && (term ? !a.side && a.categories.contains("TerminalEmulator") : a.types.contains(r.types.first())))) able << &a;
        std::sort(able.begin(), able.end(), [](const App *a, const App *b) { return a->name.localeAwareCompare(b->name) < 0; });
        // One line per program: the chosen entry, then the one in the menu, then the one its author prefers.
        auto rank = [&](const App *a) { return (a->id == now ? 2000 : 0) + (a->side ? 0 : 1000) + std::clamp(a->weight, 0, 999); };
        for (qsizetype i = 1; i < able.size();) {
            const App *x = able[i - 1], *y = able[i];
            if (x->plain == y->plain && x->program == y->program) able.removeAt(rank(x) >= rank(y) ? i : i - 1); else ++i;
        }
        QJsonArray options; QStringList others;
        for (const App *a : able) options.append(QJsonObject{{"id", a->id}, {"text", a->name}, {"icon", a->icon}});
        for (const QString &t : r.types) if (const QString o = d.opens(t); !o.isEmpty() && o != now && !others.contains(d.apps[o].name)) others << d.apps[o].name;
        all.append(QJsonObject{{"id", r.id}, {"text", r.text}, {"value", now}, {"options", options}, {"others", QJsonArray::fromStringList(others)}});
    }
    return all;
}

QJsonArray choose(const QString &role, const QString &id) {
    static QMutex one;                  // replies come from a pool; these files are read, changed and written back
    const QMutexLocker hold(&one);
    const auto r = std::find_if(book().begin(), book().end(), [&](const Role &x) { return role == x.id; });
    const Desk d;
    if (r == book().end() || !d.apps.contains(id)) throw std::runtime_error("esa aplicación ya no está instalada");

    // What was there before the first change, so that removing NOCTRA can put it back.
    const QString memo = Paths::state() + "/apps-before.json";
    QJsonObject before = QJsonDocument::fromJson(slurp(memo).toUtf8()).object();
    auto note = [&](const QString &file, const QString &key, const QJsonValue &was, const QString &ours) {
        QJsonObject f = before[file].toObject(), e = f[key].toObject();
        if (!e.contains("before")) e["before"] = was;
        e["ours"] = ours; f[key] = e; before[file] = f;
    };
    QMap<QString, QString> files;                               // path -> new text

    if (r->types.isEmpty()) {
        const QString file = configHome() + "/xdg-terminals.list", old = slurp(file);
        QStringList keep;
        for (const QString &l : old.split('\n', Qt::SkipEmptyParts)) if (l.trimmed() != id) keep << l;
        files[file] = id + "\n" + (keep.isEmpty() ? "" : keep.join('\n') + "\n");
        note(file, "", QFile::exists(file) ? QJsonValue(old) : QJsonValue(), files[file]);
    } else {
        QMap<QString, QString> keys;
        for (const QString &t : r->types)
            if (t == r->types.first() || d.apps[id].types.contains(t) || t == "x-scheme-handler/about" || t == "x-scheme-handler/unknown") keys[t] = id;
        // A per-desktop list outranks the common one: it only changes where it already speaks.
        QStringList places;
        for (const QString &n : list("XDG_CURRENT_DESKTOP", "")) places << configHome() + "/" + n.toLower() + "-mimeapps.list";
        places << configHome() + "/mimeapps.list";
        for (const QString &p : places) {
            const auto has = values(p, "Default Applications");
            QMap<QString, QString> mine;
            for (auto k = keys.begin(); k != keys.end(); ++k) if (p == places.last() || has.contains(k.key())) mine[k.key()] = k.value();
            if (mine.isEmpty()) continue;
            files[p] = edited(slurp(p), mine);
            for (auto k = mine.begin(); k != mine.end(); ++k) note(p, k.key(), has.contains(k.key()) ? QJsonValue(has[k.key()]) : QJsonValue(), k.value());
        }
    }
    if (!writeFile(memo, QJsonDocument(before).toJson())) throw std::runtime_error("no se pudo guardar el estado anterior");
    for (auto f = files.begin(); f != files.end(); ++f) if (!writeFile(f.key(), f.value().toUtf8())) throw std::runtime_error(("no se pudo escribir " + f.key()).toStdString());
    return roles();
}

} // namespace noctra::apps
