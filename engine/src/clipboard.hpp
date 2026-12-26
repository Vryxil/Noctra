#pragma once
#include "common.hpp"
#include <QHash>
#include <QSocketNotifier>
#include <QTimer>

struct wl_display; struct wl_registry; struct wl_seat;
struct ext_data_control_manager_v1; struct ext_data_control_device_v1;
struct ext_data_control_offer_v1; struct ext_data_control_source_v1;

namespace noctra {

// Clipboard history over ext-data-control-v1. Speaks Wayland directly so it
// can read the full MIME list *before* touching the contents: anything marked
// secret by a password manager is never read, let alone stored.
class Clipboard : public QObject {
    Q_OBJECT
public:
    explicit Clipboard(QObject *parent = nullptr);
    ~Clipboard() override;
    void configure(const QJsonObject &cfg);
    void setFocus(const QString &appId) { m_focus = appId.toLower(); }
    QJsonObject snapshot() const;
    bool activate(const QString &id);        // put an entry back on the clipboard
    bool pin(const QString &id, bool on);
    bool remove(const QString &id);
    void clear(bool keepPinned);
    void setText(const QString &text);
    QString setImage(const QByteArray &png, const QString &app);   // the file it was remembered in, or ""
    bool available() const { return m_device != nullptr; }

    struct Offer { QStringList mimes; };
    QHash<ext_data_control_offer_v1 *, Offer> offers;
    ext_data_control_offer_v1 *current = nullptr;
    wl_seat *seat = nullptr;
    ext_data_control_manager_v1 *manager = nullptr;
    void onSelection(ext_data_control_offer_v1 *offer);
    void onSend(const QByteArray &mime, int fd);
    void onCancelled(ext_data_control_source_v1 *src);
    void onDeviceLost();

private:
    struct Entry {
        QString id, kind, mime, app, file, preview;   // kind: text | link | color | image
        QByteArray text;
        qint64 time = 0, bytes = 0;
        int w = 0, h = 0;
        bool pinned = false;
    };
    void connectWayland();
    void receive(ext_data_control_offer_v1 *offer, const QString &mime, qint64 cap, std::function<void(QByteArray)> done);
    void store(const QString &mime, const QByteArray &data, const QString &app);
    void offerData(const QByteArray &data, const QStringList &mimes);
    void prune();
    void changed();
    void load();
    void save();
    QString dir() const;
    static bool looksSecret(const QString &s);
    QJsonObject toJson(const Entry &e) const;

    wl_display *m_display = nullptr;
    wl_registry *m_registry = nullptr;
    ext_data_control_device_v1 *m_device = nullptr;
    ext_data_control_source_v1 *m_source = nullptr;
    QSocketNotifier *m_notifier = nullptr;
    QByteArray m_payload;
    QList<Entry> m_items;
    QTimer m_notify, m_expiry;
    QString m_focus;
    // settings
    bool m_enabled = true, m_images = true, m_persist = false, m_guard = true, m_loaded = false;
    int m_limit = 120, m_ttlHours = 24;
    QStringList m_excluded;
};

} // namespace noctra
