# mktui: how to use it

mktui is a small text user interface library for Free Pascal: UTF-8, 24 bit colour (it falls back to 256 or 16), keyboard and mouse, windows that
resize with the terminal. It runs on Linux first; Windows and arm64 build, see [Platforms](#12-platforms-and-what-is-tested).

This guide has two halves. **Parts 1 to 3** get a menu driven program running in a few minutes. **Parts 4 to 12** are the reference: every widget,
every argument, the theme, the settings file, drawing your own screen, testing.

> **What is not here yet.** There is no form *widget* (a window with several fields on it), and no menu *bar*. They are on the roadmap (`PLAN.md`,
> step 5). Until then a form is a menu that shows the values, and Enter on a line edits that value ([Part 5](#5-forms)); it is how
> `examples/tuiapp.pas` does it and it is good enough for a settings screen.

Contents: [1 Set up](#1-set-up) · [2 The smallest program](#2-the-smallest-program) · [3 A fuller program](#3-a-fuller-program) · [4 How it fits together](#4-how-it-fits-together) ·
[5 Forms](#5-forms) · [6 Widget reference](#6-widget-reference) · [7 Keys and mouse](#7-keys-and-the-mouse) · [8 Drawing your own screen](#8-drawing-your-own-screen) ·
[9 Colours and the theme](#9-colours-and-the-theme) · [10 Settings files](#10-settings-files) · [11 Testing](#11-testing-a-program) · [12 Platforms](#12-platforms-and-what-is-tested) · [13 Cheat sheet](#13-cheat-sheet)

---

## 1. Set up

mktui needs [mkrtl](https://github.com/mythicalkingdom/mkrtl) (the base units: file calls, terminal I/O). Put the two projects next to each other:

```
projects/
  mkrtl/
  mktui/
  myprogram/
```

Compile with both `src` folders on the unit path. From the mktui folder, the examples build like this:

```sh
fpc -Fusrc -Fu../mkrtl/src -Fi../mkrtl/src -Fisrc -FUbuild -FEbuild examples/tuimini.pas
./build/tuimini
```

`tools/mkrtl.sh` finds mkrtl for you (`../mkrtl`, a `mkrtl` submodule, or `$MKRTL`), and `./build.sh` builds and tests everything.

For your own program add the same two `-Fu` and `-Fi` paths (mkrtl's and mktui's `src`), and put this first in the program so the dialect is right:

```pascal
{$I Tui.Def}        { sets {$MODE OBJFPC}{$H+}{$I-}{$R-}{$Q-}; found through -Fi<mktui>/src }
```

Two rules of the project that apply to programs that use it:

* **Files go through mkrtl's `MKFile`** (`mfOpen`, `mfForceDirs`, ...), not `Assign`/`Reset`, so Windows names and errors are handled in one place.
* A program must be run in a **UTF-8 terminal** (any modern one is). `TuiTermUtf8` tells you.

## 2. The smallest program

`examples/tuimini.pas`, a main menu with three entries:

```pascal
Program TuiMini;
{$I Tui.Def}
Uses SysUtils, TuiTerm, TuiScreen, TuiUi;

Var
  S: TTuiScreen;
  Ui: TTuiUi;
  Cols, Rows, Choice: Integer;
  Name: String;

Begin
  If Not TuiTermSize(Cols, Rows) Then          { 1. is there a terminal? how big? }
    Begin
    WriteLn('tuimini: not a terminal');
    Halt(2);
    End;
  S := TTuiScreen.Create(Cols, Rows, TuiTermDepth);   { 2. a screen of that size and colour depth }
  If Not S.Open Then                           { 3. raw mode, alternate screen }
    Halt(2);
  Ui := TTuiUi.Create(S, Nil);                 { 4. the widgets; Nil: nothing behind them }
  Name := 'world';
  Repeat
    Choice := Ui.Menu('tuimini', ['Say hello', 'Change the name', 'Quit'], 0);
    Case Choice Of
      0: Ui.Message('Hello', 'Hello, ' + Name + '!');
      1: Ui.Input('Your name', Name, 30);
      2, -1: If Ui.YesNo('Quit?', True) Then Break;     { -1 is Esc }
    End;
  Until False;
  S.Close;                                     { 5. the terminal as it was }
  Ui.Free;
  S.Free;
End.
```

That is the whole pattern: **open a screen, make a `TTuiUi`, call widgets; each widget runs its own key loop and returns an answer.**
There is no event loop to write and nothing to redraw: a widget draws itself, reads keys until the user decides, and returns.

Things to notice:

* `Menu` returns the **index** of the chosen item (0 based) or **-1 for Esc**. Every widget treats Esc as "cancel".
* `Input` edits the text it is given: `Name` starts as `'world'`, and Ctrl-U clears the line. On Enter it returns `True` and changes `Name`;
  on Esc it returns `False` and leaves it alone.
* If the terminal is resized while a widget is open, the screen follows and the widget is drawn again.
* If the program stops in any way (end, `Halt`, SIGTERM, SIGHUP) the terminal is put back.

## 3. A fuller program

`examples/tuiapp.pas` adds what a real program needs: something behind the widgets (a title bar and a key hint), a settings form, a file chooser,
and a settings file that remembers the choices. Run it:

```sh
fpc -Fusrc -Fu../mkrtl/src -Fi../mkrtl/src -Fisrc -FUbuild -FEbuild examples/tuiapp.pas && ./build/tuiapp
```

Its structure, which is a good template:

```pascal
Type
  TApp = Class
    S: TTuiScreen;  Ui: TTuiUi;  Conf: TTuiConf;
    Name: String;  Loud: Boolean;  Accent: TTuiColour;   { the settings }
    Procedure DrawBase;       { what is behind every widget }
    Procedure SettingsForm;   { a form }
    Procedure Run;            { the main menu }
    ...
```

* `Ui := TTuiUi.Create(S, @DrawBase)`: the second argument is the **base layer**. Before a widget draws itself it calls `DrawBase`, so the
  title bar and the hint line stay visible behind menus and dialogs, and come back when a widget closes.
* The main menu is a loop: `Sel := Ui.Menu('Main menu', [...], Sel)`. Passing the last choice back in keeps the highlight where it was.
* `SettingsForm` is a menu whose items show the current values; see [Part 5](#5-forms).
* `Conf := TTuiConf.Create('tuiapp')` keeps the settings in `~/.config/tuiapp` (`%APPDATA%\tuiapp` on Windows); see [Part 10](#10-settings-files).

Read `tuiapp.pas` top to bottom; it is about 200 lines.

---

## 4. How it fits together

| Piece | Unit | What it is |
|---|---|---|
| `TTuiScreen` | `TuiScreen` | the screen: two grids of cells (`Next` is what you draw, `Last` what the terminal shows). `Flush` writes only the difference, as one write. |
| `TTuiUi` | `TuiUi` | the widgets: `Menu`, `Input`, `Ask`, `YesNo`, `Message`, `ShowText`, `PickColour`, `Wait`, `MenuTwo`, and `GetKey`. |
| `Theme` | `TuiTheme` | the colours every widget uses; one global record, restylable by the user. |
| `TTuiConf` | `TuiConf` | a `key=value` settings file in the right place for the system. |
| `TuiChooseFile` | `TuiFiles` | a file chooser built on `Menu`. |
| `TuiPickChar` | `TuiChars` | a Unicode character picker with a "recent" list. |
| `TuiCell` | `TuiCell` | cells, colours, UTF-8 and **text width in columns**. |
| `TuiKeys`, `TuiTerm` | | the key parser, and the terminal (raw mode, size, depth, mouse). |

The ideas:

* **Modal widgets over a base layer.** There is no tree of windows. Your program draws *something* (or nothing); a widget opens over it, runs, closes.
* **Columns, not bytes.** Text is UTF-8. A wide character (漢) is 2 columns, a combining mark (the accent of é written as e + U+0301) is 0. Always
  measure with `TuiTextWidth`, cut with `TuiTextCut`, never `Length`.
* **Nothing assumes a size.** Widgets size themselves to their text, up to the screen less a margin. If the terminal is smaller than a widget's
  minimum, it shows `Terminal too small / needs WxH, Esc` instead, and comes back when the terminal grows.
* **One frame, one write.** Everything is drawn into `S.Next`, then `S.Flush` is called (the widgets do this themselves). Drawing never touches the terminal directly.

---

## 5. Forms

A form here is a menu that shows values. Each line is a field; Enter edits it with the widget that suits it; a last line ends the form.

```pascal
Procedure TApp.SettingsForm;
  Var
    Sel: Integer;
    Items: Array Of String;
    Yes: String;
  Begin
  Sel := 0;
  Repeat
    If Loud Then Yes := 'yes' Else Yes := 'no';
    Items := ['Name:     ' + Name, 'Loud:     ' + Yes, 'Colour:   ' + TuiColourText(Accent), 'Done'];
    Sel := Ui.Menu('Settings', Items, Sel);       { rebuilt every time round, so the values show }
    Case Sel Of
      0: Ui.Input('Name', Name, 30);              { text }
      1: Loud := Ui.YesNo('Greet loudly?', Loud); { yes / no }
      2: Ui.PickColour('Title bar colour', Accent);   { a colour }
      3, -1: Break;                               { Done, or Esc }
    End;
  Until False;
  SaveSettings;
  End;
```

Which widget for which field:

| Field | Widget |
|---|---|
| a line of text | `Input(Title, Text, MaxChars)` |
| yes / no | `YesNo(Question, Default)` |
| one of a few things | `Menu` (the items are the choices) or `Ask('Mode?', 'ABC')` |
| a number | `Input`, then `StrToIntDef`, and ask again if it is out of range (`Ui.Message('Error', ...)`) |
| a colour | `PickColour` |
| a file | `TuiChooseFile` |
| a character | `TuiPickChar` |
| a long choice list | `Menu` with many items (it scrolls); grouped: `MenuTwo` |

Tips:

* Pad the labels with spaces so the values line up; `Menu` is as wide as its widest item.
* Validate after the widget returns. A cancelled widget (`False`, `-1`, `#27`) changes nothing, so do not save on cancel.
* Keep a `Dirty` flag and ask `YesNo('Save changes?', True)` when the user leaves with Esc, if the form should not save at once.

---

## 6. Widget reference

Every widget takes over the screen until it is done, then returns. All of them call the base layer first, follow resizes, and treat a closed terminal
as a cancel (afterwards `Ui.Gone` is `True`; stop your loops when it is).

### `Menu`

```pascal
Function Menu(Const Title: String; Const Items: Array Of String; Sel: Integer): Integer;
```

A centred window listing `Items`. Returns the **index** chosen, or **-1** for Esc (also for an empty list).

| Argument | Meaning |
|---|---|
| `Title` | shown in the top border |
| `Items` | the lines (an open array: `['a', 'b']`, or an `Array Of String`) |
| `Sel` | the line highlighted at first (clamped to the list); pass the last answer to keep the place |

Keys: Up/Down, Home/End, PgUp/PgDn, **Enter** chooses, **Esc** cancels. Mouse: a click chooses that line; the wheel scrolls.
A list longer than the screen scrolls, with an arrow in the corner when there is more. There are no hot-keys per item; to choose by letter, put the
letter in the label and use `GetKey` yourself (Part 7) or `Ask`.

### `MenuTwo` (groups on the left, items on the right)

```pascal
Function MenuTwo(Const Title: String; Const Cats: Array Of String; Const Items: Array Of String; Var Cat, Sel: Integer): Integer;
```

For a long list that falls into groups (a settings tree). `Cats` are the group names. Each item is **one string of four fields separated by `|`**:

```
'group|id|label|keys'
 0      1  2      3
```

* `group`: the index into `Cats` (a number written as text)
* `id`: a number you choose; **this is what `MenuTwo` returns**
* `label`: the text of the line
* `keys`: text shown at the right edge (a hint such as `F5`; may be empty)

```pascal
Cat := 0; Sel := 0;
Id := Ui.MenuTwo('Settings', ['Display', 'Files'],
       ['0|10|Colours|', '0|11|Font size|', '1|20|Default folder|', '1|21|Backups|F9'], Cat, Sel);
```

`Cat` and `Sel` are `Var`: they come back with the group and line last used, so pass them in again next time to reopen where the user was.
Returns the `id`, or -1 for Esc. Keys: Up/Down in the active list, Right/Tab/Enter into the item list, Left/Tab/Esc back to the groups (Esc from the
groups leaves), Enter on an item chooses. Mouse: click a group or an item; the wheel moves the selection.

### `Input`

```pascal
Function Input(Const Title: String; Var Text: String; MaxChars: Integer): Boolean;
```

A one line editor. `Text` is the starting text and, on Enter, the answer (`True`). Esc returns `False` and leaves `Text` as it was.
`MaxChars` counts **characters**, not bytes or columns. The field is up to 64 columns wide and scrolls sideways.

Keys: type to insert; Left/Right, Home/End, Backspace, Delete; **Ctrl-U clears the line**; Enter accepts; Esc cancels. Pasting is supported
(control characters are dropped). Wide characters and combining marks work.

Note it starts with the cursor at the *end of the existing text*. To ask for something new, pass an empty string.

### `Ask` and `YesNo`

```pascal
Function Ask(Const Question, Keys: String; Default: Char = #0): Char;
Function YesNo(Const Question: String; Default: Boolean): Boolean;
```

A one line question, answered by one key. `Keys` lists the allowed answers **in capitals**; the user may press them in either case, and the answer
is returned in capitals. **Esc returns `#27`.** If `Default` is given, Enter returns it. No letters are shown for you: put them in the question
(`'Overwrite? (Y/N/A=all)'`).

```pascal
Case Ui.Ask('Save changes? (Y/N, Esc = stay)', 'YN', 'Y') Of
  'Y': Save;
  'N': ;
  #27: Exit;
End;
```

`YesNo` is `Ask(Question, 'YN', ...)`: Y, N, Enter is the default, **Esc is No**.

### `Message` and `ShowText`

```pascal
Procedure Message(Const Title, Text: String);                  { lines separated by #10 }
Procedure ShowText(Const Title: String; Const Lines: Array Of String);
```

A window of text that waits for a key. It is as wide as the longest line (up to the screen less 2) and as high as the text (up to the screen less 6),
and scrolls (Up/Down, PgUp/PgDn, Home/End, wheel) when longer. **Any other key (or Enter, or Esc) closes it.** Lines are cut to the window, not wrapped:
wrap long text yourself, at the width you want. Use `Message` for a sentence or two, `ShowText` for help and about pages and results lists.

### `Wait`

```pascal
Procedure Wait(Const Text: String);
```

Draws a "please wait" box once and writes it. It reads no key: do your slow work, and the next widget or redraw takes the box away.

```pascal
Ui.Wait('Scanning ...');
ScanEverything;
```

### `PickColour`

```pascal
Function PickColour(Const Title: String; Var C: TTuiColour): Boolean;
```

A 16 x 16 palette (the 256 colour set). `C` is the starting colour and, on Enter, the answer (`True`). Arrow keys move; click picks; **D** is the
terminal's default colour; **#** types an RGB value as six hex digits (24 bit), Enter accepts it. It needs a window of 38 x 22; a smaller terminal
shows the "too small" notice.

### `GetKey` and `GetKeyTimed`

```pascal
Function GetKey(Var K: TTuiKey): Boolean;                     { waits; False when the terminal is gone }
Function GetKeyTimed(Var K: TTuiKey; Ms: Integer): Integer;   { 0 a key, 1 nothing in Ms ms, 2 gone }
```

For your own loops (Part 7). They follow a resize (the screen is made again) and hand it on as a key of kind `kkResize`, so you can redraw.

### Window pieces: `Box`, `TooSmall`, `Draw`

For a widget of your own. `Box(X, Y, W, H, Title)` draws a framed, filled window in the frame. `TooSmall(NeedW, NeedH)` returns `True` after drawing the
"Terminal too small" notice, if the screen is smaller. `Draw` calls the base layer.

### `TuiChooseFile`

```pascal
Function TuiChooseFile(Ui: TTuiUi; Const Title, StartDir, Exts: String; Var Path: String; ShowHidden: Boolean = False): Boolean;
```

A menu of a folder: `[ type a name ]`, `..`, the folders, then the files. Enter on a folder goes in, on a file answers.

| Argument | Meaning |
|---|---|
| `StartDir` | the folder to open (use `GetCurrentDir`, or the folder of the last file) |
| `Exts` | file extensions to show, **lower case, with the dot, separated by commas**: `'.txt,.pas'`; `''` shows all files |
| `Path` | `Var`: the answer (a full path) on `True` |
| `ShowHidden` | also list names that start with a dot |

`[ type a name ]` asks for a path by typing; for a **save**, this is how the user names a new file. On Windows, at the top of a drive `..` becomes
`[ drives ]` (written for Windows 10, not yet tried there).

### `TuiPickChar`

```pascal
Function TuiPickChar(Ui: TTuiUi; Recent: TTuiRecentChars; Var U: LongWord): Boolean;
```

A Unicode picker: 17 groups (recent, box drawing, blocks, arrows, Greek, ...), 16 characters to a row. Arrow keys and PgUp/PgDn move, `[` and `]` (or Tab) change group, **U** asks for a code point (`U+2580` or `2580`), Enter picks, Esc leaves. `Recent` may be `Nil`; if
given, the picked character is added to it. `U` is where the picker starts and, on `True`, the code point chosen. `TTuiRecentChars.ToText` and
`FromText` turn the list into a line for a settings file.

---

## 7. Keys and the mouse

For anything beyond the widgets (a main screen with hot-keys, a game loop) you read keys yourself with `Ui.GetKey(K)`. `examples/tuidemo.pas`
is a complete small program written this way. The shape:

```pascal
Done := False;
While Not Done Do
  Begin
  DrawScreen;  S.Flush;                          { draw into S.Next, then write the difference }
  If Not Ui.GetKey(K) Then Break;                { terminal gone }
  Case K.Kind Of
    kkResize: ;                                  { the screen is already the new size: the loop draws again }
    kkChar:                                      { a character key }
      If K.Mods = 0 Then
        Case K.Ch Of
          Ord('q'): Done := True;
          Ord('m'): Ui.Menu(...);                { open a widget over your screen }
        End;
    kkKey: If K.Code = kEsc Then Done := True;   { a special key }
    kkMouse: ...
  End;
  End;
```

`TTuiKey` (unit `TuiKeys`):

| Field | Meaning |
|---|---|
| `Kind` | `kkChar` (a character), `kkKey` (a special key), `kkMouse`, `kkPaste`, `kkResize`, `kkReport` (answers to terminal queries; ignore) |
| `Ch` | the character (a **code point**, any Unicode; compare with `Ord('q')` for ASCII). A Ctrl-letter arrives as the letter with `kmCtrl` set |
| `Code` | for `kkKey`: `kUp kDown kLeft kRight kHome kEnd kPgUp kPgDn kIns kDel kBack kEnter kTab kEsc kF1 .. kF12` |
| `Mods` | a set of bits: `kmShift`, `kmAlt`, `kmCtrl` (test with `K.Mods And kmCtrl <> 0`) |
| `MX, MY` | mouse cell (0 based) |
| `Btn` | 1 left, 2 middle, 3 right |
| `Act` | `maDown`, `maUp`, `maDrag`, `maWheelUp`, `maWheelDown` |
| `Clicks` | on `maDown`: 1, or **2 for a double click** (same button, same cell, within 400 ms) |
| `Text` | `kkPaste`: the pasted text (bracketed paste: it arrives whole, not as keystrokes) |

* **The mouse is off unless you ask**: set `S.Mouse := True` before `S.Open`. Then clicks and the wheel work in the widgets too.
* **Tab** is `kTab`; **Shift-Tab** is `kTab` with `kmShift`. Enter is `kEnter`, Backspace `kBack`.
* Some terminals cannot tell certain combinations apart (for example Ctrl-I from Tab, Ctrl-M from Enter): do not rely on those.
* **A timer**: `Case Ui.GetKeyTimed(K, 500) Of 0: handle K; 1: tick; 2: Break; End` for a clock or animation.
* **A lone Esc** is `kkKey` with `kEsc`. The parser waits a moment to tell it from the start of an escape sequence.

---

## 8. Drawing your own screen

When your program draws its own base layer (a canvas, a list, a status line), draw into the frame and let `Flush` write it.

```pascal
S.Clear;                                                       { Next: every cell empty }
S.PutText(2, 1, 'Title', TuiIndex(15), TuiIndex(4), cfBold);   { X, Y, UTF-8 text, fg, bg, flags }
S.Next.Put(10, 5, $2588, TuiRgb(255, 128, 0), 0, 0);           { one cell: X, Y, code point, fg, bg, flags }
S.SetCursor(2, 3, True);                                       { where the cursor is, and is it shown }
S.Flush;                                                       { write what changed }
```

* Coordinates are **0 based, X across, Y down**; `S.Cols` and `S.Rows` are the size. Drawing outside the screen is ignored.
* **Colours**: `TuiIndex(N)` for the 16/256 palette (0..15 are the terminal's own colours), `TuiRgb(r, g, b)` for 24 bit, `0` for the terminal's default.
  On a terminal with fewer colours the screen reduces them for you (`S.Depth`: 0 = 16, 1 = 256, 2 = 24 bit; `TuiTermDepth` guesses it).
* **Flags** (add together): `cfBold`, `cfDim`, `cfItalic`, `cfUnderline`, `cfBlink`, `cfReverse`.
* **Text measure**: `TuiTextWidth(s)` columns, `TuiTextCut(s, n)` cut to `n` columns, `TuiTextPad(s, n)` cut or pad to exactly `n`,
  `TuiTextTail(s, n)` keeps the end (a long path), `TuiEncode(code)` / `TuiDecode(s, i)` convert one character.
* **Wide characters**: `S.Next.Put` of a width 2 character takes two cells (the second is a filler). If it does not fit at the right edge it is not drawn.
* **The size can change at any time**: draw from `S.Cols` / `S.Rows` each time; do not remember them. `kkResize` tells you.
* **Draw cheaply or not**: the screen compares frames, so redrawing everything each key costs one small write. Do not try to be clever.
* To draw a **grid of your own** (a canvas bigger than the screen) use `TTuiGrid` and `S.ShowGrid(G, OffX, OffY, ScrX, ScrY, W, H)` to show a part of it.
  `TTuiGrid.UserFlags` is a spare `LongWord` for the program, copied with the grid.

A **base layer** is just a method that does the above, handed to `TTuiUi.Create(S, @DrawBase)` (a `Procedure Of Object`). Anything you draw is under every widget.

---

## 9. Colours and the theme

Widgets take their colours from the global `Theme` (unit `TuiTheme`), so one change restyles the whole program, and a user can restyle it from the settings file.

| Role | Used for | Default |
|---|---|---|
| `Normal` | text in a window | black on light grey |
| `Frame` | the border | black on light grey |
| `Title` | the title in the border | bold black on light grey |
| `Selected` | the chosen line of the active list | white on black |
| `SelectedInactive` | the chosen line of a list without the focus | white on dark grey |
| `Field` / `FieldFocus` | an input line | black on white |
| `Disabled` | an item that cannot be used | dark grey on light grey |
| `Hint` | the key help line | black on light grey |
| `Shadow` | a window shadow (where you draw one) | dark grey on black |
| `Hotkey` | the letter that selects an item | bold red on light grey |

In code: `Theme.Selected := TuiLook(TuiIndex(0), TuiIndex(14), 0);` (fg, bg, flags). To draw with a role yourself:

```pascal
TuiFillLook(S, X, Y, Width, Theme.Hint);                 { a bar of blank cells }
TuiPutLook(S, X + 1, Y, 'F1 Help  F10 Quit', Theme.Hint);
```

As settings text a role is `"fg bg flags"`: a colour is `default`, `i:N` (palette index) or `rgb:RRGGBB`; flags are letters (`b` bold, `d` dim, `i` italic, `u` underline, `k` blink, `r` reverse):

```
theme.selected=i:15 i:4 b
theme.frame=rgb:E0E0E0 rgb:202040
```

`TuiThemeSet('selected', 'i:15 i:4 b')` sets one role from such text (`False` if it is wrong, nothing changed), `TuiThemeGet('selected')` reads it,
`TuiThemeDefault` resets all, `TuiThemeRoles` lists the names. `Conf.LoadTheme` / `Conf.SaveTheme` do the whole theme from the settings file.

---

## 10. Settings files

```pascal
Conf := TTuiConf.Create('myprog');   { ~/.config/myprog, %APPDATA%\myprog; MYPROG_CONFIG names another file }
Conf.Load;                           { False if there is none: then the defaults of your program stand }
Name := Conf.Get('name', 'world');   { the second argument is the default }
Size := Conf.GetInt('size', 12);
Conf.SetValue('name', Name);         { changes the line, or adds it at the end }
Conf.SetInt('size', Size);
Conf.Save;                           { makes the folder if needed; False if it cannot write }
Conf.Free;
```

* One `key=value` per line; keys are not case sensitive; a line that is not `key=value` (a comment, say) is kept as it is. `Save` keeps the order
  and **unknown keys survive**, so a newer or older version of the program, or a hand edit, loses nothing.
* `Conf.Path` is the file's place (`''` if there is none: no `HOME` / `APPDATA`; `Save` then returns `False`).
* `Conf.CreateAt(Path)` uses a path you choose. `TuiSettingsPath(Name)` gives the same path as `Create`.
* Store colours as text with `TuiColourText(C)` and read them with `TuiParseColour(Text, C)`.
* Store lists as one line (`'a,b,c'`), or as numbered keys (`file1=`, `file2=`).
* The user can set `MYPROG_CONFIG=/some/file` to run with another settings file (also how the tests keep out of your real one).

---

## 11. Testing a program

Terminal programs are testable without a terminal. mktui has two ways, both used by its own tests.

**A scripted terminal (inside Pascal).** Keys are read from a string instead of the keyboard and the output is collected:

```pascal
TuiScript(#27'[B' + #13, 80, 24);     { Down, Enter; a screen of 80 x 24 }
Scr := TTuiScreen.Create(80, 24, 2);  Scr.Open;
Answer := Ui.Menu('Pick', ['a', 'b', 'c'], 0);     { = 1 }
Out := TuiScriptTake;                 { everything written }
TuiScriptEnd;
```

When the script is used up `TuiKeyGone` is set and widgets return as cancelled; `Ui.Gone` then stays `True`, so make a new `TTuiUi` for the next script. `tests/TuiModel.pas` turns the output into a model screen
you can look at (`tests/tuiuitest.pas` shows how).

**A pseudo terminal (from Python).** Run the real program on a pty, send keys, and read a model of the screen. `tests/tuiexamplestest.py` does it for
`tuimini` and `tuiapp`, and is the pattern for your own: start the program, `send('...')`, look in `Term.row(y)` for text, check the settings file.

---

## 12. Platforms and what is tested

| | Status |
|---|---|
| **Linux** | the development system; everything is tested here (unit tests, pseudo terminal tests). |
| **Windows** | the code is written (console input with mouse and resize, UTF-8 output, virtual terminal sequences) and **cross compiles**; the Windows parts of mktui have so far only been compiled (the author's earlier Windows tests were of the program mktui was taken from, not of mktui itself), and no automated test runs them. The `[ drives ]` item of the file chooser has not been run. |
| **arm64** | cross compiles and links; not run on hardware at the time of writing. |

Differences to know about:

* The settings file is under `%APPDATA%` on Windows, `~/.config` (or `$XDG_CONFIG_HOME`) elsewhere. `TuiSettingsPath` hides this.
* Paths use `\` on Windows; use `TuiChooseFile`, `IncludeTrailingPathDelimiter` and mkrtl's `MKFile` calls and do not build paths by hand.
* The terminal must handle UTF-8 and (for 24 bit) true colour; the old Windows console host is the weakest; Windows Terminal is fine.
* Terminals differ in what keys and mouse reports they send. Test the keys you depend on in the terminals your users have.

---

## 13. Cheat sheet

```pascal
Uses SysUtils, TuiCell, TuiKeys, TuiTerm, TuiScreen, TuiTheme, TuiUi, TuiFiles, TuiConf;

TuiTermSize(Cols, Rows);  TuiTermDepth;  TuiTermUtf8
S  := TTuiScreen.Create(Cols, Rows, TuiTermDepth);  S.Mouse := True;  S.Open;  ...  S.Close;
Ui := TTuiUi.Create(S, @DrawBase);                       { or Nil }

Ui.Menu(Title, [items], Sel)             -> index | -1
Ui.MenuTwo(Title, [cats], ['g|id|label|keys'], Cat, Sel) -> id | -1
Ui.Input(Title, Text, MaxChars)          -> Boolean (Text changed on True)
Ui.Ask(Question, 'YN', 'Y')              -> 'Y' | 'N' | #27
Ui.YesNo(Question, Default)              -> Boolean (Esc = False)
Ui.Message(Title, 'line' + #10 + 'line');  Ui.ShowText(Title, [lines]);  Ui.Wait('text')
Ui.PickColour(Title, Colour)             -> Boolean
TuiChooseFile(Ui, Title, Dir, '.txt,.md', Path)   -> Boolean
TuiPickChar(Ui, Recent, U)               -> Boolean
Ui.GetKey(K)  /  Ui.GetKeyTimed(K, Ms)   -> your own loop

S.Clear;  S.PutText(X, Y, Text, Fg, Bg, Flags);  S.Next.Put(X, Y, Code, Fg, Bg, Flags);  S.SetCursor(X, Y, Visible);  S.Flush
TuiIndex(N)  TuiRgb(R, G, B)  cfBold cfUnderline cfReverse ...
TuiTextWidth  TuiTextCut  TuiTextPad  TuiTextTail
Theme.Selected  TuiLook(Fg, Bg, Flags)  TuiPutLook  TuiFillLook
TTuiConf.Create('name') .Load .Get .GetInt .SetValue .SetInt .Save .LoadTheme
```

Further reading: `README.md` (layout, build), `PLAN.md` (design decisions, layers, roadmap), and the sources: every public routine has a one line comment
in its unit's `Interface` section.
