#pragma once
#include "common.hpp"

// Only one program per session may ask for the administrator's password. When
// another one got there first, this asks it to leave.
namespace noctra::polkit {
QJsonValue relieve();             // names of those that left
}
