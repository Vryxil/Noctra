cmake_minimum_required(VERSION 3.22)
project(noctrad VERSION 1.0 LANGUAGES C CXX)

set(CMAKE_CXX_STANDARD 20)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_AUTOMOC ON)
if(NOT CMAKE_BUILD_TYPE)
  set(CMAKE_BUILD_TYPE Release)
endif()

find_package(Qt6 6.6 REQUIRED COMPONENTS Core Gui DBus)
find_package(PkgConfig REQUIRED)
pkg_check_modules(WAYLAND REQUIRED IMPORTED_TARGET wayland-client)
pkg_get_variable(WP_DIR wayland-protocols pkgdatadir)
pkg_get_variable(SCANNER wayland-scanner wayland_scanner)

set(XML ${WP_DIR}/staging/ext-data-control/ext-data-control-v1.xml)
set(GEN ${CMAKE_CURRENT_BINARY_DIR}/ext-data-control-v1)
add_custom_command(OUTPUT ${GEN}.h COMMAND ${SCANNER} client-header ${XML} ${GEN}.h DEPENDS ${XML})
add_custom_command(OUTPUT ${GEN}.c COMMAND ${SCANNER} private-code ${XML} ${GEN}.c DEPENDS ${XML})

add_executable(noctrad
  src/main.cpp src/color.cpp src/theme.cpp src/cursor.cpp src/library.cpp src/clipboard.cpp
  src/perf.cpp src/light.cpp src/edid.cpp src/icons.cpp src/session.cpp src/files.cpp src/share.cpp src/polkit.cpp src/apps.cpp src/shot.cpp ${GEN}.h ${GEN}.c)
target_include_directories(noctrad PRIVATE ${CMAKE_CURRENT_BINARY_DIR})
target_compile_options(noctrad PRIVATE $<$<COMPILE_LANGUAGE:CXX>:-Wall -Wextra -fno-plt>)
target_link_libraries(noctrad PRIVATE Qt6::Core Qt6::Gui Qt6::DBus PkgConfig::WAYLAND ${CMAKE_DL_LIBS})
install(TARGETS noctrad RUNTIME DESTINATION bin)
