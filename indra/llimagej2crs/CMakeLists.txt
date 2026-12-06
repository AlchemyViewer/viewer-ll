# -*- cmake -*-

# JPEG 2000 decoding and encoding with pnj2k, the Rust codec, over its C API;
# see cmake/Pnj2k.cmake. Built in place of llimagej2coj when USE_PNJ2K is on.

project(llimagej2crs)

include(00-Common)
include(LLCommon)
include(LLImage)
include(Pnj2k)

set(llimagej2crs_SOURCE_FILES
    alimagej2crs.cpp
    )

set(llimagej2crs_HEADER_FILES
    CMakeLists.txt

    alimagej2crs.h
    )

list(APPEND llimagej2crs_SOURCE_FILES ${llimagej2crs_HEADER_FILES})

add_library (llimagej2crs ${llimagej2crs_SOURCE_FILES})
target_include_directories( llimagej2crs  INTERFACE   ${CMAKE_CURRENT_SOURCE_DIR})

target_link_libraries( llimagej2crs
        llcommon
        llimage
        ll::pnj2k
    )

if (USE_PRECOMPILED_HEADERS)
  target_precompile_headers(llimagej2crs REUSE_FROM llprecompiled)
endif ()

if (LL_TESTS)
  # Decodes and encodes through LLImageJ2C, held against the images encoded
  # and against pnj2k's own C API. The viewer's skin textures stand for
  # other encoders' codestreams.
  include(LLAddGTest)
  ll_add_gtest(llimagej2crs
      SOURCES      gtests/alimagej2crs_test.cpp
      LIBRARIES    llimagej2crs llimage llcommon ll::pnj2k
      DEFINITIONS  "LL_TEST_SKIN_TEXTURES_DIR=\"${CMAKE_SOURCE_DIR}/newview/skins/default/textures\""
      )
endif ()
