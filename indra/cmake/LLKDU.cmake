# -*- cmake -*-

# USE_KDU can be set when launching cmake as an option using the argument -DUSE_KDU:BOOL=ON
# When building using proprietary binaries though (i.e. having access to LL private servers),
# we always build with KDU, unless pnj2k (USE_PNJ2K, see Pnj2k.cmake) is the codec
include(Pnj2k)
if (INSTALL_PROPRIETARY AND NOT USE_PNJ2K)
  set(USE_KDU ON CACHE BOOL "Use Kakadu library.")
endif ()

if (USE_KDU AND USE_PNJ2K)
  message(FATAL_ERROR "USE_KDU and USE_PNJ2K are both on: a viewer builds one JPEG 2000 codec")
endif ()

include_guard()
add_library( ll::kdu INTERFACE IMPORTED )

if (USE_KDU)
  include(Prebuilt)
  use_prebuilt_binary(kdu)

  find_library(KDU_LIBRARY
    NAMES
    kdu
    kdu.lib
    libkdu.a
    PATHS
      "${ARCH_PREBUILT_DIRS_RELEASE}"
      "${AUTOBUILD_INSTALL_DIR}/lib"
    PATH_SUFFIXES release
    REQUIRED
    NO_DEFAULT_PATH)

  target_link_libraries(ll::kdu INTERFACE ${KDU_LIBRARY})

  target_include_directories( ll::kdu SYSTEM INTERFACE
          ${AUTOBUILD_INSTALL_DIR}/include/kdu
          ${LIBS_OPEN_DIR}/llkdu
          )
  target_compile_definitions(ll::kdu INTERFACE KDU_NO_THREADS=1)
endif (USE_KDU)
