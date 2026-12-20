#!/usr/bin/env bash
# SPDX-License-Identifier: Apache-2.0
set -euo pipefail
package=${1:?usage: check-deb-layout.sh DEB}
LC_ALL=C dpkg-deb --fsys-tarfile "$package" |
  LC_ALL=C tar --list --file=- --quoting-style=escape |
  LC_ALL=C awk '
    $0 == "./" { next }
    $0 == "./usr/" { usr = 1; next }
    /^\.\/usr\// && !/(^|\/)\.\.(\/|$)/ { next }
    { print "Unexpected Debian payload member: " $0 > "/dev/stderr"; bad = 1 }
    END {
      if (!usr) print "Missing usr directory in Debian payload." > "/dev/stderr"
      if (bad || !usr) exit 1
    }
  '
