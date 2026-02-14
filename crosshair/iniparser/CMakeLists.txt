if(NOT CMAKE_C_COMPILER)
    enable_language(C)
endif()

add_library(iniparser STATIC
    ${CMAKE_CURRENT_SOURCE_DIR}/iniparser.c
    ${CMAKE_CURRENT_SOURCE_DIR}/dictionary.c
    ${CMAKE_CURRENT_SOURCE_DIR}/iniparser.cpp
)

target_include_directories(iniparser PUBLIC ${CMAKE_CURRENT_SOURCE_DIR})

# set a standalone version
set_target_properties(iniparser PROPERTIES VERSION 4.2.6)
