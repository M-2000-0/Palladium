#!/bin/bash
set -e

BASE="$(cd "$(dirname "$0")" && pwd)"
cd "$BASE"

echo "Palladium Chromebook launcher"
echo "Looking for the project on the mounted SSD..."

# Detect Crostini (Linux VM on ChromeOS) - user files live under /mnt/chromeos
if [ -n "$CROS_SDK_VERSION" ] || [ -f "/opt/google/cros-containers" ] || \
   [ -d "/mnt/chromeos" ] || grep -qi "chromebook\|chromeos" /proc/version 2>/dev/null; then
    echo "Detected ChromeOS (Crostini) environment."
fi

for candidate in \
    "$BASE" \
    /media/*/*/palladium \
    /mnt/*/*/palladium \
    /mnt/chromeos/*/palladium \
    /mnt/chromeos/*/*/palladium \
    /media/*/palladium \
    /mnt/*/palladium; do
    if [ -f "$candidate/palladium/palladium" ]; then
        echo "Found project at $candidate"
        cd "$candidate"
        exec ./plug-and-play.sh
    fi
done

echo "Could not find the Palladium project on the mounted SSD."
echo "Please make sure the SSD is shared with Linux and mounted in /media or /mnt."
echo "On ChromeOS: right-click the SSD in the Files app > 'Share with Linux'."
exit 1
