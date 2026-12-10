{ SPDX-License-Identifier: GPL-3.0-or-later }
program tuiuitest;
{$I Tui.Def}
{ mktui: tests of the widgets (TuiUi, TuiTheme) with the scripted terminal: keys come from a string, the frames are checked in the screen and in a model terminal (TuiModel).
  The last key of a script ends the widget, so the frame checked is the one drawn before it. }
uses SysUtils, TuiCell, TuiKeys, TuiTerm, TuiScreen, TuiTheme, TuiUi, TuiModel;

const
  Esc = #27;
  KDown = Esc + '[B'; KUp = Esc + '[A'; KLeft = Esc + '[D'; KRight = Esc + '[C'; KHome = Esc + '[H'; KEnd = Esc + '[F';
  KPgDn = Esc + '[6~'; KPgUp = Esc + '[5~'; KEnter = #13; KTab = #9;
  WheelDown = Esc + '[<65;5;5M'; WheelUp = Esc + '[<64;5;5M';

type
  THelper = class
    Scr: TTuiScreen;
    Draws: Integer;
    GrowAt: Integer;                  { at this draw the terminal gets the size GrowC x GrowR }
    GrowC, GrowR: Integer;
    procedure Draw;
  end;

var
  Fails: Integer;
  H: THelper;
  Scr: TTuiScreen;
  Ui: TTuiUi;
  MInfo: TModelInfo;

procedure Check(Name: String; Ok: Boolean; Extra: String); overload;
begin
  if Ok then writeln('ok   ', Name) else begin writeln('FAIL ', Name, '  [', Extra, ']'); Inc(Fails); end;
end;

procedure Check(Name: String; Ok: Boolean; Extra: Integer); overload;
begin
  Check(Name, Ok, IntToStr(Extra));
end;

procedure Check(Name: String; Ok: Boolean); overload;
begin
  Check(Name, Ok, '');
end;

procedure THelper.Draw;
begin
  Inc(Draws);
  Scr.Clear;
  Scr.PutText(0, 0, 'BASE', TuiIndex(2), 0, 0);
  if Draws = GrowAt then TuiScriptSize(GrowC, GrowR);
end;

procedure Start(Keys: String; C, R: Integer);
begin
  TuiScript(Keys, C, R);
  Scr := TTuiScreen.Create(C, R, 2);
  Scr.Open;
  H := THelper.Create;
  H.Scr := Scr;
  H.GrowAt := -1;
  Ui := TTuiUi.Create(Scr, @H.Draw);
end;

procedure Finish;
begin
  Scr.Close;
  Ui.Free; H.Free; Scr.Free;
  TuiScriptEnd;
end;

function Ch(G: TTuiGrid; X, Y: Integer): String;
begin
  Ch := G.CellText(X, Y);
end;

function RowText(G: TTuiGrid; Y: Integer): String;
var X: Integer;
begin
  RowText := '';
  for X := 0 to G.W - 1 do RowText := RowText + Ch(G, X, Y);
end;

function ModelSame: Boolean;      { a terminal that follows the output shows the frame in Scr.Next }
var M: TTuiGrid; X, Y: Integer;
begin
  M := TTuiGrid.Create(Scr.Cols, Scr.Rows);
  FillChar(MInfo, SizeOf(MInfo), 0);
  ModelFeed(M, TuiScriptOutput, MInfo);
  ModelSame := True;
  for Y := 0 to M.H - 1 do
    for X := 0 to M.W - 1 do
      if not M.Same(X, Y, Scr.Next, X, Y) then ModelSame := False;
  M.Free;
end;

function CursorOf(const Out: String; var CX, CY: Integer): Boolean;    { the last cursor position that was followed by cursor on }
var P, Q, Semi: Integer;
begin
  CursorOf := False;
  P := Pos(Esc + '[?25h', Out);
  Q := 0;
  while P > 0 do begin Q := P; P := Pos(Esc + '[?25h', Out, Q + 1); end;
  P := Q;
  if P < 3 then Exit;
  if Out[P - 1] <> 'H' then Exit;
  Q := P - 2;
  while (Q > 0) and (Out[Q] <> '[') do Dec(Q);
  Semi := Pos(';', Copy(Out, Q + 1, P - Q));
  if Semi = 0 then Exit;
  CY := StrToIntDef(Copy(Out, Q + 1, Semi - 1), 0) - 1;
  CX := StrToIntDef(Copy(Out, Q + 1 + Semi, P - Q - 2 - Semi), 0) - 1;
  CursorOf := True;
end;

function OutsideBlank(G: TTuiGrid; X0, Y0, W, Hh: Integer): Boolean;     { nothing but the base 'BASE' outside the box }
var X, Y: Integer;
begin
  OutsideBlank := True;
  for Y := 0 to G.H - 1 do
    for X := 0 to G.W - 1 do
      if ((X < X0) or (X >= X0 + W) or (Y < Y0) or (Y >= Y0 + Hh)) and not ((Y = 0) and (X < 4)) and not G.IsBlank(G.At(X, Y)^) then OutsideBlank := False;
end;

var
  I, R, CX, CY, Sel, Cat, N: Integer;
  S, T: String;
  Items: array of String;
  C: TTuiColour;
  Ok: Boolean;
  K: TTuiKey;
  Tk: array of String;

begin
  { ---- Menu with wide characters and combining marks }
  Start(KDown + KEnter, 40, 12);
  R := Ui.Menu('Pick', ['plain', 'e' + TuiEncode($301) + 'cole', TuiEncode($6F22) + TuiEncode($5B57) + 'menu'], 0);
  Check('menu: Down, Enter chooses the second item', R = 1);
  Check('menu: the box is centred: 14 wide (the widest item + 6), corners and title', (Ch(Scr.Next, 13, 2) = TuiEncode($250C)) and (Ch(Scr.Next, 26, 2) = TuiEncode($2510)) and (Pos('Pick', RowText(Scr.Next, 2)) > 0), RowText(Scr.Next, 2));
  Check('menu: the item with a combining mark is a letter with its mark in one cell', Ch(Scr.Next, 16, 5) = 'e' + TuiEncode($301));
  Check('menu: the selected item is white on black, the others black on light grey', (Scr.Next.At(15, 5)^.Bg = TuiIndex(0)) and (Scr.Next.At(16, 5)^.Fg = TuiIndex(15)) and (Scr.Next.At(15, 4)^.Bg = TuiIndex(7)));
  Check('menu: nothing outside the box but the base layer', OutsideBlank(Scr.Next, 13, 2, 14, 7));
  Check('menu: the model terminal shows the same frame', ModelSame);
  Finish;

  { ---- the same menu on a screen too narrow for the text: cut to the box, never off the screen }
  Start(Esc, 14, 9);
  R := Ui.Menu('A long title here', [TuiEncode($6F22) + TuiEncode($5B57) + TuiEncode($6F22) + TuiEncode($5B57) + TuiEncode($6F22) + TuiEncode($5B57), 'abcdefghijklmnopqrstuvwxyz'], 0);
  Check('menu narrow: Esc gives -1; the box is the screen less two columns (12) at column 1', (R = -1) and (Ch(Scr.Next, 1, 1) = TuiEncode($250C)) and (Ch(Scr.Next, 12, 1) = TuiEncode($2510)) and (Ch(Scr.Next, 13, 1) = ' '), RowText(Scr.Next, 1));
  Check('menu narrow: a wide character that does not fit is left out, the right border stays', (Ch(Scr.Next, 12, 4) = TuiEncode($2502)) and (Ch(Scr.Next, 12, 5) = TuiEncode($2502)) and ModelSame);
  Finish;

  { ---- too small, and the resize that brings the widget back }
  Start(Esc, 10, 6);
  R := Ui.Menu('X', ['one', 'two'], 0);
  Check('too small: the notice is drawn (cut to the 10 columns) and Esc ends the widget with -1', (R = -1) and (Pos('Terminal t', RowText(Scr.Next, 0)) = 1) and (Pos('needs 12x7', RowText(Scr.Next, 1)) = 1) and ModelSame, RowText(Scr.Next, 0) + '|' + RowText(Scr.Next, 1));
  Finish;
  Start(KDown + KEnter, 10, 6);
  H.GrowAt := 1; H.GrowC := 40; H.GrowR := 12;
  R := Ui.Menu('X', ['one', 'two'], 0);
  Check('too small: a resize to 40x12 brings the menu back and the keys then work', (R = 1) and (Scr.Cols = 40) and (Scr.Rows = 12) and (H.Draws >= 2) and ModelSame, R);
  Finish;
  Start(Esc, 20, 10);
  S := 'abc';
  Check('too small: Input at 20x10 shows the notice, Esc cancels and the text is as it was', (not Ui.Input('T', S, 20)) and (S = 'abc') and (Pos('Terminal too small', RowText(Scr.Next, 0)) = 1));
  Finish;

  { ---- a long list: scrolling, the arrows, PgDn, wheel, a click }
  SetLength(Items, 30);
  for I := 0 to 29 do Items[I] := 'item ' + IntToStr(I);
  Start(KPgDn + KPgDn + KEnter, 40, 10);
  R := Ui.Menu('Long', Items, 0);
  Check('list: 4 rows show on a screen of 10; PgDn twice selects item 8 and it is the last row on screen', (R = 8) and (Pos('item 8', RowText(Scr.Next, 6)) > 0) and (Pos('item 5', RowText(Scr.Next, 3)) > 0), RowText(Scr.Next, 6));
  Check('list: the arrow that says there is more above is drawn once scrolled, the one below too', (Pos(TuiEncode($2191), RowText(Scr.Next, 2)) > 0) and (Pos(TuiEncode($2193), RowText(Scr.Next, 7)) > 0), RowText(Scr.Next, 2) + '|' + RowText(Scr.Next, 7));
  Finish;
  Start(WheelDown + WheelDown + KEnter, 40, 10);
  R := Ui.Menu('Long', Items, 0);
  Check('list: the wheel moves the selection by three', R = 6);
  Finish;
  Start(KEnd + KEnter, 40, 10);
  R := Ui.Menu('Long', Items, 0);
  Check('list: End selects the last item', R = 29);
  Finish;
  Start(Esc + '[<0;16;6M', 40, 12);
  R := Ui.Menu('Pick', ['plain', 'second', 'third'], 0);
  Check('list: a click on an item chooses it (row 5 of the box that starts at 2: the second)', R = 1, R);
  Finish;
  Start(KEnter, 40, 12);
  R := Ui.Menu('None', [], 0);
  Check('menu: an empty menu returns -1 at once', R = -1);
  Finish;

  { ---- the line to type }
  Start(TuiEncode($6F22) + TuiEncode($5B57) + 'a' + KEnter, 60, 12);
  S := '';
  Check('input: wide characters are typed and returned', Ui.Input('Name', S, 20) and (S = TuiEncode($6F22) + TuiEncode($5B57) + 'a'));
  Finish;
  Start(TuiEncode($6F22) + TuiEncode($5B57) + 'a' + Esc, 60, 12);
  S := '';
  Ui.Input('Name', S, 20);
  Check('input: the cursor is in columns: after two wide characters and a letter it is 5 cells in', CursorOf(TuiScriptOutput, CX, CY) and (CX = 5 + 5) and (CY = 6), IntToStr(CX) + ',' + IntToStr(CY));
  Finish;
  Start(TuiEncode($6F22) + TuiEncode($5B57) + 'a' + KLeft + Esc, 60, 12);
  S := '';
  Ui.Input('Name', S, 20);
  Check('input: Left puts it before the a: 4 cells in', CursorOf(TuiScriptOutput, CX, CY) and (CX = 5 + 4), CX);
  Finish;
  Start(TuiEncode($6F22) + TuiEncode($5B57) + 'a' + KLeft + KLeft + Esc, 60, 12);
  S := '';
  Ui.Input('Name', S, 20);
  Check('input: Left again goes over a whole wide character: 2 cells in', CursorOf(TuiScriptOutput, CX, CY) and (CX = 5 + 2), CX);
  Finish;
  S := '';
  T := '';
  for I := 1 to 15 do T := T + TuiEncode($6F22);           { 30 columns of text in a field of 20 }
  Start(T + Esc, 30, 12);
  Ui.Input('Name', S, 40);
  Check('input: a text wider than the field scrolls by columns: the cursor stays inside the field', CursorOf(TuiScriptOutput, CX, CY) and (CX >= 5) and (CX <= 24), CX);
  Check('input: ... the right border is still there and the model agrees', (Ch(Scr.Next, 26, 6) = TuiEncode($2502)) and (Ch(Scr.Next, 27, 6) = ' ') and ModelSame);
  Finish;
  Start('abc' + #21 + 'x' + KEnter, 40, 12);
  S := '';
  Check('input: Ctrl-U clears the line', Ui.Input('T', S, 20) and (S = 'x'));
  Finish;
  Start('abc' + #127 + KEnter, 40, 12);
  S := '';
  Check('input: Backspace', Ui.Input('T', S, 20) and (S = 'ab'));
  Finish;
  Start('abcdef' + KEnter, 40, 12);
  S := '';
  Check('input: MaxChars counts characters', Ui.Input('T', S, 3) and (S = 'abc'));
  Finish;
  Start(Esc + '[200~hi there' + Esc + '[201~' + KEnter, 40, 12);
  S := '';
  Check('input: a paste', Ui.Input('T', S, 30) and (S = 'hi there'));
  Finish;
  Start(KEnter, 40, 12);
  S := 'xy';
  Check('input: the old text is the start and Enter keeps it', Ui.Input('T', S, 30) and (S = 'xy'));
  Finish;
  Start(Esc, 40, 12);
  S := 'xy';
  Check('input: Esc leaves the text as it was', (not Ui.Input('T', S, 30)) and (S = 'xy'));
  Finish;

  { ---- a question }
  Start('y', 40, 12);
  Check('ask: a key of the list, any case', Ui.Ask('Sure?', 'YN') = 'Y');
  Finish;
  Start('x' + Esc, 40, 12);
  Check('ask: a key that is not in the list is ignored, Esc is #27', Ui.Ask('Sure?', 'YN') = #27);
  Finish;
  Start(KEnter, 40, 12);
  Check('ask: Enter is the default', Ui.Ask('Sure?', 'YN', 'N') = 'N');
  Finish;
  Start(KEnter, 40, 12);
  Check('yesno: Enter gives the default', Ui.YesNo('Sure?', True));
  Finish;
  Start('n', 40, 12);
  Check('yesno: n', not Ui.YesNo('Sure?', True));
  Finish;
  Start(Esc, 40, 12);
  Check('yesno: Esc is no', not Ui.YesNo('Sure?', True));
  Finish;
  S := '';
  for I := 1 to 12 do S := S + 'long question ';
  Start(Esc, 30, 8);
  Ui.Ask(S, 'YN');
  Check('ask: a long question is cut to the box (the screen is 30 wide): borders in place, model agrees', (Ch(Scr.Next, 0, 2) = TuiEncode($250C)) and (Ch(Scr.Next, 29, 2) = TuiEncode($2510)) and (Ch(Scr.Next, 29, 4) = TuiEncode($2502)) and ModelSame);
  Finish;

  { ---- a page of text, a message, a wait }
  SetLength(Items, 20);
  for I := 0 to 19 do Items[I] := 'line ' + IntToStr(I);
  Start(WheelDown + 'x', 40, 12);
  Ui.ShowText('Page', Items);
  Check('text: the wheel scrolls three lines (the first row shows line 3)', Pos('line 3', RowText(Scr.Next, 3)) > 0, RowText(Scr.Next, 3));
  Finish;
  Start(KEnd + 'x', 40, 12);
  Ui.ShowText('Page', Items);
  Check('text: End shows the last line in the last row, and not the first', (Pos('line 19', RowText(Scr.Next, 8)) > 0) and (Pos('line 0', RowText(Scr.Next, 3)) = 0));
  Finish;
  Start('x', 40, 12);
  Ui.Message('Hi', 'one' + #10 + 'two');
  Check('message: the lines of the text are the lines of the page', (Pos('one', RowText(Scr.Next, 5)) > 0) and (Pos('two', RowText(Scr.Next, 6)) > 0) and ModelSame);
  Finish;
  Start('', 40, 12);
  Ui.Wait('Working');
  Check('wait: drawn once and written, no key is read', (Pos('Working', RowText(Scr.Next, 6)) > 0) and (Pos('Working', RowText(Scr.Next, 6)) > 0) and ModelSame);
  Finish;

  { ---- hot keys: ~x~ in an item }
  Start('s', 40, 12);
  R := Ui.Menu('Hot', ['~O~pen', '~S~ave', 'Save ~a~s'], 0);
  Check('hot key: a letter chooses the only item with it', R = 1);
  Finish;
  Start('A', 40, 12);
  R := Ui.Menu('Hot', ['~O~pen', '~S~ave', 'Save ~a~s'], 0);
  Check('hot key: upper case matches too', R = 2);
  Finish;
  Start('s' + KEnter, 40, 12);
  R := Ui.Menu('Hot', ['~S~tart', '~S~top', 'Other'], 0);
  Check('hot key: two items with a letter: it moves to the next, Enter chooses', R = 1);
  Finish;
  Start('x' + KEnter, 40, 12);
  R := Ui.Menu('Hot', ['~O~pen', 'Close'], 0);
  Check('hot key: a letter nobody has does nothing', R = 0);
  Finish;
  Start(Esc, 40, 12);
  R := Ui.Menu('Hot', ['~O~pen', 'Close'], 1);
  Check('hot key: the marks are not drawn, the item is as wide as its text', (Pos('Open', RowText(Scr.Next, 5)) > 0) and (Pos('~', RowText(Scr.Next, 5)) = 0), RowText(Scr.Next, 5));
  Finish;
  Start('c', 40, 12);
  Cat := 0; Sel := 0;
  R := Ui.MenuTwo('Menu', ['~E~dit', '~V~iew'], ['0|10|~C~ut|^X', '0|11|Cop~y~|^C', '1|20|~Z~oom|F5'], Cat, Sel);
  Check('hot key: in a group list a letter goes to the group (c is no group: nothing)', R = -1);
  Finish;
  Start('v' + 'z', 60, 14);
  Cat := 0; Sel := 0;
  R := Ui.MenuTwo('Menu', ['~E~dit', '~V~iew'], ['0|10|~C~ut|^X', '0|11|Cop~y~|^C', '1|20|~Z~oom|F5'], Cat, Sel);
  Check('hot key: a group letter selects the group, then a letter in its items chooses (Zoom, 20)', (R = 20) and (Cat = 1));
  Finish;

  { ---- a menu of groups }
  Start(KDown + KEnter + KEnter, 60, 14);
  Cat := 0; Sel := 0;
  R := Ui.MenuTwo('Menu', [TuiEncode($7DE8) + TuiEncode($96C6), 'View'], ['0|10|Cut|^X', '0|11|Copy|^C', '1|20|Zoom|F5'], Cat, Sel);
  Check('menu two: Down to the second group, Enter into it, Enter chooses its item (20)', (R = 20) and (Cat = 1));
  Finish;
  Start(KEnter + KDown + KEnter, 60, 14);
  Cat := 0; Sel := 0;
  R := Ui.MenuTwo('Menu', ['Edit', 'View'], ['0|10|Cut|^X', '0|11|Copy|^C', '1|20|Zoom|F5'], Cat, Sel);
  Check('menu two: the second item of the first group (11)', (R = 11) and (Sel = 1) and ModelSame);
  Finish;
  SetLength(Tk, 12);
  SetLength(Items, 12);
  for I := 0 to 11 do begin Tk[I] := 'cat ' + IntToStr(I); Items[I] := IntToStr(I) + '|' + IntToStr(100 + I) + '|it|'; end;
  S := '';
  for I := 1 to 10 do S := S + KDown;
  Start(S + Esc, 40, 12);
  Cat := 0; Sel := 0;
  R := Ui.MenuTwo('Menu', Tk, Items, Cat, Sel);
  Check('menu two: more groups than rows: the list scrolls, the selected group (10) is the last row', (Cat = 10) and (Pos('cat 10', RowText(Scr.Next, 8)) > 0) and (Pos('cat 0 ', RowText(Scr.Next, 3)) = 0) and ModelSame, RowText(Scr.Next, 8));
  Finish;

  { ---- the colour picker }
  Start(KRight + KRight + KDown + KEnter, 80, 24);
  C := TuiIndex(0);
  Check('colour: arrows and Enter give the index 18', Ui.PickColour('Colour', C) and (C = TuiIndex(18)));
  Check('colour: ... the swatches are in their own colours, the selected one is marked [] (model agrees)', (Scr.Next.At(28, 2)^.Bg = TuiIndex(2)) and (Scr.Next.At(28, 3)^.Bg = TuiIndex(18)) and (Ch(Scr.Next, 28, 3) = '[') and ModelSame);
  Finish;
  Start('d' + KEnter, 80, 24);
  C := TuiIndex(5);
  Check('colour: D is the default colour', Ui.PickColour('Colour', C) and (C = 0));
  Finish;
  Start('#ff8000' + KEnter + KEnter, 80, 24);
  C := 0;
  Check('colour: # and six hex digits is an RGB colour', Ui.PickColour('Colour', C) and (C = TuiRgb(255, 128, 0)));
  Finish;
  Start(Esc, 30, 10);
  C := TuiIndex(5);
  Check('colour: too small, Esc: False and the colour is as it was', (not Ui.PickColour('Colour', C)) and (C = TuiIndex(5)) and (Pos('needs 38x22', RowText(Scr.Next, 1)) = 1));
  Finish;

  { ---- the theme }
  Check('theme: a role is set from text and read back', TuiThemeSet('Selected', 'i:11 i:4 b') and (TuiThemeGet('selected') = 'i:11 i:4 b'));
  Start(Esc, 40, 12);
  Ui.Menu('Pick', ['plain', 'second'], 0);
  Check('theme: the menu takes the colours of the theme (the selected item is bold i:11 on i:4)', (Scr.Next.At(16, 5)^.Fg = TuiIndex(11)) and (Scr.Next.At(16, 5)^.Bg = TuiIndex(4)) and (Scr.Next.At(16, 5)^.Flags = cfBold) and ModelSame);
  Finish;
  Check('theme: RGB, default and several flags', TuiThemeSet('normal', 'rgb:102030 default bu') and (TuiThemeGet('normal') = 'rgb:102030 default bu') and (Theme.Normal.Fg = TuiRgb($10, $20, $30)) and (Theme.Normal.Bg = 0) and (Theme.Normal.Fl = cfBold or cfUnderline));
  Check('theme: bad text changes nothing (unknown role, one field, bad colour, bad flag, four fields)',
    (not TuiThemeSet('nosuch', 'i:1 i:2 -')) and (not TuiThemeSet('normal', 'i:1')) and (not TuiThemeSet('normal', 'i:300 i:2 -')) and (not TuiThemeSet('normal', 'i:1 i:2 x')) and (not TuiThemeSet('normal', 'i:1 i:2 b extra'))
    and (TuiThemeGet('normal') = 'rgb:102030 default bu') and (TuiThemeGet('nosuch') = ''));
  TuiThemeDefault;
  Check('theme: the default is back: black on light grey, selected white on black', (TuiThemeGet('normal') = 'i:0 i:7 -') and (TuiThemeGet('selected') = 'i:15 i:0 -'));
  Check('colour text: round trip of default, index, rgb; bad text is refused', TuiParseColour(TuiColourText(TuiRgb(1, 2, 3)), C) and (C = TuiRgb(1, 2, 3)) and TuiParseColour('i:200', C) and (C = TuiIndex(200)) and TuiParseColour('default', C) and (C = 0)
    and (not TuiParseColour('rgb:12', C)) and (not TuiParseColour('i:256', C)) and (not TuiParseColour('red', C)) and (C = 0));

  { ---- clicks: the second press of the same button in the same cell within 400 ms }
  TuiScript(Esc + '[<0;3;3M' + Esc + '[<0;3;3m' + Esc + '[<0;3;3M' + Esc + '[<0;4;3M' + Esc + '[<0;4;3M' + Esc + '[<2;4;3M', 40, 12);
  Ok := TuiReadKey(K, 100) and (K.Clicks = 1);
  Ok := Ok and TuiReadKey(K, 100) and (K.Act = maUp) and (K.Clicks = 0);
  Check('clicks: a press is click 1, a release has none', Ok);
  Check('clicks: the second press in the same cell is click 2', TuiReadKey(K, 100) and (K.Clicks = 2));
  Check('clicks: another cell starts again at 1, the next in it is 2, another button is 1', TuiReadKey(K, 100) and (K.Clicks = 1) and TuiReadKey(K, 100) and (K.Clicks = 2) and TuiReadKey(K, 100) and (K.Clicks = 1));
  TuiScriptAdd(Esc + '[<2;4;3M');
  Sleep(450);
  Check('clicks: after 450 ms it is a new click (1, not 2)', TuiReadKey(K, 100) and (K.Clicks = 1));
  TuiScriptEnd;

  if Fails = 0 then writeln('failures: 0') else writeln('failures: ', Fails);
  if Fails <> 0 then Halt(1);
end.
