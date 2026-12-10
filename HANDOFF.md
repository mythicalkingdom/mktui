# mktui: notes for starting a general purpose text UI library

Written 2026-12-10 from the `mkdraw8` work in the project mk-fpc (a sibling checkout, `../mk-fpc`; git `main`, last commit at the time `4dff016`).  Nothing here is copied: the code lives in
mk-fpc and these notes say where, what is general, what is tied to mkdraw8, and what to decide.  Read `MKDRAW8-PLAN.md` in mk-fpc for the history and the reasons.

## What it is

A UTF-8, 24 bit colour text user interface in Free Pascal (objfpc, `{$H+}`), no Free Vision.  It was written for `mkdraw8` (a UTF-8 screen editor) and
turned out faster and nicer looking than Free Vision.  It is a set of units and procedures (modal widgets over a base layer you draw), not an event-driven view framework.
Linux first; the Windows body has run on a real Windows machine (see "Not verified" for what is still unchecked).

## The units (all in `mk-fpc/src/`)

General already (nothing about drawing programs in them):

| unit | lines | what | notes |
|---|---|---|---|
| `MKU8Cell.pas` | 553 | `TU8Cell`, `TU8Grid` (cells, combining mark list, undo-friendly `TakeFrom`, `CopyFrom`, `ShiftRow`, `Repair`), `TU8Colour` (default / palette index / RGB in one LongWord), `CharWidth`, `U8Encode`, `U8Decode` | width tables come from `MKU8Width.Inc`, made by `tools/gen-u8-width.py` (Unicode 15.1) |
| `MKU8Scr.pas` | 477 | `TU8Screen`: two grids (`Next`, `Last`), `Render` diffs them into one string (runs, own CUP after wide characters and marks, synchronised output `?2026`, alt screen `?1049`, autowrap off), `Open` / `Close` / `Flush`, colour depth cut (24 bit, 256, 16 through `MKExtColor`), `TerminalSize`, `TerminalDepth` | Windows body is in the `{$ELSE}` of `{$IFDEF UNIX}` near the end |
| `MKU8Key.pas` | 896 | `TU8KeyParser` (bytes to events: chars, keys with Shift / Alt / Ctrl, SGR mouse incl. wheel, bracketed paste, `?1016` pixel mouse, query replies as `kkReport`), `ReadKey` with a timeout, `KeysOn` / `KeysOff`, `ConsoleOpen` for Windows | one reading loop for both systems; only `WriteOut`, `WaitByte`, `ReadBytes`, `HookResize` differ.  `KeyGone` tells a closed terminal from a timeout |
| `MKU8Ui.pas` | 712 | `TU8Ui`: `GetKey`, `GetKeyTimed`, `Draw` (calls your base layer), `Box`, `Input` (line editor with UTF-8, Home / End / Del), `Ask`, `Menu`, `MenuTwo` (groups on the left, items and keys on the right), `ShowText` (scrolling page), `PickColour` (16 x 16 palette grid, D default, # hex RGB, mouse) | colours are fixed palette indexes (black on light grey) so it looks the same everywhere |
| `MKU8Files.pas` | 99 | `ChooseFile`: folder menu with an extension filter and a "type a name" entry | uses `MKFile` (`mf...`) for the file calls |
| `MKU8Chars.pas` | 260 | `PickChar`: 17 groups of Unicode, recent list, U = code point | recent list is a unit variable |
| `MKU8Conf.pas` | 206 | settings file `key=value` (`~/.config/<name>`, `%APPDATA%`, an environment variable overrides) | the keys written are mkdraw8's; the path and reading code is general |

Tied to mkdraw8 (leave behind, or use as examples): `MKU8Edit.pas` (the editor, 1945 lines: the best example of how to use the widgets, selection, undo by snapshots, the key table),
`MKU8File.pas` (the `.utf` format), `MKU8Sub.pas` and `MKU8Line.pas` (block and line drawing), `MKU8Ans.pas` (CP437 export, chafa), `MKDraw8.pas` (command line and start-up order).

Supporting units the library needs, **now in the project `mkrtl`** (`../mkrtl`, https://github.com/mythicalkingdom/mkrtl, GPL-3.0; moved out of mk-fpc 2026-12-10): `MKExtColor` (`Nearest16`, `RgbTo256`,
`Index256Rgb`, `TermColors`), `MKFile` (all file / folder calls go through `mf...`; `tests/filecalls.py` in mkrtl enforces it), `MKFold` + `MKFoldTab.Inc` and `MKCp437` (Unicode to CP437 folding, only if CP437
output is wanted), `MKString`, `MKPlat`.  Also there and useful for a terminal program: `MKFdIO` (read / write / wait on a descriptor, several at once: keyboard plus socket; terminal modes; Linux and Windows) and
`MKSignal` (stop and reload signals; Ctrl-C and console close on Windows), `MKSock`, `MKNet`, `MKTls`, `MKHttp`.  See mkrtl's README for the full table.

## How the pieces fit (the shape worth keeping)

1. `TU8Screen.Create(cols, rows, depth)`, `Open` (raw mode, alt screen, mouse on).
2. Your program owns a base layer procedure (`Compose`) that clears `S.Next`, draws into it (`S.ShowGrid`, `S.PutText`, `S.Next.Put`), sets the cursor.
3. `Ui := TU8Ui.Create(S, @Compose)`; the main loop is `Ui.Draw; S.Flush; Ui.GetKey(K)` (or `GetKeyTimed` for a blinking cursor or a clock).
4. A widget is a loop of its own: `Draw` the base, draw itself over it, `Flush`, read a key.  A resize is followed inside the widget (the screen is made again, the base redrawn).
5. `Close` restores the terminal; an exit procedure and SIGTERM / SIGHUP handlers do too.

This is why it feels responsive: one diffed write per key, no view tree, no idle redraw.

## Tests worth carrying over

* `tests/u8term.py`: a small UTF-8 / 24 bit terminal emulator (cells with colour, wide characters, combining marks, CUP, SGR, ED / EL, modes) used to check what a program really shows.
* `tests/mkdraw8test.py`: runs the real program in a pty, sends keys, reads the model terminal (use as the template for any new program's script tests).
* `tests/mkdraw8test.pas`: unit tests of the key parser, grid, renderer (a model terminal in Pascal), file format.
* `build.sh` lines for `mkdraw8` and `mkdraw8test` show how they are run.

## Decisions to take in mktui

* **Name and namespace:** the units are `MKU8*` / `TU8*` (U8 = UTF-8).  Choose a prefix (`TUI`?) before others depend on it; renaming later is a mechanical but wide change.
* **Dependencies (decided 2026-12-10):** mktui depends on **mkrtl**, it does not copy it.  Use the same convention as mk-fpc, mkbtf, mkdbf and mklua: a sibling checkout `../mkrtl` (development), the git
  submodule `mkrtl` (releases, pinned), or `MKRTL=` to override; copy `tools/mkrtl.sh` from mk-fpc (sourced by the build scripts: finds it or stops with a message) and put `-Fu"$MKRTL/src" -Fi"$MKRTL/src"` on every
  compile (the `-Fi` is for `MKB.Def`).  Windows cross builds: `$MKRTL/tools/winfpc.sh` (run in the project); arm64: `$MKRTL/tools/arm64-fpc.sh` or source `arm64-toolchain.sh` and use `$CROSS`.
  Check a change to a base unit with `mkrtl/tests/run.sh` and `mkrtl/tools/check-consumers.sh`.  mkrtl must not use anything from mktui (layering: mkrtl <- mktui <- programs; `tools/depmap.py --check` in mk-fpc tests mkrtl's side).
* **Grid size:** mkdraw8 uses 80 x 23 but `TU8Grid` takes any size and `TU8Screen` any size; the widgets centre in the screen.  Check nothing assumes 80 columns (the colour picker is 38 x 22, the group menu about 56 wide).
* **Form widgets (missing):** text fields inside a dialog, checkbox, radio buttons, buttons, a list with a scroll bar, tab order, a menu bar and a status bar as components, overlapping or movable windows.
  The first real test should be porting one of the programs that now use Free Vision: `mkconfig` or `mkusered` (mk-fpc), which need forms.  Decide: keep the "modal procedure" style (simple) or add a small view layer only for forms.
* **Themes:** the chrome uses fixed palette colours (black on light grey, selected = white on black).  A theme record (fg, bg, selected, frame, shadow) would be the first generalisation.
* **Key set:** a key table (name to key) so programs can offer their own bindings; mkdraw8's are hard-coded in `HandleKey`.
* **Mouse:** click, drag, wheel, pixel position (`?1016`) work in the parser; widgets use only click and wheel.  Double click, hover, drag of windows are not done.
* **Unicode data:** widths are from Unicode 16.0 (`tools/gen-tui-width.py`, run on the UCD files); the block characters of Unicode 16 (sextants / octants / quarters) are handled by mkdraw8's tables, not here.  A names table (for a character search) is not present.

## Couplings found while splitting mkrtl (cut these when the units are copied)

* `MKU8Scr` uses `MKU8File` (the mkdraw8 `.utf` format) only for `U8Sgr` (the SGR string of a look at a colour depth: 16 / 256 / 24 bit): move `U8Sgr` / `ColCode` into a general unit, `MKU8Scr` should not need the file format.
* `MKU8Conf` uses `MKU8Edit` in its interface (the keys it writes are mkdraw8's): the reading and writing code is general, the key list is not.
* `MKU8Key` reads and waits with its own `BaseUnix` / Windows code; `MKFdIO` (mkrtl) already has `fdWait`, `fdWaitAny` and the terminal modes for both systems: decide whether MKU8Key should use it (one place for the Windows details).

## Known quirks that cost time (keep a note in mktui)

* `for` counters must be local to the routine: a nested procedure cannot use the outer routine's loop variable ("Illegal counter variable").
* Identifiers that look like Pascal file calls (`Rewrite`, `Erase`, `Assign`) trip `tests/filecalls.py`; names such as `RewriteSgr`, `EraseCell`, `TakeFrom` were used.
* A key reader that returns False on a timeout and on a closed terminal looks the same unless `KeyGone` is set.
* The parser must be fed the escape sequence in one piece or wait about 40 ms for the rest (a lone Esc is a key after that time).
* Sending a mouse report mode without turning it off at exit leaves the shell printing junk: `KeysOff` is called from `RestoreTty` and the exit procedure.
* Bold or colour reset: write `ESC[0m` before the CR LF of each line when saving files, or the next line inherits the background.
* FPC on Windows: `ReadConsoleInputW` with `ENABLE_VIRTUAL_TERMINAL_INPUT` gives the escape sequences as key events (take `bKeyDown` records, `UnicodeChar`, combine surrogate pairs).

## Other text user interfaces in the tree (what mktui should replace)

`MKRTL-MAP.md` / `MKRTL-PLAN.md` in mk-fpc (2026-12-10) found three: Free Vision (`mkconfig`, `mkmenu`, `mkusered`, `mkdraw`, `mkqwkcfg`; units `MKKbd`, `CfgForm`, `MKDrawCf` ...), a copy of mkedit's
(`MKTuiCp`, `MKTuiKeys`, `MKTuiScr`: over the `Video` unit with CP437 cells; used by `mkconnect`, units `MKConnUi`, `MKConnCall`), and the `MKU8*` units of mkdraw8.  The base units are now in mkrtl (done: waves 1 to 3; the map is `MKRTL-MAP.md`, the plan and what stayed in mk-fpc is `MKRTL-PLAN.md`).  The mkedit copy uses `MKFdIO` and `MKSignal`, which are in mkrtl too, so
mktui can use them directly.  mktui depends on mkrtl, not on mk-fpc.

## Not verified (as of 2026-12-10)

* The Windows body: the author ran mkdraw8 on a real Windows machine and it worked (2026-12-10; version, terminal and features tried not recorded).  Still unchecked: both Windows Terminal and the old console host separately, the refusal message on an old host, resize and mouse details.
* Real terminals: the tests use the model terminal.  Hand tests planned: kitty / WezTerm / foot (24 bit), a 256 colour terminal, SyncTERM, MKTerm (web, `original/mkterm` and `web/mkterm` in mk-fpc).
* The `?1016` pixel mouse on a real terminal.
* arm64: `mkdraw8` builds for aarch64 (`tools/cross-arm64.sh`, 2026-12-10, linked only); it has not been run on an ARM machine.

## Switching the mk-fpc programs over

(Since 2026-12-10 this is done from the mk-fpc session: see `MKTUI-NOTES.md` there.  What follows is the original plan.)

When mktui is complete the Free Vision programs in mk-fpc (`mkconfig`, `mkmenu`, `mkusered`, `mkdraw`, `mkqwkcfg`, see `MKBBS.md`) can move to it one by one; `mkdraw8` first, since it already uses the same code.
Plan for it: mk-fpc builds against mktui the way it does against mkrtl (a sibling `../mktui` for development, a git submodule `mktui` pinned for releases, `MKTUI=` to override; `tools/mkrtl.sh` is the
pattern, extend it or add `tools/mktui.sh`; `-Fu`/`-Fi` paths in `build.sh`, `tools/wincheck.sh`, `tools/cross-arm64.sh`, `tools/winfpc.sh`), and the `MKU8*` units in mk-fpc become thin or disappear.  Do it in
one commit, delete the moved units in the same commit (a stale `.ppu` or a second copy on the path is what to avoid), run the full `build.sh`, `tools/wincheck.sh` and `tools/cross-arm64.sh`, and ask before
pushing; mkrtl's way of doing wave 1 to 3 (branch, full build, push, move the pin, merge) worked well.

## Where to read more in mk-fpc

* `MKDRAW8-PLAN.md`: the phases, the design decisions of phase 0, findings and deviations, the Windows body notes.
* `MKDRAW8.md`, `man/mkdraw8.1`: the user side.
* `MAINTENANCE-PLAN.md` item 7: where the idea started.
* Conventions of the earlier sessions: MKFile only for file calls, warn about Windows, ask before the full `build.sh`.
