{ SPDX-License-Identifier: GPL-3.0-or-later }
program tuimenubartest;
{$I Tui.Def}
{ mktui: tests of TuiMenuBar with the scripted terminal.  The frame checked is the one drawn before the last key. }
uses SysUtils, TuiCell, TuiKeys, TuiTerm, TuiScreen, TuiTheme, TuiUi, TuiMenuBar;

const
  Esc = #27;
  KDown = Esc + '[B'; KUp = Esc + '[A'; KLeft = Esc + '[D'; KRight = Esc + '[C'; KHome = Esc + '[H'; KEnd = Esc + '[F';
  KEnter = #13; KF10 = Esc + '[21~';
  cmNew = 1; cmOpen = 2; cmSave = 3; cmQuit = 4; cmUndo = 5; cmCut = 6; cmWrap = 7; cmAbout = 8;

var
  Fails: Integer;
  Scr: TTuiScreen;
  Ui: TTuiUi;
  Bar: TTuiMenuBar;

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

type
  TBase = class
    procedure Draw;
  end;

var Base: TBase;

procedure TBase.Draw;
begin
  Scr.Clear;
  Bar.Draw(Scr);
  Scr.PutText(0, 3, 'BASE', 0, 0, 0);
end;

procedure Start(Keys: String; C, R: Integer);
begin
  TuiScript(Keys, C, R);
  Scr := TTuiScreen.Create(C, R, 2);
  Scr.Open;
  Ui := TTuiUi.Create(Scr, @Base.Draw);
end;

procedure Finish;
begin
  Scr.Close;
  Ui.Free; Scr.Free;
  TuiScriptEnd;
end;

function KeyOf(S: String): TTuiKey;
var P: TTuiKeyParser; K: TTuiKey;
begin
  P.Init; P.Feed(S);
  FillChar(K, SizeOf(K), 0);
  P.Next(K, True);
  KeyOf := K;
end;

var
  M, Id, I: Integer;
  S: String;

begin
  Fails := 0;
  Base := TBase.Create;
  Bar := TTuiMenuBar.Create;
  M := Bar.AddMenu('~F~ile');
  Bar.AddItem(M, '~N~ew', 'Ctrl+N', cmNew);
  Bar.AddItem(M, '~O~pen ...', 'Ctrl+O', cmOpen);
  Bar.AddSeparator(M);
  Bar.AddItem(M, '~S~ave', 'Ctrl+S', cmSave);
  Bar.AddItem(M, 'E~x~it', 'Alt+X', cmQuit);
  M := Bar.AddMenu('~E~dit');
  Bar.AddItem(M, '~U~ndo', '', cmUndo);
  Bar.AddItem(M, 'Cu~t~', '', cmCut);
  M := Bar.AddMenu('~V~iew');
  Bar.AddItem(M, '~W~ord wrap', '', cmWrap);
  Bar.AddItem(M, '~A~bout', '', cmAbout);
  Bar.SetChecked(cmWrap, True);
  Bar.SetDisabled(cmCut, True);
  Bar.SetHint(cmOpen, 'Open a file');
  Bar.SetHint(cmUndo, 'Undo the last change');

  { ---------------------------------------------------------------- the bar }
  Start(Esc, 60, 14);
  Id := Bar.Run(Ui, 0);
  Check('bar: Esc closes, -1', Id = -1, Id);
  S := RowText(0);
  Check('bar: the titles are in the top row', (Pos('File', S) > 0) and (Pos('Edit', S) > 0) and (Pos('View', S) > 0) and (Pos('~', S) = 0), S);
  Check('bar: the open title is in the Selected look', Scr.Next.At(ColOf('File', 0), 0)^.Bg = Theme.Selected.Bg);
  Check('bar: another title is not', Scr.Next.At(ColOf('Edit', 0), 0)^.Bg = Theme.Normal.Bg);
  Check('bar: the hot key letter of a title is in the Hotkey look', Scr.Next.At(ColOf('Edit', 0), 0)^.Fg = Theme.Hotkey.Fg);
  Check('bar: the base layer is drawn behind (the first letter, the drop-down covers the rest)', Pos('B', RowText(3)) = 1, RowText(3));
  Finish;

  { ---------------------------------------------------------------- the drop-down }
  Start(Esc, 60, 14);
  Bar.Run(Ui, 0);
  S := Screen;
  Check('drop-down: the items, without ~', (RowOf('New') >= 0) and (RowOf('Open ...') >= 0) and (RowOf('Exit') >= 0) and (Pos('~', S) = 0), S);
  Check('drop-down: the shortcuts are at the right edge', (RowOf('Ctrl+N') >= 0) and (ColOf('Ctrl+N', RowOf('New')) = ColOf('Ctrl+S', RowOf('Save'))), S);
  Check('drop-down: a separator is a line', Pos(#$E2#$94#$80#$E2#$94#$80#$E2#$94#$80, RowText(RowOf('Open ...') + 1)) > 0, RowText(RowOf('Open ...') + 1));
  Check('drop-down: the first item is selected', Scr.Next.At(ColOf('New', RowOf('New')), RowOf('New'))^.Bg = Theme.Selected.Bg);
  Check('drop-down: the others are not', Scr.Next.At(ColOf('Save', RowOf('Save')), RowOf('Save'))^.Bg = Theme.Normal.Bg);
  Finish;
  Start(KEnter, 60, 14);
  Id := Bar.Run(Ui, 0);
  Check('choose: Enter on the first item', Id = cmNew, Id);
  Finish;
  Start(KDown + KDown + KEnter, 60, 14);
  Id := Bar.Run(Ui, 0);
  Check('choose: Down skips the separator', Id = cmSave, Id);
  Finish;
  Start(KUp + KEnter, 60, 14);
  Id := Bar.Run(Ui, 0);
  Check('choose: Up from the first goes round to the last', Id = cmQuit, Id);
  Finish;
  Start(KEnd + KEnter, 60, 14);
  Id := Bar.Run(Ui, 0);
  Check('choose: End', Id = cmQuit, Id);
  Finish;
  Start(KEnd + KHome + KEnter, 60, 14);
  Id := Bar.Run(Ui, 0);
  Check('choose: Home', Id = cmNew, Id);
  Finish;
  Start('x', 60, 14);
  Id := Bar.Run(Ui, 0);
  Check('choose: the hot key letter chooses (no Enter)', Id = cmQuit, Id);
  Finish;
  Start('S', 60, 14);
  Id := Bar.Run(Ui, 0);
  Check('choose: upper case works too', Id = cmSave, Id);
  Finish;
  Start(KDown + ' ', 60, 14);
  Id := Bar.Run(Ui, 0);
  Check('choose: Space chooses the selected item', Id = cmOpen, Id);
  Finish;
  Start('z', 60, 14);
  Id := Bar.Run(Ui, 0);
  Check('choose: a letter that is no hot key does nothing (the script ends the menu)', Id = -1, Id);
  Finish;

  { ---------------------------------------------------------------- menus left and right }
  Start(KRight + KEnter, 60, 14);
  Id := Bar.Run(Ui, 0);
  Check('menus: Right opens the next menu', Id = cmUndo, Id);
  Finish;
  Start(KLeft + KEnter, 60, 14);
  Id := Bar.Run(Ui, 0);
  Check('menus: Left from the first goes round to the last', Id = cmWrap, Id);
  Finish;
  Start(KRight + KDown + KEnter, 60, 14);
  Id := Bar.Run(Ui, 0);
  Check('menus: the disabled item is skipped (Down from Undo stays, Cut is dimmed)', Id = cmUndo, Id);
  Finish;
  Start(Esc, 60, 14);
  Bar.Run(Ui, 1);
  Check('menus: Run(1) opens Edit; the dimmed item is in the Disabled look', Scr.Next.At(ColOf('Cut', RowOf('Cut')), RowOf('Cut'))^.Fg = Theme.Disabled.Fg);
  Finish;
  Start(Esc, 60, 14);
  Bar.Run(Ui, 2);
  Check('menus: a check mark before a checked item', Pos(#$E2#$9C#$93, RowText(RowOf('Word wrap'))) > 0, RowText(RowOf('Word wrap')));
  Check('menus: Last is the menu that was open', Bar.Last = 2, Bar.Last);
  Finish;
  Bar.SetChecked(cmWrap, False);
  Start(Esc, 60, 14);
  Bar.Run(Ui, 2);
  Check('menus: unchecked: no mark', Pos(#$E2#$9C#$93, RowText(RowOf('Word wrap'))) = 0);
  Finish;
  Bar.SetChecked(cmWrap, True);

  { ---------------------------------------------------------------- keys that open }
  Check('opens: F10 opens the first menu', Bar.Opens(KeyOf(KF10)) = 0);
  Check('opens: Alt+E opens Edit', Bar.Opens(KeyOf(Esc + 'e')) = 1);
  Check('opens: Alt+V (upper case) opens View', Bar.Opens(KeyOf(Esc + 'V')) = 2);
  Check('opens: Alt+Q opens nothing', Bar.Opens(KeyOf(Esc + 'q')) = -1);
  Check('opens: a plain letter opens nothing', Bar.Opens(KeyOf('f')) = -1);
  Check('opens: a click on a title', Bar.Opens(KeyOf(Esc + '[<0;9;1M')) = 1, Bar.Opens(KeyOf(Esc + '[<0;9;1M')));
  Check('opens: a click on the bar past the titles opens nothing', Bar.Opens(KeyOf(Esc + '[<0;50;1M')) = -1);
  Check('opens: a click below the bar opens nothing', Bar.Opens(KeyOf(Esc + '[<0;3;5M')) = -1);

  { ---------------------------------------------------------------- the mouse }
  Start(Esc, 60, 14);
  Bar.Run(Ui, 0);
  I := RowOf('Save');
  M := ColOf('Save', I);
  Finish;
  Start(Esc + '[<0;' + IntToStr(M + 2) + ';' + IntToStr(I + 1) + 'M', 60, 14);
  Id := Bar.Run(Ui, 0);
  Check('mouse: a click on an item chooses it', Id = cmSave, Id);
  Finish;
  Start(Esc + '[<0;9;1M' + KEnter, 60, 14);
  Id := Bar.Run(Ui, 0);
  Check('mouse: a click on another title opens that menu', Id = cmUndo, Id);
  Finish;
  Start(Esc + '[<0;40;10M' + KEnter, 60, 14);
  Id := Bar.Run(Ui, 0);
  Check('mouse: a click elsewhere closes it', Id = -1, Id);
  Finish;
  Start(Esc + '[<65;5;5M' + KEnter, 60, 14);
  Id := Bar.Run(Ui, 0);
  Check('mouse: the wheel moves the selection', Id = cmOpen, Id);
  Finish;
  Start(Esc + '[<0;3;3M' + KEnter, 60, 14);
  Id := Bar.Run(Ui, 0);
  Check('mouse: a click on a separator does nothing, the menu stays open', Id = cmNew, Id);
  Finish;

  { ---------------------------------------------------------------- hints }
  Start(KDown + Esc, 60, 14);
  Bar.Run(Ui, 0);
  Check('hint: the hint of the selected item is on the last row', Pos('Open a file', RowText(13)) > 0, RowText(13));
  Check('hint: in the Hint look', Scr.Next.At(2, 13)^.Bg = Theme.Hint.Bg);
  Finish;
  Start(Esc, 60, 14);
  Bar.Run(Ui, 0);
  Check('hint: an item without one shows none', Pos('Open a file', RowText(13)) = 0, RowText(13));
  Finish;

  { ---------------------------------------------------------------- sizes }
  Start(Esc, 12, 14);
  Bar.Run(Ui, 0);
  Check('narrow: a bar wider than the screen is cut, the drop-down fits', (Pos('File', RowText(0)) > 0) and (RowOf('New') >= 0), Screen);
  Finish;
  for I := 1 to 12 do Bar.AddItem(1, 'Extra ' + IntToStr(I), '', 100 + I);
  Start(KEnd + Esc, 60, 8);
  Id := Bar.Run(Ui, 1);
  Check('scroll: a drop-down taller than the screen shows what fits and scrolls to the selection', (RowOf('Extra 12') >= 0) and (RowOf('Undo') < 0), Screen);
  Finish;
  Start(KEnd + KEnter, 60, 8);
  Id := Bar.Run(Ui, 1);
  Check('scroll: and End then Enter chooses the last one', Id = 112, Id);
  Finish;
  Start(Esc, 30, 3);
  Id := Bar.Run(Ui, 1);
  Check('small: no room for a drop-down: it ends with Esc', Id = -1, Id);
  Finish;

  writeln('failures: ', Fails);
  if Fails > 0 then Halt(1);
end.
