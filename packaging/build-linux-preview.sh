#!/usr/bin/env bash
# SPDX-License-Identifier: Apache-2.0
set -euo pipefail
root=$(cd "$(dirname "$0")/.." && pwd)
flutter=${FLUTTER:-flutter}
output=$(realpath -m "${1:?usage: build-linux-preview.sh OUTPUT_DEB}")
cd "$root"
line=${OCF_LINUX_PREVIEW_VERSION:-$(sed -n 's/^version:[[:space:]]*//p' pubspec.yaml)}
[[ $line =~ ^([0-9]+[.][0-9]+[.][0-9]+)-([a-z]+[.][0-9]+)[+]([0-9]+)$ ]]
version="$line"
deb_version="${BASH_REMATCH[1]}~${BASH_REMATCH[2]}-1"
build="${BASH_REMATCH[3]}"
if [[ -n ${SOURCE_DATE_EPOCH:-} ]]; then
    date_utc=$(date -u -d "@$SOURCE_DATE_EPOCH" +%F)
else
    date_utc=$(date -u +%F)
fi
visualizer_args=()
visualizer_pack_args=()
experimental=${OCF_LINUX_EXPERIMENTAL_VISUAL_SOURCES:-0}
[[ $experimental == 0 || $experimental == 1 ]]
if [[ $experimental == 1 && -z ${OCF_LINUX_VISUALIZER_PREFIX:-} ]]; then
    echo 'Experimental Linux Visualizer sources require the pinned renderer.' >&2
    exit 2
fi
channel_args=()
if [[ ${OCF_OFFICIAL_GITHUB_LINUX_DEB:-0} == 1 ]]; then
    channel_args+=(--dart-define=OCF_DESKTOP_GITHUB_PACKAGE=ocf-github-linux-deb-v1)
fi
if [[ -n ${OCF_LINUX_VISUALIZER_PREFIX:-} ]]; then
    visualizer_args+=(
        --dart-define=OCF_MAIN_PROJECTM_LINUX=true
        --dart-define=OCF_LABS_ORIGINAL_MOTION=true
    )
    visualizer_pack_args+=("$OCF_LINUX_VISUALIZER_PREFIX")
    if [[ $experimental == 1 ]]; then
        visualizer_args+=(
            --dart-define=OCF_EXPERIMENTAL_VISUAL_SOURCES=true
            --dart-define=OCF_MAIN_PROJECTM_LINUX_ANALYSIS=true
        )
    fi
fi
"$flutter" --no-version-check build linux --release --no-pub "${visualizer_args[@]}" "${channel_args[@]}" \
    --dart-define="OCF_APP_VERSION=${version%+*}" \
    --dart-define="OCF_APP_BUILD=$build" \
    --dart-define="OCF_APP_BUILD_DATE_UTC=$date_utc"
if [[ $experimental == 1 ]]; then
    bash "$root/packaging/check-linux-measured-engine.sh" build/linux/x64/release/bundle/lib/libocf_engine.so
fi
"$root/packaging/build-deb.sh" build/linux/x64/release/bundle "$deb_version" "$output" "${visualizer_pack_args[@]}"
