# mktui: plan and decisions

Started 2026-12-10 from `HANDOFF.md` (the notes written in mk-fpc) and an analysis of the code of the `MKU8*` units.  The roadmap is at the end, with what is done.

## Decisions (2026-12-10)

* **Names:** units `Tui*`, types `TTui*` (`PTui*` pointers), free routines `tui*` (`TuiEncode`, `TuiTextWidth` ...), the short constants stay (`kUp`, `kkChar`, `cfBold`, `ckRgb`).  Not `MKTui*`: mk-fpc has `MKTuiScr`, `MKTuiKeys` (the mkconnect copy) until mkconnect is ported.
* **Licence / hosting:** GPL-3.0-or-later, GitHub `mythicalkingdom/mktui` like mkrtl.
* **Layering:** mkrtl <- mktui <- programs.  `tools/layercheck.py` enforces it (every unit listed in `LAYERS`, a unit uses only lower layers, mkrtl and a list of RTL units).  mktui uses nothing from mk-fpc.
* **Dialect:** objfpc, `{$H+}` (`src/Tui.Def`).  mkrtl is Turbo Pascal dialect with ShortString: the programs that talk to mkrtl-style units convert at the boundary.
* **Files:** every file and folder call through `MKFile` (`mf...`); `build.sh` runs mkrtl's `tests/filecalls.py` on `src/`.
* **Terminal I/O:** Unix through `MKFdIO` (poll, read, write loop, raw mode, size); Windows keeps its own console code in `TuiTerm` (MKFdIO's console mode is code page 437 with no mouse or size events, and drops resize events).  Later a UTF-8 / mouse / resize console mode for MKFdIO may be proposed to mkrtl (the owner agreed; a change across consumers, checked with `mkrtl/tests/run.sh` and `tools/check-consumers.sh`).  mktui keeps its own SIGWINCH / SIGTERM / SIGHUP handlers (MKSignal treats HUP as "reload") and on Windows a console control handler.
* **Grid size:** no default size in the library (80 x 23 was mkdraw8's).  Widgets lay out from the screen size, clip, and have a minimum; below it "Terminal too small".  Text is measured in columns (`TuiTextWidth`, `TuiTextFit`, `TuiTextCut`, `TuiTextPad`), never with `Length`.
* **Forms:** keep the modal-procedure style for everything; add a small form layer (`TuiForm`) only for dialogs: `TTuiForm` holds controls (label, edit, check, radio, choice, button, list with scroll bar), tab order, hotkeys, mouse focus, a hint line, `OnF2` / `OnLeave` / validation.  `Form.Run` is one more modal loop (draw the base, draw the form, one flush, read a key).  The menu bar and the status line are components the program's base layer draws; `MenuBar.Run` opens pull-downs modally.  No overlapping or movable windows (stacked modals look like overlap); revisit only if a port needs it.
* **Themes:** a `TTuiTheme` record (Normal, Frame, Title, Selected, SelectedInactive, Field, FieldFocus, Disabled, Hint, Shadow, Hotkey: fg, bg, flags), one global `Theme`, defaults = today's black on light grey with palette indexes, `LoadTheme` from the settings file.
* **Key table (done 2026-12-10):** `TuiKeyMap`: `TuiKeyName` / `TuiParseKey` / `TuiKeyEqual` and `TTuiBindings` (key to command id, shortcut text, rebinding, a user's key file).  mkdraw8's `HandleKey` moves to it in the mk-fpc session (`MKTUI-NOTES.md` there).
* **Mouse:** widgets use click and wheel (list, menu, text page) and a double click (400 ms, same cell, in `TuiKeys`).  No hover, no window dragging.  (The wheel is parsed but no widget used it before.)
* **Code pages:** the library is UTF-8.  Programs whose data are CP437 (the BBS files; so far only ASCII is in them) convert at the boundary with mkrtl's `MKCp437` / `MKFold`; the form layer must be able to read and write a field in CP437 (a field option), and a field limit counts what the file holds, not UTF-8 bytes.
* **Screens may be redesigned** where it improves usability when the Free Vision programs are ported; the keys that people use (Esc, Enter, Tab, Alt-letter) stay.
* **Unicode data:** `tools/gen-tui-width.py` makes `src/TuiWidth.Inc` (Unicode 16.0, from the UCD files: `tools/gen-tui-width.py DIR` with `UnicodeData.txt` and `EastAsianWidth.txt` of that version from unicode.org; Python's own `unicodedata` is only 15.1).  mkdraw8 uses this table too (its `MKU8Width.Inc` is gone), so it gets 16.0 with the next pin.  Block glyphs (sextants / octants) stay in mkdraw8.  No character names table (about 1 MB).
* **Real-terminal checks** (the author tests; not claimed until done): Windows 10/11 was run for mkdraw8 (2026-12-10); still open: Windows Terminal and the old console host separately, the refusal on an old host, resize and mouse details, the `?1016` pixel mouse, kitty / WezTerm / foot / SyncTERM, arm64 hardware (cross build links only).

## Layers (each uses only the ones below it)

| layer | units | from |
|---|---|---|
| mkrtl | `MKExtColor`, `MKFdIO`, `MKFile`, `MKCp437` ... | mkrtl |
| 1 | `TuiVer`, `TuiCell` (cell, grid, colours, UTF-8, widths of characters and text) | MKU8Cell |
| 2 | `TuiSgr` (colour sequences by depth), `TuiKeys` (the key parser: bytes to events, no terminal) | MKU8File (ColCode, U8Sgr), MKU8Key |
| 3 | `TuiKeyMap` (key names, key to command table), `TuiTerm` (raw mode, read, write, size, depth, locale, signals, Windows console, the scripted terminal) | MKU8Key, MKU8Scr |
| 4 | `TuiScreen` (two grids, `Render` diff, `Open` / `Close` / `Flush`) | MKU8Scr |
| 5 | `TuiTheme` (looks, the global `Theme`, settings text of a look) | new |
| 6 | `TuiEdit` (`TTuiEdit`: the line editor of `Input` and of the form fields) | from MKU8Ui (`Input`) |
| 7 | `TuiUi` (`GetKey`, `Box`, `Input`, `Ask`, `YesNo`, `Menu`, `MenuTwo`, `ShowText`, `Message`, `Wait`, `PickColour`, `TooSmall`) | MKU8Ui |
| 8 | `TuiChars` (picker, `TTuiRecentChars`), `TuiFiles` (`TuiChooseFile`), `TuiConf` (`TTuiConf`: settings file, theme keys) | MKU8Chars, MKU8Files, MKU8Conf |
| 8 | (also) `TuiAttr` (the DOS attribute picker) | CfgColor |
| 9 | `TuiForm` (`TTuiForm`: fields, checks, hot keys, placed or automatic layout), `TuiList` (pick / edit / mark lists) | new (step 5) |
| 10 | `TuiMenuBar` (`TTuiMenuBar`: titles, drop-downs, check marks, shortcuts; uses the caption helpers of `TuiForm`) | new (step 5) |

(The first plan had `TuiKeys` and `TuiTerm` on one layer; the parser is below the terminal so the parser can be tested alone, and the screen is above the terminal.)

## What changed from the MKU8 code (step 2)

* `Ice` (iCE colours, a part of mkdraw8's file format) and `U8DefW` / `U8DefH` left `TuiCell`; mkdraw8 keeps them in its own document.
* `MKU8Scr` no longer uses `MKU8File`: `ColCode` / `U8Sgr` are `TuiColCode` / `TuiSgrOf` in `TuiSgr`.
* The resize hook (SIGWINCH) is set by `TuiTermOpen`, not by the mouse switch: a resize is followed with the mouse off too (tested).
* One write loop that survives a short write and `EINTR` (there were two, one of them did not); one read loop (`TuiReadKey` and `TuiReadRaw` share it).
* The scripted terminal (`TuiScript`): keys come from a string, output is collected, the size is given.  Programs and widgets can be tested with no terminal and no pty.
* Windows: a console control handler restores the console when its window is closed (not tested on Windows).

## Roadmap

1. **Skeleton** (done): layout, `Tui.Def`, `build.sh`, `mkrtl.sh`, `layercheck.py`, `tuihello`; builds on Linux, win64 and arm64 (cross: link only).
2. **Core port, layers 1 to 4** (done): `TuiCell`, `TuiSgr`, `TuiKeys`, `TuiTerm`, `TuiScreen`.  `tests/tuitest.pas` (74 checks: the key parser, width, UTF-8, grid, renderer against a model terminal, colour depth, text width, the scripted terminal) and `tests/tuidemotest.py` (29 checks with a pty at 80x24, 40x12, 200x60, 20x6: drawing, keys, mouse, paste, resize with and without the mouse, colour depths, restore on exit and on SIGTERM / SIGHUP, refusals) pass.
3. **Widgets, theme, width fixes** (done): `TuiTheme`, `TuiUi`, `TuiChars`, `TuiFiles`, `TuiConf`.  Text is measured in columns; every widget clips to its box and has a minimum size (below it "Terminal too small", Esc leaves, a resize brings the widget back); the wheel scrolls menus, pages, the picker; the colours come from `Theme`; `TTuiKey.Clicks` counts double clicks (400 ms, same cell and button; no widget uses it yet, the lists of the form layer will).  `tests/tuiuitest.pas` (58 checks: menus with CJK and combining marks, narrow and tiny screens, resize back from too small, long lists, wheel and click, the line to type in columns with scrolling, ask / yes-no, pages, groups menu with more groups than rows, colour picker, theme set / get / bad text, clicks), `tests/tuifilestest.pas` (30: chooser in a real temp folder, picker, recent list, settings file) and 14 more checks in `tuidemotest.py` (the widgets in a real pty: open, choose, Esc, input with wide characters and the cursor column, ask, resize with a menu open, too small, the colour picker) pass.
   Changes from the MKU8 code: the colour picker and the chooser lost nothing; `Ask` has an optional Enter default; `YesNo`, `Message`, `Wait`, scroll arrows (the menu and the page), `ShowHidden` and (Windows) a drive list in the chooser are new; the recent characters are an object (`TTuiRecentChars`) and not a unit variable; the settings file is `TTuiConf` (any program, keeps lines it does not know, `theme.<role>` keys) instead of mkdraw8's key list (which stays in mkdraw8); `MenuTwo` scrolls its group list (before, groups past the screen could be selected but not seen).
4. **Port mkdraw8** (done 2026-12-10: merged in mk-fpc `main`, mktui is a submodule there; first real use, one commit): `tools/mktui.sh` (the `mkrtl.sh` pattern: sibling `../mktui`, submodule `mktui`, or `MKTUI=`), `-Fu` / `-Fi` in `build.sh`, `tools/wincheck.sh`, `tools/cross-arm64.sh`, `tools/winfpc.sh`; `MKU8Edit`, `MKU8File`, `MKU8Sub`, `MKU8Line`, `MKU8Ans` and a mkdraw8-only config unit switch to `Tui*`; in the same commit delete `MKU8Cell`, `MKU8Scr`, `MKU8Key`, `MKU8Ui`, `MKU8Files`, `MKU8Chars`, `MKU8Width.Inc` and clean the old `.ppu`; extend `tools/depmap.py --check` (mktui uses nothing from mk-fpc).  Accept: `mkdraw8test.pas` and `tests/mkdraw8test.py` pass with unchanged expectations; wincheck and cross-arm64 link.  Ask before the full `build.sh` and before pushing; then push mktui, pin the submodule, merge (the way of mkrtl waves 1 to 3).
5. **Form layer and menu bar** (form and bar done 2026-12-10; the list widget is still to do).
   Done: `TuiEdit` (the line editor, taken out of `Input`; the 58 widget checks passed unchanged), `TuiForm` (`tests/tuiformtest.pas`, 70 checks: tab order, hot keys, validation that keeps the focus, `Check` functions, OK checks every field, cancel restores, read only / hidden / disabled, F2 pick and buttons, the mouse, scrolling and columns, placed fields, "too small"), `TuiMenuBar` (`tests/tuimenubartest.pas`, 44 checks: opening keys, choosing by key, hot key, mouse, check marks, disabled items, scrolling, narrow screens), a theme role `Error`, the examples `tuiapp` (settings form) and `tuibar` (bar, form, chooser) with pty tests in `tests/tuiexamplestest.py`.
   What the forms programs of mk-fpc need beyond this (read from `CfgForm` for step 6): fields bound to program variables of several widths and kinds (the facade copies in and out of `Fields[]`: `FieldText` / `StoreText` in `CfgForm` are the model); a form's cancel discards (done: `Run` restores); `F2` choosers and `OnLeave` hooks (done); hints per field (done); placed fields (done; the facade's `Row/Col/FRow/FCol` are `Place`); a choice field cycled by Left / Right (done; up / down move the focus, where `CfgForm` cycled with them as well); ShortString and `{$MODE TP}` stay in the facade, `TuiForm` is UTF-8 `String`.
   **Also done (read from `CfgList`, `CfgBox`, `CfgColor`, `CfgPal`, `CfgMenu`):** `TuiList` (`RunList` = `TuiRunList` / `TTuiList` with `OnKey` for Ins / Del, `RunPick` = `TuiPickList`, `RunPickNav` = `OnNav`, `RunChecks` = `TuiChecks`, `RunMarkList` = `TuiMarkList`; items numbered from 0, text asked for on demand so a list of 100 000 costs the window; type-ahead, wheel, double click, scroll bar; `tests/tuilisttest.pas`, 68 checks), `TuiAttr` (`TuiPickAttr`: the 16 x 8 DOS attribute picker of `CfgColor`, `TuiDosColour` for the DOS to palette order; `tests/tuiattrtest.pas`), item hints in `TuiMenuBar` (`SetHint`: the hint line of `CfgMenu`).  Not needed: `CfgBox` is `TuiUi` (`DoYesNo` = `Ask('YN')`, `MsgBox` = `Message`, `ProcessBox` = `Wait`, `InputLine` = `Input`), and `CfgPal` (the Free Vision hot key red redefined with OSC 4) goes away: the theme role `Hotkey` can be any colour, 24 bit if wished.  `ShowText` of `CfgList` is `TuiUi.ShowText` / `Message`.
   **Tables (done):** `TTuiList` with `Columns` / `GetCell` is a table: a header row (a click calls `OnHeader`, an arrow shows `SortCol`), columns with a width or measured on the first hundred rows, left / right / centre alignment, sideways scrolling with Left / Right, all three modes.  **Hot keys per item (done):** `~x~` in `Menu` / `MenuTwo` items (shared caption code now in TuiCell / TuiTheme). No known gaps left for step 6.
6. **Moved to the mk-fpc session (2026-12-10): port the forms programs and clean up `mkconnect`.**  They change mk-fpc code, so the session there does them; the plan and the facade mapping are in `MKTUI-NOTES.md` in mk-fpc.  mktui has everything they need (forms, lists, tables, menu bar, attribute picker, hot keys); a gap found while porting goes back to the mktui session as a request.
7. **Later (mktui):** a `MKFdIO` UTF-8 console mode (to propose to mkrtl).  The key map is built; moving mkdraw8 to it is for the mk-fpc session.

## Known quirks (kept from the handoff, still true here)

* `for` counters must be local to the routine (a nested procedure cannot use the outer loop variable).
* Names that look like Pascal file calls (`Rewrite`, `Erase`, `Assign`) trip `filecalls.py`; use `RewriteSgr`, `EraseCell`, `TakeFrom`.
* A key reader that returns False on a timeout and on a closed terminal looks the same unless `TuiKeyGone` is set.
* The parser must be fed an escape sequence in one piece or wait about 40 ms for the rest (a lone Esc is a key after that time).
* A mouse report mode left on at exit makes the shell print junk: `TuiKeysOff` is called from `RestoreTty` and the exit procedure.
* Write `ESC[0m` before the CR LF of each line when saving files, or the next line inherits the background.
* FPC on Windows: `ReadConsoleInputW` with `ENABLE_VIRTUAL_TERMINAL_INPUT` gives the escape sequences as key events (take `bKeyDown` records, `UnicodeChar`, combine surrogate pairs).
* Unit order: `Uses Windows, SysUtils` (SysUtils last) or `GetEnvironmentVariable` is the Windows one.
