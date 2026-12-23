# SPDX-License-Identifier: Apache-2.0
# Receipt bytes are stamped into the native runner at configuration time.
# This is a release binding, not a signature or OS installation attestation.
function(ocf_desktop_locale_evidence target channel package)
  set(receipt "${CMAKE_SOURCE_DIR}/../assets/locale-package/receipt.json")
  set(enabled "$ENV{OCF_DESKTOP_LOCALE_PAYLOAD}")
  set(revision "$ENV{OCF_DESKTOP_LOCALE_REVISION}")
  set(version "$ENV{OCF_DESKTOP_LOCALE_VERSION}")
  set(build "$ENV{OCF_DESKTOP_LOCALE_BUILD}")
  if(NOT enabled STREQUAL "" AND NOT enabled STREQUAL "1")
    message(FATAL_ERROR "Invalid desktop locale capability flag")
  endif()
  if(enabled STREQUAL "1")
    string(LENGTH "${revision}" revision_length)
    if(NOT revision_length EQUAL 40 OR NOT revision MATCHES "^[0-9a-f]+$"
        OR NOT version MATCHES "^0[.]1[.]0-alpha[.][1-9][0-9]*$"
        OR NOT build MATCHES "^[1-9][0-9]*$" OR NOT EXISTS "${receipt}")
      message(FATAL_ERROR "Desktop locale admission needs exact version, revision and staged receipt")
    endif()
    if(build GREATER 2100000000 OR (WIN32 AND build GREATER 65535))
      message(FATAL_ERROR "Desktop locale build exceeds native range")
    endif()
    if(WIN32 AND NOT FLUTTER_VERSION STREQUAL "${version}+${build}")
      message(FATAL_ERROR "Desktop locale receipt version must match Windows PE version")
    endif()
    set_property(DIRECTORY APPEND PROPERTY CMAKE_CONFIGURE_DEPENDS "${receipt}")
    file(SHA256 "${receipt}" digest)
    target_compile_definitions(${target} PRIVATE
      "$<$<CONFIG:Release>:OCF_DESKTOP_LOCALE_EVIDENCE>"
      "OCF_DESKTOP_LOCALE_CHANNEL=\"${channel}\""
      "OCF_DESKTOP_LOCALE_PACKAGE=\"${package}\""
      "OCF_DESKTOP_LOCALE_REVISION=\"${revision}\""
      "OCF_DESKTOP_LOCALE_VERSION=\"${version}\""
      "OCF_DESKTOP_LOCALE_BUILD=\"${build}\""
      "OCF_DESKTOP_LOCALE_DIGEST=\"${digest}\"")
  endif()
endfunction()
