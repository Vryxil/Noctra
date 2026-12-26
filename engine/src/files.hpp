#pragma once
#include "common.hpp"
#include <QDBusConnection>
#include <QDBusContext>
#include <QDBusMessage>
#include <QDBusObjectPath>

namespace noctra {

struct FileRule { uint kind = 0; QString text; };                 // 0 glob, 1 mime type
struct FileFilter { QString name; QList<FileRule> rules; };
struct FileChoice { QString id, value; };

// The file dialog of every application that asks the desktop for one:
// Firefox, Chromium, Electron, Flatpak, GTK and Qt through the portal. The
// shell draws it; this class speaks D-Bus and reads the disk.
class FilePortal : public QObject, protected QDBusContext {
    Q_OBJECT
    Q_CLASSINFO("D-Bus Interface", "org.freedesktop.impl.portal.FileChooser")
public:
    explicit FilePortal(QObject *parent = nullptr);
    void start();
    void answer(const QJsonObject &a);
    static QJsonValue list(const QJsonObject &a);
    static QJsonValue recent(const QJsonObject &a);
    static QJsonValue places();
    static QJsonValue check(const QString &path);
    static QJsonValue mkdir(const QString &path);
    void withdraw(const QString &handle);
public slots:
    uint OpenFile(const QDBusObjectPath &handle, const QString &app, const QString &parent, const QString &title, const QVariantMap &options, QVariantMap &results);
    uint SaveFile(const QDBusObjectPath &handle, const QString &app, const QString &parent, const QString &title, const QVariantMap &options, QVariantMap &results);
    uint SaveFiles(const QDBusObjectPath &handle, const QString &app, const QString &parent, const QString &title, const QVariantMap &options, QVariantMap &results);
private:
    struct Ask { QDBusMessage message; QList<FileFilter> filters; QObject *request = nullptr; };
    uint ask(const QString &mode, const QDBusObjectPath &handle, const QString &app, const QString &title, const QVariantMap &options);
    void finish(const QString &handle, uint response, const QVariantMap &results);
    QHash<QString, Ask> m_open;
};

// org.freedesktop.impl.portal.Request: lets the application change its mind.
class FileRequest : public QObject {
    Q_OBJECT
    Q_CLASSINFO("D-Bus Interface", "org.freedesktop.impl.portal.Request")
public:
    FileRequest(FilePortal *p, QString handle) : QObject(p), m_portal(p), m_handle(std::move(handle)) {}
public slots:
    void Close() { m_portal->withdraw(m_handle); }
private:
    FilePortal *m_portal;
    QString m_handle;
};

} // namespace noctra

Q_DECLARE_METATYPE(noctra::FileRule)
Q_DECLARE_METATYPE(noctra::FileFilter)
Q_DECLARE_METATYPE(noctra::FileChoice)
