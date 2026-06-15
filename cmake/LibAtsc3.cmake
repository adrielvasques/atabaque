include_guard(GLOBAL)

find_package(PkgConfig REQUIRED)
find_package(Threads REQUIRED)

pkg_check_modules(LIBATSC3_PCAP REQUIRED IMPORTED_TARGET libpcap)
pkg_check_modules(LIBATSC3_ZLIB REQUIRED IMPORTED_TARGET zlib)
pkg_check_modules(LIBATSC3_PCRE2 REQUIRED IMPORTED_TARGET libpcre2-8)
pkg_check_modules(LIBATSC3_OPENSSL REQUIRED IMPORTED_TARGET openssl)
pkg_check_modules(LIBATSC3_XML2 REQUIRED IMPORTED_TARGET libxml-2.0)
pkg_check_modules(LIBATSC3_NCURSES QUIET IMPORTED_TARGET ncurses)

if(TARGET PkgConfig::LIBATSC3_NCURSES)
    set(LIBATSC3_NCURSES_TARGET PkgConfig::LIBATSC3_NCURSES)
else()
    find_library(LIBATSC3_NCURSES_LIB ncurses
        PATHS "${CMAKE_CURRENT_SOURCE_DIR}/.deps/ncurses-dev/usr/lib/x86_64-linux-gnu"
        NO_DEFAULT_PATH
    )
    if(NOT LIBATSC3_NCURSES_LIB)
        find_library(LIBATSC3_NCURSES_LIB ncurses REQUIRED)
    endif()

    find_library(LIBATSC3_TINFO_LIB tinfo
        PATHS "${CMAKE_CURRENT_SOURCE_DIR}/.deps/ncurses-dev/usr/lib/x86_64-linux-gnu"
        NO_DEFAULT_PATH
    )
    if(NOT LIBATSC3_TINFO_LIB)
        find_library(LIBATSC3_TINFO_LIB tinfo)
    endif()
    add_library(libatsc3_ncurses_fallback INTERFACE)
    if(LIBATSC3_TINFO_LIB)
        target_link_libraries(libatsc3_ncurses_fallback INTERFACE "${LIBATSC3_NCURSES_LIB}" "${LIBATSC3_TINFO_LIB}")
    else()
        target_link_libraries(libatsc3_ncurses_fallback INTERFACE "${LIBATSC3_NCURSES_LIB}")
    endif()
    set(LIBATSC3_NCURSES_TARGET libatsc3_ncurses_fallback)
endif()

set(LIBATSC3_ROOT "${CMAKE_CURRENT_SOURCE_DIR}/third_party/libatsc3")
set(LIBATSC3_SRC "${LIBATSC3_ROOT}/src")
set(LIBATSC3_ARCHIVE_DIR "${CMAKE_BINARY_DIR}/third_party/libatsc3")
set(LIBATSC3_ARCHIVE "${LIBATSC3_ARCHIVE_DIR}/libatsc3_core.a")

if(NOT EXISTS "${LIBATSC3_SRC}/makefile")
    message(FATAL_ERROR "libatsc3 source tree not found at ${LIBATSC3_SRC}")
endif()

add_custom_command(
    OUTPUT "${LIBATSC3_ARCHIVE}"
    COMMAND "${CMAKE_COMMAND}" -E make_directory "${LIBATSC3_ARCHIVE_DIR}"
    COMMAND "${CMAKE_COMMAND}" -E env
            "REPO_ROOT=${CMAKE_CURRENT_SOURCE_DIR}"
            "LIBATSC3_ARCHIVE=${LIBATSC3_ARCHIVE}"
            "${CMAKE_CURRENT_SOURCE_DIR}/scripts/build-libatsc3-core.sh"
    DEPENDS
        "${CMAKE_CURRENT_SOURCE_DIR}/scripts/build-libatsc3-core.sh"
        "${LIBATSC3_SRC}/makefile"
    WORKING_DIRECTORY "${CMAKE_CURRENT_SOURCE_DIR}"
    COMMENT "Building libatsc3 core archive from source"
    VERBATIM
)

add_custom_target(libatsc3_core_build DEPENDS "${LIBATSC3_ARCHIVE}")

set(LIBATSC3_INCLUDE_DIRS "${LIBATSC3_SRC}")
foreach(candidate
        "${LIBATSC3_ROOT}/android/atsc3_core/libpcre/include"
        "${LIBATSC3_ROOT}/openssl/build_ssl/include"
        "${LIBATSC3_ROOT}/srt"
        "${LIBATSC3_ROOT}/srt/build/include"
        "${CMAKE_CURRENT_SOURCE_DIR}/.deps/ncurses-dev/usr/include"
        "${CMAKE_CURRENT_SOURCE_DIR}/.deps/ncurses-dev/usr/include/ncursesw")
    if(EXISTS "${candidate}")
        list(APPEND LIBATSC3_INCLUDE_DIRS "${candidate}")
    endif()
endforeach()

add_library(libatsc3_core STATIC IMPORTED GLOBAL)
set_target_properties(libatsc3_core PROPERTIES
    IMPORTED_LOCATION "${LIBATSC3_ARCHIVE}"
    INTERFACE_INCLUDE_DIRECTORIES "${LIBATSC3_INCLUDE_DIRS}"
)
add_dependencies(libatsc3_core libatsc3_core_build)

add_library(atabaque::libatsc3 ALIAS libatsc3_core)

set(LIBATSC3_SYSTEM_LIBRARIES
    PkgConfig::LIBATSC3_PCAP
    PkgConfig::LIBATSC3_ZLIB
    PkgConfig::LIBATSC3_PCRE2
    PkgConfig::LIBATSC3_OPENSSL
    PkgConfig::LIBATSC3_XML2
    ${LIBATSC3_NCURSES_TARGET}
    Threads::Threads
    m
)
