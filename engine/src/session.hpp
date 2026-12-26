#pragma once
#include "common.hpp"
#include <QDBusConnection>
#include <QDBusContext>
#include <QDBusMessage>
#include <QDBusObjectPath>
#include <QDBusUnixFileDescriptor>
#include <QDBusVariant>

namespace noctra {

// logind: lock/unlock requests and a delay inhibitor, so the lock screen is on
// glass *before* the machine suspends.
class Session : public QObject {
    Q_OBJECT
public:
    explicit Session(QObject *parent = nullptr);
    void start();
    void ready() { m_inhibitor = {}; }            // lock is up, let the system sleep
    void setLocked(bool locked);
    static QJsonArray touchpads();
    static void agenda(int days, Reply reply, QObject *ctx);
private slots:
    void onLock() { emitEvent("session.lock", true); }
    void onUnlock() { emitEvent("session.lock", false); }
    void onSleep(bool before);
private:
    void inhibit();
    QDBusUnixFileDescriptor m_inhibitor;
    QString m_path;
};

// power-profiles-daemon (or any drop-in that owns its bus name).
class Power : public QObject {
    Q_OBJECT
public:
    explicit Power(QObject *parent = nullptr);
    void start();
    void refresh();
    void set(const QString &profile, Reply reply, Fail fail);
    QJsonObject snapshot() const { return m_state; }
private slots:
    void onChanged(const QString &iface, const QVariantMap &, const QStringList &) { if (iface.contains("PowerProfiles")) refresh(); }
private:
    QJsonObject m_state;
};

// BlueZ pairing agent: turns PIN / passkey requests into shell dialogs.
class PairingAgent : public QObject, protected QDBusContext {
    Q_OBJECT
    Q_CLASSINFO("D-Bus Interface", "org.bluez.Agent1")
public:
    explicit PairingAgent(QObject *parent = nullptr) : QObject(parent) {}
    void start();
    void answer(bool accept, const QString &value);
public slots:
    Q_SCRIPTABLE void Release() {}
    Q_SCRIPTABLE QString RequestPinCode(const QDBusObjectPath &device);
    Q_SCRIPTABLE uint RequestPasskey(const QDBusObjectPath &device);
    Q_SCRIPTABLE void DisplayPinCode(const QDBusObjectPath &device, const QString &pin);
    Q_SCRIPTABLE void DisplayPasskey(const QDBusObjectPath &device, uint passkey, ushort entered);
    Q_SCRIPTABLE void RequestConfirmation(const QDBusObjectPath &device, uint passkey);
    Q_SCRIPTABLE void RequestAuthorization(const QDBusObjectPath &device);
    Q_SCRIPTABLE void AuthorizeService(const QDBusObjectPath &, const QString &) {}
    Q_SCRIPTABLE void Cancel();
private:
    void ask(const QString &kind, const QDBusObjectPath &device, const QString &code);
    void registerAgent();
    QDBusMessage m_pending;
    QString m_kind;
};

} // namespace noctra
