#pragma once
#include "common.hpp"
#include <QFileSystemWatcher>
#include <QProcess>
#include <QTimer>

namespace noctra {

// Brightness for internal panels (logind + sysfs) and external monitors
// (DDC/CI through ddcutil). Only controls a monitor really reports are listed.
class Light : public QObject {
    Q_OBJECT
public:
    explicit Light(QObject *parent = nullptr);
    void detect(bool ddc, Reply reply);
    void set(const QString &id, int code, double value, Reply reply, Fail fail);
    QJsonObject snapshot() const;

private:
    struct Feature { int code = 0; int value = 0, max = 0; bool choice = false; QJsonArray options; };
    struct Display { QString id, name, connector, kind, sysfs; int bus = -1; QMap<int, Feature> features; };
    struct Job { QStringList args; std::function<void(int, QString)> done; int bus; QString merge; };
    void run(Job job);
    void pump();
    void detectBacklight();
    void parseDetect(const QString &out, Reply reply);
    void queryFeatures(int index, std::function<void()> done);
    void announce() { emitEvent("light", snapshot()); }

    QList<Display> m_displays;
    QList<Job> m_queue;
    bool m_busy = false, m_ddcTried = false;
    QString m_ddcState = "sin comprobar";
    QFileSystemWatcher m_watch;
    QTimer m_settle;
};

} // namespace noctra
