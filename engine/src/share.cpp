#include "share.hpp"
#include <climits>
#include <cstdio>

namespace noctra {

static constexpr auto kService = "org.freedesktop.impl.portal.desktop.noctra";
static constexpr auto kPath = "/org/noctra/Share";
static constexpr auto kInterface = "org.noctra.Share";

// Takes what comes before `mark` and leaves the rest. Null when the mark is missing.
static QByteArray until(QByteArray &s, const char *mark) {
    const qsizetype i = s.indexOf(mark);
    if (i < 0) { s.clear(); return {}; }
    const QByteArray r = s.first(i);
    s.remove(0, i + qsizetype(strlen(mark)));
    return r.isNull() ? QByteArray("") : r;
}

// id[HC>]class[HT>]title[HE>]address[HA>], once per window.
static QJsonArray windows(QByteArray s) {
    QJsonArray out;
    while (!s.isEmpty()) {
        const QByteArray id = until(s, "[HC>]"), cls = until(s, "[HT>]"), title = until(s, "[HE>]"), at = until(s, "[HA>]");
        if (at.isNull()) break;
        bool ok; id.toUInt(&ok);
        const qulonglong a = at.toULongLong();
        if (ok) out.append(QJsonObject{{"id", QString::fromLatin1(id)}, {"app", QString::fromUtf8(cls)}, {"title", QString::fromUtf8(title)}, {"address", a ? QString::number(a, 16) : QString()}});
    }
    return out;
}

// id[HN>]4:name[HM>]1:4:DP-1[HE>], once per workspace. A name may hold any of
// those marks, so it is measured, in bytes, and not searched for.
static QJsonArray workspaces(QByteArray s) {
    QJsonArray out;
    auto measured = [&s](bool &ok) {
        const qsizetype n = until(s, ":").toLongLong(&ok);
        if (!ok || n < 0 || n > s.size()) { ok = false; return QByteArray(); }
        const QByteArray r = s.first(n);
        s.remove(0, n);
        return r;
    };
    while (!s.isEmpty()) {
        bool ok; const QByteArray id = until(s, "[HN>]"); id.toULongLong(&ok);
        if (!ok) break;
        const QByteArray name = measured(ok);
        if (!ok || !s.startsWith("[HM>]")) break;
        s.remove(0, 5);
        int n = until(s, ":").toInt(&ok);
        QJsonArray on;
        for (; ok && n > 0; --n) { const QByteArray o = measured(ok); if (ok) on.append(QString::fromUtf8(o)); }
        if (!ok || !s.startsWith("[HE>]")) break;
        s.remove(0, 5);
        out.append(QJsonObject{{"id", QString::fromLatin1(id)}, {"name", QString::fromUtf8(name)}, {"screens", on}});
    }
    return out;
}

SharePicker::SharePicker(QObject *parent) : QObject(parent) {
    m_gone.setWatchMode(QDBusServiceWatcher::WatchForUnregistration);
    connect(&m_gone, &QDBusServiceWatcher::serviceUnregistered, this, [this](const QString &who) {
        m_gone.removeWatchedService(who);
        for (const QString &id : m_open.keys()) if (m_open[id].service() == who) { m_open.remove(id); emitEvent("share.gone", id); }
    });
}

void SharePicker::start() {
    auto bus = QDBusConnection::sessionBus();
    if (!bus.isConnected()) return;
    m_gone.setConnection(bus);
    bus.registerObject(kPath, this, QDBusConnection::ExportAllSlots);
}

QString SharePicker::Pick(const QByteArray &w, const QByteArray &ws, bool token) {
    setDelayedReply(true);
    const QString id = QString::number(++m_next);
    m_open.insert(id, message());
    m_gone.addWatchedService(message().service());
    emitEvent("share.ask", QJsonObject{{"id", id}, {"windows", windows(w)}, {"workspaces", workspaces(ws)}, {"token", token}});
    return {};
}

void SharePicker::answer(const QString &id, const QString &selection) {
    if (!m_open.contains(id)) return;
    const QDBusMessage m = m_open.take(id);
    m_gone.removeWatchedService(m.service());
    QDBusConnection::sessionBus().send(m.createReply(selection));
}

int SharePicker::ask(bool token) {
    QDBusMessage m = QDBusMessage::createMethodCall(kService, kPath, kInterface, "Pick");
    m.setAutoStartService(false);
    m << qgetenv("XDPH_WINDOW_SHARING_LIST") << qgetenv("XDPH_WORKSPACE_SHARING_LIST_V3") << token;
    const QDBusMessage r = QDBusConnection::sessionBus().call(m, QDBus::Block, INT_MAX);       // someone is choosing: there is no hurry
    if (r.type() != QDBusMessage::ReplyMessage) { fprintf(stderr, "noctrad: %s\n", qPrintable(r.errorMessage())); return 75; }
    const QString s = r.arguments().value(0).toString();
    if (!s.isEmpty()) printf("[SELECTION]%s\n", qPrintable(s));
    return 0;
}

} // namespace noctra
