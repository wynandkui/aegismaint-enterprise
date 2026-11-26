#!/bin/sh
set -eu
mountpoint -q /opt/aegis-ci/_work || { echo 'CI workspace not mounted' >&2; exit 1; }
[ "$(findmnt -T /opt/aegis-ci/_work -no FSTYPE)" = ext4 ] || exit 1
case "$(findmnt -T /opt/aegis-ci/_work -no SOURCE)" in /dev/loop*) ;; *) echo 'CI workspace is not a loop-mounted filesystem' >&2; exit 1 ;; esac
awk '{ if ($1 > 3.0) exit 1 }' /proc/loadavg || { echo 'System too busy for CI' >&2; exit 1; }
awk '$1 == "MemAvailable:" {if ($2 < 1572864) exit 1; found=1} END {if (!found) exit 1}' /proc/meminfo || { echo 'Memory reserve too low' >&2; exit 1; }
avail=$(df -PB1 /opt/aegis-ci/_work | awk 'NR==2 {print $4}')
[ "$avail" -gt 1073741824 ] || { echo 'CI workspace disk reserve too low' >&2; exit 1; }
exit 0
