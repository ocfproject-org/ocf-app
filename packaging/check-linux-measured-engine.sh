#!/usr/bin/env bash
# SPDX-License-Identifier: Apache-2.0
# Verify the Linux runtime exports required by the measured Visualizer mode.
set -euo pipefail
[[ $# == 1 && -f $1 ]]
symbols=$(nm --dynamic --defined-only "$1")
for name in ocf_labs_visual_enable ocf_labs_visual_read ocf_labs_analysis_enable ocf_labs_analysis_spectrum; do
    grep -E "[[:space:]]T[[:space:]]$name$" <<<"$symbols"
done
