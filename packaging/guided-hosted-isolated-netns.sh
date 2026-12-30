#!/usr/bin/env bash
# SPDX-License-Identifier: Apache-2.0
# Disposable GitHub runner only. Root creates a network namespace and raises lo;
# trusted setpriv drops all privileges BEFORE any guest or caller script runs.
set -euo pipefail
umask 077
[[ ${GITHUB_ACTIONS:-} == true && $# -ge 1 ]] || { echo 'Held: hosted network isolation only'; exit 2; }
mode=$1; shift
uid=$(/usr/bin/id -u); gid=$(/usr/bin/id -g); host_ns=$(/usr/bin/readlink /proc/self/ns/net)
[[ $uid =~ ^[0-9]+$ && $gid =~ ^[0-9]+$ && $uid != 0 && $gid != 0 && $host_ns =~ ^net:\[[0-9]+\]$ ]]
: "${RUNNER_TEMP:?}"
root= inputs= evidence= source=
if [[ $mode == --preflight && $# == 0 ]]; then
  # Only trusted fixed code and identity assertions run. No caller stdin.
  limit=(/usr/bin/timeout --kill-after=5s 30s)
elif [[ $mode == --run && $# == 3 && ${OCF_MIGRATION_HOSTED_QA:-} == yes ]]; then
  root=$(/usr/bin/realpath -e -- "$1"); inputs=$(/usr/bin/realpath -e -- "$2"); evidence=$(/usr/bin/realpath -e -- "$3")
  temp=$(/usr/bin/realpath -e -- "$RUNNER_TEMP"); [[ $inputs == "$temp/"* && $evidence == "$temp/"* && $inputs != "$evidence" ]]
  : "${ANDROID_HOME:?}" "${JAVA_HOME:?}" "${OCF_MIGRATION_RECEIVER_SOURCE:?}"
  source=$OCF_MIGRATION_RECEIVER_SOURCE; [[ $source =~ ^[a-f0-9]{40}$ ]]
  limit=()
else echo 'Held: invalid isolated hosted operation'; exit 2; fi
[[ -c /dev/kvm && -r /dev/kvm && -w /dev/kvm ]] || { echo 'Held: runner KVM unavailable before namespace creation'; exit 1; }
# Do not preserve the caller environment in the privileged process. No repo
# script, ADB, emulator, build, or caller stdin is interpreted while privileged.
# Root only uses absolute trusted system executables and fixed literal code.
"${limit[@]}" /usr/bin/sudo -n /usr/bin/unshare --net -- /usr/bin/env -i PATH=/usr/sbin:/usr/bin:/sbin:/bin /bin/bash --noprofile --norc -c '
set -euo pipefail
umask 077
uid=$1; gid=$2; host_ns=$3; mode=$4; caller_home=$5; android=$6; java=$7; temp=$8; source=$9; shift 9
root=$1; inputs=$2; evidence=$3
[[ $(/usr/bin/id -u) == 0 && $uid =~ ^[0-9]+$ && $gid =~ ^[0-9]+$ && $uid != 0 && $gid != 0 ]]
ns=$(/usr/bin/readlink /proc/self/ns/net); [[ $ns != "$host_ns" && $ns =~ ^net:\[[0-9]+\]$ ]]
/usr/sbin/ip link set lo up
[[ $(/usr/sbin/ip -o link show | /usr/bin/wc -l) == 1 && -z $(/usr/sbin/ip -4 route show default) && -z $(/usr/sbin/ip -6 route show default) ]]
/usr/sbin/ip -o link show dev lo >/dev/null
# setpriv executes env and bash as original disposable runner uid/gid with
# no supplementary groups, no capability sets or ability to regain privileges.
exec /usr/bin/setpriv --reuid "$uid" --regid "$gid" --clear-groups --bounding-set=-all --inh-caps=-all --ambient-caps=-all --no-new-privs -- /usr/bin/env -i \
 PATH="${java:+$java/bin:}/usr/bin:/bin:/usr/sbin:/sbin" HOME="$caller_home" LANG=C.UTF-8 \
 ANDROID_HOME="$android" ANDROID_SDK_ROOT="$android" JAVA_HOME="$java" RUNNER_TEMP="$temp" GITHUB_ACTIONS=true \
 OCF_MIGRATION_HOSTED_QA=yes OCF_MIGRATION_RECEIVER_SOURCE="$source" OCF_QA_NETNS="$ns" OCF_QA_HOST_NETNS="$host_ns" OCF_QA_RUNNER_UID="$uid" OCF_QA_RUNNER_GID="$gid" \
 /bin/bash --noprofile --norc -c '\''
set -euo pipefail
umask 077
mode=$1; root=$2; inputs=$3; evidence=$4
[[ $(/usr/bin/id -u) == "$OCF_QA_RUNNER_UID" && $(/usr/bin/id -g) == "$OCF_QA_RUNNER_GID" && $(/usr/bin/id -u) != 0 && $(/usr/bin/id -G) == "$OCF_QA_RUNNER_GID" ]]
[[ $(/usr/bin/readlink /proc/self/ns/net) == "$OCF_QA_NETNS" && $OCF_QA_NETNS != "$OCF_QA_HOST_NETNS" ]]
[[ $(/usr/bin/grep -Ec "^Cap(Inh|Prm|Eff|Bnd|Amb):[[:space:]]*0+$" /proc/self/status) == 5 ]]
/usr/bin/grep -Eq "^NoNewPrivs:[[:space:]]*1$" /proc/self/status
[[ $(/usr/sbin/ip -o link show | /usr/bin/wc -l) == 1 && -z $(/usr/sbin/ip -4 route show default) && -z $(/usr/sbin/ip -6 route show default) ]]
/usr/sbin/ip -o link show dev lo >/dev/null
[[ -c /dev/kvm && -r /dev/kvm && -w /dev/kvm ]]
printf "%s\\n" "ISOLATED_RUNNER_NONROOT_CAPZERO_NNP1_LOOPBACK_ONLY_KVM_PASS"
if [[ $mode == --preflight ]]; then exit 0; fi
[[ $mode == --run && -d $root && -d $inputs && -d $evidence ]]
exec /bin/bash --noprofile --norc -s -- "$root" "$inputs" "$evidence"
'\'' -- "$mode" "$root" "$inputs" "$evidence"
' -- "$uid" "$gid" "$host_ns" "$mode" "$HOME" "${ANDROID_HOME:-}" "${JAVA_HOME:-}" "$RUNNER_TEMP" "$source" "$root" "$inputs" "$evidence" || { echo 'Held: private network namespace creation, capability drop or isolated workload failed'; exit 1; }
