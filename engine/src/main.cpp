// noctrad - NOCTRA's single companion process.
//
// Without arguments it speaks JSON lines on stdin/stdout with the shell:
//   -> {"id": 7, "cmd": "theme.generate", "args": {...}}
//   <- {"id": 7, "ok": true, "data": ...}      reply
//   <- {"ev": "perf", "data": ...}             event
// It exits when stdin closes, so it can never outlive the shell.
// `noctrad theme|preview|machine|share` are one-shot commands for scripts.
#include "apps.hpp"
#include "clipboard.hpp"
#include "shot.hpp"
#include "common.hpp"
#include "library.hpp"
#include "light.hpp"
#include "perf.hpp"
#include "session.hpp"
#include "edid.hpp"
#include "icons.hpp"
#include "theme.hpp"
#include "cursor.hpp"
#include "files.hpp"
#include "polkit.hpp"
#include "share.hpp"
#include <QDir>
#include <QCoreApplication>
#include <QSaveFile>
#include <QSocketNotifier>
#include <csignal>
#include <cstdio>
#include <fcntl.h>
#include <malloc.h>
#include <unistd.h>

namespace noctra {

static void put(const QJsonObject &o) {
    static QMutex lock;
    const QByteArray b = QJsonDocument(o).toJson(QJsonDocument::Compact) + '\n';
    QMutexLocker l(&lock);
    fwrite(b.constData(), 1, b.size(), stdout);
    fflush(stdout);
}
void emitEvent(const QString &name, const QJsonValue &data) { put({{"ev", name}, {"data", data}}); }

bool writeFile(const QString &path, const QByteArray &data, bool priv) {
    QDir().mkpath(QFileInfo(path).path());
    QSaveFile f(path);
    if (!f.open(QIODevice::WriteOnly)) return false;
    f.setPermissions(QFile::ReadOwner | QFile::WriteOwner | (priv ? QFile::Permissions() : QFile::ReadGroup | QFile::ReadOther));
    return f.write(data) == data.size() && f.commit();
}

class Daemon : public QObject {
public:
    Daemon() {
        for (const QString &p : {Paths::config(), Paths::state(), Paths::cache(), Paths::runtime()}) QDir().mkpath(p);
        m_perf.moveToThread(&m_perfThread);
        m_perfThread.setObjectName("perf");
        m_perfThread.start(QThread::LowPriority);
        QThreadPool::globalInstance()->setMaxThreadCount(qBound(1, QThread::idealThreadCount() / 2, 4));
        QThreadPool::globalInstance()->setExpiryTimeout(4000);
        m_session.start();
        m_power.start();
        m_agent.start();
        m_share.start();             // before the name they share is on the bus
        m_files.start();

        fcntl(0, F_SETFL, fcntl(0, F_GETFL) | O_NONBLOCK);
        connect(&m_stdin, &QSocketNotifier::activated, this, &Daemon::readInput);
        // another desktop may have left the preference elsewhere
        QFile palette(Paths::state() + "/palette.json");
        if (palette.open(QIODevice::ReadOnly))
            theme::announce(QJsonDocument::fromJson(palette.readAll()).object()["mode"].toString() != "light");
        emitEvent("ready", QJsonObject{{"machine", Perf::machine()}, {"touchpads", Session::touchpads()}});
    }
    ~Daemon() override {
        QMetaObject::invokeMethod(&m_perf, &Perf::stop, Qt::BlockingQueuedConnection);
        m_perfThread.quit();
        m_perfThread.wait();
        QThreadPool::globalInstance()->waitForDone(1500);
    }

private:
    void readInput() {
        char buf[8192];
        for (;;) {
            const ssize_t n = ::read(0, buf, sizeof buf);
            if (n > 0) { m_buffer.append(buf, n); continue; }
            if (n == 0) { qApp->quit(); return; }
            break;
        }
        for (qsizetype nl; (nl = m_buffer.indexOf('\n')) >= 0;) {
            const QByteArray l = m_buffer.left(nl);
            m_buffer.remove(0, nl + 1);
            if (l.trimmed().isEmpty()) continue;
            QJsonParseError err;
            const QJsonObject o = QJsonDocument::fromJson(l, &err).object();
            if (err.error) put({{"ok", false}, {"error", err.errorString()}});
            else handle(o["id"], o["cmd"].toString(), o["args"].toObject());
        }
    }

    // Heavy work leaves the event loop; the reply is posted back to it.
    void async(const QJsonValue &id, std::function<QJsonValue()> fn, std::function<void(const QJsonValue &)> then = {}) {
        QThreadPool::globalInstance()->start([=, this] {
            QJsonObject r{{"id", id}};
            QJsonValue v;
            try { v = fn(); r["ok"] = true; r["data"] = v; }
            catch (const std::exception &e) { r["ok"] = false; r["error"] = QString::fromUtf8(e.what()); }
            QMetaObject::invokeMethod(this, [=] { put(r); if (then && r["ok"].toBool()) then(v); malloc_trim(0); });
        });
    }

    void handle(const QJsonValue &id, const QString &cmd, const QJsonObject &a) {
        const Reply ok = [id](const QJsonValue &v) { put({{"id", id}, {"ok", true}, {"data", v}}); };
        const Fail no = [id](const QString &e) { put({{"id", id}, {"ok", false}, {"error", e}}); };
        auto list = [&](const char *k) { QStringList l; for (const QJsonValue &v : a[k].toArray()) l << v.toString(); return l; };

        if (cmd == "theme.generate") async(id, [a] { return theme::generate(a); }, [](const QJsonValue &v) {
            QStringList h; for (const QJsonValue &x : v["hooks"].toArray()) h << x.toString(); theme::poke(h); theme::announce(v["mode"].toString() != "light"); });
        else if (cmd == "theme.preview") async(id, [a] { return theme::preview(a); });
        else if (cmd == "pointer.write") async(id, [t = a["tokens"].toObject()] { return QJsonValue(cursor::write(Paths::env("XDG_DATA_HOME", "/.local/share") + "/icons/Noctra-Pointer", t)); });
        else if (cmd == "theme.still") async(id, [f = a["from"].toString(), t = a["to"].toString()] { return QJsonValue(theme::still(f, t)); });
        else if (cmd == "apps.roles") async(id, [] { return apps::roles(); });
        else if (cmd == "apps.choose") async(id, [r = a["role"].toString(), x = a["app"].toString()] { return apps::choose(r, x); });
        else if (cmd == "library.scan") m_library.scan(list("dirs"), ok);
        else if (cmd == "library.import") async(id, [files = list("files"), dest = a["dest"].toString()] { return Library::import(files, dest); });
        else if (cmd == "library.erase") async(id, [p = a["path"].toString(), own = a["own"].toString(), dirs = m_library.dirs()] { return Library::erase(p, dirs, own); });
        else if (cmd == "perf.start") { const int ms = a["interval"].toInt(1000); const bool d = a["detail"].toBool();
            QMetaObject::invokeMethod(&m_perf, [this, ms, d] { m_perf.subscribe(ms, d); }); ok(true); }
        else if (cmd == "perf.stop") { QMetaObject::invokeMethod(&m_perf, &Perf::stop); ok(true); }
        else if (cmd == "proc.signal") {
            const int pid = a["pid"].toInt(), sig = a["force"].toBool() ? SIGKILL : SIGTERM;
            pid > 1 && ::kill(pid, sig) == 0 ? ok(true) : no(QString::fromLocal8Bit(strerror(errno)));
        }
        else if (cmd == "clipboard.configure") { m_clip.configure(a); ok(m_clip.available()); }
        else if (cmd == "clipboard.focus") m_clip.setFocus(a["app"].toString());
        else if (cmd == "clipboard.copy") m_clip.activate(a["id"].toString()) ? ok(true) : no("la entrada ya no existe");
        else if (cmd == "clipboard.text") { m_clip.setText(a["text"].toString()); ok(true); }
        else if (cmd == "shot.save") {
            // Cutting and encoding happen aside; the clipboard belongs to this thread.
            QThreadPool::globalInstance()->start([=, this] {
                shot::Result r; QString bad;
                try { r = shot::cut(a); } catch (const std::exception &e) { bad = QString::fromUtf8(e.what()); }
                QMetaObject::invokeMethod(this, [=, this] {
                    if (r.png.isEmpty()) { no(bad); return; }
                    const bool copy = a["copy"].toBool(true) || !r.trouble.isEmpty();
                    const QString kept = copy ? m_clip.setImage(r.png, "Captura") : QString();
                    ok(QJsonObject{{"path", r.path}, {"kept", kept}, {"trouble", r.trouble}, {"copied", copy && m_clip.available()}, {"w", r.size.width()}, {"h", r.size.height()}});
                    malloc_trim(0);
                });
            });
        }
        else if (cmd == "clipboard.pin") ok(m_clip.pin(a["id"].toString(), a["on"].toBool()));
        else if (cmd == "clipboard.remove") ok(m_clip.remove(a["id"].toString()));
        else if (cmd == "clipboard.clear") { m_clip.clear(a["keepPinned"].toBool(true)); ok(true); }
        else if (cmd == "light.detect") m_light.detect(a["ddc"].toBool(true), ok);
        else if (cmd == "light.set") m_light.set(a["display"].toString(), a["code"].toInt(0x10), a["value"].toDouble(), ok, no);
        else if (cmd == "power.get") { m_power.refresh(); ok(m_power.snapshot()); }
        else if (cmd == "power.set") m_power.set(a["profile"].toString(), ok, no);
        else if (cmd == "session.ready") { m_session.ready(); ok(true); }
        else if (cmd == "session.locked") { m_session.setLocked(a["on"].toBool()); ok(true); }
        else if (cmd == "bluetooth.answer") { m_agent.answer(a["accept"].toBool(), a["value"].toString()); ok(true); }
        else if (cmd == "input.touchpads") ok(Session::touchpads());
        else if (cmd == "display.caps") ok(displayCapabilities());
        else if (cmd == "icons.themes") ok(iconThemes());
        else if (cmd == "files.list") async(id, [a] { return FilePortal::list(a); });
        else if (cmd == "files.recent") async(id, [a] { return FilePortal::recent(a); });
        else if (cmd == "files.places") async(id, [] { return FilePortal::places(); });
        else if (cmd == "files.check") async(id, [p = a["path"].toString()] { return FilePortal::check(p); });
        else if (cmd == "files.mkdir") async(id, [p = a["path"].toString()] { return FilePortal::mkdir(p); });
        else if (cmd == "files.answer") { m_files.answer(a); ok(true); }
        else if (cmd == "share.answer") { m_share.answer(a["id"].toString(), a["selection"].toString()); ok(true); }
        else if (cmd == "polkit.relieve") async(id, [] { return polkit::relieve(); });
        else if (cmd == "calendar.agenda") Session::agenda(a["days"].toInt(14), ok, this);
        else no("orden desconocida: " + cmd);
    }

    QSocketNotifier m_stdin{0, QSocketNotifier::Read};
    QByteArray m_buffer;
    QThread m_perfThread;
    Perf m_perf;
    Library m_library;
    Clipboard m_clip;
    Light m_light;
    Session m_session;
    Power m_power;
    PairingAgent m_agent;
    FilePortal m_files;
    SharePicker m_share;
};

static int oneShot(const QStringList &args) {
    const QString verb = args.value(1);
    if (verb == "machine") { put(Perf::machine()); return 0; }
    if (verb == "touchpads") { put({{"touchpads", Session::touchpads()}}); return 0; }
    if (verb == "share") return SharePicker::ask(args.contains("--allow-token"));
    if (verb == "opens" && args.size() > 2) { printf("%s\n", qPrintable(apps::current(args[2]))); return 0; }
    if (verb != "theme" && verb != "preview") {
        fputs("uso: noctrad                      (modo servicio, JSON por stdin)\n"
              "     noctrad theme  --image F [--accent #hex] [--flavor fiel|vibrante|mineral|mono] [--mode dark|light]\n"
              "                    [--targets kitty,dolphin,hyprland,sddm] [--templates DIR]\n"
              "     noctrad preview --image F [...]\n     noctrad machine | touchpads\n     noctrad opens TIPO | terminal   (qué aplicación lo abre)\n     noctrad share [--allow-token]   (selector de pantalla para xdg-desktop-portal-hyprland)\n", stderr);
        return verb == "--help" || verb == "help" ? 0 : 2;
    }
    QJsonObject a;
    for (int i = 2; i + 1 < args.size(); i += 2) {
        const QString k = args[i].mid(2), v = args[i + 1];
        if (k == "targets") a[k] = QJsonArray::fromStringList(v.split(',', Qt::SkipEmptyParts));
        else if (k == "vars") a[k] = QJsonDocument::fromJson(v.toUtf8()).object();
        else a[k == "sddm" ? "sddmDir" : k] = v;
    }
    try {
        const QJsonObject r = verb == "theme" ? theme::generate(a) : theme::preview(a);
        fputs(QJsonDocument(r).toJson().constData(), stdout);
        QStringList h;
        for (const QJsonValue &x : r["hooks"].toArray()) h << x.toString();
        theme::poke(h);
        return 0;
    } catch (const std::exception &e) { fprintf(stderr, "noctrad: %s\n", e.what()); return 1; }
}

} // namespace noctra

int main(int argc, char **argv) {
    mallopt(M_ARENA_MAX, 2);
    signal(SIGPIPE, SIG_IGN);
    QCoreApplication::setApplicationName("noctrad");
    if (argc > 1) { QCoreApplication app(argc, argv); return noctra::oneShot(app.arguments()); }
    QCoreApplication app(argc, argv);
    noctra::Daemon d;
    return app.exec();
}
