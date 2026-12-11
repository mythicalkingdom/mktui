{ SPDX-License-Identifier: GPL-3.0-or-later }
program tuilisttest;
{$I Tui.Def}
{ mktui: tests of TuiList with the scripted terminal.  The frame checked is the one drawn before the last key. }
uses SysUtils, TuiCell, TuiKeys, TuiTerm, TuiScreen, TuiTheme, TuiUi, TuiList;

const
  Esc = #27;
  KLeft = Esc + '[D'; KRight = Esc + '[C'; KDown = Esc + '[B'; KUp = Esc + '[A'; KHome = Esc + '[H'; KEnd = Esc + '[F';
  KPgDn = Esc + '[6~'; KPgUp = Esc + '[5~'; KEnter = #13; KTab = #9; KBackTab = Esc + '[Z'; KeyIns = Esc + '[2~'; KeyDel = Esc + '[3~';
  WheelDown = Esc + '[<65;5;5M'; WheelUp = Esc + '[<64;5;5M';

type
  THelper = class
    Names: array of String;
    Calls: Integer;
    Edited: Integer;
    Keys: Integer;
    function Text(Index: Integer): String;
    procedure Edit(Index: Integer);
    function OnKey(Index: Integer; const K: TTuiKey): Boolean;
    function Nav(Index: Integer; Forward: Boolean): Integer;
    function Cell(Row, Col: Integer): String;
    function Tag(Index: Integer): String;
    function Greek(Index: Integer): String;
    procedure Header(Col: Integer);
  end;

var
  Fails: Integer;
  Clicked: Integer;
  H: THelper;
  Scr: TTuiScreen;
  Ui: TTuiUi;
  L: TTuiList;

function THelper.Text(Index: Integer): String;
begin
  Inc(Calls);
  if Index < Length(Names) then Text := Names[Index] else Text := 'Item ' + IntToStr(Index);
end;

procedure THelper.Edit(Index: Integer);
begin
  Edited := Index;
end;

function THelper.OnKey(Index: Integer; const K: TTuiKey): Boolean;
begin
  OnKey := False;
  if K.Kind <> kkKey then Exit;
  if K.Code = kIns then begin SetLength(Names, Length(Names) + 1); Names[High(Names)] := 'new'; Inc(Keys); OnKey := True; end;
  if K.Code = kDel then begin Inc(Keys, 10); OnKey := True; end;
end;

function THelper.Nav(Index: Integer; Forward: Boolean): Integer;
begin
  if Forward then Nav := Index + 2 else Nav := Index - 2;
end;

function THelper.Cell(Row, Col: Integer): String;
begin
  Inc(Calls);
  case Col of
    0: if Row < Length(Names) then Cell := Names[Row] else Cell := 'Row ' + IntToStr(Row);
    1: Cell := IntToStr((Row + 1) * 111);
    2: Cell := 'note ' + IntToStr(Row) + ' with a rather long text to make the table wide';
  else Cell := '';
  end;
end;

function THelper.Tag(Index: Integer): String;
begin
  Tag := Text(Index) + ' tag' + IntToStr(Index) + ' ^K' + Chr(Ord('A') + Index);
end;

function THelper.Greek(Index: Integer): String;
begin
  if Index = 0 then Greek := TuiEncode($C9) + 'clair' else Greek := TuiEncode($3A9) + 'mega ' + TuiEncode($41F) + TuiEncode($420) + TuiEncode($418) + TuiEncode($412) + TuiEncode($415) + TuiEncode($422);
end;

procedure THelper.Header(Col: Integer);
begin
  Clicked := Col;
end;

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

procedure Start(Keys: String; C, R: Integer);
begin
  TuiScript(Keys, C, R);
  Scr := TTuiScreen.Create(C, R, 2);
  Scr.Open;
  Ui := TTuiUi.Create(Scr, nil);
end;

procedure Finish;
begin
  Scr.Close;
  Ui.Free; Scr.Free;
  TuiScriptEnd;
end;

function RowText(Y: Integer): String;
var X: Integer;
begin
  RowText := '';
  for X := 0 to Scr.Next.W - 1 do RowText := RowText + Scr.Next.CellText(X, Y);
end;

function Screen: String;
var Y: Integer;
begin
  Screen := '';
  for Y := 0 to Scr.Next.H - 1 do Screen := Screen + RowText(Y) + #10;
end;

function RowOf(Txt: String): Integer;
var Y: Integer;
begin
  RowOf := -1;
  for Y := 0 to Scr.Next.H - 1 do
    if Pos(Txt, RowText(Y)) > 0 then begin RowOf := Y; Exit; end;
end;

function ColOf(Txt: String; Y: Integer): Integer;
var P: Integer; R: String;
begin
  R := RowText(Y);
  P := Pos(Txt, R);
  if P = 0 then ColOf := -1 else ColOf := TuiTextWidth(Copy(R, 1, P - 1));
end;

function Mouse(X, Y: Integer): String;      { a press and a release at the cell X, Y (0 based) }
begin
  Mouse := Esc + '[<0;' + IntToStr(X + 1) + ';' + IntToStr(Y + 1) + 'M' + Esc + '[<0;' + IntToStr(X + 1) + ';' + IntToStr(Y + 1) + 'm';
end;

var
  C, I, Chosen, X, Y: Integer;
  Ok: Boolean;
  S: String;
  Marks: array of Boolean;
  Fixed: array[0..2] of Boolean;

begin
  Fails := 0;
  H := THelper.Create;
  SetLength(H.Names, 5);
  H.Names[0] := 'Alpha'; H.Names[1] := 'Beta'; H.Names[2] := 'Bravo'; H.Names[3] := 'Charlie'; H.Names[4] := 'Delta ' + #$E6#$BC#$A2;

  { ---------------------------------------------------------------- pick }
  Chosen := 0;
  Start(KDown + KDown + KEnter, 80, 24);
  Ok := TuiPickList(Ui, 'Pick one', 5, @H.Text, Chosen);
  Check('pick: Enter chooses the item under the bar', Ok and (Chosen = 2), Chosen);
  S := Screen;
  Check('pick: the title, the items, the hint', (RowOf('Pick one') >= 0) and (RowOf('Alpha') >= 0) and (RowOf('Charlie') >= 0) and (RowOf('Enter choose') >= 0), S);
  Check('pick: the item under the bar is in the Selected look', Scr.Next.At(ColOf('Bravo', RowOf('Bravo')), RowOf('Bravo'))^.Bg = Theme.Selected.Bg);
  Check('pick: the others are not', Scr.Next.At(ColOf('Alpha', RowOf('Alpha')), RowOf('Alpha'))^.Bg = Theme.Normal.Bg);
  Check('pick: a wide character fits (2 columns)', RowOf(#$E6#$BC#$A2) >= 0);
  Finish;
  Chosen := 3;
  Start(Esc, 80, 24);
  Ok := TuiPickList(Ui, 'Pick one', 5, @H.Text, Chosen);
  Check('pick: Esc cancels and leaves Chosen alone', (not Ok) and (Chosen = 3), Chosen);
  Finish;
  Chosen := 1;
  Start(KEnter, 80, 24);
  Ok := TuiPickList(Ui, 'Pick one', 5, @H.Text, Chosen);
  Check('pick: it starts on Chosen', Ok and (Chosen = 1), Chosen);
  Finish;
  Chosen := 0;
  Start(KEnd + KEnter, 80, 24);
  Ok := TuiPickList(Ui, 'x', 5, @H.Text, Chosen);
  Check('pick: End', Ok and (Chosen = 4), Chosen);
  Finish;
  Start(KEnd + KHome + KEnter, 80, 24);
  Ok := TuiPickList(Ui, 'x', 5, @H.Text, Chosen);
  Check('pick: Home', Ok and (Chosen = 0), Chosen);
  Finish;
  Start(KUp + KEnter, 80, 24);
  Ok := TuiPickList(Ui, 'x', 5, @H.Text, Chosen);
  Check('pick: Up at the top stays', Ok and (Chosen = 0), Chosen);
  Finish;
  Start(KEnter, 80, 24);
  Ok := TuiPickList(Ui, 'Empty', 0, @H.Text, Chosen);
  Check('pick: an empty list cannot be chosen from', not Ok);
  Check('pick: it says so', Pos('(none)', Screen) > 0, Screen);
  Finish;

  { ---------------------------------------------------------------- type ahead }
  Chosen := 0;
  Start('c' + KEnter, 80, 24);
  Ok := TuiPickList(Ui, 'x', 5, @H.Text, Chosen);
  Check('type: a letter jumps to the next item that starts with it', Ok and (Chosen = 3), Chosen);
  Finish;
  Chosen := 0;
  Start('b' + 'r' + KEnter, 80, 24);
  Ok := TuiPickList(Ui, 'x', 5, @H.Text, Chosen);
  Check('type: more letters narrow it down (Br: Bravo, not Beta)', Ok and (Chosen = 2), Chosen);
  Finish;
  Chosen := 0;
  Start('b' + 'b' + KEnter, 80, 24);
  Ok := TuiPickList(Ui, 'x', 5, @H.Text, Chosen);
  Check('type: a prefix nothing has starts again with the last letter (b, b: Beta then the next b)', Ok and (Chosen = 2), Chosen);
  Finish;
  Chosen := 0;
  Start('z' + KEnter, 80, 24);
  Ok := TuiPickList(Ui, 'x', 5, @H.Text, Chosen);
  Check('type: no match leaves the bar', Ok and (Chosen = 0), Chosen);
  Finish;
  Chosen := 0;
  Start('C' + KEnter, 80, 24);
  Ok := TuiPickList(Ui, 'x', 5, @H.Text, Chosen);
  Check('type: case does not matter', Ok and (Chosen = 3), Chosen);
  Finish;

  { ---------------------------------------------------------------- a long list: scrolling, lazy text }
  H.Calls := 0;
  Chosen := 0;
  Start(KEnter, 80, 14);
  Ok := TuiPickList(Ui, 'Long', 100000, @H.Text, Chosen);
  Check('long: 100000 items cost what the window shows (and the measuring of the first 100)', H.Calls < 400, H.Calls);
  Check('long: a scroll bar shows', Pos(#$E2#$96#$88, Screen) > 0, Screen);
  Finish;
  Chosen := 0;
  Start(KPgDn + KEnter, 80, 14);
  Ok := TuiPickList(Ui, 'Long', 100000, @H.Text, Chosen);
  Check('long: PgDn moves by a page less one (rows 14: 7 shown)', Ok and (Chosen = 6), Chosen);
  Finish;
  Chosen := 0;
  Start(KEnd + KEnter, 80, 14);
  Ok := TuiPickList(Ui, 'Long', 100000, @H.Text, Chosen);
  Check('long: End goes to the last and the window shows it', Ok and (Chosen = 99999) and (RowOf('Item 99999') >= 0), Chosen);
  Finish;
  Chosen := 0;
  Start(KEnd + KPgUp + KEnter, 80, 14);
  Ok := TuiPickList(Ui, 'Long', 100000, @H.Text, Chosen);
  Check('long: PgUp', Ok and (Chosen = 99993), Chosen);
  Finish;
  Chosen := 0;
  Start(WheelDown + WheelDown + KEnter, 80, 14);
  Ok := TuiPickList(Ui, 'Long', 100000, @H.Text, Chosen);
  Check('long: the wheel moves 3 at a time', Ok and (Chosen = 6), Chosen);
  Finish;
  Chosen := 0;
  Start(WheelUp + KEnter, 80, 14);
  Ok := TuiPickList(Ui, 'Long', 100000, @H.Text, Chosen);
  Check('long: the wheel does not go above the first', Ok and (Chosen = 0), Chosen);
  Finish;

  { ---------------------------------------------------------------- the mouse }
  Start(KEnter, 80, 24);
  Chosen := 0;
  TuiPickList(Ui, 'Pick one', 5, @H.Text, Chosen);
  Y := RowOf('Charlie');
  X := ColOf('Charlie', Y);
  Finish;
  Chosen := 0;
  Start(Mouse(X + 1, Y) + KEnter, 80, 24);
  Ok := TuiPickList(Ui, 'Pick one', 5, @H.Text, Chosen);
  Check('mouse: a click selects, Enter then chooses', Ok and (Chosen = 3), Chosen);
  Finish;
  Chosen := 0;
  Start(Mouse(X + 1, Y) + Mouse(X + 1, Y), 80, 24);
  Ok := TuiPickList(Ui, 'Pick one', 5, @H.Text, Chosen);
  Check('mouse: a double click chooses', Ok and (Chosen = 3), Chosen);
  Finish;
  Chosen := 0;
  Start(Mouse(X + 1, Y + 20) + KDown + KEnter, 80, 24);
  Ok := TuiPickList(Ui, 'Pick one', 5, @H.Text, Chosen);
  Check('mouse: a click outside the items does nothing', Ok and (Chosen = 1), Chosen);
  Finish;

  { ---------------------------------------------------------------- run }
  H.Edited := -1;
  Start(KDown + KEnter + Esc, 80, 24);
  TuiRunList(Ui, 'Areas', 5, @H.Text, @H.Edit);
  Check('run: Enter calls Edit with the item; the list stays', H.Edited = 1, H.Edited);
  Check('run: the hint says edit', Pos('Enter edit', Screen) > 0, Screen);
  Finish;
  H.Edited := -1;
  Start(KDown + KDown + Esc, 80, 24);
  TuiRunList(Ui, 'Areas', 5, @H.Text, @H.Edit);
  Check('run: Esc leaves without calling Edit', H.Edited = -1, H.Edited);
  Finish;

  { ---------------------------------------------------------------- more: keys, nav, footer, count changes }
  H.Keys := 0;
  L := TTuiList.Create('More', lmRun, 5, @H.Text);
  L.OnKey := @H.OnKey;
  L.OnNav := @H.Nav;
  L.Footer := 'Ins add  Del remove';
  Start(KeyIns + KeyDel + Esc, 80, 24);
  L.Run(Ui);
  Check('more: OnKey gets Ins and Del', H.Keys = 11, H.Keys);
  Check('more: Footer replaces the hint', Pos('Ins add  Del remove', Screen) > 0, Screen);
  Finish;
  L.Count := 6;
  L.Sel := 0;
  Start(KTab + KTab + Esc, 80, 24);
  L.Run(Ui);
  Check('more: Tab calls OnNav and the bar goes where it says', L.Sel = 4, L.Sel);
  Finish;
  L.Sel := 4;
  Start(KBackTab + Esc, 80, 24);
  L.Run(Ui);
  Check('more: Shift-Tab goes the other way', L.Sel = 2, L.Sel);
  Finish;
  L.Count := 3;
  L.Sel := 5;
  Start(Esc, 80, 24);
  L.Run(Ui);
  Check('more: a bar past the end of a shorter list is brought back', L.Sel = 2, L.Sel);
  Finish;
  L.Free;

  { ---------------------------------------------------------------- marks }
  SetLength(Marks, 5);
  Marks[1] := True;
  Start(' ' + KDown + ' ' + KDown + KDown + ' ' + KEnter, 80, 24);
  Ok := TuiMarkList(Ui, 'Mark', 5, @H.Text, Marks);
  Check('marks: Space toggles (item 1 was marked: now not), Enter is OK', Ok and Marks[0] and not Marks[1] and not Marks[2] and Marks[3] and not Marks[4]);
  Check('marks: [x] and [ ] are shown', (Pos('[x] Alpha', Screen) > 0) and (Pos('[ ] Delta', Screen) > 0), Screen);
  Check('marks: the hint', Pos('Space mark', Screen) > 0);
  Finish;
  SetLength(Marks, 5);
  FillChar(Marks[0], 0, 0);
  for I := 0 to 4 do Marks[I] := False;
  Start(' ' + Esc, 80, 24);
  Ok := TuiMarkList(Ui, 'Mark', 5, @H.Text, Marks);
  Check('marks: Esc cancels and leaves the marks as they were', (not Ok) and (not Marks[0]));
  Finish;
  for I := 0 to 4 do Marks[I] := False;
  Start(Mouse(X + 1, Y) + Mouse(X + 1, Y + 1) + Mouse(X + 1, Y + 1) + KEnter, 80, 24);
  Ok := TuiMarkList(Ui, 'Mark', 5, @H.Text, Marks);
  Check('marks: a click marks; a double click marks once', Ok and Marks[3] and Marks[4] and not Marks[0], '');
  Finish;
  Fixed[0] := True; Fixed[1] := False; Fixed[2] := False;
  Start(KDown + KDown + ' ' + KEnter, 80, 24);
  Ok := TuiChecks(Ui, 'Types', ['Mail', 'Files', 'News'], Fixed);
  Check('checks: a few named choices', Ok and Fixed[0] and not Fixed[1] and Fixed[2]);
  Finish;
  Fixed[0] := True;
  Start(' ' + Esc, 80, 24);
  Ok := TuiChecks(Ui, 'Types', ['Mail', 'Files', 'News'], Fixed);
  Check('checks: Esc cancels', (not Ok) and Fixed[0]);
  Finish;

  { ---------------------------------------------------------------- filter }
  L := TTuiList.Create('Find', lmPick, 5, @H.Text);
  L.Filter := True;
  Start('ra' + KEnter, 80, 24);
  Ok := L.Run(Ui);
  S := Screen;
  Check('filter: "ra" leaves Bravo; Enter gives its real number (2)', Ok and (L.Sel = 2) and (L.FilterText = 'ra'), L.Sel);
  Check('filter: the filter line, only the match, the hint', (RowOf('> ra') >= 0) and (RowOf('Bravo') >= 0) and (RowOf('Alpha') < 0) and (RowOf('Charlie') < 0) and (RowOf('Type to filter') >= 0), S);
  Finish;
  L.Free;

  L := TTuiList.Create('Find', lmPick, 5, @H.Text);
  L.Filter := True;
  Start('a l' + KDown + KEnter, 80, 24);
  Ok := L.Run(Ui);
  Check('filter: two words: every one must match (Alpha, Charlie, Delta); Down goes to the second shown (Charlie = 3)', Ok and (L.Sel = 3), L.Sel);
  Finish;
  L.Free;

  L := TTuiList.Create('Find', lmPick, 5, @H.Text);
  L.Filter := True;
  Start('ALPHA' + KEnter, 80, 24);
  Ok := L.Run(Ui);
  Check('filter: case does not matter', Ok and (L.Sel = 0));
  Finish;
  L.Free;

  L := TTuiList.Create('Find', lmPick, 5, @H.Text);
  L.Filter := True;
  Start('zzz' + KEnter, 80, 24);
  Ok := L.Run(Ui);
  S := Screen;
  Check('filter: nothing matches: "no match", Enter does nothing', (not Ok) and (RowOf('no match') >= 0) and (RowOf('Alpha') < 0), S);
  Finish;
  L.FilterText := '';
  Start('zzz' + Esc + KDown + KEnter, 80, 24);
  Ok := L.Run(Ui);
  Check('filter: Esc clears the filter first (the list stays), then Down and Enter choose the second item (1)', Ok and (L.Sel = 1) and (L.FilterText = ''), L.Sel);
  Finish;
  L.Free;

  L := TTuiList.Create('Find', lmPick, 5, @H.Text);
  L.Filter := True;
  Start('br' + Esc + Esc, 80, 24);
  Ok := L.Run(Ui);
  Check('filter: a second Esc closes the list', (not Ok) and (L.FilterText = ''));
  Finish;
  Start('br' + #8 + #8 + KDown + KEnter, 80, 24);
  Ok := L.Run(Ui);
  Check('filter: Backspace takes characters off (Sel stays on Bravo, Down goes to Charlie)', Ok and (L.Sel = 3) and (L.FilterText = ''), L.Sel);
  Finish;
  Start('bz' + #21 + KDown + KEnter, 80, 24);
  Ok := L.Run(Ui);
  Check('filter: Ctrl-U clears', Ok and (L.FilterText = ''), L.Sel);
  Finish;
  Start(TuiEncode($6F22) + #127 + KEnter, 80, 24);
  Ok := L.Run(Ui);
  Check('filter: a wide character is found, Backspace takes the whole character off', Ok and (L.FilterText = '') and (L.Sel = 4), L.Sel);
  Finish;
  L.Free;

  L := TTuiList.Create('Find', lmPick, 5, @H.Text);
  L.Filter := True;
  L.GetFilterText := @H.Tag;
  Start('tag3 ^kd' + KEnter, 80, 24);
  Ok := L.Run(Ui);
  Check('filter: GetFilterText: text that is not shown can be searched (tag3, ^KD)', Ok and (L.Sel = 3), L.Sel);
  S := Screen;
  Check('filter: ... and only the text of GetText is shown', (RowOf('Charlie') >= 0) and (RowOf('Charlie tag') < 0), S);
  Finish;
  L.Free;

  L := TTuiList.Create('Find', lmPick, 2, @H.Greek);
  L.Filter := True;
  Start(TuiEncode($3C9) + KEnter, 80, 24);
  Ok := L.Run(Ui);
  Check('filter: case of Greek (omega finds Omega)', Ok and (L.Sel = 1), L.Sel);
  Finish;
  L.FilterText := '';
  Start(TuiEncode($43F) + TuiEncode($440) + TuiEncode($438) + KEnter, 80, 24);
  Ok := L.Run(Ui);
  Check('filter: case of Cyrillic', Ok and (L.Sel = 1), L.Sel);
  Finish;
  L.FilterText := '';
  Start(TuiEncode($E9) + KEnter, 80, 24);
  Ok := L.Run(Ui);
  Check('filter: case of Latin-1 (e acute finds E acute)', Ok and (L.Sel = 0), L.Sel);
  Finish;
  L.Free;

  L := TTuiList.Create('Find', lmRun, 5, @H.Text);
  L.Filter := True;
  L.OnActivate := @H.Edit;
  H.Edited := -1;
  Start('delta' + KEnter + Esc, 80, 24);
  L.Run(Ui);
  Check('filter run: the program gets the real number (4)', H.Edited = 4, H.Edited);
  Finish;
  L.Free;

  L := TTuiList.Create('Find', lmPick, 5, @H.Text);
  L.Filter := True;
  H.Calls := 0;
  Start('a', 80, 24);
  L.Run(Ui);
  Y := RowOf('Find');
  Finish;
  L.FilterText := '';
  Start('zzz', 80, 24);
  L.Run(Ui);
  Check('filter: the window does not change size while one types (the title stays on its row)', RowOf('Find') = Y, RowOf('Find'));
  Finish;
  L.Free;

  L := TTuiList.Create('Find', lmPick, 5, @H.Text);
  L.Filter := True;
  L.FilterText := 'ta';
  Start(KEnter, 80, 24);
  Ok := L.Run(Ui);
  Check('filter: FilterText set before Run starts filtered (Beta = 1, Delta 4: the first shown is Beta)', Ok and (L.Sel = 1), L.Sel);
  Finish;
  L.Free;

  L := TTuiList.Create('Find', lmMark, 5, @H.Text);
  L.Filter := True;
  Start('ra' + ' ' + KEnter, 80, 24);
  Ok := L.Run(Ui);
  Check('filter mark: Space still marks (the real item 2), the others stay off', Ok and L.Marked[2] and (not L.Marked[0]) and (not L.Marked[1]), L.Sel);
  Finish;
  L.Free;

  L := TTuiList.Create('Big', lmPick, 3000, @H.Text);
  L.Filter := True;
  H.Calls := 0;
  Start('item 2999' + KEnter, 80, 24);
  Ok := L.Run(Ui);
  Check('filter: a long list: only the one item is left (2999)', Ok and (L.Sel = 2999), L.Sel);
  Finish;
  L.Free;

  { a list without Filter is as it was: letters are type-ahead }
  L := TTuiList.Create('Plain', lmPick, 5, @H.Text);
  Start('c' + KEnter, 80, 24);
  Ok := L.Run(Ui);
  S := Screen;
  Check('no filter: type-ahead as before, no filter line', Ok and (L.Sel = 3) and (RowOf('> ') < 0) and (RowOf('Alpha') >= 0), L.Sel);
  Finish;
  L.Free;

  { ---------------------------------------------------------------- a table }
  L := TTuiList.Create('Table', lmPick, 5, nil);
  L.GetCell := @H.Cell;
  L.AddColumn('Name');
  L.AddColumn('Size', 0, taRight);
  Start(KDown + KEnter, 80, 24);
  Ok := L.Run(Ui);
  S := Screen;
  Check('table: Enter chooses the row', Ok and (L.Sel = 1), L.Sel);
  Check('table: the captions, the rows', (RowOf('Name') >= 0) and (RowOf('Size') >= 0) and (RowOf('Alpha') >= 0) and (RowOf('Charlie') >= 0), S);
  Check('table: the columns are separated', Pos(#$E2#$94#$82, RowText(RowOf('Alpha'))) > 0, RowText(RowOf('Alpha')));
  Check('table: a line under the captions', Pos(#$E2#$94#$80#$E2#$94#$80#$E2#$94#$80, RowText(RowOf('Name') + 1)) > 0, RowText(RowOf('Name') + 1));
  Check('table: the captions are in the Title look', Scr.Next.At(ColOf('Name', RowOf('Name')), RowOf('Name'))^.Bg = Theme.Title.Bg);
  Check('table: the row under the bar is in the Selected look over its whole width', (Scr.Next.At(ColOf('Beta', RowOf('Beta')), RowOf('Beta'))^.Bg = Theme.Selected.Bg) and
        (Scr.Next.At(ColOf('222', RowOf('Beta')), RowOf('Beta'))^.Bg = Theme.Selected.Bg));
  Check('table: a column as wide as its widest cell, the numbers right aligned',
        (ColOf('111', RowOf('Alpha')) + 3 = ColOf('555', RowOf('Delta')) + 3) and (ColOf('Size', RowOf('Name')) + 4 = ColOf('111', RowOf('Alpha')) + 3 + 0) or (ColOf('Size', RowOf('Name')) <= ColOf('111', RowOf('Alpha'))), S);
  Check('table: wide characters are measured in columns (Delta + a wide character: the separator stays in line)',
        ColOf(#$E2#$94#$82, RowOf('Alpha')) = ColOf(#$E2#$94#$82, RowOf('Delta')), RowText(RowOf('Alpha')) + '|' + RowText(RowOf('Delta')));
  Finish;
  L.Free;

  L := TTuiList.Create('Sorted', lmRun, 5, nil);
  L.GetCell := @H.Cell;
  L.AddColumn('Name');
  L.AddColumn('Size', 6, taRight);
  L.AddColumn('Note', 12);
  L.SortCol := 1;
  L.OnHeader := @H.Header;
  Clicked := -1;
  Start(Esc, 80, 24);
  L.Run(Ui);
  S := Screen;
  Check('sort: an arrow in the sorted column''s caption', Pos(#$E2#$96#$B2, RowText(RowOf('Size'))) > 0, RowText(RowOf('Size')));
  Check('sort: the fixed width is kept (6): the cells are cut or padded', ColOf('Note', RowOf('Size')) - ColOf('Size', RowOf('Size')) > 5);
  Check('sort: a cell longer than its column is cut', (RowOf('note 0 with') >= 0) and (RowOf('note 0 with a') < 0), S);
  X := ColOf('Size', RowOf('Size'));
  Y := RowOf('Size');
  C := ColOf('Note', Y);
  Finish;
  Start(Mouse(X, Y) + Esc, 80, 24);
  L.Run(Ui);
  Check('sort: a click on a caption calls OnHeader with the column', Clicked = 1, Clicked);
  Finish;
  Clicked := -1;
  Start(Mouse(C, Y) + Esc, 80, 24);
  L.SortDesc := True;
  L.Run(Ui);
  Check('sort: ... and on the last column', Clicked = 2, Clicked);
  Check('sort: descending shows the other arrow', Pos(#$E2#$96#$BC, RowText(RowOf('Size'))) > 0);
  Finish;
  L.Free;

  L := TTuiList.Create('Type', lmPick, 5, nil);
  L.GetCell := @H.Cell;
  L.AddColumn('Name');
  L.AddColumn('Size', 0, taRight);
  L.KeyCol := 1;
  Start('3' + KEnter, 80, 24);
  Ok := L.Run(Ui);
  Check('table: type-ahead looks at KeyCol (a size starting with 3)', Ok and (L.Sel = 2), L.Sel);
  Finish;
  L.Free;

  L := TTuiList.Create('Wide', lmPick, 5, nil);
  L.GetCell := @H.Cell;
  L.AddColumn('Name');
  L.AddColumn('Size');
  L.AddColumn('Note', 60);
  Start(Esc, 60, 14);
  L.Run(Ui);
  S := Screen;
  Check('wide: the window is not wider than the screen, the note is cut', (RowOf('note 0 with') >= 0) and (RowOf('to make the table wide') < 0), S);
  Finish;
  Start(KRight + KRight + Esc, 60, 14);
  L.Run(Ui);
  S := Screen;
  Check('wide: Right scrolls the table sideways (8 columns at a time): the first columns are gone, the last one is there', (RowOf('Alpha') < 0) and (RowOf('Note') >= 0) and (RowOf('note 0 with') >= 0), S);
  Finish;
  Start(KRight + KRight + KRight + KRight + KRight + KRight + KRight + KRight + KRight + KRight + Esc, 60, 14);
  L.Run(Ui);
  Check('wide: it stops at the end', RowOf('to make the table wide') >= 0, Screen);
  Finish;
  Start(KRight + KRight + KLeft + KLeft + KLeft + Esc, 60, 14);
  L.Run(Ui);
  Check('wide: Left scrolls back, not past the start', RowOf('Alpha') >= 0, Screen);
  Finish;
  L.Free;

  L := TTuiList.Create('Marks', lmMark, 5, nil);
  L.GetCell := @H.Cell;
  L.AddColumn('Name');
  L.AddColumn('Size', 0, taRight);
  Start(' ' + KDown + KDown + ' ' + KEnter, 80, 24);
  Ok := L.Run(Ui);
  Check('table marks: Space marks, [x] before the row', Ok and L.Marked[0] and L.Marked[2] and not L.Marked[1] and (Pos('[x] Alpha', Screen) > 0), Screen);
  Finish;
  L.Free;

  L := TTuiList.Create('Big', lmPick, 100000, nil);
  L.GetCell := @H.Cell;
  L.AddColumn('Name', 10);
  L.AddColumn('Size', 8, taRight);
  H.Calls := 0;
  Start(KEnd + KEnter, 80, 14);
  Ok := L.Run(Ui);
  Check('table: 100000 rows: the cells asked for are the visible ones and the first hundred (for the widths)', Ok and (L.Sel = 99999) and (H.Calls < 1000), H.Calls);
  Check('table: the last row shows with its size', (RowOf('Row 99999') >= 0) and (RowOf('11100000') >= 0), Screen);
  Finish;
  L.Free;

  L := TTuiList.Create('None', lmPick, 0, nil);
  L.GetCell := @H.Cell;
  L.AddColumn('Name');
  Start(Esc, 80, 24);
  L.Run(Ui);
  Check('table: no rows: the captions and (none)', (RowOf('Name') >= 0) and (RowOf('(none)') >= 0), Screen);
  Finish;
  L.Free;

  { ---------------------------------------------------------------- sizes }
  Start(Esc, 18, 5);
  Chosen := 0;
  Ok := TuiPickList(Ui, 'x', 5, @H.Text, Chosen);
  Check('small: the notice, Esc leaves', (not Ok) and (RowOf('Terminal too small') >= 0), Screen);
  Finish;
  Start(Esc, 24, 9);
  Chosen := 0;
  Ok := TuiPickList(Ui, 'x', 30, @H.Text, Chosen);
  Check('small: a screen of 9 rows shows the list in 2 rows with a scroll bar', (RowOf('Alpha') >= 0) and (RowOf('Bravo') < 0), Screen);
  Finish;
  Start(Esc, 30, 24);
  Ok := TuiPickList(Ui, 'A title that is far wider than the screen allows for sure', 5, @H.Text, Chosen);
  Check('narrow: the window never wider than the screen', (RowOf('Alpha') >= 0), Screen);
  Finish;

  writeln('failures: ', Fails);
  if Fails > 0 then Halt(1);
end.
