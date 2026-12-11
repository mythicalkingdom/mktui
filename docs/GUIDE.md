# mktui: how to use it

mktui is a small text user interface library for Free Pascal: UTF-8, 24 bit colour (it falls back to 256 or 16), keyboard and mouse, windows that
resize with the terminal. It runs on Linux first; Windows and arm64 build, see [Platforms](#12-platforms-and-what-is-tested).

This guide has two halves. **Parts 1 to 3** get a menu driven program running in a few minutes. **Parts 4 to 13** are the reference: every widget,
every argument, the theme, the settings file, drawing your own screen, testing.

> **What is here.** Menus and dialogs ([Part 6](#6-widget-reference)), forms (`TTuiForm`, [Part 5](#5-forms)), menu bars (`TTuiMenuBar`), long lists
> (`TTuiList`: pick, edit, mark, also as a table with columns) and a DOS attribute picker.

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
* `SettingsForm` is a `TTuiForm` (a window of fields: a name, a yes/no, a colour chosen with F2); see [Part 5](#5-forms).
* `Conf := TTuiConf.Create('tuiapp')` keeps the settings in `~/.config/tuiapp` (`%APPDATA%\tuiapp` on Windows); see [Part 10](#10-settings-files).

Read `tuiapp.pas` top to bottom; it is about 200 lines.

---

## 4. How it fits together

| Piece | Unit | What it is |
|---|---|---|
| `TTuiScreen` | `TuiScreen` | the screen: two grids of cells (`Next` is what you draw, `Last` what the terminal shows). `Flush` writes only the difference, as one write. |
| `TTuiUi` | `TuiUi` | the widgets: `Menu`, `Input`, `Ask`, `YesNo`, `Message`, `ShowText`, `PickColour`, `Wait`, `MenuTwo`, and `GetKey`. |
| `TTuiForm` | `TuiForm` | a window of labelled fields: text, number, hex, character, yes/no, choice, buttons; checks; hot keys. |
| `TTuiMenuBar` | `TuiMenuBar` | titles in a row and drop-down menus with hot keys, shortcuts, check marks. |
| `TTuiList` | `TuiList` | a scrolling list or table of any length: pick one, edit them one after another, mark several. The program supplies the text of a row or cell on request. |
| `TuiPickAttr` | `TuiAttr` | the colour picker for a DOS attribute byte (16 x 8). |
| `TTuiEdit` | `TuiEdit` | the line editor inside `Input` and the form's fields (use it for a field of your own). |
| `TTuiMemo` | `TuiMemo` | a multi-line text editor engine (lines of bytes, cursor, selection, undo, word wrap, quoting, find and replace, load and save); the program draws it and maps the keys. |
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

A form is a window with labelled fields. You describe the fields, call `Run`, and read the values back. `Run` returns `True` for OK and `False` for
Cancel; on Cancel every field has the value it had before.

```pascal
Uses TuiForm;

Var
  F: TTuiForm;
  I: Integer;
Begin
  F := TTuiForm.Create('Settings');
  F.AddString('~N~ame', Name, 30, 'Used in the greeting');      { caption, text, longest, hint }
  F.AddNumber('~A~ge', Age, 1, 120, 'Years');                    { caption, value, min, max, hint }
  F.AddYesNo('~L~oud', Loud, 'Space or Y / N');
  F.AddChoice('~M~ode', ['one', 'two', 'three'], Mode, 0, '');  { names, the chosen value, the value of the first name }
  If F.Run(Ui) Then
    Begin
    Name := F.Fields[0].Text;
    Age := F.Fields[1].Value;
    Loud := F.Fields[2].Value <> 0;
    Mode := F.Fields[3].Value;
    End;
  F.Free;
End;
```

* A caption marks its **hot key** with `~ ~` (`'~N~ame'` shows *Name* with the N underlined; **Alt+N** jumps to that field).
* `Add...` returns the **index** of the field; keep it, or count (`Fields[0]` is the first one you added).
* Values live in the field record: **`Text`** for strings and characters, **`Value`** (an `Int64`) for numbers, hex, yes/no (0 or 1) and choices.
* The user moves with **Tab / Shift-Tab** or **Up / Down**, **Enter** goes to the next field (on the OK button it accepts; **Ctrl+S** and **F10** accept from any field; every field is checked first), **Esc** cancels (it asks first when a value was changed; see `EnterMoves` and `ConfirmCancel` below).
* A field is **checked when the focus leaves it**, and all of them when the user chooses OK. A bad value keeps the focus in its field and shows the reason in
  the line above the buttons until the next key. A number out of range, or one that is empty, is refused; your own rule is a `Check` function (below).

### Field kinds

| Add... | Value | What the user does |
|---|---|---|
| `AddLabel(Caption)` | none | nothing: a line of text in the form (a heading, a note) |
| `AddString(Caption, Text, MaxLen, Hint)` | `Text` | types; `MaxLen` counts characters |
| `AddNumber(Caption, Value, Min, Max, Hint)` | `Value` | types digits (a minus sign only when `Min < 0`); must be in `Min..Max` |
| `AddHex(Caption, Value, Digits, Hint)` | `Value` | types hex digits; shown with `Digits` digits |
| `AddChar(Caption, Text, Hint)` | `Text` | one character; a new one replaces the old |
| `AddYesNo(Caption, Value, Hint)` | `Value` 0/1 | Space toggles; **Y** / **N** set it; a click toggles |
| `AddChoice(Caption, Names, Value, First, Hint)` | `Value` | Left / Right, Space, `+` / `-` step through the names (wrapping); `First` is the value of the first name |
| `AddButton(Caption, Proc, Hint)` | none | Enter, Space, a click or its hot key calls `Proc(Form, Index)`; the form stays open |

### Options of a field

Set them on the record after adding: `F.Fields[I].ReadOnly := True;`

| Field of the record | Meaning |
|---|---|
| `Hint` | the line shown under the fields while the field has the focus |
| `Width` | columns of the field; 0 = from the kind (the string's length, the number's digits, the longest choice) |
| `Filter` | the characters that may be typed (UTF-8), e.g. `'0123456789.'`; `''` = any |
| `Digits` | number: show leading zeros up to this many digits; hex: the digits |
| `ReadOnly` | no typing. With `OnPick` the field can still be chosen (**F2** or Space); without it **Tab skips it** |
| `Hidden` | shown as `*****` unless the field has the focus (passwords) |
| `Disabled` | shown dimmed, Tab skips it |
| `OnPick` | **F2** (and Space on a read-only field) calls `OnPick(Form, Index)`: open a file chooser, a colour picker, anything; set the field's `Text` / `Value` from it. A hint `(F2 = choose)` shows. The form keeps `Form.Ui` for you to open widgets with |
| `OnLeave` | called when the focus has left the field and its value was good (fill in a related field, say) |
| `Check` | `Function(Form, Index): String`: return `''` if the value is good, else the message to show |

The procedures are **methods** (`Procedure Pick(Form: TTuiForm; Index: Integer)` of an object, assigned as `F.Fields[I].OnPick := @Self.Pick;`), so they can reach
your program's data.

```pascal
Function TApp.CheckName(Form: TTuiForm; Index: Integer): String;
  Begin
  If Pos(' ', Form.Fields[Index].Text) > 0 Then CheckName := 'No spaces, please' Else CheckName := '';
  End;
...
F.Fields[0].Check := @CheckName;
```

### Layout

* **Automatic** (the default): the labels in a column on the left, the fields in a column next to them, one row each. If the screen is not high enough the fields go in
  two or three columns, and if it is still not, the window scrolls (arrow in the corner; the wheel and PgUp / PgDn move; the window follows the focus).
* **Placed**: put each field where you want it, for a form that must look a certain way:

  ```pascal
  F.WinW := 60;                           { the window is this wide }
  F.Place(0, 1, 2, 1, 14);                { field 0: label at row 1 column 2, the field itself at row 1 column 14 }
  F.Place(1, 3, 2, 3, 14);
  ```
  Rows count from 1 (the first line inside the frame); columns from the frame (0). Every field must be placed. Placed forms do not scroll: a screen smaller
  than the window shows "Terminal too small".
* The window's size is **at least 44 columns**, or less if the screen is narrower. A screen too small for the form shows "Terminal too small / needs WxH, Esc".

### The rest

* `F.Focus` is the field that has the focus: set it before `Run` to start elsewhere; after `Run` it is where the user ended.
* `F.OKCaption` and `F.CancelCaption` rename the buttons (they may have `~ ~` hot keys too).
* `F.EnterMoves` (default `True`): Enter goes to the next field (on **OK** it accepts, on **Cancel** it cancels) instead of accepting the form from any field; Ctrl+S and F10 accept from anywhere. A long form is no longer closed by an Enter meant to finish one field. Default `True` (set it `False` for the old behaviour: Enter accepts the form from any field).
* `F.ConfirmCancel` (default `True`): Esc or Cancel asks "Discard the changes? (Y/N)" when a value (or the text being typed) differs from what the form started with; an untouched form closes at once. Default `True` (set it `False` for the old behaviour: Enter accepts the form from any field).
* The Hint, Error and Hotkey colours are the theme roles `Hint`, `Error` (white on red) and `Hotkey`; fields use `Field` and `FieldFocus`; a dimmed field `Disabled`.
* A **button** does not close the form: its procedure runs, may change other fields (`Form.Fields[0].Text := ...`) or open widgets with `Form.Ui`, and the form is drawn again.

Tips: validate with `Check` rather than after `Run` where the user can still fix it; keep captions short (the label column is as wide as the longest);
write a hint for every field that is not obvious.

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
A list longer than the screen scrolls, with an arrow in the corner when there is more.

**Hot keys:** put `~x~` round one character of an item (`'~O~pen'`, `'Save ~a~s'`; `~~` is a literal tilde). The marks are not shown, the character is drawn in the `Hotkey`
colour, and pressing that letter (either case, no Ctrl or Alt) **chooses the item**. If several items share a letter the first press moves to the next of them
and Enter chooses. Items without marks work as before. The same marks work in `MenuTwo` (a group letter goes to that group and into its items; a letter in
the items chooses) and in forms and the menu bar. `TuiPlainCaption`, `TuiHotkeyOf` (TuiCell) and `TuiPutCaption` (TuiTheme) are there for your own widgets.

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

### `TTuiForm`

A window of fields, described in [Part 5](#5-forms): `Create(Title)`, the `Add...` methods, `Place`, `Run(Ui): Boolean`, `Fields[]`, `Focus`, `WinW`, `OKCaption`, `CancelCaption`.

### `TTuiMenuBar`

<a id="tuimenubar"></a>

A row of titles with drop-down menus. Your program draws the bar as part of its base layer and passes keys to it; the bar returns **what was chosen**, and your program acts.

```pascal
Bar := TTuiMenuBar.Create;                         { Bar.Row := 0 is the top row }
M := Bar.AddMenu('~F~ile');                        { a title; ~x~ is its hot key (Alt+x) }
Bar.AddItem(M, '~O~pen ...', 'Ctrl+O', cmOpen);    { caption, the shortcut text shown at the right, the id you get back }
Bar.AddSeparator(M);
Bar.AddItem(M, 'E~x~it', 'Alt+X', cmQuit);
Bar.SetHint(cmOpen, 'Open a file');                 { shown on the last row while the item is selected }

{ in the base layer: }  Bar.Draw(S);

{ in the key loop: }
M := Bar.Opens(K);                                 { F10, Alt+letter, a click on a title: the menu to open, else -1 }
If M >= 0 Then
  Case Bar.Run(Ui, M) Of                           { the id of the item chosen, -1 if closed }
    cmOpen: ...;
    cmQuit: Break;
  End;
```

| Method | Meaning |
|---|---|
| `AddMenu(Caption)` | a title; returns its number |
| `AddItem(Menu, Caption, Shortcut, Id)` | an item; `Id` is what `Run` returns. The `Shortcut` is only **shown**: handle the key yourself in the loop |
| `AddSeparator(Menu)` | a line |
| `SetChecked(Id, On)` | a check mark (a toggle such as "Word wrap") |
| `SetDisabled(Id, On)` | the item is dimmed and cannot be chosen |
| `SetHint(Id, Text)` | a line shown on the last row of the screen while the item is selected |
| `Draw(S, Active)` | the bar into the frame (`Run` does this itself while a menu is open) |
| `Opens(K)` | which menu the key opens |
| `Run(Ui, Menu)` | opens the menu over the program; returns the id chosen or -1 |
| `Last` | the menu that was open last (to reopen where the user left) |

In an open menu: Up / Down (dimmed items and separators are skipped), Home / End, **Left / Right** to the next menu, **Enter** or Space chooses, the underlined **letter** chooses that
item at once, **Esc** or F10 closes. Mouse: a click on an item chooses, on another title switches, elsewhere closes; the wheel moves.
A bar wider than the screen is cut; a drop-down taller than the screen scrolls. Run `examples/tuibar.pas` for a bar with a form and a chooser.

### `TuiPickList`, `TuiRunList`, `TuiMarkList`, `TuiChecks` (long lists)

<a id="tuilist"></a>

For a list too long or too dynamic for `Menu` (records, areas, users): the list does **not** hold the items. It asks you for the text of item *i* when it draws it, so
a list of 100 000 records costs what the window shows. Items are numbered from 0.

```pascal
Function TApp.AreaText(Index: Integer): String;      { a method of your object: Function(Index: Integer): String Of Object }
  Begin
  AreaText := Areas[Index].Name;
  End;

Chosen := 0;
If TuiPickList(Ui, 'Choose an area', Length(Areas), @AreaText, Chosen) Then ...      { one item }
TuiRunList(Ui, 'Areas', Length(Areas), @AreaText, @EditArea);                         { Enter on an item calls EditArea(Index); the list is drawn again }
If TuiMarkList(Ui, 'Send to', N, @NodeText, Marked) Then ...                           { Marked: Array Of Boolean, one per item }
If TuiChecks(Ui, 'Types', ['Mail', 'Files', 'News'], Marked) Then ...                  { the same over a few fixed names }
```

| Call | Keys | Returns |
|---|---|---|
| `TuiPickList(Ui, Title, Count, GetText, Chosen)` | Enter or double click chooses, Esc cancels. `Chosen` is where the bar starts and, on `True`, the item | `True` when one was chosen |
| `TuiRunList(Ui, Title, Count, GetText, Edit)` | Enter or double click calls `Edit(Index)` (open a form, say); Esc leaves | nothing |
| `TuiMarkList(Ui, Title, Count, GetText, Marked)` | Space or a click marks, **Enter is OK**, Esc cancels (the marks stay as they were) | `True` for OK |
| `TuiChecks(Ui, Title, Names, Marked)` | as `TuiMarkList`, for a few named choices | `True` for OK |

Everywhere: Up / Down, PgUp / PgDn, Home / End, the wheel (3 lines); **typing letters jumps to the next item that starts with them** (the letters are forgotten after a second; a
letter repeated goes to the next item with that letter); a click selects, a double click chooses. A scroll bar shows when the list is longer than the window. The window is as wide as
the longest of the first hundred items (set `Width` for more), as high as the list within the screen, and never wider than the screen.

For more, create a **`TTuiList`** yourself and set its fields before `Run`:

| Field | Meaning |
|---|---|
| `Mode` | `lmPick`, `lmRun` or `lmMark` |
| `Count`, `Sel` | the number of items; the item under the bar (also the answer) |
| `Width` | columns for an item; 0 = measured |
| `Footer` | the line of keys under the list (a hint for your own keys) |
| `GetText` | `Function(Index: Integer): String Of Object` |
| `OnActivate` | `lmRun`: Enter or a double click |
| `OnKey` | `Function(Index: Integer; Const K: TTuiKey): Boolean Of Object`: called for the keys the list does not use (Ins, Del, F-keys). Return `True` when you handled it; the list is drawn again, and **`Count` may have changed** (add or delete a record) |
| `OnNav` | `Function(Index: Integer; Forward: Boolean): Integer Of Object`: Tab / Shift-Tab: the item to go to |
| `Columns`, `GetCell`, `KeyCol`, `SortCol`, `SortDesc`, `OnHeader` | a table, see below |
| `Filter`, `FilterText`, `GetFilterText` | type to filter, see below |
| `Marked` | `lmMark`: one flag per item |

```pascal
L := TTuiList.Create('Areas', lmRun, Length(Areas), @AreaText);
L.OnActivate := @EditArea;
L.OnKey := @AreaKey;                 { Ins adds an area and bumps L.Count }
L.Footer := 'Enter edit   Ins add   Del delete';
L.Run(Ui);
L.Free;
```

#### Type to filter

Set `Filter := True` and the list becomes a finder (a command list, a long set of names): the first line of the window is a filter line, typed characters go into it
instead of jumping (type-ahead is off), and only the items that **contain every word** of the text are listed, whatever their case.

```pascal
L := TTuiList.Create('Commands', lmRun, CommandCount, @CommandName);
L.Filter := True;
L.GetFilterText := @CommandSearch;     { optional: what is searched; CommandName's own text if nil; a table row: all its cells }
L.OnActivate := @RunCommand;           { gets the REAL item number, not the line in the filtered view }
L.Width := 60;                         { the width is measured on the first 100 items: give one for a list with longer ones later }
L.Run(Ui);
```

* **Numbers are real.** `Sel`, `OnActivate`, `OnKey`, `OnNav`, `Marked[]` and the answer of `TuiPickList` use the item's number in your list, never its line. `Count` is yours and does not change.
* **Keys:** letters, digits, Space (between words) add to the text; **Backspace** takes the last character off (a whole UTF-8 character); **Ctrl-U** clears the line;
  **Esc clears the filter first, and closes the list when the line is already empty**. Up, Down, PgUp, PgDn, Home, End, the wheel, clicks and double clicks work on the lines shown,
  Enter chooses (or runs) the item under the bar. In a list of marks (`lmMark`) Space marks, so there it cannot separate words.
* **Nothing matches:** the list says "no match" and Enter does nothing; Esc clears the line.
* The bar stays on its item when the text changes, if the item is still shown; the window keeps its size while one types (it is made from `Count`).
* Case is folded for ASCII, Latin-1 and Latin Extended-A, Greek and Cyrillic; other scripts match exactly.
* Cost: `GetFilterText` (or the item text) is asked for **every item** when the text changes, and then only for the items still matching as it grows. Fine for hundreds or thousands; for a very long list prefer your own search.
* `FilterText` can be set before `Run` to start filtered; it keeps the text typed when `Run` returns.

#### A table: columns

Give the list columns and a `GetCell` instead of `GetText` and it becomes a table with a header row. It works in all three modes.

```pascal
Function TApp.Cell(Row, Col: Integer): String;       { Function(Row, Col: Integer): String Of Object }
  Begin
  Case Col Of
    0: Cell := Users[Row].Name;
    1: Cell := IntToStr(Users[Row].Level);
    2: Cell := Users[Row].LastCall;
  End;
  End;

L := TTuiList.Create('Users', lmRun, Length(Users), Nil);
L.GetCell := @Cell;
L.AddColumn('Name');                       { caption; the width is that of the widest of the caption and the first 100 rows }
L.AddColumn('Level', 6, taRight);          { a width of its own, right aligned (taLeft, taRight, taCenter) }
L.AddColumn('Last call', 0, taCenter);
L.SortCol := 0;                            { an arrow ▲ (▼ when SortDesc is True) shows in that caption }
L.OnHeader := @SortBy;                     { a click on a caption: Procedure(Col: Integer) Of Object; sort, set SortCol / SortDesc, the list is drawn again }
L.OnActivate := @EditUser;
L.Run(Ui);
```

* The columns are separated by a line (│), under the captions there is a rule. Cells are cut to their column and padded by **columns** (wide characters count 2).
* A column's automatic width is measured on the **first hundred rows** (at most 40 columns): give a `Width` where later rows are longer.
* A table wider than the window scrolls **sideways: Left / Right move 8 columns**. Up / Down, PgUp / PgDn, the wheel, type-ahead (on the column `KeyCol`, 0 by default), the scroll bar,
  `OnKey`, `OnNav`, `Footer` all work as in a list. In a table of marks `[x]` comes before the first column.
* Sorting is yours: the table does not reorder anything; it asks for rows and shows what the program gives it. Sort your data in `OnHeader`.

### `TuiPickAttr` (a DOS colour attribute)

```pascal
Function TuiPickAttr(Ui: TTuiUi; Const Title: String; Var Attr: Byte): Boolean;
Function TuiDosColour(N: Integer): TTuiColour;      { DOS colour 0..15 -> a colour to draw with (DOS 1 is blue, ANSI 1 is red) }
Function TuiAttrFg(Attr: Byte): TTuiColour;  Function TuiAttrBg(Attr: Byte): TTuiColour;
```

For programs that keep a colour as one byte, the DOS way: bits 0..3 the foreground, bits 4..6 the background (bit 7 is left as it was). The picker is a grid of 16 columns
(foreground) by 8 rows (background), each cell a `*` in its own colours; arrows, Home / End, a click, Enter or a double click take it; a sample and the numbers show under the grid.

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

### Key names and a table of commands (`TuiKeyMap`)

A long `Case` of `Ord('s')` and `kmCtrl` tests works for a small program. For a larger one, give each command a number and keep the keys in a table: one table then
serves the key handler, the shortcut text in your menus, a help screen and a user's own key file.

```pascal
Uses TuiKeys, TuiKeyMap;

Const cmSave = 10; cmQuit = 11; cmMenu = 12;

Keys := TTuiBindings.Create;
Keys.Add('Ctrl+S', cmSave, 'save', 'Save the file');     { key text, command, a name (for a key file), a line of help }
Keys.Add('Ctrl+Q', cmQuit, 'quit');
Keys.Add('F10',    cmMenu, 'menu');
Keys.Add('Alt+M',  cmMenu);                              { a second key for the same command }

{ in the key loop }
Case Keys.Find(K) Of                                     { the command, or -1 when the key is not bound }
  cmSave: Save;
  cmQuit: Done := True;
  cmMenu: DoMenu;
End;

{ the shortcut text for a menu line }
Item := 'Save' + #9 + Keys.KeyText(cmSave);              { 'Ctrl+S' ; KeysText gives them all: 'F10, Alt+M' }
```

| Call | What it does |
|---|---|
| `TuiKeyName(K)` | the text of a key: `Ctrl+S`, `Alt+X`, `Shift+F2`, `Ctrl+Alt+Shift+Left`, `Enter`, `Space`, `a` (`''` for a mouse event) |
| `TuiParseKey(Text, K)` | the reverse; case and the order of `Ctrl+`, `Alt+`, `Shift+` do not matter; `^S`, `Delete`, `Insert`, `PageUp`, `PageDown`, `Return`, `Escape`, `BS` are accepted. `False` for nonsense |
| `TuiKeyEqual(A, B)` | the same binding? A letter with Ctrl or Alt matches in either case (`Alt+x` = `Alt+X`); a plain letter keeps its case; Shift is not told apart on such a character |
| `Add(Text, Id, Name, Help)` | bind a key; `False` (nothing added) if the text is not a key or the key is bound already. `Id` is yours (0 is fine); `-1` means "not bound" in `Find` |
| `AddKey(K, Id, ...)` | the same with a key you already have |
| `Find(K)` | the command of a key, `-1` if none |
| `KeyText(Id)`, `KeysText(Id)` | the first key, or all of them (`F10, Alt+M`), as text for menus and help; `''` if none |
| `IdOf(Name)` | the command with that name (case does not matter) |
| `Rebind(Id, 'F2, Ctrl+Alt+S')` | replace the keys of a command; `False` and **nothing changed** if a key is bad, repeated, or another command's. A comma as a key: `','`, `'Alt+,'` |
| `RebindName(Name, Text)` | the same by name |
| `Load(Lines)` | a user's key file as lines `name = Ctrl+S, F2` (`#` starts a comment); returns how many lines were **not** used (unknown name, bad or taken key). Read the file with `TuiConf` or your own code, call `Load` after your defaults |
| `Remove(Id)`, `Count`, `Items` | the table itself (`Items[i].Key / Id / Name / Help`) for a help screen |

Notes on what a terminal can tell: `Ctrl+I` is Tab, `Ctrl+M` and `Ctrl+J` are Enter, `Ctrl+H` is Backspace, `Ctrl+[` is Esc and `Ctrl+@` is `Ctrl+Space`: the parser
and `TuiParseKey` treat each pair as the same key, so a binding written either way matches. `Ctrl+\`, `Ctrl+]`, `Ctrl+^`, `Ctrl+_`, `Alt+[` and `Alt+O` arrive as keys (they were dropped up to 0.0.4).

**Ctrl+J as its own key.** A terminal in raw mode sends byte 13 for Enter and byte 10 for Ctrl+J, so they can be told apart, and QEdit / WordStar / JOE style editors use Ctrl+J (QEdit: go to line). Set `TuiCtrlJIsKey := True` once, before the terminal is opened, and byte 10 arrives as the key Ctrl+J (`kkChar`, `Ch = 'j'`, `kmCtrl`) while Enter stays byte 13; `TuiParseKey('Ctrl+J')` then gives that key too, so a key file can bind it. (One parser can also be set by hand: `Parser.CtrlJIsKey`.) The default is `False`: byte 10 is Enter, as before. Cautions: text pasted into a terminal without bracketed paste, and scripted input (`expect`, `tmux send-keys`, a pipe), use byte 10 for a new line, and the Windows console has no separate Ctrl+J. Over SSH and in GNU screen the two bytes stay separate (checked).
`Ctrl+Enter`, `Ctrl+Tab` and `Ctrl+Backspace` are told apart only by terminals that send the CSI u form (kitty and others); mktui does not ask a terminal for it yet,
so on most terminals they arrive as Enter, Tab and Backspace. Keypad keys come as the characters typed.

A user's key file overriding the defaults is then: `Keys.Load(Lines)`; the menus built afterwards show the new keys because their text comes from `KeyText`.
Keys that depend on the program's state (a block mode that has its own keys, text entry) stay in your code: look the table up only where it applies.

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
| `Error` | a message that a field is wrong | bold white on red |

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
Uses SysUtils, TuiCell, TuiKeys, TuiTerm, TuiScreen, TuiTheme, TuiUi, TuiForm, TuiMenuBar, TuiList, TuiAttr, TuiFiles, TuiConf;

TuiTermSize(Cols, Rows);  TuiTermDepth;  TuiTermUtf8
S  := TTuiScreen.Create(Cols, Rows, TuiTermDepth);  S.Mouse := True;  S.Open;  ...  S.Close;
Ui := TTuiUi.Create(S, @DrawBase);                       { or Nil }

Ui.Menu(Title, [items], Sel)             -> index | -1
Ui.MenuTwo(Title, [cats], ['g|id|label|keys'], Cat, Sel) -> id | -1
TuiParseKey / TuiKeyName / TuiKeyEqual, TTuiBindings (Add, Find, KeyText, Rebind, Load)   - key names and a key to command table
Ui.Input(Title, Text, MaxChars)          -> Boolean (Text changed on True)
Ui.Ask(Question, 'YN', 'Y')              -> 'Y' | 'N' | #27
Ui.YesNo(Question, Default)              -> Boolean (Esc = False)
F := TTuiForm.Create(Title);  F.AddString(Caption, Text, MaxLen, Hint);  F.AddNumber(..);  F.AddYesNo(..);  F.AddChoice(..);  F.AddButton(..)
F.Run(Ui) -> Boolean; values in F.Fields[i].Text / .Value;  .ReadOnly .Hidden .Disabled .OnPick .Check
Bar := TTuiMenuBar.Create;  Bar.AddMenu('~F~ile');  Bar.AddItem(M, 'caption', 'Ctrl+O', Id);  Bar.Draw(S);  Bar.Opens(K) -> menu;  Bar.Run(Ui, M) -> Id
Ui.Message(Title, 'line' + #10 + 'line');  Ui.ShowText(Title, [lines]);  Ui.Wait('text')
Ui.PickColour(Title, Colour)             -> Boolean
TuiPickAttr(Ui, Title, Attr: Byte)       -> Boolean   (DOS attribute)
TuiPickList(Ui, Title, Count, @GetText, Chosen) -> Boolean;  TuiRunList(Ui, Title, Count, @GetText, @Edit);  TuiMarkList(...);  TuiChecks(Ui, Title, [names], Marked)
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
