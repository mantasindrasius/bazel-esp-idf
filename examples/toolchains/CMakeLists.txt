# The Milestone 7 probe of the toolchains example: the cmake() target below can only configure
# when the resolved cmake is exactly the pinned binary 4.0.7 — a host-PATH cmake or the
# rules_foreign_cc default (3.31.12) fails the version check. The tiny static library gives the
# rules_foreign_cc output validation an installed lib/cmake_probe.a to expect.
cmake_minimum_required(VERSION 4.0.7)
project(tools_probe NONE LANGUAGES C)

if(NOT CMAKE_VERSION VERSION_EQUAL 4.0.7)
    message(FATAL_ERROR "expected the pinned cmake 4.0.7, got ${CMAKE_VERSION}")
endif()

add_library(cmake_probe STATIC probe.c)
install(TARGETS cmake_probe ARCHIVE DESTINATION lib)
