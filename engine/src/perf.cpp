#include "perf.hpp"
#include <algorithm>
#include <cmath>
#include <dirent.h>
#include <dlfcn.h>
#include <fcntl.h>
#include <pwd.h>
#include <sys/stat.h>
#include <sys/statvfs.h>
#include <sys/utsname.h>
#include <unistd.h>

namespace noctra {
namespace {

QByteArray slurp(const QString &path, int cap = 65536) {
    const int fd = ::open(path.toLocal8Bit().constData(), O_RDONLY | O_CLOEXEC);
    if (fd < 0) return {};
    QByteArray out(cap, Qt::Uninitialized);
    qint64 n = 0;
    while (n < cap) {
        const ssize_t r = ::read(fd, out.data() + n, cap - n);
        if (r <= 0) break;
        n += r;
    }
    ::close(fd);
    out.truncate(n);
    return out;
}
QString line(const QString &p) { return QString::fromUtf8(slurp(p, 4096)).trimmed(); }
double number(const QString &p, double miss = -1) {
    bool ok;
    const double v = line(p).toDouble(&ok);
    return ok ? v : miss;
}
QStringList dirs(const QString &p, const QStringList &filter = {}) { return QDir(p).entryList(filter, QDir::Dirs | QDir::NoDotAndDotDot, QDir::Name); }

// NVML is loaded on demand so NOCTRA never links or depends on the driver.
struct Nvml {
    using Dev = void *;
    struct Util { unsigned gpu, mem; };
    struct Mem { unsigned long long total, free, used; };
    int (*init)() = nullptr;
    int (*count)(unsigned *) = nullptr;
    int (*handle)(unsigned, Dev *) = nullptr;
    int (*name)(Dev, char *, unsigned) = nullptr;
    int (*util)(Dev, Util *) = nullptr;
    int (*mem)(Dev, Mem *) = nullptr;
    int (*temp)(Dev, int, unsigned *) = nullptr;
    int (*power)(Dev, unsigned *) = nullptr;
    int (*clock)(Dev, int, unsigned *) = nullptr;
    bool ok = false;
    static Nvml &get() {
        static Nvml n;
        static bool tried = false;
        if (tried) return n;
        tried = true;
        void *lib = dlopen("libnvidia-ml.so.1", RTLD_LAZY | RTLD_LOCAL);
        if (!lib) return n;
        auto sym = [&](auto &fn, const char *s) { fn = reinterpret_cast<std::remove_reference_t<decltype(fn)>>(dlsym(lib, s)); return fn != nullptr; };
        n.ok = sym(n.init, "nvmlInit_v2") && sym(n.count, "nvmlDeviceGetCount_v2") && sym(n.handle, "nvmlDeviceGetHandleByIndex_v2") &&
               sym(n.name, "nvmlDeviceGetName") && sym(n.util, "nvmlDeviceGetUtilizationRates") && sym(n.mem, "nvmlDeviceGetMemoryInfo") &&
               sym(n.temp, "nvmlDeviceGetTemperature") && sym(n.power, "nvmlDeviceGetPowerUsage") && sym(n.clock, "nvmlDeviceGetClockInfo") && n.init() == 0;
        return n;
    }
};

QString pciName(const QString &vendor, const QString &device) {
    for (const char *db : {"/usr/share/hwdata/pci.ids", "/usr/share/misc/pci.ids"}) {
        QFile f(db);
        if (!f.open(QIODevice::ReadOnly)) continue;
        bool in = false;
        while (!f.atEnd()) {
            const QByteArray l = f.readLine();
            if (l.startsWith('#') || l.size() < 6) continue;
            if (l[0] != '\t') { if (in) break; in = l.startsWith(vendor.toLatin1()); }
            else if (in && l[1] != '\t' && l.mid(1).startsWith(device.toLatin1())) return QString::fromUtf8(l.mid(7)).trimmed();
        }
    }
    return {};
}

} // namespace

Perf::Perf() = default;

QJsonObject Perf::machine() {
    utsname u{};
    uname(&u);
    QString model, distro = "Linux";
    int threads = 0;
    QSet<QString> cores;
    QString phys;
    for (const QByteArray &l : slurp("/proc/cpuinfo", 1 << 20).split('\n')) {
        const QByteArray v = l.mid(l.indexOf(':') + 1).trimmed();
        if (l.startsWith("model name") && model.isEmpty()) model = QString::fromUtf8(v);
        if (l.startsWith("processor")) ++threads;
        if (l.startsWith("physical id")) phys = v;
        if (l.startsWith("core id")) cores.insert(phys + ":" + v);
    }
    model.remove(QRegularExpression(R"(\((R|TM|r|tm)\)|CPU|Processor|\d+-Core|@.*$)"));
    for (const QByteArray &l : slurp("/etc/os-release").split('\n'))
        if (l.startsWith("PRETTY_NAME=")) distro = QString::fromUtf8(l.mid(12)).remove('"');
    const QString board = line("/sys/class/dmi/id/product_name");
    return {{"kernel", u.release}, {"host", u.nodename}, {"arch", u.machine}, {"distro", distro}, {"cpu", model.simplified()},
            {"threads", threads}, {"cores", cores.isEmpty() ? threads : int(cores.size())}, {"zen", QString(u.release).contains("zen")},
            {"machine", board}, {"user", QString::fromLocal8Bit(qgetenv("USER"))}};
}

void Perf::probe() {
    // CPU temperature: prefer the package sensor of the CPU driver.
    int best = 0;
    for (const QString &h : dirs("/sys/class/hwmon")) {
        const QString base = "/sys/class/hwmon/" + h, name = line(base + "/name");
        const int driver = name == "coretemp" || name == "k10temp" || name == "zenpower" ? 40 : name == "cpu_thermal" ? 30 : name == "acpitz" ? 10 : 0;
        if (!driver) continue;
        for (const QString &f : QDir(base).entryList({"temp*_input"}, QDir::Files, QDir::Name)) {
            const QString label = line(base + "/" + QString(f).replace("_input", "_label"));
            const int rank = driver + (label.startsWith("Package") || label == "Tdie" ? 3 : label == "Tctl" ? 2 : 0);
            if (rank > best) { best = rank; m_tempFile = base + "/" + f; m_tempLabel = label.isEmpty() ? name : label; }
        }
    }
    static const QRegularExpression card("^card\\d+$");
    for (const QString &c : QDir("/sys/class/drm").entryList(QDir::Dirs | QDir::NoDotAndDotDot, QDir::Name)) {
        if (!card.match(c).hasMatch()) continue;
        Gpu g;
        g.card = c;
        g.base = "/sys/class/drm/" + c + "/device";
        g.driver = QFileInfo(QFile::symLinkTarget(g.base + "/driver")).fileName();
        g.nvidia = g.driver == "nvidia";
        g.name = pciName(line(g.base + "/vendor").mid(2), line(g.base + "/device").mid(2));
        if (g.name.contains('[')) g.name = g.name.section('[', 1).section(']', 0, 0);
        if (g.name.isEmpty()) g.name = g.driver.isEmpty() ? c : g.driver;
        const QStringList hw = dirs(g.base + "/hwmon");
        if (!hw.isEmpty()) g.hwmon = g.base + "/hwmon/" + hw.first();
        for (const QString &p : {"/sys/class/drm/" + c + "/gt/gt0/rc6_residency_ms", g.base + "/tile0/gt0/gtidle/idle_residency_ms"})
            if (QFile::exists(p)) g.idle = p;
        m_gpus.append(g);
    }
}

void Perf::subscribe(int interval, bool detail) {
    if (!m_timer) {
        probe();
        m_timer = new QTimer(this);
        m_timer->setTimerType(Qt::CoarseTimer);
        connect(m_timer, &QTimer::timeout, this, &Perf::tick);
    }
    m_detail = detail;
    m_round = 0;
    const bool cold = !m_timer->isActive();
    m_timer->start(qBound(250, interval, 10000));
    if (cold) {
        m_cpu.clear();
        m_procs.clear();
        m_counters.clear();
        m_clock.start();
        cpu();
        if (detail) processes(1);
        // First delta after a short window, so gauges fill immediately.
        QTimer::singleShot(220, this, [this] { if (m_timer->isActive()) tick(); });
    }
}
void Perf::stop() { if (m_timer) m_timer->stop(); m_procs.clear(); }

QJsonObject Perf::cpu() {
    const auto lines = slurp("/proc/stat", 1 << 18).split('\n');
    QJsonArray cores;
    double total = 0;
    int row = 0;
    for (const QByteArray &l : lines) {
        if (!l.startsWith("cpu")) break;
        const auto f = l.simplified().split(' ');
        quint64 sum = 0;
        for (int i = 1; i < f.size() && i <= 8; ++i) sum += f[i].toULongLong();
        const quint64 idle = f.value(4).toULongLong() + f.value(5).toULongLong();
        const Cpu now{sum - idle, sum};
        if (m_cpu.size() <= row) m_cpu.append(now);
        const double dt = double(now.total) - double(m_cpu[row].total);
        const double load = dt > 0 ? std::clamp((double(now.busy) - double(m_cpu[row].busy)) / dt, 0.0, 1.0) : 0;
        m_cpu[row] = now;
        if (row == 0) total = load; else cores.append(std::round(load * 1000) / 1000);
        ++row;
    }
    QJsonArray freq;
    double fmax = 0;
    for (int i = 0; i < cores.size(); ++i) {
        const double khz = number(QString("/sys/devices/system/cpu/cpu%1/cpufreq/scaling_cur_freq").arg(i));
        if (khz > 0) { freq.append(std::round(khz / 1000)); fmax = std::max(fmax, khz / 1000); }
    }
    QJsonObject o{{"load", std::round(total * 1000) / 1000}, {"cores", cores}, {"freq", freq}, {"freqMax", std::round(fmax)}};
    if (!m_tempFile.isEmpty())
        if (const double t = number(m_tempFile); t > 0) { o["temp"] = std::round(t / 100) / 10; o["tempLabel"] = m_tempLabel; }
    o["avg"] = line("/proc/loadavg").section(' ', 0, 2);
    return o;
}

QJsonObject Perf::memory() const {
    QHash<QByteArray, double> m;
    for (const QByteArray &l : slurp("/proc/meminfo").split('\n')) m[l.left(l.indexOf(':'))] = l.mid(l.indexOf(':') + 1).simplified().split(' ').first().toDouble() * 1024;
    return {{"total", m["MemTotal"]}, {"used", m["MemTotal"] - m["MemAvailable"]}, {"cached", m["Cached"] + m["SReclaimable"]},
            {"swapTotal", m["SwapTotal"]}, {"swapUsed", m["SwapTotal"] - m["SwapFree"]}, {"dirty", m["Dirty"]}};
}

QJsonArray Perf::gpus(double dt) {
    QJsonArray out;
    int nv = 0;
    for (Gpu &g : m_gpus) {
        QJsonObject o{{"name", g.name}, {"driver", g.driver}};
        // Reading a runtime-suspended dGPU would wake it and burn battery.
        const QString pm = line(g.base + "/power/runtime_status");
        if (pm == "suspended") { o["asleep"] = true; out.append(o); if (g.nvidia) ++nv; continue; }
        if (g.nvidia) {
            Nvml &n = Nvml::get();
            Nvml::Dev d;
            if (n.ok && n.handle(nv++, &d) == 0) {
                char name[96] = {};
                if (n.name(d, name, sizeof name) == 0) o["name"] = QString::fromUtf8(name).remove("NVIDIA ").remove("GeForce ");
                Nvml::Util u{};
                Nvml::Mem m{};
                unsigned v = 0;
                if (n.util(d, &u) == 0) { o["busy"] = u.gpu / 100.0; o["source"] = "NVML"; }
                if (n.mem(d, &m) == 0) { o["vramTotal"] = double(m.total); o["vramUsed"] = double(m.used); }
                if (n.temp(d, 0, &v) == 0) o["temp"] = int(v);
                if (n.power(d, &v) == 0) o["power"] = std::round(v / 100.0) / 10;
                if (n.clock(d, 0, &v) == 0) o["freq"] = int(v);
            }
        } else {
            if (const double b = number(g.base + "/gpu_busy_percent"); b >= 0) { o["busy"] = b / 100; o["source"] = "sysfs"; }
            else if (!g.idle.isEmpty()) {
                const quint64 idle = quint64(number(g.idle, 0)), before = m_counters.value(g.idle, idle);
                m_counters[g.idle] = idle;
                o["busy"] = std::clamp(1 - double(idle - before) / (dt * 1000), 0.0, 1.0);
                o["source"] = "residencia RC6";
            }
            if (const double t = number(g.base + "/mem_info_vram_total"); t > 0) { o["vramTotal"] = t; o["vramUsed"] = number(g.base + "/mem_info_vram_used", 0); }
            for (const QString &f : {"/sys/class/drm/" + g.card + "/gt_act_freq_mhz", g.base + "/tile0/gt0/freq0/act_freq"})
                if (const double v = number(f); v > 0) o["freq"] = v;
            if (!g.hwmon.isEmpty()) {
                if (const double t = number(g.hwmon + "/temp1_input"); t > 0) o["temp"] = std::round(t / 1000);
                double p = number(g.hwmon + "/power1_average");
                if (p <= 0) p = number(g.hwmon + "/power1_input");
                if (p > 0) o["power"] = std::round(p / 1e5) / 10;
                if (const double v = number(g.hwmon + "/freq1_input"); v > 0) o["freq"] = std::round(v / 1e6);
            }
        }
        out.append(o);
    }
    return out;
}

QJsonArray Perf::processes(double dt) {
    static const long hz = sysconf(_SC_CLK_TCK), page = sysconf(_SC_PAGESIZE), ncpu = std::max(1L, sysconf(_SC_NPROCESSORS_ONLN));
    struct Row { int pid; QByteArray name; double cpu, mem; uint uid; };
    QVector<Row> rows;
    QHash<int, Proc> next;
    DIR *d = opendir("/proc");
    if (!d) return {};
    const int dfd = dirfd(d);
    char path[64], buf[1024];
    while (dirent *e = readdir(d)) {
        const int pid = atoi(e->d_name);
        if (pid <= 0) continue;
        snprintf(path, sizeof path, "%d/stat", pid);
        const int fd = openat(dfd, path, O_RDONLY | O_CLOEXEC);
        if (fd < 0) continue;
        const ssize_t n = read(fd, buf, sizeof buf - 1);
        struct stat st{};
        fstat(fd, &st);
        ::close(fd);
        if (n <= 0) continue;
        buf[n] = 0;
        char *open = strchr(buf, '('), *close = strrchr(buf, ')');
        if (!open || !close) continue;
        unsigned long long ut = 0, stime = 0;
        long rss = 0;
        sscanf(close + 2, "%*c %*d %*d %*d %*d %*d %*u %*u %*u %*u %*u %llu %llu %*d %*d %*d %*d %*d %*d %*u %*u %ld", &ut, &stime, &rss);
        if (rss <= 0) continue;   // kernel threads
        const quint64 ticks = ut + stime;
        next[pid] = {ticks};
        const auto old = m_procs.constFind(pid);
        const double c = old == m_procs.cend() ? 0 : double(ticks - old->ticks) / hz / dt;
        rows.append({pid, QByteArray(open + 1, close - open - 1), std::clamp(c / ncpu, 0.0, 1.0), double(rss) * page, st.st_uid});
    }
    closedir(d);
    m_procs.swap(next);
    // Enough rows to fill both rankings; the table sorts client-side.
    QSet<int> keep;
    auto take = [&](auto cmp) {
        const int n = std::min<int>(24, rows.size());
        std::partial_sort(rows.begin(), rows.begin() + n, rows.end(), cmp);
        for (int i = 0; i < n; ++i) keep.insert(rows[i].pid);
    };
    take([](const Row &a, const Row &b) { return a.mem > b.mem; });
    take([](const Row &a, const Row &b) { return a.cpu > b.cpu; });
    static QHash<uint, QString> users;
    QJsonArray out;
    for (const Row &r : std::as_const(rows)) {
        if (!keep.contains(r.pid)) continue;
        if (!users.contains(r.uid)) { const passwd *pw = getpwuid(r.uid); users[r.uid] = pw ? pw->pw_name : QString::number(r.uid); }
        out.append(QJsonObject{{"pid", r.pid}, {"name", QString::fromUtf8(r.name)}, {"cpu", std::round(r.cpu * 1000) / 1000}, {"mem", r.mem}, {"user", users[r.uid]}, {"mine", r.uid == getuid()}});
    }
    return out;
}

QJsonArray Perf::disks() const {
    static const QSet<QByteArray> real{"ext4", "ext3", "ext2", "btrfs", "xfs", "f2fs", "zfs", "bcachefs", "vfat", "exfat", "ntfs3", "ntfs", "fuseblk", "nfs", "nfs4", "cifs"};
    QJsonArray out;
    QSet<QByteArray> seen;
    for (const QByteArray &l : slurp("/proc/self/mounts", 1 << 18).split('\n')) {
        const auto f = l.split(' ');
        if (f.size() < 3 || !real.contains(f[2]) || seen.contains(f[0])) continue;
        seen.insert(f[0]);
        QByteArray mount = f[1];
        mount.replace("\\040", " ");
        struct statvfs v{};
        if (statvfs(mount.constData(), &v) || !v.f_blocks) continue;
        const double total = double(v.f_blocks) * v.f_frsize, free = double(v.f_bfree) * v.f_frsize;
        out.append(QJsonObject{{"mount", QString::fromUtf8(mount)}, {"dev", QString::fromUtf8(f[0])}, {"fs", QString::fromLatin1(f[2])}, {"total", total}, {"used", total - free}, {"avail", double(v.f_bavail) * v.f_frsize}});
        if (out.size() >= 8) break;
    }
    return out;
}

void Perf::tick() {
    const double dt = std::max(0.05, m_clock.restart() / 1000.0);
    QJsonObject o{{"cpu", cpu()}, {"mem", memory()}, {"gpu", gpus(dt)}, {"dt", dt}, {"uptime", line("/proc/uptime").section(' ', 0, 0).toDouble()}};
    auto rate = [&](const QString &key, quint64 now) {
        const quint64 before = m_counters.value(key, now);
        m_counters[key] = now;
        return now >= before ? std::round(double(now - before) / dt) : 0.0;
    };
    double rd = 0, wr = 0;
    static const QRegularExpression whole("^(sd[a-z]+|nvme\\d+n\\d+|vd[a-z]+|mmcblk\\d+|xvd[a-z]+)$");
    for (const QByteArray &l : slurp("/proc/diskstats", 1 << 18).split('\n')) {
        const auto f = l.simplified().split(' ');
        if (f.size() < 10 || !whole.match(QString::fromLatin1(f[2])).hasMatch()) continue;
        rd += rate("r" + f[2], f[5].toULongLong() * 512);
        wr += rate("w" + f[2], f[9].toULongLong() * 512);
    }
    o["io"] = QJsonObject{{"read", rd}, {"write", wr}};
    QJsonArray nets;
    double rxAll = 0, txAll = 0;
    for (const QByteArray &l : slurp("/proc/net/dev").split('\n').mid(2)) {
        const QByteArray name = l.left(l.indexOf(':')).trimmed();
        const auto f = l.mid(l.indexOf(':') + 1).simplified().split(' ');
        if (name.isEmpty() || name == "lo" || f.size() < 9 || !QFile::exists("/sys/class/net/" + name + "/device")) continue;   // physical links only
        const double rx = rate("rx" + name, f[0].toULongLong()), tx = rate("tx" + name, f[8].toULongLong());
        rxAll += rx; txAll += tx;
        nets.append(QJsonObject{{"name", QString::fromLatin1(name)}, {"rx", rx}, {"tx", tx}, {"rxTotal", f[0].toDouble()}, {"txTotal", f[8].toDouble()}});
    }
    o["net"] = QJsonObject{{"rx", rxAll}, {"tx", txAll}, {"links", nets}};
    if (m_detail) {
        o["procs"] = processes(dt);
        if (m_round++ % 10 == 0) m_disks = disks();
        o["disks"] = m_disks;
    }
    QMetaObject::invokeMethod(qApp, [o] { emitEvent("perf", o); });
}

} // namespace noctra
