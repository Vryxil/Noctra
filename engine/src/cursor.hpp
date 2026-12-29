#pragma once
#include "common.hpp"

namespace noctra::cursor {
// The pointer theme, drawn from the palette and written as XCursor files, which
// every toolkit reads. Returns a mark that changes only when its look does.
QString write(const QString &dest, const QJsonObject &tokens);
}
