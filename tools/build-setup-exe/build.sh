#!/bin/sh
# Build Setup.exe for ScanMail on Linux using Zig (installed via pip: pip install ziglang).
set -e
cd "$(dirname "$0")"
ZIG="${ZIG:-$HOME/.local/lib/python3.11/site-packages/ziglang/zig}"
if [ ! -x "$ZIG" ]; then
  ZIG="$(command -v zig || true)"
fi
if [ -z "$ZIG" ]; then
  echo "Zig not found. Install it with: pip3 install --user ziglang" >&2
  exit 1
fi
python3 generate_data.py ../../ScanMail setup_data.h
"$ZIG" cc -target x86_64-windows-gnu -O2 -Wl,--subsystem,windows \
  -o ../../ScanMail/Setup.exe setup_launcher.c
echo "Built ../../ScanMail/Setup.exe"
