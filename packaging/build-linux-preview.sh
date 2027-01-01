#!/usr/bin/env bash
# SPDX-License-Identifier: Apache-2.0
set -euo pipefail
root=$(cd "$(dirname "$0")/.." && pwd)
flutter=${FLUTTER:-flutter}
output=$(realpath -m "${1:?usage: build-linux-preview.sh OUTPUT_DEB}")
staged_locale=false
case "${2:-}" in
    '') ;;
    --staged-locale-source) staged_locale=true ;;
    *) echo 'Unknown Linux preview build option.' >&2; exit 2 ;;
esac
guided_production=false
guided_candidate=false
case "${3:-}" in
    '') ;;
    --guided-production) guided_production=true ;;
    --guided-held-candidate) guided_candidate=true ;;
    *) echo 'Unknown Linux guided production option.' >&2; exit 2 ;;
esac
[[ $# -le 3 ]]
if [[ -n ${OCF_DESKTOP_GUIDED_HOST_PROOF:-} ]]; then
    echo 'Ordinary Linux installer may not package a guided proof build.' >&2; exit 2
fi
if [[ "$guided_production" == true ]]; then
    [[ "$staged_locale" == true && ${OCF_OFFICIAL_GITHUB_LINUX_DEB:-0} == 1 ]] || {
        echo 'Guided production needs the exact ordinary staged Linux channel.' >&2; exit 2;
    }
elif [[ "$guided_candidate" == true ]]; then
    [[ "$staged_locale" == true && ${OCF_OFFICIAL_GITHUB_LINUX_DEB:-0} == 1 &&
       -n ${OCF_DESKTOP_GUIDED_BUILD_REVIEW:-} && -z ${OCF_DESKTOP_GUIDED_PRODUCTION:-} &&
       $(basename "$output") == ocf-held-guided_*.deb ]] || {
        echo 'Held guided candidate needs staged source and a non-release output name.' >&2; exit 2;
    }
elif [[ -n ${OCF_DESKTOP_GUIDED_PRODUCTION:-} || -n ${OCF_DESKTOP_GUIDED_ADMISSION_RECORD:-} ||
        -n ${OCF_DESKTOP_GUIDED_ADMISSION_SIGNATURE:-} || -n ${OCF_DESKTOP_GUIDED_HELD_CANDIDATE:-} ||
        -n ${OCF_DESKTOP_GUIDED_BUILD_REVIEW:-} ]]; then
    echo 'Guided production authorization requires explicit normal installer option.' >&2; exit 2
fi
guided_args=()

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
locale_args=()
if [[ "$staged_locale" == true ]]; then
    [[ "${OCF_DESKTOP_LOCALE_PAYLOAD:-0}" == 1 &&
       "${OCF_DESKTOP_LOCALE_REVISION:-}" =~ ^[0-9a-f]{40}$ &&
       "${OCF_DESKTOP_LOCALE_VERSION:-}" == "${version%+*}" &&
       "${OCF_DESKTOP_LOCALE_BUILD:-}" == "$build" &&
       "${SOURCE_DATE_EPOCH:-}" =~ ^[0-9]+$ &&
       "${OCF_FROZEN_CHANGELOG_SHA256:-}" =~ ^[0-9a-f]{64}$ ]]
    [[ "$(sha256sum CHANGELOG.md | cut -d ' ' -f 1)" == "$OCF_FROZEN_CHANGELOG_SHA256" ]]
    locale_gate=(python3 packaging/regular-locale-payload.py --channel github-linux-deb
        --app-revision "$OCF_DESKTOP_LOCALE_REVISION" --version-name "${version%+*}" --version-code "$build")
    "${locale_gate[@]}" verify-desktop-tree "$root"
    if [[ "$guided_production" == true ]]; then
        python3 packaging/guided-desktop-production.py prebuild --channel github-linux-deb
        export OCF_DESKTOP_GUIDED_PRODUCTION=1
        guided_args+=(--dart-define=OCF_MAIN_GUIDED_VISUALS=true --dart-define=OCF_DESKTOP_GUIDED_HOST_PRODUCTION=true)
    elif [[ "$guided_candidate" == true ]]; then
        python3 packaging/guided-desktop-production.py candidate-prebuild --channel github-linux-deb
        export OCF_DESKTOP_GUIDED_HELD_CANDIDATE=1
        guided_args+=(--dart-define=OCF_MAIN_GUIDED_VISUALS=true --dart-define=OCF_DESKTOP_GUIDED_HOST_PRODUCTION=true)
    fi
    "$flutter" --no-version-check pub get --enforce-lockfile
    locale_args+=(--dart-define=OCF_REGULAR_LOCALE_PAYLOAD=true)
elif [[ "${OCF_DESKTOP_LOCALE_PAYLOAD:-0}" == 1 ]]; then
    echo 'Locale-marked build requires --staged-locale-source.' >&2
    exit 2
fi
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
source_args=()
if [[ -n ${OCF_DESKTOP_SOURCES_BUNDLE:-} ]]; then
    python3 packaging/audio-sources/stage-desktop-sources.py --prepared "$OCF_DESKTOP_SOURCES_BUNDLE" --target linux-x64
    source_args+=(--dart-define=OCF_DESKTOP_AUDIO_SOURCES=true)
fi
"$flutter" --no-version-check build linux --release --no-pub "${visualizer_args[@]}" "${channel_args[@]}" "${locale_args[@]}" "${guided_args[@]}" "${source_args[@]}" \
    --dart-define="OCF_APP_VERSION=${version%+*}" \
    --dart-define="OCF_APP_BUILD=$build" \
    --dart-define="OCF_APP_BUILD_DATE_UTC=$date_utc"
if [[ -n ${OCF_DESKTOP_SOURCES_BUNDLE:-} ]]; then
    python3 packaging/audio-sources/stage-desktop-sources.py --prepared "$OCF_DESKTOP_SOURCES_BUNDLE" --target linux-x64 --bundle build/linux/x64/release/bundle
fi
if [[ "$staged_locale" == true ]]; then
    bundle=build/linux/x64/release/bundle/data/flutter_assets
    "${locale_gate[@]}" verify-desktop-tree "$bundle"
    cmp -- CHANGELOG.md "$bundle/CHANGELOG.md"
fi
if [[ $experimental == 1 ]]; then
    bash "$root/packaging/check-linux-measured-engine.sh" build/linux/x64/release/bundle/lib/libocf_engine.so
fi
if [[ "$guided_production" == true ]]; then
    "$root/packaging/build-deb.sh" build/linux/x64/release/bundle "$deb_version" "$output" "${OCF_LINUX_VISUALIZER_PREFIX:-}" --guided-production
elif [[ "$guided_candidate" == true ]]; then
    "$root/packaging/build-deb.sh" build/linux/x64/release/bundle "$deb_version" "$output" "${OCF_LINUX_VISUALIZER_PREFIX:-}" --guided-held-candidate
else
    "$root/packaging/build-deb.sh" build/linux/x64/release/bundle "$deb_version" "$output" "${visualizer_pack_args[@]}"
fi
