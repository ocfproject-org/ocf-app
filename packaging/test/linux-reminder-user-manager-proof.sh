#!/usr/bin/env bash
# SPDX-License-Identifier: Apache-2.0
# Actual standard-user systemd manager + exact installed DEB helper, only on a
# disposable GitHub-hosted VM. No existing user/session or real notification
# service is used. This never runs on a personal computer or self-hosted runner.
set -euo pipefail
[[ ${GITHUB_ACTIONS:-} == true && ${RUNNER_ENVIRONMENT:-} == github-hosted ]]
[[ $# == 2 && $2 =~ ^[a-f0-9]{64}$ ]]
package=$(realpath -e -- "$1")
[[ $(sha256sum "$package" | cut -d' ' -f1) == "$2" ]]
[[ $(dpkg-deb -f "$package" Package) == ocf-preview ]]
[[ $(dpkg-query -W -f='${db:Status-Status}' ocf-preview) == installed ]]
[[ $(dpkg-query -W -f='${Version}' ocf-preview) == "$(dpkg-deb -f "$package" Version)" ]]
root=$(cd "$(dirname "$0")/../.." && pwd)
test -d "${RUNNER_TEMP:?}"
work=$(mktemp -d /tmp/ocf-linux-reminder-user.XXXXXXXX)
chmod 755 "$work"
home="$work/home"
user="ocfreminder$(printf '%08x' "$RANDOM")"
uid=''
server=''
cleanup() {
  if [[ -n $uid ]]; then
    sudo -n systemctl stop "user@$uid.service" || true
    sudo -n pkill -TERM -u "$uid" || true
    sudo -n systemctl stop "user-runtime-dir@$uid.service" || true
    sudo -n userdel --remove "$user" || true
  fi
  if [[ -n $server ]]; then wait "$server" 2>/dev/null || true; fi
  rm -rf -- "$work"
}
trap cleanup EXIT
if getent passwd "$user" >/dev/null; then exit 1; fi
dpkg-deb --fsys-tarfile "$package" | tar -xOf - ./usr/lib/ocf-preview/ocf_reminder_helper > "$work/helper"
cmp "$work/helper" /usr/lib/ocf-preview/ocf_reminder_helper
dart compile exe "$root/packaging/test/linux-reminder-user-manager-probe.dart" -o "$work/probe"
chmod 755 "$work/probe"
cp "$root/packaging/test/linux-reminder-user-daemon.py" "$work/daemon.py"
chmod 644 "$work/daemon.py"
sudo -n useradd --create-home --home-dir "$home" --shell /usr/sbin/nologin "$user"
uid=$(id -u "$user")
[[ "$uid" != 0 && "$uid" != "$(id -u)" ]]
as_user() {
  sudo -n -u "$user" env -i PATH=/usr/bin:/bin LC_ALL=C.UTF-8 HOME="$home" \
    XDG_CONFIG_HOME="$home/.config" XDG_RUNTIME_DIR="/run/user/$uid" \
    DBUS_SESSION_BUS_ADDRESS="unix:path=/run/user/$uid/bus" OCF_SYNTHETIC_REMINDER_USER=1 "$@"
}
manager_start() {
  sudo -n systemctl start "user-runtime-dir@$uid.service" "user@$uid.service"
  for i in {1..40}; do
    if as_user systemctl --user show --property=Version --value >/dev/null 2>&1 && [[ -S /run/user/$uid/bus ]]; then break; fi
    sleep .25
  done
  as_user systemctl --user show --property=Version --value
  # Do not import or mutate manager environment. The product-owned helper
  # unit must bind its own conventional per-user runtime bus independently.
  [[ ! -e "/var/lib/systemd/linger/$user" ]]
  if linger=$(loginctl show-user "$user" -p Linger --value 2>/dev/null); then [[ "$linger" == no ]]; fi
  as_user rm -f "$home/daemon-ready"
  as_user /usr/bin/python3 "$work/daemon.py" "$home" &
  server=$!
  for i in {1..40}; do as_user test -s "$home/daemon-ready" && break; sleep .25; done
  as_user test -s "$home/daemon-ready"
}
diagnose_delivery() {
  # All queries are confined to the disposable user's manager/UID.
  for witness in notification-received route-received notification-closed daemon-error; do
    if as_user test -s "$home/$witness"; then
      printf 'OCF_LINUX_SYNTHETIC_WITNESS %s=present\n' "$witness"
    else
      printf 'OCF_LINUX_SYNTHETIC_WITNESS %s=missing\n' "$witness"
    fi
  done
  as_user systemctl --user list-timers --all 'ocf-preview-practice-v1-*' || true
  as_user systemctl --user list-units --all 'ocf-preview-practice-v1-*' || true
  as_user systemctl --user show 'ocf-preview-practice-v1-*' \
    --property=Id,ActiveState,SubState,Result,LastTriggerUSec,NextElapseUSecRealtime,ExecMainCode,ExecMainStatus || true
  sudo -n journalctl --no-pager _UID="$uid" --since '-3 min' -n 80 || true
}
manager_start
# Real standard-user manager is reachable even if app session bus is invalid
# or missing. No timer/ownership receipt may be created in either case.
as_user env DBUS_SESSION_BUS_ADDRESS="unix:path=$home/nonstandard-bus" "$work/probe" "$home" reject-session
as_user env -u XDG_RUNTIME_DIR "$work/probe" "$home" reject-session
before_env=$(as_user systemctl --user show-environment | grep -E '^(DBUS_SESSION_BUS_ADDRESS|XDG_RUNTIME_DIR)=' || true)
# GLib default, matching /run/user/<effective UID>/bus; no global import.
as_user env -u DBUS_SESSION_BUS_ADDRESS "$work/probe" "$home" schedule
after_env=$(as_user systemctl --user show-environment | grep -E '^(DBUS_SESSION_BUS_ADDRESS|XDG_RUNTIME_DIR)=' || true)
[[ "$before_env" == "$after_env" ]]
echo OCF_LINUX_REAL_USER_MANAGER_ENV_UNCHANGED_PASS
# The scheduling process is now gone. The actual systemd timer invokes the
# actual installed helper. The private synthetic daemon sends no OS toast.
for i in {1..360}; do
  if as_user test -e "$home/daemon-error"; then diagnose_delivery; exit 1; fi
  if as_user test -s "$home/notification-received" && as_user test -s "$home/route-received" && as_user test -s "$home/notification-closed"; then break; fi
  sleep .25
done
if ! (as_user test -s "$home/notification-received" &&
      as_user test -s "$home/route-received" &&
      as_user test -s "$home/notification-closed") ||
      as_user test -e "$home/daemon-error"; then
  diagnose_delivery
  exit 1
fi
echo OCF_LINUX_REAL_USER_CLOSED_PROCESS_DELIVERY_PASS
# Let the one-shot service return before cancellation/status.
sleep 1
as_user env DBUS_SESSION_BUS_ADDRESS="unix:path=$home/nonstandard-bus" "$work/probe" "$home" after-delivery
sudo -n systemctl stop "user@$uid.service"
sudo -n pkill -TERM -u "$uid" || true
wait "$server" 2>/dev/null || true
server=''
manager_start
as_user "$work/probe" "$home" verify-restart
as_user env -u XDG_RUNTIME_DIR -u DBUS_SESSION_BUS_ADDRESS "$work/probe" "$home" after-manager-restart
if as_user test -e "$home/daemon-error"; then exit 1; fi
echo OCF_LINUX_INSTALLED_USER_MANAGER_PROOF_PASS
