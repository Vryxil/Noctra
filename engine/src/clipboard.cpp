#include "clipboard.hpp"
#include "ext-data-control-v1.h"
#include <QColor>
#include <QImage>
#include <cerrno>
#include <cstring>
#include <fcntl.h>
#include <unistd.h>
#include <wayland-client.h>

namespace noctra {
namespace {

constexpr qint64 kTextCap = 2 << 20, kImageCap = 40 << 20;

const ext_data_control_offer_v1_listener offerListener = {
    [](void *d, ext_data_control_offer_v1 *o, const char *mime) { static_cast<Clipboard *>(d)->offers[o].mimes << QString::fromUtf8(mime); }};

const ext_data_control_device_v1_listener deviceListener = {
    [](void *d, ext_data_control_device_v1 *, ext_data_control_offer_v1 *o) {
        static_cast<Clipboard *>(d)->offers.insert(o, {});
        ext_data_control_offer_v1_add_listener(o, &offerListener, d);
    },
    [](void *d, ext_data_control_device_v1 *, ext_data_control_offer_v1 *o) { static_cast<Clipboard *>(d)->onSelection(o); },
    [](void *d, ext_data_control_device_v1 *) { static_cast<Clipboard *>(d)->onDeviceLost(); },
    [](void *d, ext_data_control_device_v1 *, ext_data_control_offer_v1 *o) {   // primary selection: not recorded
        auto *c = static_cast<Clipboard *>(d);
        if (o && o != c->current) { c->offers.remove(o); ext_data_control_offer_v1_destroy(o); }
    }};

const ext_data_control_source_v1_listener sourceListener = {
    [](void *d, ext_data_control_source_v1 *, const char *mime, int32_t fd) { static_cast<Clipboard *>(d)->onSend(mime, fd); },
    [](void *d, ext_data_control_source_v1 *s) { static_cast<Clipboard *>(d)->onCancelled(s); }};

const wl_registry_listener registryListener = {
    [](void *d, wl_registry *r, uint32_t name, const char *iface, uint32_t) {
        auto *c = static_cast<Clipboard *>(d);
        if (!strcmp(iface, wl_seat_interface.name) && !c->seat) c->seat = static_cast<wl_seat *>(wl_registry_bind(r, name, &wl_seat_interface, 1));
        else if (!strcmp(iface, ext_data_control_manager_v1_interface.name))
            c->manager = static_cast<ext_data_control_manager_v1 *>(wl_registry_bind(r, name, &ext_data_control_manager_v1_interface, 1));
    },
    [](void *, wl_registry *, uint32_t) {}};

QString hashOf(const QByteArray &b) { return QCryptographicHash::hash(b, QCryptographicHash::Sha256).toHex().left(24); }

} // namespace

Clipboard::Clipboard(QObject *parent) : QObject(parent) {
    m_notify.setSingleShot(true);
    m_notify.setInterval(40);
    connect(&m_notify, &QTimer::timeout, this, [this] { emitEvent("clipboard", snapshot()); save(); });
    m_expiry.setInterval(10 * 60 * 1000);
    connect(&m_expiry, &QTimer::timeout, this, [this] { const auto n = m_items.size(); prune(); if (n != m_items.size()) changed(); });
}

Clipboard::~Clipboard() {
    if (m_display) wl_display_disconnect(m_display);
}

void Clipboard::configure(const QJsonObject &c) {
    const bool persistBefore = m_persist;
    m_enabled = c["enabled"].toBool(true);
    m_images = c["images"].toBool(true);
    m_guard = c["guard"].toBool(true);
    m_persist = c["persist"].toBool(false);
    m_limit = qBound(10, c["limit"].toInt(120), 1000);
    m_ttlHours = c["ttlHours"].toInt(24);
    m_excluded.clear();
    for (const QJsonValue &v : c["exclude"].toArray()) m_excluded << v.toString().toLower();
    if (!m_loaded || persistBefore != m_persist) {
        if (m_loaded && persistBefore && !m_persist) QFile::remove(Paths::state() + "/clipboard/history.json");
        if (!m_loaded) load();
        m_loaded = true;
    }
    if (m_enabled && !m_display) connectWayland();
    m_expiry.start();
    prune();
    changed();
}

void Clipboard::connectWayland() {
    m_display = wl_display_connect(nullptr);
    if (!m_display) return;
    m_registry = wl_display_get_registry(m_display);
    wl_registry_add_listener(m_registry, &registryListener, this);
    wl_display_roundtrip(m_display);
    if (!manager || !seat) {
        qWarning("clipboard: the compositor does not expose ext-data-control-v1");
        wl_display_disconnect(m_display);
        m_display = nullptr;
        return;
    }
    m_device = ext_data_control_manager_v1_get_data_device(manager, seat);
    ext_data_control_device_v1_add_listener(m_device, &deviceListener, this);
    m_notifier = new QSocketNotifier(wl_display_get_fd(m_display), QSocketNotifier::Read, this);
    connect(m_notifier, &QSocketNotifier::activated, this, [this] {
        if (wl_display_dispatch(m_display) < 0) { m_notifier->setEnabled(false); onDeviceLost(); return; }
        wl_display_flush(m_display);
    });
    wl_display_flush(m_display);
}

void Clipboard::onDeviceLost() { m_device = nullptr; emitEvent("clipboard", snapshot()); }

void Clipboard::onSelection(ext_data_control_offer_v1 *offer) {
    if (current) { offers.remove(current); ext_data_control_offer_v1_destroy(current); }
    current = offer;
    if (!offer || !m_enabled || m_source) return;   // m_source: the selection is ours
    const QStringList mimes = offers[offer].mimes;
    const QString app = m_focus;
    for (const QString &x : std::as_const(m_excluded)) if (!x.isEmpty() && app.contains(x)) { emitEvent("clipboard.skipped", QJsonObject{{"reason", "app"}, {"app", app}}); return; }
    if (mimes.contains("x-kde-passwordManagerHint")) { emitEvent("clipboard.skipped", QJsonObject{{"reason", "secret"}, {"app", app}}); return; }

    QString pick;
    for (const char *m : {"text/plain;charset=utf-8", "UTF8_STRING", "text/plain", "STRING"}) if (mimes.contains(m)) { pick = m; break; }
    const bool files = mimes.contains("text/uri-list");
    if (!files && m_images) {
        // An image wins over its textual alt (browsers offer both).
        for (const char *m : {"image/png", "image/webp", "image/jpeg", "image/bmp"}) if (mimes.contains(m)) { pick = m; break; }
    }
    if (pick.isEmpty()) return;
    receive(offer, pick, pick.startsWith("image/") ? kImageCap : kTextCap, [this, pick, app](const QByteArray &data) { store(pick, data, app); });
}

void Clipboard::receive(ext_data_control_offer_v1 *offer, const QString &mime, qint64 cap, std::function<void(QByteArray)> done) {
    int fds[2];
    if (pipe2(fds, O_CLOEXEC | O_NONBLOCK) < 0) return;
    ext_data_control_offer_v1_receive(offer, mime.toUtf8().constData(), fds[1]);
    wl_display_flush(m_display);
    ::close(fds[1]);
    auto *buf = new QByteArray;
    auto *n = new QSocketNotifier(fds[0], QSocketNotifier::Read, this);
    auto *guard = new QTimer(n);
    guard->setSingleShot(true);
    auto finish = [=](bool ok) {
        n->setEnabled(false);
        ::close(fds[0]);
        n->deleteLater();
        if (ok && !buf->isEmpty()) done(*buf);
        delete buf;
    };
    connect(guard, &QTimer::timeout, this, [finish] { finish(false); });   // a stalled source must not leak the pipe
    guard->start(8000);
    connect(n, &QSocketNotifier::activated, this, [=] {
        char chunk[65536];
        for (;;) {
            const ssize_t r = ::read(fds[0], chunk, sizeof chunk);
            if (r > 0) { buf->append(chunk, r); if (buf->size() > cap) { finish(false); return; } continue; }
            if (r < 0 && (errno == EAGAIN || errno == EINTR)) return;
            finish(r == 0);
            return;
        }
    });
}

bool Clipboard::looksSecret(const QString &s) {
    const QString t = s.trimmed();
    static const QRegularExpression known(
        R"(-----BEGIN [A-Z ]*PRIVATE KEY-----|^(gh[pousr]_|github_pat_|sk-|xox[baprs]-|AKIA|ASIA|glpat-|AIza)|^eyJ[\w-]+\.eyJ[\w-]+\.)");
    if (known.match(t).hasMatch()) return true;
    if (t.size() < 10 || t.size() > 72 || t.contains(QRegularExpression("\\s"))) return false;
    if (t.contains("://") || t.startsWith('/') || t.startsWith('~') || t.contains('@') || t.contains("::")) return false;
    int lower = 0, upper = 0, digit = 0, symbol = 0, turns = 0, prev = -1;
    for (const QChar c : t) {
        const int k = c.isLower() ? 0 : c.isUpper() ? 1 : c.isDigit() ? 2 : 3;
        (k == 0 ? lower : k == 1 ? upper : k == 2 ? digit : symbol)++;
        if (prev >= 0 && prev != k) ++turns;
        prev = k;
    }
    // Password-like: every character class and constantly switching between them.
    return lower && upper && digit && symbol && turns * 10 >= t.size() * 4;
}

void Clipboard::store(const QString &mime, const QByteArray &data, const QString &app) {
    Entry e;
    e.mime = mime;
    e.app = app;
    e.time = QDateTime::currentMSecsSinceEpoch();
    e.bytes = data.size();
    if (mime.startsWith("image/")) {
        const QImage img = QImage::fromData(data);
        if (img.isNull()) return;
        e.kind = "image";
        e.id = hashOf(data);
        e.w = img.width();
        e.h = img.height();
        e.file = dir() + "/" + e.id + "." + mime.section('/', 1);
        if (!QFile::exists(e.file) && !writeFile(e.file, data, true)) return;
    } else {
        const QString s = QString::fromUtf8(data);
        const QString t = s.trimmed();
        if (t.isEmpty()) return;
        if (m_guard && looksSecret(s)) { emitEvent("clipboard.skipped", QJsonObject{{"reason", "pattern"}, {"app", app}}); return; }
        static const QRegularExpression color(R"(^#([0-9a-fA-F]{3}|[0-9a-fA-F]{6}|[0-9a-fA-F]{8})$)"), link(R"(^(https?|ftp|mailto|magnet|file):\S+$)");
        e.kind = color.match(t).hasMatch() ? "color" : link.match(t).hasMatch() ? "link" : "text";
        e.id = hashOf(data);
        e.text = data;
        e.preview = s.left(4000);
    }
    for (int i = 0; i < m_items.size(); ++i)
        if (m_items[i].id == e.id) { e.pinned = m_items[i].pinned; m_items.removeAt(i); break; }
    m_items.prepend(e);
    prune();
    changed();
}

void Clipboard::prune() {
    const qint64 now = QDateTime::currentMSecsSinceEpoch(), ttl = qint64(m_ttlHours) * 3600 * 1000;
    int loose = 0;
    for (int i = 0; i < m_items.size();) {
        const Entry &e = m_items[i];
        if (!e.pinned && (++loose > m_limit || (m_ttlHours > 0 && now - e.time > ttl))) {
            if (!e.file.isEmpty()) QFile::remove(e.file);
            m_items.removeAt(i);
        } else ++i;
    }
    if (m_persist) return;
    // Pictures live in memory, in a folder that sockets and captures need too: they
    // may take a quarter of it, and beyond that the oldest leave. The last one stays.
    const qint64 room = QStorageInfo(dir()).bytesTotal() / 4;
    qint64 used = 0;
    for (int i = 0; room > 0 && i < m_items.size();) {
        const Entry &e = m_items[i];
        if (e.file.isEmpty() || e.pinned || (used += e.bytes) <= room || used == e.bytes) { ++i; continue; }
        used -= e.bytes;
        QFile::remove(e.file);
        m_items.removeAt(i);
    }
}

void Clipboard::changed() { m_notify.start(); }

QJsonObject Clipboard::toJson(const Entry &e) const {
    return {{"id", e.id}, {"kind", e.kind}, {"mime", e.mime}, {"app", e.app}, {"file", e.file}, {"preview", e.preview},
            {"time", e.time}, {"bytes", e.bytes}, {"w", e.w}, {"h", e.h}, {"pinned", e.pinned}};
}

QJsonObject Clipboard::snapshot() const {
    QJsonArray a;
    for (const Entry &e : m_items) a.append(toJson(e));
    return {{"available", available()}, {"enabled", m_enabled}, {"items", a}};
}

// Session-only by default: images live in $XDG_RUNTIME_DIR (tmpfs). Only pinned
// entries, or everything when the user opts in, reach the disk, mode 0600.
QString Clipboard::dir() const {
    const QString d = m_persist ? Paths::state() + "/clipboard" : Paths::runtime() + "/clipboard";
    QDir().mkpath(d);
    QFile::setPermissions(d, QFile::ReadOwner | QFile::WriteOwner | QFile::ExeOwner);
    return d;
}

void Clipboard::save() {
    QJsonArray keep, session;
    for (const Entry &e : std::as_const(m_items)) {
        QJsonObject o = toJson(e);
        o["text"] = QString::fromLatin1(e.text.toBase64());
        o.remove("preview");
        session.append(o);
        if (!e.pinned && !m_persist) continue;
        if (!e.file.isEmpty() && !e.file.startsWith(Paths::state())) {
            const QString kept = Paths::state() + "/clipboard/" + QFileInfo(e.file).fileName();
            QDir().mkpath(Paths::state() + "/clipboard");
            if (!QFile::exists(kept)) { QFile::copy(e.file, kept); QFile::setPermissions(kept, QFile::ReadOwner | QFile::WriteOwner); }
            o["file"] = kept;
        }
        keep.append(o);
    }
    const QString disk = Paths::state() + "/clipboard/history.json";
    if (!keep.isEmpty() || QFile::exists(disk)) writeFile(disk, QJsonDocument(keep).toJson(QJsonDocument::Compact), true);
    writeFile(Paths::runtime() + "/clipboard/session.json", QJsonDocument(session).toJson(QJsonDocument::Compact), true);
}

void Clipboard::load() {
    QSet<QString> seen;
    for (const QString &path : {Paths::runtime() + "/clipboard/session.json", Paths::state() + "/clipboard/history.json"}) {
        QFile f(path);
        if (!f.open(QIODevice::ReadOnly)) continue;
        for (const QJsonValue &v : QJsonDocument::fromJson(f.readAll()).array()) {
            const QJsonObject o = v.toObject();
            Entry e;
            e.id = o["id"].toString(); e.kind = o["kind"].toString(); e.mime = o["mime"].toString(); e.app = o["app"].toString();
            e.file = o["file"].toString(); e.text = QByteArray::fromBase64(o["text"].toString().toLatin1());
            e.time = qint64(o["time"].toDouble()); e.bytes = qint64(o["bytes"].toDouble());
            e.w = o["w"].toInt(); e.h = o["h"].toInt(); e.pinned = o["pinned"].toBool();
            e.preview = QString::fromUtf8(e.text).left(4000);
            if (seen.contains(e.id) || (e.kind == "image" && !QFile::exists(e.file))) continue;
            seen.insert(e.id);
            m_items.append(e);
        }
    }
}

void Clipboard::offerData(const QByteArray &data, const QStringList &mimes) {
    if (!m_device) return;
    ext_data_control_source_v1 *old = m_source;
    m_payload = data;
    m_source = ext_data_control_manager_v1_create_data_source(manager);
    ext_data_control_source_v1_add_listener(m_source, &sourceListener, this);
    for (const QString &m : mimes) ext_data_control_source_v1_offer(m_source, m.toUtf8().constData());
    ext_data_control_device_v1_set_selection(m_device, m_source);
    if (old) ext_data_control_source_v1_destroy(old);
    wl_display_flush(m_display);
}

bool Clipboard::activate(const QString &id) {
    for (int i = 0; i < m_items.size(); ++i) {
        if (m_items[i].id != id) continue;
        Entry e = m_items.takeAt(i);
        if (e.kind == "image") {
            QFile f(e.file);
            if (!f.open(QIODevice::ReadOnly)) return false;
            offerData(f.readAll(), {e.mime});
        } else offerData(e.text, {"text/plain;charset=utf-8", "text/plain", "UTF8_STRING", "STRING", "TEXT"});
        e.time = QDateTime::currentMSecsSinceEpoch();
        m_items.prepend(e);
        changed();
        return true;
    }
    return false;
}

void Clipboard::setText(const QString &text) { offerData(text.toUtf8(), {"text/plain;charset=utf-8", "text/plain", "UTF8_STRING", "STRING"}); }

QString Clipboard::setImage(const QByteArray &png, const QString &app) {
    if (!m_display) connectWayland();          // the history may be off; copying still has to work
    offerData(png, {"image/png"});
    if (!m_enabled || !m_images || !m_device) return {};
    store("image/png", png, app);
    return m_items.isEmpty() ? QString() : m_items.first().file;
}

void Clipboard::onSend(const QByteArray &, int fd) {
    // Pasting a large image into a slow client must not stall the event loop.
    QThreadPool::globalInstance()->start([fd, data = m_payload] {
        qint64 off = 0;
        fcntl(fd, F_SETFL, fcntl(fd, F_GETFL) & ~O_NONBLOCK);
        while (off < data.size()) {
            const ssize_t w = ::write(fd, data.constData() + off, data.size() - off);
            if (w <= 0) { if (errno == EINTR) continue; break; }
            off += w;
        }
        ::close(fd);
    });
}

void Clipboard::onCancelled(ext_data_control_source_v1 *src) {
    ext_data_control_source_v1_destroy(src);
    if (src == m_source) {
        m_source = nullptr;
        m_payload.clear();
        if (current) { auto *o = current; current = nullptr; onSelection(o); }   // someone else copied: record it now
    }
}

bool Clipboard::pin(const QString &id, bool on) {
    for (Entry &e : m_items) if (e.id == id) { e.pinned = on; changed(); return true; }
    return false;
}
bool Clipboard::remove(const QString &id) {
    for (int i = 0; i < m_items.size(); ++i)
        if (m_items[i].id == id) {
            if (!m_items[i].file.isEmpty()) { QFile::remove(m_items[i].file); QFile::remove(Paths::state() + "/clipboard/" + QFileInfo(m_items[i].file).fileName()); }
            m_items.removeAt(i);
            changed();
            return true;
        }
    return false;
}
void Clipboard::clear(bool keepPinned) {
    const auto all = m_items;
    for (const Entry &e : all) if (!keepPinned || !e.pinned) remove(e.id);
    changed();
}

} // namespace noctra
