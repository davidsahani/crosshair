cmake_minimum_required(VERSION 3.26)
project(CrosshairWorkspace)

set(CMAKE_CXX_STANDARD 20)
set(CMAKE_CXX_STANDARD_REQUIRED ON)

# Set the output directory for all targets (executables and libraries)
set(CMAKE_RUNTIME_OUTPUT_DIRECTORY ${CMAKE_BINARY_DIR})

# Build the components as part of the main project
add_subdirectory(crosshair)
