cmake_minimum_required(VERSION 3.14)
project(kinetik_player LANGUAGES CXX)

set(BINARY_NAME "kinetik_player")

cmake_policy(SET CMP0063 NEW)

set(CMAKE_INSTALL_RPATH "$ORIGIN/lib")

if(FLUTTER_ROOT)
  set(FLUTTER_MANAGED_DIR "${CMAKE_CURRENT_SOURCE_DIR}/flutter")
endif()

add_subdirectory("flutter")
add_subdirectory("runner")
