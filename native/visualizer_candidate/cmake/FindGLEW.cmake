# SPDX-License-Identifier: Apache-2.0
# Standalone reviewed candidate only. The caller has already built the exact
# GLEW source release as a real shared library target (not an API stub).
if(NOT TARGET ocf_candidate_glew OR NOT TARGET GLEW::glew)
  message(FATAL_ERROR "Visualiser candidate requires the staged GLEW source target")
endif()
set(GLEW_FOUND TRUE)
set(GLEW_LIBRARIES GLEW::glew)
