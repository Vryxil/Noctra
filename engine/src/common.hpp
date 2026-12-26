#pragma once
#include <QtCore>
#include <functional>

// Shared plumbing for the companion process. Every module talks to the shell
// through these two calls; nothing else may write to stdout.
namespace noctra {

void emitEvent(const QString &name, const QJsonValue &data);

using Reply = std::function<void(const QJsonValue &data)>;
using Fail = std::function<void(const QString &reason)>;

struct Paths {
    static QString env(const char *name, const QString &fallback) {
        const QString v = qEnvironmentVariable(name);
        return v.isEmpty() ? QDir::homePath() + fallback : v;
    }
    static QString config() { return env("XDG_CONFIG_HOME", "/.config") + "/noctra"; }
    static QString state() { return env("XDG_STATE_HOME", "/.local/state") + "/noctra"; }
    static QString cache() { return env("XDG_CACHE_HOME", "/.cache") + "/noctra"; }
    static QString data() { return env("XDG_DATA_HOME", "/.local/share") + "/noctra"; }
    static QString runtime() {
        const QString r = qEnvironmentVariable("XDG_RUNTIME_DIR");
        return (r.isEmpty() ? cache() : r) + "/noctra";
    }
};

inline QString expand(QString p) {
    if (p.startsWith("file://")) p = QUrl(p).toLocalFile();
    if (p == "~" || p.startsWith("~/")) p.replace(0, 1, QDir::homePath());
    return p;
}

// Atomic write; optionally private to the user. Returns false on failure.
bool writeFile(const QString &path, const QByteArray &data, bool priv = false);

} // namespace noctra
