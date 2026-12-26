#!/usr/bin/env bash
# Stage public, pinned locale text and the frozen published notes. No signer.
set -euo pipefail
umask 077
[[ $# == 4 && "$1" =~ ^[0-9a-f]{40}$ && "$2" =~ ^[1-9][0-9]{0,3}$ &&
   ( "$3" == apple-ios-production || "$3" == apple-macos-production ) ]]
source_sha=$1 build=$2 channel=$3 destination=$4
[[ "$(git rev-parse HEAD)" == "$source_sha" ]]
[[ ! -e "$destination" && ! -L "$destination" ]]
mkdir "$destination"
tag=v0.1.0-alpha.$build
gh api "repos/ocfproject-org/ocf-app/git/ref/tags/$tag" > "$destination/tag.json"
gh api "repos/ocfproject-org/ocf-app/releases/tags/$tag" > "$destination/release.json"
python3 packaging/replay-preview-release.py --source "$source_sha" --tag "$tag" \
    --tag-json "$destination/tag.json" --release-jsonl "$destination/release.json" \
    --output "$destination/notes"
bash packaging/stage-regular-locale-payload.sh "$source_sha" "$channel" "${tag#v}" "$build" "$destination/payload"
# Public tag/release records need not cross the job boundary.
rm "$destination/tag.json" "$destination/release.json"
