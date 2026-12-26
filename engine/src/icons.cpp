#include "icons.hpp"
#include <QDir>
#include <QJsonObject>
#include <QRegularExpression>
#include <QSet>
#include <QSettings>
#include <QStandardPaths>

static QString sample(const QString &root, const QStringList &dirs, const QString &name) {
    // Largest directory first; scalable counts as large.
    QString best;
    int rank = -1;
    static const QRegularExpression num("(\\d+)");
    for (const QString &d : dirs) {
        const auto m = num.match(d);
        const int r = d.contains("scalable") ? 96 : d.contains("symbolic") || d.contains("@") ? -1 : m.hasMatch() ? qMin(m.captured(1).toInt(), 128) : 1;
        if (r <= rank) continue;
        for (const char *e : {".svg", ".png"})
            if (const QString f = root + "/" + d + "/" + name + e; QFile::exists(f)) { best = f; rank = r; break; }
    }
    return best;
}

QJsonArray iconThemes() {
    QStringList roots{QDir::homePath() + "/.icons"};
    for (const QString &d : QStandardPaths::standardLocations(QStandardPaths::GenericDataLocation)) roots << d + "/icons";
    QJsonArray out;
    QSet<QString> seen;
    for (const QString &root : roots) for (const QString &id : QDir(root).entryList(QDir::Dirs | QDir::NoDotAndDotDot, QDir::Name | QDir::IgnoreCase)) {
        const QString base = root + "/" + id;
        if (seen.contains(id) || id == "hicolor" || id == "Noctra" || id == "default" || !QFile::exists(base + "/index.theme")) continue;
        QSettings ini(base + "/index.theme", QSettings::IniFormat);
        ini.beginGroup("Icon Theme");
        const QStringList dirs = ini.value("Directories").toStringList();
        if (dirs.isEmpty() || ini.value("Hidden").toString() == "true") continue;       // cursor-only or internal
        QJsonArray samples;
        for (const char *n : {"folder", "folder-documents", "text-x-generic", "system-file-manager", "utilities-terminal"})
            if (const QString f = sample(base, dirs, n); !f.isEmpty()) samples.append(f);
        if (samples.isEmpty() && ini.value("Inherits").toString().isEmpty()) continue;
        seen.insert(id);
        out.append(QJsonObject{{"id", id}, {"name", ini.value("Name", id).toString()}, {"inherits", ini.value("Inherits").toStringList().join(", ")}, {"samples", samples}});
    }
    return out;
}
