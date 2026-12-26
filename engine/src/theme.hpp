#pragma once
#include "common.hpp"

namespace noctra::theme {
// Full pipeline: image (or manual accent) -> tokens -> exported files.
// Blocking; run it from a worker thread. Throws std::runtime_error.
QJsonObject generate(const QJsonObject &args);
QJsonObject preview(const QJsonObject &args);      // tokens only, nothing written
void poke(const QStringList &hooks);
void announce(bool dark);               // main thread: tell running apps to re-read
}
