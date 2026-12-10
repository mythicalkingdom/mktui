# mktui

A simple, fast, cross-platform text user interface for Free Pascal: UTF-8, 24 bit colour, no Free Vision.
Linux first, Windows and arm64 as well.  Written for `mkdraw8`, built for any program that needs a text mode UI.
Modal widgets over a base layer you draw, one diffed write per key, no view tree; a small form layer for dialogs.

Status: the core (cells and grid, key parser, terminal, screen with the diffed render), the widgets (menus, line to type, questions, pages of text, colour / character pickers, file chooser, theme, settings file), forms (`TuiForm`) and a menu bar (`TuiMenuBar`) are in; mkdraw8 (mk-fpc) uses it: steps 1 to 5 of `PLAN.md` (a list widget for the forms programs is next).  Version in `src/TuiVer.pas`.
See `PLAN.md` for the decisions and the roadmap and `HANDOFF.md` for where the code comes from (the `MKU8*` units in mk-fpc).

**Using it: [docs/GUIDE.md](docs/GUIDE.md)** (a menu driven program in a few minutes, then the reference for every widget).

## Layout

    src/        the units (Tui*), Tui.Def = compiler settings (objfpc, {$H+})
    examples/   programs that use the library (tuihello is the skeleton check)
    tests/      tuitest.pas, tuiuitest.pas, tuifilestest.pas (unit tests, the widgets run on the scripted terminal), TuiModel.pas (a model terminal in Pascal), tuidemotest.py (pty test: the pattern for programs), tuiterm.py (a model terminal in Python)
    tools/      mkrtl.sh, layercheck.py, cross-arm64.sh, wincheck.sh
    build.sh    build and check on this machine

## Dependencies

mktui depends on **mkrtl** (https://github.com/mythicalkingdom/mkrtl): a sibling checkout `../mkrtl`, a git submodule `mkrtl`, or `MKRTL=`.
`tools/layercheck.py` enforces the layering: mkrtl <- mktui <- programs.  mktui uses nothing from mk-fpc.
All file and folder calls go through mkrtl's `MKFile` (`mf...`); `build.sh` runs mkrtl's `tests/filecalls.py` on `src/`.

## Names

Units `Tui*`, types `TTui*`, free routines `tui*`.

## Build

    ./build.sh               # Linux: layer check, file-call check, every unit, the examples, the unit tests and the pty tests
    tools/cross-arm64.sh     # aarch64 Linux: compile and link only
    MK_WIN64_UNITS=.../rtl/units/x86_64-win64 tools/wincheck.sh   # win64: compile and link only

## Testing a program without a terminal

`TuiScript(input, cols, rows)` (unit `TuiTerm`) replaces the keyboard and the screen: keys are read from the string (`TuiKeyGone` is set when it is used up), what is written is collected (`TuiScriptOutput`), `TuiScriptSize` makes a resize.  Feed the output to `TuiModel.ModelFeed` to see what a terminal would show.

## Licence

GPL-3.0-or-later.
