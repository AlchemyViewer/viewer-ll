# -*- cmake -*-
#
# pnj2k, the Rust JPEG 2000 codec (https://crates.io/crates/pnj2k), over its
# C API (https://crates.io/crates/pnj2k-capi).
#
# USE_PNJ2K makes it the viewer's codec: llimage then links llimagej2crs in
# place of llimagej2coj, and of llkdu. cargo builds the C API from
# indra/rust/pnj2k_libc as a static library, the release build in every
# configuration, fetching the crates its Cargo.lock pins from crates.io on
# the first build. A build with pnj2k needs Rust 1.89 or later
# (https://rustup.rs). On macOS each architecture in CMAKE_OSX_ARCHITECTURES
# is built and the results joined with lipo; a target rustup lacks is added.
#
# Defines ll::pnj2k, empty unless USE_PNJ2K is on.

include_guard(GLOBAL)

option(USE_PNJ2K "Decode and encode JPEG 2000 with pnj2k, the Rust codec" OFF)

add_library(ll::pnj2k INTERFACE IMPORTED)

if (NOT USE_PNJ2K)
  return()
endif ()

set(PNJ2K_CRATE_DIR "${CMAKE_SOURCE_DIR}/rust/pnj2k_libc")
set(PNJ2K_CARGO_DIR "${CMAKE_BINARY_DIR}/pnj2k-cargo")

# cargo and rustc, from the path, ~/.cargo/bin, or Homebrew's keg-only rustup.
set(pnj2k_rust_hints "$ENV{HOME}/.cargo/bin" "$ENV{USERPROFILE}/.cargo/bin")
if (DARWIN)
  list(APPEND pnj2k_rust_hints /opt/homebrew/opt/rustup/bin /usr/local/opt/rustup/bin)
endif ()
find_program(CARGO_EXECUTABLE cargo HINTS ${pnj2k_rust_hints})
find_program(RUSTC_EXECUTABLE rustc HINTS ${pnj2k_rust_hints})
find_program(RUSTUP_EXECUTABLE rustup HINTS ${pnj2k_rust_hints})
if (NOT CARGO_EXECUTABLE OR NOT RUSTC_EXECUTABLE)
  message(FATAL_ERROR "USE_PNJ2K needs cargo and rustc, Rust 1.89 or later: install them with rustup (https://rustup.rs)")
endif ()

if (WINDOWS)
  set(pnj2k_lib_name "pnj2k_libc.lib")
else ()
  set(pnj2k_lib_name "libpnj2k_libc.a")
endif ()

# The Rust targets to build: one per macOS architecture, else the host's.
set(pnj2k_triples "")
if (DARWIN)
  foreach (arch IN LISTS CMAKE_OSX_ARCHITECTURES)
    if (arch STREQUAL "arm64")
      list(APPEND pnj2k_triples aarch64-apple-darwin)
    elseif (arch STREQUAL "x86_64")
      list(APPEND pnj2k_triples x86_64-apple-darwin)
    else ()
      message(FATAL_ERROR "pnj2k: no Rust target for macOS architecture '${arch}'")
    endif ()
  endforeach ()
  if (NOT pnj2k_triples)
    if (CMAKE_SYSTEM_PROCESSOR STREQUAL "arm64")
      set(pnj2k_triples aarch64-apple-darwin)
    else ()
      set(pnj2k_triples x86_64-apple-darwin)
    endif ()
  endif ()

  # Add a target rustup lacks, as for an x86_64 slice on Apple silicon.
  if (RUSTUP_EXECUTABLE)
    execute_process(
      COMMAND ${RUSTUP_EXECUTABLE} target list --installed
      OUTPUT_VARIABLE pnj2k_installed_targets
      ERROR_QUIET
      )
    foreach (triple IN LISTS pnj2k_triples)
      if (NOT pnj2k_installed_targets MATCHES "${triple}")
        message(STATUS "pnj2k: adding Rust target ${triple}")
        execute_process(COMMAND ${RUSTUP_EXECUTABLE} target add ${triple} RESULT_VARIABLE pnj2k_rustup_result)
        if (NOT pnj2k_rustup_result EQUAL 0)
          message(FATAL_ERROR "pnj2k: `rustup target add ${triple}` failed")
        endif ()
      endif ()
    endforeach ()
  endif ()
endif ()

# RUSTC names the rustc found beside cargo, which may not be on the build's
# path (Homebrew's keg-only rustup).
set(pnj2k_env ${CMAKE_COMMAND} -E env
  "CARGO_TARGET_DIR=${PNJ2K_CARGO_DIR}"
  "RUSTC=${RUSTC_EXECUTABLE}"
  )
if (DARWIN AND CMAKE_OSX_DEPLOYMENT_TARGET)
  # The objects are built for the viewer's minimum macOS, so the link does
  # not warn of objects built for a newer one.
  list(APPEND pnj2k_env "MACOSX_DEPLOYMENT_TARGET=${CMAKE_OSX_DEPLOYMENT_TARGET}")
endif ()

set(pnj2k_cargo_build
  ${pnj2k_env} ${CARGO_EXECUTABLE} build --release --locked
  --manifest-path "${PNJ2K_CRATE_DIR}/Cargo.toml"
  )

set(pnj2k_commands "")
set(pnj2k_slices "")
if (pnj2k_triples)
  foreach (triple IN LISTS pnj2k_triples)
    list(APPEND pnj2k_commands COMMAND ${pnj2k_cargo_build} --target ${triple})
    list(APPEND pnj2k_slices "${PNJ2K_CARGO_DIR}/${triple}/release/${pnj2k_lib_name}")
  endforeach ()
else ()
  list(APPEND pnj2k_commands COMMAND ${pnj2k_cargo_build})
  list(APPEND pnj2k_slices "${PNJ2K_CARGO_DIR}/release/${pnj2k_lib_name}")
endif ()

set(PNJ2K_LIBRARY "${PNJ2K_CARGO_DIR}/${pnj2k_lib_name}")
list(LENGTH pnj2k_slices pnj2k_slice_count)
if (pnj2k_slice_count GREATER 1)
  list(APPEND pnj2k_commands COMMAND lipo -create ${pnj2k_slices} -output "${PNJ2K_LIBRARY}")
else ()
  list(APPEND pnj2k_commands COMMAND ${CMAKE_COMMAND} -E copy_if_different ${pnj2k_slices} "${PNJ2K_LIBRARY}")
endif ()

# The crates are pinned, so the library is built again only when the
# wrapper crate changes.
add_custom_command(
  OUTPUT "${PNJ2K_LIBRARY}"
  ${pnj2k_commands}
  DEPENDS
    "${PNJ2K_CRATE_DIR}/Cargo.toml"
    "${PNJ2K_CRATE_DIR}/Cargo.lock"
    "${PNJ2K_CRATE_DIR}/src/lib.rs"
  COMMENT "Building pnj2k's C API with cargo"
  USES_TERMINAL
  VERBATIM
  )
add_custom_target(pnj2k_cargo DEPENDS "${PNJ2K_LIBRARY}")
set_target_properties(pnj2k_cargo PROPERTIES FOLDER "Libraries")

add_library(pnj2k_static STATIC IMPORTED GLOBAL)
set_target_properties(pnj2k_static PROPERTIES IMPORTED_LOCATION "${PNJ2K_LIBRARY}")
add_dependencies(pnj2k_static pnj2k_cargo)

# What Rust's standard library takes from the system
# (rustc --print native-static-libs).
if (WINDOWS)
  set(pnj2k_system_libs kernel32 ntdll userenv ws2_32 dbghelp bcrypt)
elseif (LINUX)
  set(pnj2k_system_libs gcc_s util rt pthread m dl)
else ()
  set(pnj2k_system_libs "")
endif ()

target_include_directories(ll::pnj2k SYSTEM INTERFACE "${PNJ2K_CRATE_DIR}/include")
target_link_libraries(ll::pnj2k INTERFACE pnj2k_static ${pnj2k_system_libs})
