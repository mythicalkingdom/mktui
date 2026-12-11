#!/bin/sh
# SPDX-License-Identifier: GPL-3.0-or-later
# build.sh - build and check mktui on this machine (run from the top of mktui).  Windows and arm64: see README.md.
cd "$(dirname "$0")" || exit 1
. tools/mkrtl.sh || exit 1          # MKRTL: sibling ../mkrtl, the submodule mkrtl, or $MKRTL
mkdir -p build
FLAGS="-B -Fusrc -Futests -Fu$MKRTL/src -Fi$MKRTL/src -Fisrc -FEbuild -FUbuild -vewn -Sh -O2 -Cr -Ct"
python3 tools/layercheck.py || exit 1
python3 "$MKRTL/tests/filecalls.py" src > /dev/null || { python3 "$MKRTL/tests/filecalls.py" src; exit 1; }   # every file call through MKFile
for f in src/*.pas; do                                   # every unit on its own (a unit that no program uses is checked too)
  fpc $FLAGS "$f" > build/compile.log 2>&1 || { cat build/compile.log; exit 1; }
done
for p in examples/tuihello examples/tuidemo examples/tuimini examples/tuiapp examples/tuibar tests/tuitest tests/tuiuitest tests/tuifilestest tests/tuiformtest tests/tuimenubartest tests/tuilisttest tests/tuiattrtest tests/tuikeymaptest tests/tuimemotest; do
  fpc $FLAGS -o"$(basename "$p")" "$p.pas" > build/compile.log 2>&1 || { cat build/compile.log; exit 1; }
done
./build/tuihello || exit 1
./build/tuitest > build/tuitest.log; rc=$?; tail -1 build/tuitest.log; grep FAIL build/tuitest.log; [ $rc = 0 ] || exit 1
TUIFILESTEST_CONFIG="$PWD/build/envconf" ./build/tuifilestest > build/tuifilestest.log; rc=$?; tail -1 build/tuifilestest.log; grep FAIL build/tuifilestest.log; [ $rc = 0 ] || exit 1
./build/tuiuitest > build/tuiuitest.log; rc=$?; tail -1 build/tuiuitest.log; grep FAIL build/tuiuitest.log; [ $rc = 0 ] || exit 1
./build/tuiformtest > build/tuiformtest.log; rc=$?; tail -1 build/tuiformtest.log; grep FAIL build/tuiformtest.log; [ $rc = 0 ] || exit 1
./build/tuimenubartest > build/tuimenubartest.log; rc=$?; tail -1 build/tuimenubartest.log; grep FAIL build/tuimenubartest.log; [ $rc = 0 ] || exit 1
./build/tuilisttest > build/tuilisttest.log; rc=$?; tail -1 build/tuilisttest.log; grep FAIL build/tuilisttest.log; [ $rc = 0 ] || exit 1
./build/tuiattrtest > build/tuiattrtest.log; rc=$?; tail -1 build/tuiattrtest.log; grep FAIL build/tuiattrtest.log; [ $rc = 0 ] || exit 1
./build/tuikeymaptest > build/tuikeymaptest.log; rc=$?; tail -1 build/tuikeymaptest.log; grep FAIL build/tuikeymaptest.log; [ $rc = 0 ] || exit 1
mkdir -p build/memowork; ./build/tuimemotest build/memowork > build/tuimemotest.log; rc=$?; tail -1 build/tuimemotest.log; grep FAIL build/tuimemotest.log; [ $rc = 0 ] || exit 1
python3 tests/tuidemotest.py build > build/tuidemotest.log; rc=$?; tail -1 build/tuidemotest.log; grep FAIL build/tuidemotest.log; [ $rc = 0 ] || exit 1
python3 tests/tuiexamplestest.py build build/exwork > build/tuiexamplestest.log; rc=$?; tail -1 build/tuiexamplestest.log; grep FAIL build/tuiexamplestest.log; [ $rc = 0 ] || exit 1
