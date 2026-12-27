#include "polkit.hpp"
#include <csignal>
#include <sys/stat.h>
#include <unistd.h>

namespace noctra::polkit {

// Programs whose whole job is that window. A desktop that does it among other
// things is not here: closing it would take the desktop away.
static const QSet<QString> kAgents{"hyprpolkitagent", "polkit-gnome-authentication-agent-1", "polkit-kde-authentication-agent-1", "polkit-mate-authentication-agent-1",
                                   "lxqt-policykit-agent", "lxpolkit", "xfce-polkit", "polkit-efl-authentication-agent-1", "soteria"};

QJsonValue relieve() {
    const QByteArray here = "WAYLAND_DISPLAY=" + qgetenv("WAYLAND_DISPLAY");
    QHash<int, QString> told;
    for (const QString &d : QDir("/proc").entryList(QDir::Dirs | QDir::NoDotAndDotDot)) {
        bool ok; const int pid = d.toInt(&ok);
        struct stat st;
        if (!ok || pid == getpid() || ::stat(qPrintable("/proc/" + d), &st) || st.st_uid != getuid()) continue;
        const QString name = QFileInfo(QFile::symLinkTarget("/proc/" + d + "/exe").remove(" (deleted)")).fileName();     // updated since it started
        if (!kAgents.contains(name)) continue;
        QFile env("/proc/" + d + "/environ");               // another session of the same user keeps its own
        if (!env.open(QIODevice::ReadOnly) || !env.readAll().split('\0').contains(here)) continue;
        if (::kill(pid, SIGTERM) == 0) told.insert(pid, name);
    }
    QJsonArray left;
    for (int i = 0; i < 20 && !told.isEmpty(); ++i) {
        QThread::msleep(50);
        for (const int pid : told.keys()) if (::kill(pid, 0) != 0) left.append(told.take(pid));
    }
    return left;
}

} // namespace noctra::polkit
