#pragma once
#include "common.hpp"

// Screenshots. The shell freezes a whole screen; here a piece of it becomes a PNG.
namespace noctra::shot {

struct Result { QByteArray png; QString path; QSize size; QString trouble; };      // trouble: it could not be written, but the image is good

// area and stage are logical; the frame decides how many pixels that really is.
// radius/power follow Hyprland's corner, so a window comes out without its background.
Result cut(const QJsonObject &args);

} // namespace noctra::shot
