#pragma once
#include "common.hpp"

// Default applications, read and written the way the rest of the desktop does:
// MimeType= in .desktop files and the freedesktop mimeapps.list chain.
namespace noctra::apps {

QJsonArray roles();                                     // every role with its options and what is chosen today
QJsonArray choose(const QString &role, const QString &app);
QString current(const QString &type);                   // desktop file id that opens a MIME type, or ""

} // namespace noctra::apps
