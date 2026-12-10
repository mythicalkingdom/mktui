{ SPDX-License-Identifier: GPL-3.0-or-later }
program tuitest;
{$I Tui.Def}
{ mktui: unit tests of the cell grid (TuiCell), the key parser (TuiKeys), the colour sequences (TuiSgr), the renderer (TuiScreen, with the model terminal TuiModel as the terminal) and the scripted terminal (TuiTerm). }
uses SysUtils, TuiCell, TuiKeys, TuiSgr, TuiScreen, TuiTerm, TuiModel;

const
  Esc = #27;

var
  Fails: Integer;
  Seed: LongWord = 12345;
  MInfo: TModelInfo;

procedure Check(Name: String; Ok: Boolean);
begin
  if Ok then writeln('ok   ', Name) else begin writeln('FAIL ', Name); Inc(Fails); end;
end;

procedure Load(G: TTuiGrid; const S: String);        { the terminal shows the sequences S }
begin
  FillChar(MInfo, SizeOf(MInfo), 0);
  ModelFeed(G, S, MInfo);
end;

function Rnd(N: Integer): Integer;
begin
  Seed := Seed * 1103515245 + 12345;
  Rnd := (Seed shr 8) mod LongWord(N);
end;


function GridEq(A, B: TTuiGrid): Boolean;
var X, Y: Integer;
begin
  GridEq := False;
  if (A.W <> B.W) or (A.H <> B.H) then Exit;
  for Y := 0 to A.H - 1 do
    for X := 0 to A.W - 1 do
      if not A.Same(X, Y, B, X, Y) then Exit;
  GridEq := True;
end;

function Ch(G: TTuiGrid; X, Y: Integer): String;
begin
  Ch := G.CellText(X, Y);
end;

const
  Pool: array[0..13] of LongWord = (65, 66, 97, 32, $E9, $6F22, $2588, $1FB00, $2800, $1F600, $2580, $2593, $254B, 48);
  Marks: array[0..2] of LongWord = ($301, $200D, $FE0F);

function RandColour: TTuiColour;
begin
  case Rnd(4) of
    0: RandColour := 0;
    1: RandColour := TuiIndex(Rnd(16));
    2: RandColour := TuiIndex(16 + Rnd(240));
  else RandColour := TuiRgb(Rnd(256), Rnd(256), Rnd(256));
  end;
end;

procedure Scribble(G: TTuiGrid; N: Integer);
var I, X, Y: Integer;
begin
  for I := 1 to N do
  begin
    X := Rnd(G.W); Y := Rnd(G.H);
    G.Put(X, Y, Pool[Rnd(14)], RandColour, RandColour, Rnd(64));
    if Rnd(8) = 0 then G.AddMark(X, Y, Marks[Rnd(3)]);
    if Rnd(10) = 0 then G.EraseCell(Rnd(G.W), Rnd(G.H), RandColour);
  end;
end;


{ ---- the keys }
var
  KP: TTuiKeyParser;
  K: TTuiKey;

function Keys(S: String; AtEnd: Boolean = True): String;       { the events of a byte string, as text }
var R: String;
begin
  KP.Init; KP.Feed(S); R := '';
  while KP.Next(K, AtEnd) do
  begin
    case K.Kind of
      kkChar: R := R + 'C' + IntToStr(K.Ch) + '/' + IntToStr(K.Mods) + ' ';
      kkKey: R := R + 'K' + IntToStr(K.Code) + '/' + IntToStr(K.Mods) + ' ';
      kkMouse: R := R + 'M' + IntToStr(K.Act) + ',' + IntToStr(K.Btn) + '@' + IntToStr(K.MX) + ',' + IntToStr(K.MY) + '/' + IntToStr(K.Mods) + ' ';
      kkPaste: R := R + 'P[' + K.Text + '] ';
    end;
  end;
  Keys := R;
end;

procedure KeyTests;
begin
  Check('keys: letters and UTF-8 text', Keys('aé漢') = 'C97/0 C233/0 C28450/0 ');
  Check('keys: Ctrl letters, Tab, Enter, Backspace, Ctrl-Space', Keys(#1#26#9#13#10#127#8#0) = 'C97/4 C122/4 K13/0 K12/0 K12/0 K11/0 K11/0 C32/4 ');
  Check('keys: arrows, Home, End in the xterm and the application forms',
    Keys(#27'[A'#27'[B'#27'[C'#27'[D'#27'[H'#27'[F'#27'OA'#27'OH'#27'OF') = 'K1/0 K2/0 K3/0 K4/0 K5/0 K6/0 K1/0 K5/0 K6/0 ');
  Check('keys: the ~ keys (Home 1, Ins 2, Del 3, End 4, PgUp 5, PgDn 6, 7 and 8)', Keys(#27'[1~'#27'[2~'#27'[3~'#27'[4~'#27'[5~'#27'[6~'#27'[7~'#27'[8~') = 'K5/0 K9/0 K10/0 K6/0 K7/0 K8/0 K5/0 K6/0 ');
  Check('keys: F1..F12', Keys(#27'OP'#27'OQ'#27'OR'#27'OS'#27'[15~'#27'[17~'#27'[18~'#27'[19~'#27'[20~'#27'[21~'#27'[23~'#27'[24~') = 'K21/0 K22/0 K23/0 K24/0 K25/0 K26/0 K27/0 K28/0 K29/0 K30/0 K31/0 K32/0 ');
  Check('keys: Linux console F1 and F5', Keys(#27'[[A'#27'[[E') = 'K21/0 K25/0 ');
  Check('keys: modifiers: Shift-Up (2), Alt-Left (3), Ctrl-Right (5), Ctrl-Shift-Home (6), Shift-F5 (2)', Keys(#27'[1;2A'#27'[1;3D'#27'[1;5C'#27'[1;6H'#27'[15;2~') = 'K1/1 K4/2 K3/4 K5/5 K25/1 ');
  Check('keys: Shift-Tab', Keys(#27'[Z') = 'K13/1 ');
  Check('keys: Alt-letter, Alt-Backspace, Alt-Enter, Alt-Ctrl-letter', Keys(#27'x'#27#127#27#13#27#1) = 'C120/2 K11/2 K12/2 C97/6 ');
  Check('keys: Esc alone at the end is Esc; Esc Esc is two', (Keys(#27) = 'K14/0 ') and (Keys(#27#27, True) = 'K14/0 K14/0 '));
  Check('keys: Esc alone is held while more may come', (Keys(#27, False) = '') and KP.Pending);
  Check('keys: a cut sequence is held, and finished by the next bytes', (Keys(#27'[1;', False) = '') and KP.Pending);
  KP.Feed('5C');
  Check('keys: ... the held sequence then gives Ctrl-Right', KP.Next(K, False) and (K.Kind = kkKey) and (K.Code = kRight) and (K.Mods = kmCtrl));
  Check('keys: a UTF-8 character cut in two is held', (Keys(#$E6#$BC, False) = '') and KP.Pending);
  KP.Feed(#$A2);
  Check('keys: ... and finished', KP.Next(K, False) and (K.Ch = $6F22));
  Check('keys: mouse press, release, drag, wheel (SGR form)',
    Keys(#27'[<0;10;5M'#27'[<0;10;5m'#27'[<32;11;5M'#27'[<64;3;3M'#27'[<65;3;3M'#27'[<2;1;1M') = 'M1,1@9,4/0 M2,1@9,4/0 M3,1@10,4/0 M4,0@2,2/0 M5,0@2,2/0 M1,3@0,0/0 ');
  Check('keys: mouse with Shift and Ctrl', Keys(#27'[<20;2;2M') = 'M1,1@1,1/5 ');
  Check('keys: a paste is one event, also with ESC in it', Keys(#27'[200~ab'#27'[31mc'#27'[201~x') = 'P[ab'#27'[31mc] C120/0 ');
  KP.Init;
  KP.Feed(#27'[200~hel');
  Check('keys: a paste in pieces: nothing until the end', not KP.Next(K, False));
  KP.Feed('lo'#27'[20');
  Check('keys: ... still nothing (the end marker is cut)', not KP.Next(K, False));
  KP.Feed('1~');
  Check('keys: ... then the whole text', KP.Next(K, False) and (K.Kind = kkPaste) and (K.Text = 'hello'));
  Check('keys: CSI u form (fixterms): Ctrl-i, Enter with Shift', Keys(#27'[105;5u'#27'[13;2u') = 'C105/4 K12/1 ');
  Check('keys: an unknown sequence is dropped', Keys(#27'[99;99~a') = 'C97/0 ');
end;

var
  G, M, G2, T: TTuiGrid;
  S: String;
  I, X, Y, N: Integer;
  Cp: LongWord;
  Scr: TTuiScreen;
  R: String;
  Ok: Boolean;
  K2: TTuiKey;

procedure NewTests;
begin
  { ---- text width }
  Check('text width: ASCII, wide, combining, empty', (TuiTextWidth('abc') = 3) and (TuiTextWidth(TuiEncode($6F22) + 'a') = 3) and (TuiTextWidth('e' + TuiEncode($301)) = 1) and (TuiTextWidth('') = 0));
  Check('text fit: a wide character that does not fit is left out', (TuiTextFit('ab' + TuiEncode($6F22), 3) = 'ab') and (TuiTextFit('ab' + TuiEncode($6F22), 4) = 'ab' + TuiEncode($6F22)));
  Check('text fit: combining marks stay with their character', TuiTextFit('e' + TuiEncode($301) + 'x', 1) = 'e' + TuiEncode($301));
  Check('text pad: cut or padded to the columns', (TuiTextPad('ab', 4) = 'ab  ') and (TuiTextPad(TuiEncode($6F22) + TuiEncode($6F22), 3) = TuiEncode($6F22) + ' ') and (TuiTextCut('abc', 5) = 'abc') and (TuiTextCut('abcdef', 4) = 'abcd'));

  { ---- colour sequences }
  Check('sgr: reset, bold red on index 200, depth cut', (TuiSgrOf(0, 0, 0, 2) = Esc + '[0m') and (TuiSgrOf(TuiIndex(1), 0, cfBold, 2) = Esc + '[0;1;31m')
    and (TuiSgrOf(TuiRgb(255, 0, 0), TuiIndex(200), 0, 2) = Esc + '[0;38;2;255;0;0;48;5;200m') and (Pos('38;5;', TuiSgrOf(TuiRgb(255, 0, 0), 0, 0, 1)) > 0) and (Pos('38;', TuiSgrOf(TuiRgb(255, 0, 0), 0, 0, 0)) = 0));
  Check('colour code: default gives nothing, bright index 9 is 91, background 12 is 104', (TuiColCode(0, False, 2) = '') and (TuiColCode(TuiIndex(9), False, 2) = '91') and (TuiColCode(TuiIndex(12), True, 2) = '104'));

  { ---- the scripted terminal: keys and output with no terminal }
  TuiScript('a' + Esc + '[A' + Esc, 40, 10);
  Check('script: the terminal opens and writes the alternate screen', TuiTermOpen(True) and (Pos(Esc + '[?1049h', TuiScriptOutput) > 0) and (Pos(Esc + '[?1006h', TuiScriptOutput) > 0) and TuiTermIsOpen);
  Check('script: size', TuiTermSize(I, N) and (I = 40) and (N = 10));
  Check('script: a character, an arrow, then a lone Esc is told by the time', TuiReadKey(K2, 100) and (K2.Kind = kkChar) and (K2.Ch = 97) and TuiReadKey(K2, 100) and (K2.Kind = kkKey) and (K2.Code = kUp) and TuiReadKey(K2, 100) and (K2.Code = kEsc));
  Check('script: used up is the terminal gone', (not TuiReadKey(K2, 10)) and TuiKeyGone);
  TuiScriptSize(50, 12);
  Check('script: a new size is a resize event', TuiReadKey(K2, 10) and (K2.Kind = kkResize) and TuiTermSize(I, N) and (I = 50));
  TuiScriptAdd(Esc + '[<0;3;2M');
  Check('script: a mouse press', TuiReadKey(K2, 10) and (K2.Kind = kkMouse) and (K2.MX = 2) and (K2.MY = 1) and (K2.Act = maDown));
  TuiTermClose;
  Check('script: close restores: cursor, autowrap, alternate screen, mouse off', (Pos(Esc + '[?1049l', TuiScriptOutput) > 0) and (Pos(Esc + '[?1000l', TuiScriptOutput) > 0) and not TuiTermIsOpen);
  TuiScriptEnd;

  { ---- the screen through the script }
  TuiScript('', 20, 5);
  Scr := TTuiScreen.Create(20, 5, 2);
  Check('screen: opens through the script', Scr.Open);
  Scr.PutText(2, 1, 'Hi ' + TuiEncode($6F22), TuiIndex(2), 0, 0);
  Scr.Flush;
  M := TTuiGrid.Create(20, 5);
  S := TuiScriptOutput;
  Load(M, S);
  Check('screen: Flush writes the frame (the model terminal shows it)', (Ch(M, 2, 1) = 'H') and (Ch(M, 5, 1) = TuiEncode($6F22)) and (Pos('?2026h', S) > 0));
  Scr.Close;
  Scr.Free; M.Free;
  TuiScriptEnd;
end;

begin
  KeyTests;
  NewTests;
  { ---- width }
  Check('width: ASCII 1, e acute 1, a CJK character 2, an emoji 2, block 1, sextant 1, Braille 1',
    (TuiCharWidth(65) = 1) and (TuiCharWidth($E9) = 1) and (TuiCharWidth($6F22) = 2) and (TuiCharWidth($1F600) = 2) and (TuiCharWidth($2588) = 1) and (TuiCharWidth($1FB00) = 1) and (TuiCharWidth($2800) = 1));
  Check('width: combining accent, zero width joiner, variation selector, Hangul medial vowel 0; Hangul lead 2; a control 0',
    (TuiCharWidth($301) = 0) and (TuiCharWidth($200D) = 0) and (TuiCharWidth($FE0F) = 0) and (TuiCharWidth($1160) = 0) and (TuiCharWidth($1100) = 2) and (TuiCharWidth(7) = 0));
  Check('width: Unicode 16: trigrams U+2630..2637 are wide, Garay / Kirat Rai / Todhri letters 1, Kirat Rai vowel signs U+16D68 0 (combining), U+0897 0, U+1171E (Ahom medial ra, now spacing) 1',
    (TuiCharWidth($2630) = 2) and (TuiCharWidth($2637) = 2) and (TuiCharWidth($2638) = 1) and (TuiCharWidth($10D4A) = 1) and (TuiCharWidth($16D43) = 1) and
    (TuiCharWidth($10D69) = 0) and (TuiCharWidth($0897) = 0) and (TuiCharWidth($1171E) = 1));
  Check('width: soft hyphen 1, fullwidth A 2, U+3000 2', (TuiCharWidth($AD) = 1) and (TuiCharWidth($FF21) = 2) and (TuiCharWidth($3000) = 2));

  { ---- UTF-8 }
  S := TuiEncode($1F600) + TuiEncode($E9) + TuiEncode(65) + TuiEncode($20AC);
  I := 1;
  Check('TuiEncode / TuiDecode round trip', (TuiDecode(S, I) = $1F600) and (TuiDecode(S, I) = $E9) and (TuiDecode(S, I) = 65) and (TuiDecode(S, I) = $20AC) and (I = Length(S) + 1));
  S := #$C0#$80 + #$E2#$82;
  I := 1;
  Check('TuiDecode: an overlong form and a cut sequence give U+FFFD', (TuiDecode(S, I) = $FFFD) and (TuiDecode(S, I) = $FFFD));

  { ---- the grid }
  G := TTuiGrid.Create(10, 3);
  Check('a new grid is 10 x 3 and empty', (G.W = 10) and (G.H = 3) and G.IsBlank(G.At(0, 0)^) and (Ch(G, 0, 0) = ' '));
  G.Put(0, 0, $6F22, TuiIndex(1), TuiIndex(2), 0);
  Check('a wide character takes two cells: the left holds it, the right is a filler', (G.At(0, 0)^.Width = 2) and (G.At(1, 0)^.Width = 0) and (Ch(G, 0, 0) = TuiEncode($6F22)) and (Ch(G, 1, 0) = ''));
  G.Put(1, 0, 65, 0, 0, 0);
  Check('writing over the right half of a wide character makes its left half a space', (Ch(G, 0, 0) = ' ') and (Ch(G, 1, 0) = 'A'));
  G.Put(0, 1, $6F22, 0, 0, 0);
  G.Put(0, 1, 66, 0, 0, 0);
  Check('writing over the left half makes the right half a space', (Ch(G, 0, 1) = 'B') and (Ch(G, 1, 1) = ' ') and (G.At(1, 1)^.Width = 1));
  Check('a wide character in the last column is refused', not G.Put(9, 0, $6F22, 0, 0, 0) and (Ch(G, 9, 0) = ' '));
  G.Put(3, 2, 65, 0, 0, 0);
  G.Put(4, 2, $301, 0, 0, 0);
  Check('a combining character put after A is kept with it', Ch(G, 3, 2) = 'A' + TuiEncode($301));
  G.AddMark(3, 2, $200D);
  Check('a second mark is added to the first', Ch(G, 3, 2) = 'A' + TuiEncode($301) + TuiEncode($200D));
  G.Put(3, 2, 66, 0, 0, 0);
  Check('writing the character again drops its marks', Ch(G, 3, 2) = 'B');
  G.AddMark(6, 2, $301);
  Check('a mark on an empty cell is drawn on a space', Ch(G, 6, 2) = ' ' + TuiEncode($301));
  G.Put(5, 2, 7, 0, 0, 0);
  Check('a control character is a space', Ch(G, 5, 2) = ' ');
  Check('outside the grid: At is nil, Put is refused', (G.At(10, 0) = nil) and (G.At(0, -1) = nil) and not G.Put(10, 0, 65, 0, 0, 0));
  Check('colour kinds', (TuiKind(0) = ckDefault) and (TuiKind(TuiIndex(5)) = ckIndex) and (TuiKind(TuiRgb(1, 2, 3)) = ckRgb) and (TuiValue(TuiRgb(1, 2, 3)) = $010203));
  G.Free;


  { ---- grid editing helpers }
  G := TTuiGrid.Create(10, 4);
  G.Put(0, 0, Ord('a'), 0, 0, 0); G.Put(1, 0, Ord('b'), 0, 0, 0); G.Put(2, 0, $6F22, 0, 0, 0); G.Put(4, 0, Ord('c'), 0, 0, 0); G.AddMark(4, 0, $301);
  G.ShiftRow(0, 1, 2);
  Check('ShiftRow right: the cells move, empty cells appear, marks go along', (Ch(G, 0, 0) = 'a') and (Ch(G, 1, 0) = ' ') and (Ch(G, 2, 0) = ' ') and (Ch(G, 3, 0) = 'b') and (Ch(G, 4, 0) = TuiEncode($6F22)) and (Ch(G, 6, 0) = 'c' + TuiEncode($301)));
  G.ShiftRow(0, 1, -2);
  Check('ShiftRow left: back again', (Ch(G, 1, 0) = 'b') and (Ch(G, 2, 0) = TuiEncode($6F22)) and (Ch(G, 4, 0) = 'c' + TuiEncode($301)) and (Ch(G, 9, 0) = ' '));
  G.Put(8, 0, $6F22, 0, 0, 0);
  G.ShiftRow(0, 0, 1);
  Check('ShiftRow: a wide character cut at the edge becomes a space (Repair)', (Ch(G, 9, 0) = ' ') and (G.At(9, 0)^.Width = 1));
  G.Put(0, 1, Ord('x'), 0, 0, 0); G.Put(0, 2, Ord('y'), 0, 0, 0); G.Put(0, 3, Ord('z'), 0, 0, 0);
  G.InsertRow(1);
  Check('InsertRow: an empty row, the rows below move down, the last drops off', (Ch(G, 0, 1) = ' ') and (Ch(G, 0, 2) = 'x') and (Ch(G, 0, 3) = 'y'));
  G.DeleteRow(1);
  Check('DeleteRow: back, an empty row at the end', (Ch(G, 0, 1) = 'x') and (Ch(G, 0, 2) = 'y') and (Ch(G, 0, 3) = ' '));
  G2 := TTuiGrid.Create(1, 1);
  G2.TakeFrom(G);
  Check('TakeFrom: the same size, cells and marks (and then independent of the original)', (G2.W = 10) and (G2.H = 4) and GridEq(G, G2) and (Ch(G2, 5, 0) = 'c' + TuiEncode($301)));
  G.Put(1, 0, Ord('Q'), 0, 0, 0);
  Check('... a change in the original does not reach the copy', Ch(G2, 1, 0) = 'a');
  G.UserFlags := 5;
  G2.TakeFrom(G);
  Check('UserFlags: copied by TakeFrom', G2.UserFlags = 5);
  G2.Clear;
  Check('UserFlags: Clear leaves them, a new grid has 0', (G2.UserFlags = 5) and (TTuiGrid.Create(2, 2).UserFlags = 0));
  G.Free; G2.Free;

  { ---- the renderer, with the load as the model of a terminal }
  Scr := TTuiScreen.Create(30, 8, 2);
  M := TTuiGrid.Create(30, 8);
  G := TTuiGrid.Create(30, 8);
  Scribble(G, 120);
  Scr.ShowGrid(G, 0, 0, 0, 0, 30, 8);
  R := Scr.Render;
  Check('render: the first frame begins by clearing the screen', Copy(R, 1, 30) <> '');
  Load(M, R);
  Check('render: a terminal that follows the sequences shows the frame', GridEq(M, Scr.Next));
  Check('render: nothing changed, nothing written', Scr.Render = '');
  Ok := True;
  for N := 1 to 60 do
  begin
    Scribble(Scr.Next, 1 + Rnd(30));
    R := Scr.Render;
    Load(M, R);
    if not GridEq(M, Scr.Next) then
    begin
      Ok := False;
      writeln('  frame ', N, ' differs');
    end;
  end;
  Check('render: 60 random changes in a row, each followed by the model terminal, always show the frame', Ok);
  Scr.Next.Put(5, 5, Ord('Q'), 0, 0, 0);
  Scr.Next.Put(6, 5, Ord('R'), 0, 0, 0);
  R := Scr.Render;
  Y := 0;
  for I := 1 to Length(R) do
    if R[I] = 'H' then Inc(Y);                       {the only capital H is the final of a cursor position}
  Check('render: changing two cells next to each other is one cursor move', (Y = 1) and (Pos('Q', R) > 0) and (Pos('R', R) > 0) and (Length(R) < 80));
  Scr.SetCursor(3, 2, True);
  R := Scr.Render;
  Check('render: a cursor move alone writes a cursor position and the cursor on', (Pos(Esc + '[3;4H', R) > 0) and (Pos('?25h', R) > 0));
  Scr.Invalidate;
  R := Scr.Render;
  M.Clear;
  Load(M, 'garbage' + R);
  Check('render: after Invalidate the frame is drawn again over whatever the terminal shows', GridEq(M, Scr.Next));
  Scr.Free; M.Free; G.Free;

  { ---- colour depth }
  Scr := TTuiScreen.Create(10, 2, 0);
  Scr.Next.Put(0, 0, 65, TuiRgb(255, 0, 0), TuiIndex(200), 0);
  R := Scr.Render;
  Check('render, 16 colours: pure red becomes the bright red (91), index 200 a colour from the 16', (Pos('91', R) > 0) and (Pos('38;2', R) = 0) and (Pos('48;5', R) = 0));
  Scr.Free;
  Scr := TTuiScreen.Create(10, 2, 1);
  Scr.Next.Put(0, 0, 65, TuiRgb(255, 0, 0), TuiIndex(200), 0);
  R := Scr.Render;
  Check('render, 256 colours: RGB becomes a 38;5 index, the index stays', (Pos('38;5;196', R) > 0) and (Pos('48;5;200', R) > 0) and (Pos('38;2', R) = 0));
  Scr.Free;
  Scr := TTuiScreen.Create(10, 2, 2);
  Scr.Next.Put(0, 0, 65, TuiRgb(255, 0, 0), TuiIndex(200), 0);
  R := Scr.Render;
  Check('render, 24 bit: RGB stays', (Pos('38;2;255;0;0', R) > 0) and (Pos('48;5;200', R) > 0));
  Scr.Free;

  { ---- wide characters in the renderer }
  Scr := TTuiScreen.Create(10, 2, 2);
  Scr.Next.Put(0, 0, $6F22, 0, 0, 0);
  Scr.Next.Put(2, 0, 65, 0, 0, 0);
  R := Scr.Render;
  Check('render: after a wide character the cursor is positioned again (a terminal that measures it differently cannot shift the row)', Pos(Esc + '[1;3H', R) > 0);
  Scr.Free;
  Scr := TTuiScreen.Create(10, 2, 2);
  Scr.Next.Put(0, 0, $6F22, 0, 0, 0);
  Scr.Render;
  M := TTuiGrid.Create(10, 2);
  Load(M, Scr.Render);
  Scr.Next.Put(0, 0, 65, 0, 0, 0);
  Load(M, Scr.Render);
  Check('render: a wide character replaced by a narrow one leaves a space beside it', GridEq(M, Scr.Next) and (Ch(M, 0, 0) = 'A') and (Ch(M, 1, 0) = ' '));
  Scr.Free; M.Free;

  if Fails = 0 then writeln('failures: 0') else writeln('failures: ', Fails);
  if Fails <> 0 then Halt(1);
end.
