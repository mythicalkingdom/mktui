#!/bin/sh
# SPDX-License-Identifier: GPL-3.0-or-later
# wincheck.sh - compile and link the examples for win64 (not run: test on Windows).  Run from the top of mktui.
# usage: tools/wincheck.sh [dir of the win64 units]   (default: $MK_WIN64_UNITS; without any the check is skipped, exit 0)
cd "$(dirname "$0")/.." || exit 1
. tools/mkrtl.sh || exit 1
U=${1:-$MK_WIN64_UNITS}
if [ -z "$U" ] || [ ! -f "$U/sysutils.ppu" ]; then echo "wincheck: skipped (no win64 units; set MK_WIN64_UNITS)"; exit 0; fi
export MK_WIN64_UNITS=$U
for p in examples/*.pas tests/tui*test.pas; do
  "$MKRTL/tools/winfpc.sh" -B -Futests -Fisrc -vewn -Sh "$p" > build/wincheck.log 2>&1 || { cat build/wincheck.log; exit 1; }
  echo "win64 ok: $p"
done
