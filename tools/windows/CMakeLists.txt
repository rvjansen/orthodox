cmake_minimum_required(VERSION 3.20)
project(nx2_windows LANGUAGES C CXX)
if(NOT MINGW)
    message(FATAL_ERROR "Use a 64-bit MinGW-w64 toolchain")
endif()
get_filename_component(root "${CMAKE_CURRENT_SOURCE_DIR}/../.." ABSOLUTE)
set(term "${root}/src/terminal")
set(CREXX_SOURCE_DIR "" CACHE PATH "Matching cREXX checkout")
set(CREXX_BUILD_DIR "" CACHE PATH "cREXX build with generated headers")
set(CRXCURSES_SOURCE_DIR "" CACHE PATH "Patched crxcurses checkout")
set(pdc "${CRXCURSES_SOURCE_DIR}/pdcurses")
foreach(file "${pdc}/curses.h" "${CREXX_BUILD_DIR}/generated/crexx_version.h"
             "${CREXX_SOURCE_DIR}/rxpa/crexxpa.h" "${CREXX_SOURCE_DIR}/interpreter/crexxsaa.h")
    if(NOT EXISTS "${file}")
        message(FATAL_ERROR "Missing ${file}")
    endif()
endforeach()

# Both RXPA modules need the same stdscr, colour pairs and keyboard state.
file(GLOB pdc_sources "${pdc}/pdcurses/*.c" "${pdc}/wincon/*.c")
add_library(nx2pdc SHARED ${pdc_sources})
target_include_directories(nx2pdc PUBLIC "${pdc}" PRIVATE "${pdc}/wincon")
target_compile_definitions(nx2pdc PUBLIC PDC_DLL_BUILD PDC_FORCE_UTF8 PDC_RGB)
target_link_libraries(nx2pdc PRIVATE winmm)
set_target_properties(nx2pdc PROPERTIES PREFIX "")
include("${CRXCURSES_SOURCE_DIR}/rxpa/RXPluginFunction.cmake")
# crxcurses normally undefines PDC_DLL_BUILD for its static Windows build.
add_dynamic_plugin_target(curses "${CRXCURSES_SOURCE_DIR}/rxcurses.c")
add_dynamic_plugin_target(nxnative "${term}/nxnative.c" "${root}/keywords.cpp")
target_compile_features(nxnative PRIVATE cxx_std_17)
foreach(plugin curses nxnative)
    target_include_directories(${plugin} BEFORE PRIVATE "${CREXX_SOURCE_DIR}/rxpa"
        "${CREXX_BUILD_DIR}/generated" "${root}" "${CMAKE_CURRENT_SOURCE_DIR}")
    target_link_libraries(${plugin} PRIVATE nx2pdc)
    target_link_options(${plugin} PRIVATE -static-libgcc -static-libstdc++)
endforeach()
target_link_options(nxnative PRIVATE -static)
set(DSLSH "" CACHE PATH "Optional matching DSL-Syntax-Highlighter checkout")
if(DSLSH)
    add_subdirectory("${DSLSH}/codebuffer" dslsh EXCLUDE_FROM_ALL)
    target_sources(nxnative PRIVATE "${root}/dsl.c")
    set(DSLSH_RXC "rxc.exe" CACHE STRING "Syntax server executable or absolute path")
    target_compile_options(dslsyntax_editor PRIVATE -include stdlib.h)
    target_compile_definitions(nxnative PRIVATE HAVE_DSLSH NEPM_RXC="${DSLSH_RXC}")
    target_link_libraries(nxnative PRIVATE dslsyntax_editor)
endif()
add_executable(nx2 "${term}/winmain.c")
add_executable(nxfilter "${term}/winfilter.c")
add_executable(nxhost "${term}/nxhost.c")
target_include_directories(nxhost PRIVATE "${CREXX_SOURCE_DIR}/interpreter")
# MinGW's import library is usually under lib or bin. Cross-builds can
# generate it from the SAA entry points used by nxhost.
set(SAA_DLL "crexxsaa.dll" CACHE STRING "Name of the Windows cREXX SAA DLL")
if(EXISTS "${CREXX_BUILD_DIR}/bin/libcrexxsaa.dll")
    set(SAA_DLL "libcrexxsaa.dll")
endif()
set(importlib "${CMAKE_CURRENT_BINARY_DIR}/libnx2saa.a")
add_custom_command(OUTPUT "${importlib}"
    COMMAND "${CMAKE_DLLTOOL}" -D "${SAA_DLL}" -d "${CMAKE_CURRENT_SOURCE_DIR}/saa.def" -l "${importlib}"
    DEPENDS saa.def VERBATIM)
target_sources(nxhost PRIVATE "${importlib}")
target_link_libraries(nxhost PRIVATE "${importlib}")

if(NOT CMAKE_CROSSCOMPILING)
    set(parts curses files commands profile ring marks help xcommands nx2b)
    set(inputs "")
    foreach(part IN LISTS parts)
        list(APPEND inputs "${term}/${part}.crexx")
    endforeach()
    add_custom_command(OUTPUT nx2b.rxbin
        COMMAND "${CMAKE_COMMAND}" "-Dinputs=${inputs}" -P "${CMAKE_CURRENT_SOURCE_DIR}/join.cmake"
        COMMAND rxc -i "${CMAKE_CURRENT_BINARY_DIR}" nx2b.crexx
        COMMAND rxas nx2b.rxas
        DEPENDS curses nxnative ${inputs} join.cmake VERBATIM)
    add_custom_command(OUTPUT nxdriver.rxbin
        COMMAND "${CMAKE_COMMAND}" -E copy "${root}/xhost.rexx" nxdriver.rexx
        COMMAND rxc nxdriver.rexx
        COMMAND rxas nxdriver.rxas
        DEPENDS "${root}/xhost.rexx" VERBATIM)
    add_custom_target(bytecode ALL DEPENDS nx2b.rxbin nxdriver.rxbin)
endif()

add_executable(nx2-smoke smoke.c)
target_include_directories(nx2-smoke PRIVATE "${term}")
enable_testing()
add_test(NAME edit-save-quit COMMAND nx2-smoke)
