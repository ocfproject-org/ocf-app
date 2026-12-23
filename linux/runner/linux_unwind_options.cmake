# SPDX-License-Identifier: Apache-2.0
# The Flutter assembly target supplies the exact linked engine artifact.
# Fail closed when we cannot inspect it instead of assuming it is fixed.
if(NOT DEFINED ENGINE OR NOT EXISTS "${ENGINE}" OR NOT DEFINED NM OR NM STREQUAL "" OR NOT DEFINED OUTPUT)
  message(FATAL_ERROR "Cannot determine Flutter Linux unwinder symbols")
endif()
execute_process(COMMAND "${NM}" --dynamic --defined-only "${ENGINE}"
  RESULT_VARIABLE result OUTPUT_VARIABLE exports ERROR_VARIABLE error)
if(NOT result STREQUAL "0")
  message(FATAL_ERROR "Cannot inspect Flutter Linux engine unwinder: ${error}")
endif()
if(NOT exports MATCHES "[ \t]fl_dart_project_new([@\r\n]|$)")
  message(FATAL_ERROR "Flutter Linux engine export table is missing its public entry point")
endif()
if(exports MATCHES "[ \t]_Unwind_[A-Za-z0-9_]+")
  # Upstream flutter/flutter#196402 app-side workaround. The compiler driver
  # expands the response; one -Wl token passes every flag to the linker.
  # These options precede libraries, giving libgcc_s the first NEEDED.
  set(options "-Wl,--push-state,--no-as-needed,-lgcc_s,--pop-state\n")
  message(STATUS "Flutter Linux engine exports unwind symbols; using GCC unwinder first")
else()
  set(options "")
  message(STATUS "Flutter Linux engine has private unwinder; no link workaround")
endif()
file(WRITE "${OUTPUT}.tmp" "${options}")
execute_process(COMMAND "${CMAKE_COMMAND}" -E copy_if_different "${OUTPUT}.tmp" "${OUTPUT}"
  RESULT_VARIABLE copied)
file(REMOVE "${OUTPUT}.tmp")
if(NOT copied STREQUAL "0")
  message(FATAL_ERROR "Cannot prepare Flutter Linux unwinder link options")
endif()
