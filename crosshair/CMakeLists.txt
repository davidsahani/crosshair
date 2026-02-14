cmake_minimum_required(VERSION 3.26)
set(PROJECT_NAME crosshair)
project(${PROJECT_NAME} LANGUAGES CXX)

add_subdirectory("${CMAKE_CURRENT_SOURCE_DIR}/iniparser")

# Add executable target and source files
file(GLOB_RECURSE SOURCES
    "${CMAKE_CURRENT_SOURCE_DIR}/*.cpp"
)

add_executable(${PROJECT_NAME}
    ${SOURCES}
    "${CMAKE_CURRENT_SOURCE_DIR}/resources/resources.rc"
)

target_include_directories(${PROJECT_NAME} PRIVATE
    ${CMAKE_CURRENT_SOURCE_DIR}
)

target_link_libraries(${PROJECT_NAME} PRIVATE iniparser gdiplus)

# Disable console window for release build
target_link_options(${PROJECT_NAME} PRIVATE 
    $<$<CONFIG:Release>:/SUBSYSTEM:windows>
    $<$<CONFIG:Release>:/ENTRY:mainCRTStartup>
)

# Set the target output directory (where the executable is placed)
if(DEFINED CMAKE_RUNTIME_OUTPUT_DIRECTORY)
    set(TARGET_BIN_DIR "${CMAKE_RUNTIME_OUTPUT_DIRECTORY}/$<CONFIG>")
else()
    set(TARGET_BIN_DIR "${CMAKE_BINARY_DIR}${CMAKE_BUILD_TYPE}/$<CONFIG>")
endif()

include("${CMAKE_SOURCE_DIR}/functions.cmake")

set(FILES
    "${CMAKE_SOURCE_DIR}/settings.ini"
)

# Copy files to the build directory during post build
copy_files_post_build(${PROJECT_NAME} "${FILES}" "${TARGET_BIN_DIR}")

# Copy crosshairs to the build directory during post build
copy_dirs_post_build(${PROJECT_NAME} "${CMAKE_SOURCE_DIR}/crosshairs" "${TARGET_BIN_DIR}")
