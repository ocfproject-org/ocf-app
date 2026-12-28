# SPDX-License-Identifier: Apache-2.0
# CMake's generated file(INSTALL) scripts write absolute source filenames
# into quoted arguments. A raw Win32 path can become an invalid \a escape
# or a literal tab when that script is parsed, despite a successful build.
function(ocf_normalize_windows_projectm_prefix raw output)
  string(REPLACE "\\" "/" normalized "${raw}")
  string(FIND "${normalized}" "\r" carriage)
  string(FIND "${normalized}" "\n" newline)
  if(NOT IS_ABSOLUTE "${normalized}" OR normalized MATCHES "[;\"$]" OR
      NOT carriage EQUAL -1 OR NOT newline EQUAL -1)
    message(FATAL_ERROR "Use an exact isolated native proof prefix")
  endif()
  set("${output}" "${normalized}" PARENT_SCOPE)
endfunction()
