#pragma once
#include "common.hpp"
#include <QHash>
#include <QThread>
#include <QTimer>

namespace noctra {

// Telemetry sampler. Lives in its own thread and only ticks while somebody is
// subscribed: no visible gauge, no /proc reads.
class Perf : public QObject {
    Q_OBJECT
public:
    Perf();
    static QJsonObject machine();    // static facts, read once
public slots:
    void subscribe(int intervalMs, bool detail);   // detail: per-process table, disks
    void stop();
private:
    struct Cpu { quint64 busy = 0, total = 0; };
    struct Proc { quint64 ticks = 0; };
    void tick();
    QJsonObject cpu();
    QJsonObject memory() const;
    QJsonArray gpus(double dt);
    QJsonArray processes(double dt);
    QJsonArray disks() const;
    void probe();

    QTimer *m_timer = nullptr;
    bool m_detail = false;
    int m_round = 0;
    QElapsedTimer m_clock;
    QVector<Cpu> m_cpu;
    QHash<int, Proc> m_procs;
    QHash<QString, quint64> m_counters;
    QString m_tempFile, m_tempLabel;
    struct Gpu { QString card, driver, name, base, hwmon, idle; bool nvidia = false; int nv = -1; };
    QVector<Gpu> m_gpus;
    QJsonArray m_disks;
};

} // namespace noctra
