#!/bin/bash
# Double-click (macOS), or right-click and Run as a Program (Linux): sign the draft release and make it public.
# What it does: tools/package/sign_release.sh. The window stays open until you press Enter.
cd "$(dirname "$0")" && ./sign_release.sh "$@"
echo
read -r -p "Press Enter to close. " _
