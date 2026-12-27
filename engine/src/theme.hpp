#pragma once
#include "common.hpp"

namespace noctra::theme {
// Full pipeline: image (or manual accent) -> tokens -> exported files.
// Blocking; run it from a worker thread. Throws std::runtime_error.
QJsonObject generate(const QJsonObject &args);
QJsonObject preview(const QJsonObject &args);      // tokens only, nothing written
QString still(const QString &from, const QString &to);  // a small preview made fit to fill a screen
QString backdropOf(const QString &image);  // where its blurred copy is kept
void poke(const QStringList &hooks);
void announce(bool dark);               // main thread: tell running apps to re-read
}
