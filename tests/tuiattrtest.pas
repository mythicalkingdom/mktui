{ SPDX-License-Identifier: GPL-3.0-or-later }
program tuiattrtest;
{$I Tui.Def}
{ mktui: tests of TuiAttr (the DOS attribute picker) with the scripted terminal }
uses SysUtils, TuiCell, TuiKeys, TuiTerm, TuiScreen, TuiTheme, TuiUi, TuiAttr;

const
  Esc = #27;
  KDown = Esc + '[B'; KUp = Esc + '[A'; KLeft = Esc + '[D'; KRight = Esc + '[C'; KHome = Esc + '[H'; KEnd = Esc + '[F'; KEnter = #13;

var
  Fails: Integer;
  Scr: TTuiScreen;
  Ui: TTuiUi;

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

var
  A: Byte;
  Ok: Boolean;

begin
  Fails := 0;
  Check('colours: DOS 1 is blue (palette index 4), DOS 4 is red (index 1), DOS 14 is yellow (11)', (TuiDosColour(1) = TuiIndex(4)) and (TuiDosColour(4) = TuiIndex(1)) and (TuiDosColour(14) = TuiIndex(11)));
  Check('colours: attribute $1F is white (15 -> 15) on blue', (TuiAttrFg($1F) = TuiIndex(15)) and (TuiAttrBg($1F) = TuiIndex(4)));
  Check('colours: bit 7 does not change the background', TuiAttrBg($9F) = TuiIndex(4));

  A := $1F;
  Start(KEnter, 80, 24);
  Ok := TuiPickAttr(Ui, 'Colour', A);
  Check('pick: Enter takes the attribute as it was', Ok and (A = $1F), A);
  Check('pick: the numbers are shown', Pos('foreground 15  background 1  attribute 31 ($1F)', Screen) > 0, Screen);
  Check('pick: the sample is in the colours chosen', Scr.Next.At(Pos('Sample', RowText(RowOf('Sample'))) + 3, RowOf('Sample'))^.Bg = TuiIndex(4), '');
  Finish;
  A := $1F;
  Start(KLeft + KLeft + KDown + KEnter, 80, 24);
  Ok := TuiPickAttr(Ui, 'Colour', A);
  Check('pick: Left / Down change foreground and background', Ok and (A = $2D), A);
  Finish;
  A := $1F;
  Start(KLeft + Esc, 80, 24);
  Ok := TuiPickAttr(Ui, 'Colour', A);
  Check('pick: Esc cancels', (not Ok) and (A = $1F), A);
  Finish;
  A := $00;
  Start(KEnd + KEnter, 80, 24);
  Ok := TuiPickAttr(Ui, 'Colour', A);
  Check('pick: End is white on grey ($7F)', Ok and (A = $7F), A);
  Finish;
  Start(KEnd + KHome + KEnter, 80, 24);
  Ok := TuiPickAttr(Ui, 'Colour', A);
  Check('pick: Home is $00', Ok and (A = $00), A);
  Finish;
  A := $8A;
  Start(KEnter, 80, 24);
  Ok := TuiPickAttr(Ui, 'Colour', A);
  Check('pick: bit 7 is kept', Ok and (A = $8A), A);
  Finish;
  A := $00;
  Start(KRight + KRight + KRight + KRight + KRight + KRight + KRight + KRight + KRight + KRight + KRight + KRight + KRight + KRight + KRight + KRight + KRight + KRight + KEnter, 80, 24);
  Ok := TuiPickAttr(Ui, 'Colour', A);
  Check('pick: it stops at the last colour', Ok and (A = $0F), A);
  Finish;
  A := $00;
  Start(Esc + '[<0;21;7M' + Esc + '[<0;21;7m' + Esc + '[<0;21;7M' + Esc + '[<0;21;7m', 80, 24);
  Ok := TuiPickAttr(Ui, 'Colour', A);
  Check('mouse: a double click takes the cell (foreground 1, background 1)', Ok and (A = $11), A);
  Finish;
  A := $07;
  Start(Esc, 40, 10);
  Ok := TuiPickAttr(Ui, 'Colour', A);
  Check('small: the notice, Esc leaves', (not Ok) and (RowOf('Terminal too small') >= 0), Screen);
  Finish;

  writeln('failures: ', Fails);
  if Fails > 0 then Halt(1);
end.
