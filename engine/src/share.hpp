#pragma once
#include "common.hpp"
#include <QDBusConnection>
#include <QDBusContext>
#include <QDBusMessage>
#include <QDBusServiceWatcher>

namespace noctra {

// What to share: OBS, a browser or a call asks for the screen, Hyprland's portal
// runs a picker and reads one line from it. That picker is `noctrad share`: it
// only carries the question to the shell, which is already awake, and the answer back.
class SharePicker : public QObject, protected QDBusContext {
    Q_OBJECT
    Q_CLASSINFO("D-Bus Interface", "org.noctra.Share")
public:
    explicit SharePicker(QObject *parent = nullptr);
    void start();
    void answer(const QString &id, const QString &selection);
    static int ask(bool token);                    // the other end; 75 when nobody is there to answer
public slots:
    QString Pick(const QByteArray &windows, const QByteArray &workspaces, bool token);
private:
    QHash<QString, QDBusMessage> m_open;
    QDBusServiceWatcher m_gone;
    int m_next = 0;
};

} // namespace noctra
