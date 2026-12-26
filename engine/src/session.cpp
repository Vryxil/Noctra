#include "session.hpp"
#include <QDBusArgument>
#include <QDBusConnectionInterface>
#include <QDBusInterface>
#include <QDBusMetaType>
#include <QDBusPendingCallWatcher>
#include <QDBusPendingReply>
#include <QDBusServiceWatcher>
#include <QProcess>
#include <QStandardPaths>

namespace noctra {

static const char *kLogin = "org.freedesktop.login1";

Session::Session(QObject *parent) : QObject(parent) {}

void Session::start() {
    auto bus = QDBusConnection::systemBus();
    if (!bus.isConnected()) return;
    QDBusMessage m = QDBusMessage::createMethodCall(kLogin, "/org/freedesktop/login1/session/auto", "org.freedesktop.DBus.Properties", "Get");
    m << "org.freedesktop.login1.Session" << "Id";
    auto *w = new QDBusPendingCallWatcher(bus.asyncCall(m), this);
    connect(w, &QDBusPendingCallWatcher::finished, this, [this, w] {
        const QDBusPendingReply<QDBusVariant> r = *w;
        w->deleteLater();
        const QString id = r.isValid() ? r.value().variant().toString() : qEnvironmentVariable("XDG_SESSION_ID");
        if (id.isEmpty()) return;
        QDBusMessage g = QDBusMessage::createMethodCall(kLogin, "/org/freedesktop/login1", "org.freedesktop.login1.Manager", "GetSession");
        g << id;
        const QDBusReply<QDBusObjectPath> p = QDBusConnection::systemBus().call(g, QDBus::Block, 1500);
        if (!p.isValid()) return;
        m_path = p.value().path();
        auto b = QDBusConnection::systemBus();
        b.connect(kLogin, m_path, "org.freedesktop.login1.Session", "Lock", this, SLOT(onLock()));
        b.connect(kLogin, m_path, "org.freedesktop.login1.Session", "Unlock", this, SLOT(onUnlock()));
    });
    bus.connect(kLogin, "/org/freedesktop/login1", "org.freedesktop.login1.Manager", "PrepareForSleep", this, SLOT(onSleep(bool)));
    inhibit();
}

void Session::inhibit() {
    QDBusMessage m = QDBusMessage::createMethodCall(kLogin, "/org/freedesktop/login1", "org.freedesktop.login1.Manager", "Inhibit");
    m << "sleep" << "NOCTRA" << "Bloquear la sesión antes de suspender" << "delay";
    auto *w = new QDBusPendingCallWatcher(QDBusConnection::systemBus().asyncCall(m), this);
    connect(w, &QDBusPendingCallWatcher::finished, this, [this, w] {
        const QDBusPendingReply<QDBusUnixFileDescriptor> r = *w;
        if (r.isValid()) m_inhibitor = r.value();
        w->deleteLater();
    });
}

void Session::onSleep(bool before) {
    emitEvent("session.sleep", before);
    if (!before) inhibit();
}

void Session::setLocked(bool locked) {
    if (m_path.isEmpty()) return;
    QDBusMessage m = QDBusMessage::createMethodCall(kLogin, m_path, "org.freedesktop.login1.Session", "SetLockedHint");
    m << locked;
    QDBusConnection::systemBus().asyncCall(m);
}

// The kernel's own capability bits, so no root and no libinput context needed.
QJsonArray Session::touchpads() {
    auto text = [](const QString &p) { QFile f(p); return f.open(QIODevice::ReadOnly) ? QString::fromUtf8(f.readAll()).trimmed() : QString(); };
    auto bit = [](const QString &mask, int n) {
        const QStringList words = mask.split(' ', Qt::SkipEmptyParts);
        const int w = words.size() - 1 - n / 64;
        return w >= 0 && (words[w].toULongLong(nullptr, 16) >> (n % 64) & 1);
    };
    QJsonArray out;
    const QString root = "/sys/class/input/";
    for (const QString &d : QDir(root).entryList({"input*"}, QDir::Dirs)) {
        const QString props = text(root + d + "/properties"), keys = text(root + d + "/capabilities/key");
        if (bit(props, 1) || !bit(keys, 0x145) || !bit(keys, 0x14a)) continue;   // not direct, reports a finger and touch
        const QString name = text(root + d + "/name");
        const int fingers = bit(keys, 0x148) ? 5 : bit(keys, 0x14f) ? 4 : bit(keys, 0x14e) ? 3 : bit(keys, 0x14d) ? 2 : 1;
        out.append(QJsonObject{{"name", name}, {"hypr", name.toLower().replace(' ', '-')}, {"fingers", fingers}, {"clickpad", bit(props, 2)}, {"semiMt", bit(props, 3)}});
    }
    return out;
}

void Session::agenda(int days, Reply reply, QObject *ctx) {
    if (QStandardPaths::findExecutable("khal").isEmpty()) { reply(QJsonObject{{"source", ""}, {"events", QJsonArray()}}); return; }
    auto *p = new QProcess(ctx);
    connect(p, &QProcess::finished, ctx, [p, reply](int code) {
        QJsonArray events;
        for (const QByteArray &l : p->readAllStandardOutput().split('\n'))   // one JSON array per day
            for (const QJsonValue &v : QJsonDocument::fromJson(l).array()) events.append(v);
        reply(QJsonObject{{"source", code == 0 ? "khal" : ""}, {"events", events}, {"error", code == 0 ? "" : QString::fromUtf8(p->readAllStandardError()).left(300)}});
        p->deleteLater();
    });
    QTimer::singleShot(8000, p, &QProcess::kill);
    p->start("khal", {"list", "--json", "title", "--json", "start-date", "--json", "start-time", "--json", "end-time", "--json", "all-day", "--json", "calendar",
                      "--json", "location", "today", QString::number(days) + "d"});
}

// ---------------------------------------------------------------------------

static const char *kPpd = "org.freedesktop.UPower.PowerProfiles", *kPpdPath = "/org/freedesktop/UPower/PowerProfiles";

Power::Power(QObject *parent) : QObject(parent) {}

void Power::start() {
    auto bus = QDBusConnection::systemBus();
    bus.connect(kPpd, kPpdPath, "org.freedesktop.DBus.Properties", "PropertiesChanged", this, SLOT(onChanged(QString,QVariantMap,QStringList)));
    auto *w = new QDBusServiceWatcher(kPpd, bus, QDBusServiceWatcher::WatchForOwnerChange, this);
    connect(w, &QDBusServiceWatcher::serviceOwnerChanged, this, [this] { refresh(); });
    refresh();
}

void Power::refresh() {
    QDBusMessage m = QDBusMessage::createMethodCall(kPpd, kPpdPath, "org.freedesktop.DBus.Properties", "GetAll");
    m << kPpd;
    auto *w = new QDBusPendingCallWatcher(QDBusConnection::systemBus().asyncCall(m), this);
    connect(w, &QDBusPendingCallWatcher::finished, this, [this, w] {
        const QDBusPendingReply<QVariantMap> r = *w;
        w->deleteLater();
        if (!r.isValid()) {
            const bool installed = QFile::exists("/usr/share/dbus-1/system-services/org.freedesktop.UPower.PowerProfiles.service");
            m_state = {{"available", false}, {"installed", installed}, {"reason", r.error().name() == "org.freedesktop.DBus.Error.ServiceUnknown" ? "sin servicio" : r.error().message()}};
        } else {
            const QVariantMap p = r.value();
            auto maps = [](const QVariant &v) {
                QList<QVariantMap> l;
                const QDBusArgument a = v.value<QDBusArgument>();
                a.beginArray();
                while (!a.atEnd()) { QVariantMap e; a >> e; l << e; }
                a.endArray();
                return l;
            };
            QJsonArray profiles, holds;
            for (const QVariantMap &e : maps(p["Profiles"]))
                profiles.append(QJsonObject{{"id", e["Profile"].toString()}, {"platform", e["PlatformDriver"].toString()}, {"cpu", e["CpuDriver"].toString()}});
            for (const QVariantMap &e : maps(p["ActiveProfileHolds"]))
                holds.append(QJsonObject{{"id", e["Profile"].toString()}, {"app", e["ApplicationId"].toString()}, {"reason", e["Reason"].toString()}});
            m_state = {{"available", true}, {"active", p["ActiveProfile"].toString()}, {"profiles", profiles}, {"holds", holds},
                       {"degraded", p["PerformanceDegraded"].toString()}, {"version", p["Version"].toString()}};
        }
        emitEvent("power", m_state);
    });
}

void Power::set(const QString &profile, Reply reply, Fail fail) {
    QDBusMessage m = QDBusMessage::createMethodCall(kPpd, kPpdPath, "org.freedesktop.DBus.Properties", "Set");
    m << kPpd << "ActiveProfile" << QVariant::fromValue(QDBusVariant(profile));
    auto *w = new QDBusPendingCallWatcher(QDBusConnection::systemBus().asyncCall(m), this);
    connect(w, &QDBusPendingCallWatcher::finished, this, [=, this] {
        w->isError() ? fail(w->error().message()) : reply(true);
        w->deleteLater();
        refresh();
    });
}

// ---------------------------------------------------------------------------

void PairingAgent::start() {
    auto bus = QDBusConnection::systemBus();
    if (!bus.isConnected() || !bus.registerObject("/org/noctra/agent", this, QDBusConnection::ExportScriptableSlots)) return;
    auto *w = new QDBusServiceWatcher("org.bluez", bus, QDBusServiceWatcher::WatchForRegistration, this);
    connect(w, &QDBusServiceWatcher::serviceRegistered, this, [this] { registerAgent(); });
    if (bus.interface()->isServiceRegistered("org.bluez")) registerAgent();
}
void PairingAgent::registerAgent() {
    const QDBusObjectPath me("/org/noctra/agent");
    for (const char *method : {"RegisterAgent", "RequestDefaultAgent"}) {
        QDBusMessage m = QDBusMessage::createMethodCall("org.bluez", "/org/bluez", "org.bluez.AgentManager1", method);
        m << QVariant::fromValue(me);
        if (!strcmp(method, "RegisterAgent")) m << "KeyboardDisplay";
        QDBusConnection::systemBus().asyncCall(m);
    }
}
void PairingAgent::ask(const QString &kind, const QDBusObjectPath &device, const QString &code) {
    setDelayedReply(true);
    m_pending = message();
    m_kind = kind;
    emitEvent("bluetooth.pair", QJsonObject{{"kind", kind}, {"device", device.path()}, {"code", code}});
}
QString PairingAgent::RequestPinCode(const QDBusObjectPath &d) { ask("pin", d, {}); return {}; }
uint PairingAgent::RequestPasskey(const QDBusObjectPath &d) { ask("passkey", d, {}); return 0; }
void PairingAgent::RequestConfirmation(const QDBusObjectPath &d, uint k) { ask("confirm", d, QString::number(k).rightJustified(6, '0')); }
void PairingAgent::RequestAuthorization(const QDBusObjectPath &d) { ask("authorize", d, {}); }
void PairingAgent::DisplayPinCode(const QDBusObjectPath &d, const QString &pin) { emitEvent("bluetooth.pair", QJsonObject{{"kind", "display"}, {"device", d.path()}, {"code", pin}}); }
void PairingAgent::DisplayPasskey(const QDBusObjectPath &d, uint k, ushort n) {
    emitEvent("bluetooth.pair", QJsonObject{{"kind", "display"}, {"device", d.path()}, {"code", QString::number(k).rightJustified(6, '0')}, {"entered", n}});
}
void PairingAgent::Cancel() { m_pending = {}; emitEvent("bluetooth.pair", QJsonObject{{"kind", "cancel"}}); }

void PairingAgent::answer(bool accept, const QString &value) {
    if (m_pending.type() != QDBusMessage::MethodCallMessage) return;
    auto bus = QDBusConnection::systemBus();
    if (!accept) bus.send(m_pending.createErrorReply("org.bluez.Error.Rejected", "Rechazado por el usuario"));
    else if (m_kind == "pin") bus.send(m_pending.createReply(value));
    else if (m_kind == "passkey") bus.send(m_pending.createReply(QVariant::fromValue(value.toUInt())));
    else bus.send(m_pending.createReply());
    m_pending = {};
}

} // namespace noctra
