#!/usr/bin/env bash
# Copies AllyOptimizer onto a USB drive (Mac or Linux), into an AllyOptimizer folder on it.
#   bash make-usb.sh /Volumes/MYUSB
# Then on the PC, open the drive and double-click AllyOptimizer\Run AllyOptimizer.cmd.
set -eu
usb="${1:-}"
if [ -z "$usb" ] || [ ! -d "$usb" ]; then
    echo "Usage: bash make-usb.sh /Volumes/<your USB drive>"
    echo "Drives found:"; ls /Volumes 2>/dev/null || ls /media/"$USER" 2>/dev/null || true
    exit 1
fi
here="$(cd "$(dirname "$0")" && pwd)"
mkdir -p "$usb/AllyOptimizer"
for f in AllyOptimizer.ps1 AllyOptimizerGui.ps1 Main.ps1 install.ps1 start.ps1 "Run AllyOptimizer.cmd" xboxWallpaper.jpg README.md; do
    cp "$here/$f" "$usb/AllyOptimizer/"
done
# Remove the hidden ._ files macOS adds on USB drives.
dot_clean -m "$usb/AllyOptimizer" 2>/dev/null || true
find "$usb/AllyOptimizer" -name '._*' -delete 2>/dev/null || true
echo "Done: $usb/AllyOptimizer. On the PC, double-click 'Run AllyOptimizer.cmd' in that folder."
