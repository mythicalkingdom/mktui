#!/bin/sh
# SPDX-License-Identifier: GPL-3.0-or-later
# cross-arm64.sh - compile and link the examples for aarch64 Linux (not run: test on an ARM machine).  Run from the top of mktui.
cd "$(dirname "$0")/.." || exit 1
. tools/mkrtl.sh || exit 1
mkdir -p build/a64
for p in examples/*.pas tests/tui*test.pas; do
  "$MKRTL/tools/arm64-fpc.sh" -B -Fusrc -Futests -Fisrc -FEbuild/a64 -FUbuild/a64 -vewn -Sh "$p" > build/a64/compile.log 2>&1 || { cat build/a64/compile.log; exit 1; }
  echo "arm64 ok: $p"
done
