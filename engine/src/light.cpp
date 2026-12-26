#include "light.hpp"
#include <QDBusConnection>
#include <QDBusMessage>
#include <QDBusPendingCall>
#include <QStandardPaths>
#include <cmath>

namespace noctra {
namespace {
QString line(const QString &p) {
    QFile f(p);
    return f.open(QIODevice::ReadOnly) ? QString::fromUtf8(f.readAll()).trimmed() : QString();
}
// VCP codes worth exposing, from the MCCS standard.
const QMap<int, QString> kNames{{0x10, "brillo"}, {0x12, "contraste"}, {0x14, "preset"}, {0x16, "rojo"}, {0x18, "verde"}, {0x1A, "azul"}, {0x62, "volumen"}, {0x87, "nitidez"}};
}

Light::Light(QObject *parent) : QObject(parent) {
    // sysfs attributes notify through poll/inotify when the firmware or another
    // program changes brightness; coalesce bursts from held keys.
    m_settle.setSingleShot(true);
    m_settle.setInterval(30);
    connect(&m_settle, &QTimer::timeout, this, [this] {
        bool moved = false;
        for (Display &d : m_displays) {
            if (d.kind != "backlight") continue;
            const int v = line(d.sysfs + "/brightness").toInt();
            if (v != d.features[0x10].value) { d.features[0x10].value = v; moved = true; }
        }
        if (moved) announce();
    });
    connect(&m_watch, &QFileSystemWatcher::fileChanged, this, [this](const QString &p) {
        if (!m_watch.files().contains(p)) m_watch.addPath(p);
        m_settle.start();
    });
}

void Light::detectBacklight() {
    m_displays.removeIf([](const Display &d) { return d.kind == "backlight"; });
    for (const QString &n : QDir("/sys/class/backlight").entryList(QDir::Dirs | QDir::NoDotAndDotDot)) {
        Display d;
        d.id = "backlight:" + n;
        d.kind = "backlight";
        d.sysfs = "/sys/class/backlight/" + n;
        d.name = "Panel integrado";
        // .../card1-eDP-1/amdgpu_bl1 -> connector eDP-1
        static const QRegularExpression conn(R"(card\d+-([A-Za-z]+-[\w-]+))");
        if (const auto m = conn.match(QFileInfo(d.sysfs).canonicalFilePath()); m.hasMatch()) d.connector = m.captured(1);
        Feature f;
        f.code = 0x10;
        f.max = line(d.sysfs + "/max_brightness").toInt();
        f.value = line(d.sysfs + "/brightness").toInt();
        if (f.max <= 0) continue;
        d.features[0x10] = f;
        m_displays.prepend(d);
        m_watch.addPath(d.sysfs + "/brightness");
        if (QFile::exists(d.sysfs + "/actual_brightness")) m_watch.addPath(d.sysfs + "/actual_brightness");
    }
}

void Light::detect(bool ddc, Reply reply) {
    detectBacklight();
    if (!ddc) { m_ddcState = "desactivado"; m_displays.removeIf([](auto &d) { return d.kind == "ddc"; }); reply(snapshot()); announce(); return; }
    if (QStandardPaths::findExecutable("ddcutil").isEmpty()) { m_ddcState = "ddcutil no está instalado"; reply(snapshot()); announce(); return; }
    m_ddcState = "detectando";
    announce();
    run({{"detect", "--terse"}, [this, reply](int code, const QString &out) {
        Q_UNUSED(code)
        parseDetect(out, reply);
    }, -1, {}});
}

void Light::parseDetect(const QString &out, Reply reply) {
    m_displays.removeIf([](auto &d) { return d.kind == "ddc"; });
    Display cur;
    bool valid = false;
    auto commit = [&] { if (valid && cur.bus >= 0) m_displays.append(cur); cur = {}; valid = false; };
    for (const QString &raw : out.split('\n')) {
        const QString l = raw.trimmed();
        if (!raw.startsWith(' ') && !l.isEmpty()) { commit(); valid = l.startsWith("Display "); cur.kind = "ddc"; continue; }
        const QString v = l.section(':', 1).trimmed();
        if (l.startsWith("I2C bus:")) { cur.bus = v.section("i2c-", 1).toInt(); cur.id = "ddc:" + QString::number(cur.bus); }
        else if (l.startsWith("DRM") && l.contains("connector")) cur.connector = v.section('-', 1);
        else if (l.startsWith("Monitor:")) cur.name = v.section(':', 1, 1).isEmpty() ? v : v.section(':', 1, 1);
    }
    commit();
    int first = -1, total = 0;
    for (int i = 0; i < m_displays.size(); ++i) if (m_displays[i].kind == "ddc") { if (first < 0) first = i; ++total; }
    if (!total) {
        m_ddcState = QDir("/dev").entryList({"i2c-*"}, QDir::System).isEmpty() ? "módulo i2c-dev no cargado" : "ningún monitor responde a DDC/CI";
        reply(snapshot());
        announce();
        return;
    }
    auto step = std::make_shared<std::function<void(int)>>();
    *step = [this, step, reply](int i) {
        if (i >= m_displays.size()) { m_ddcState = "listo"; reply(snapshot()); announce(); QTimer::singleShot(0, this, [step] { *step = nullptr; }); return; }
        queryFeatures(i, [this, step, i] { announce(); (*step)(i + 1); });
    };
    (*step)(first);
}

void Light::queryFeatures(int index, std::function<void()> done) {
    const int bus = m_displays[index].bus;
    run({{"capabilities", "--bus", QString::number(bus)}, [=, this](int, const QString &caps) {
        // Capabilities say which features exist and which presets are valid.
        QSet<int> has;
        QJsonArray presets;
        int code = -1;
        static const QRegularExpression feat(R"(^\s*Feature:\s*([0-9A-Fa-f]{2})\b)"), val(R"(^\s*([0-9A-Fa-f]{2}):\s*(.+)$)");
        for (const QString &l : caps.split('\n')) {
            if (const auto m = feat.match(l); m.hasMatch()) { code = m.captured(1).toInt(nullptr, 16); has.insert(code); }
            else if (const auto v = val.match(l); v.hasMatch() && code == 0x14) presets.append(QJsonObject{{"value", v.captured(1).toInt(nullptr, 16)}, {"label", v.captured(2).trimmed()}});
        }
        QStringList args{"getvcp"};
        for (int c : kNames.keys()) if (has.isEmpty() ? c == 0x10 || c == 0x12 : has.contains(c)) args << QString::number(c, 16).rightJustified(2, '0');
        if (args.size() == 1) { done(); return; }
        args << "--bus" << QString::number(bus) << "--terse";
        run({args, [=, this](int, const QString &out) {
            static const QRegularExpression cont(R"(^VCP ([0-9A-Fa-f]{2}) C (\d+) (\d+))"), choice(R"(^VCP ([0-9A-Fa-f]{2}) SNC x([0-9A-Fa-f]+))");
            for (Display &d : m_displays) {
                if (d.bus != bus) continue;
                for (const QString &l : out.split('\n')) {
                    if (const auto m = cont.match(l); m.hasMatch() && m.captured(3).toInt() > 0) {
                        const int c = m.captured(1).toInt(nullptr, 16);
                        d.features[c] = {c, m.captured(2).toInt(), m.captured(3).toInt(), false, {}};
                    } else if (const auto s = choice.match(l); s.hasMatch()) {
                        const int c = s.captured(1).toInt(nullptr, 16);
                        if (c == 0x14 && !presets.isEmpty()) d.features[c] = {c, s.captured(2).toInt(nullptr, 16), 0, true, presets};
                    }
                }
            }
            done();
        }, bus, {}});
    }, bus, {}});
}

// ddcutil calls are strictly serialised: concurrent access to an I2C bus
// corrupts replies. Pending writes to the same control collapse to the last.
void Light::run(Job job) {
    if (!job.merge.isEmpty())
        for (Job &q : m_queue) if (q.merge == job.merge) { q = std::move(job); return; }
    m_queue.append(std::move(job));
    pump();
}
void Light::pump() {
    if (m_busy || m_queue.isEmpty()) return;
    m_busy = true;
    const Job job = m_queue.takeFirst();
    auto *p = new QProcess(this);
    auto *limit = new QTimer(p);
    limit->setSingleShot(true);
    connect(limit, &QTimer::timeout, p, &QProcess::kill);
    limit->start(20000);
    connect(p, &QProcess::finished, this, [=, this](int code) {
        const QString out = QString::fromUtf8(p->readAllStandardOutput());
        p->deleteLater();
        m_busy = false;
        job.done(code, out);
        pump();
    });
    connect(p, &QProcess::errorOccurred, this, [=, this](QProcess::ProcessError e) {
        if (e != QProcess::FailedToStart) return;
        p->deleteLater();
        m_busy = false;
        job.done(-1, {});
        pump();
    });
    p->start("ddcutil", job.args);
}

void Light::set(const QString &id, int code, double value, Reply reply, Fail fail) {
    for (Display &d : m_displays) {
        if (d.id != id) continue;
        if (!d.features.contains(code)) return fail("el monitor no ofrece ese control");
        Feature &f = d.features[code];
        const int raw = f.choice ? int(value) : qBound(code == 0x10 && d.kind == "backlight" ? qMax(1, f.max / 100) : 0, int(std::lround(value * f.max)), f.max);
        f.value = raw;
        if (d.kind == "backlight") {
            // logind grants the active session write access: no root, no setuid.
            QDBusMessage m = QDBusMessage::createMethodCall("org.freedesktop.login1", "/org/freedesktop/login1/session/auto", "org.freedesktop.login1.Session", "SetBrightness");
            m << "backlight" << QFileInfo(d.sysfs).fileName() << uint(raw);
            auto *w = new QDBusPendingCallWatcher(QDBusConnection::systemBus().asyncCall(m), this);
            connect(w, &QDBusPendingCallWatcher::finished, this, [=, this] {
                if (w->isError()) {
                    QFile direct(d.sysfs + "/brightness");   // udev rules may grant write access instead
                    if (direct.open(QIODevice::WriteOnly) && direct.write(QByteArray::number(raw)) > 0) reply(snapshot());
                    else fail("logind: " + w->error().message());
                } else reply(snapshot());
                w->deleteLater();
            });
        } else {
            run({{"setvcp", QString::number(code, 16).rightJustified(2, '0'), QString::number(raw), "--bus", QString::number(d.bus), "--noverify"},
                 [=, this](int rc, const QString &) { rc == 0 ? reply(snapshot()) : fail("ddcutil devolvió un error"); }, d.bus, d.id + ':' + QString::number(code)});
        }
        announce();
        return;
    }
    fail("pantalla desconocida: " + id);
}

QJsonObject Light::snapshot() const {
    QJsonArray a;
    for (const Display &d : m_displays) {
        QJsonArray fs;
        for (const Feature &f : d.features)
            fs.append(QJsonObject{{"code", f.code}, {"key", kNames.value(f.code)}, {"value", f.value}, {"max", f.max},
                                  {"ratio", f.max ? double(f.value) / f.max : 0}, {"choice", f.choice}, {"options", f.options}});
        a.append(QJsonObject{{"id", d.id}, {"name", d.name}, {"connector", d.connector}, {"kind", d.kind}, {"features", fs}});
    }
    return {{"displays", a}, {"ddc", m_ddcState}};
}

} // namespace noctra
