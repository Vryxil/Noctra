#pragma once
#include "common.hpp"
#include <QFileSystemWatcher>
#include <QTimer>

namespace noctra {

// Wallpaper index: walks the configured folders, measures each image once
// (size, dominant hue, luminance) and keeps thumbnails on disk.
class Library : public QObject {
    Q_OBJECT
public:
    explicit Library(QObject *parent = nullptr);
    void scan(const QStringList &dirs, Reply reply);
    static QJsonArray import(const QStringList &files, const QString &dest);
    // Gone for good, without passing through the trash.
    static bool erase(const QString &path, const QStringList &roots, const QString &own);
    const QStringList &dirs() const { return m_dirs; }

private:
    void launch();
    QStringList m_dirs;
    QFileSystemWatcher m_watch;
    QTimer m_debounce;
    int m_generation = 0;
};

} // namespace noctra
