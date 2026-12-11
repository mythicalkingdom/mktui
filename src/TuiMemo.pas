{ SPDX-License-Identifier: GPL-3.0-or-later }
Unit TuiMemo;   {a multi-line text editor engine: lines of bytes (CP437 for BBS text), cursor, selection, undo, word wrap, quoting, search (no screen: the program draws it)}

{$I Tui.Def}

{
     The engine of a multi-line editor (the message editor of MKRead draws and drives it).  The text is a list of lines of bytes (the text of the message bases is CP437,
     the screen converts); a file is read and written with CR LF line ends.  Columns count bytes: a line holds no tabs (they are expanded when a file is loaded and Tab inserts spaces).
     Row and Col are 0 based; the cursor can stand just after the last character of a line.
}

Interface

Type
  TMemoSnap = Record
    Lines: Array Of AnsiString;
    Row, Col: Integer;
    End;

  TTuiMemo = Class
    Lines: Array Of AnsiString;           {at least one line}
    Row, Col: Integer;                    {the cursor}
    AnchorRow, AnchorCol: Integer;        {where the selection began}
    HasSel: Boolean;
    Overwrite: Boolean;
    Modified: Boolean;
    RightMargin: Integer;                 {Wrap breaks a line that is longer than this at the last space}
    MaxLine: Integer;                     {a word longer than a line is broken at this column}
    LastFind: AnsiString;
    Constructor Create;
    Function  Load(Const FN: String): Boolean;
    Function  Save(Const FN: String): Boolean;
    Function  LineCount: Integer;
    Procedure Clear;
    { moving; Extend: the selection grows (else it is dropped) }
    Procedure MoveTo(ARow, ACol: Integer; Extend: Boolean);
    Procedure Left(Extend: Boolean);
    Procedure Right(Extend: Boolean);
    Procedure Up(Extend: Boolean);
    Procedure Down(Extend: Boolean);
    Procedure LineStart(Extend: Boolean);
    Procedure LineEnd(Extend: Boolean);
    Procedure WordLeft(Extend: Boolean);
    Procedure WordRight(Extend: Boolean);
    Procedure DocStart(Extend: Boolean);
    Procedure DocEnd(Extend: Boolean);
    { editing (each is one step of Undo; typing in a row is one) }
    Procedure InsertChar(Ch: Char);
    Procedure InsertText(Const S: AnsiString);   {CR, LF or CR LF make a new line}
    Procedure NewLine;
    Procedure Backspace;
    Procedure DeleteChar;
    Procedure DeleteLine;
    Procedure DeleteWord;
    Procedure Tab;
    Function  Wrap: Boolean;              {after a typed character: the line is broken at the margin when it is too long; True when it was}
    Procedure QuoteLines(Const Q: AnsiString);   {the selection or the line starts with Q}
    Procedure UnquoteLines;               {a prefix of a few characters ending in '>' (and a blank) is taken off}
    { selection, clipboard }
    Procedure SelectNone;
    Function  SelectedText: AnsiString;
    Function  SelStartPos(Var R, C: Integer): Boolean;   {the first position of the selection (False: none)}
    Function  InSelection(R, C: Integer): Boolean;
    Procedure CopySel;
    Procedure Cut;
    Procedure Paste;
    Procedure DeleteSelection;
    { search }
    Function  Find(Const S: AnsiString): Boolean;       {from the cursor on, not case sensitive; the match is selected}
    Function  ReplaceAll(Const S, T: AnsiString): Integer;
    { undo }
    Procedure Undo;
    Procedure Mark;                       {the state now is what Undo goes back to (called before an edit)}
    Private
    Undos: Array Of TMemoSnap;
    Typing: Boolean;
    Procedure Snap(Var S: TMemoSnap);
    Procedure Restore(Const S: TMemoSnap);
    Procedure Extend_(Extend: Boolean);
    Procedure InsertLineAt(Index: Integer; Const S: AnsiString);
    Procedure DeleteLineAt(Index: Integer);
    End;

Var
  TuiMemoClip: AnsiString;                   {the clipboard (shared by all editors)}

Implementation

Uses SysUtils, MKFile;

Constructor TTuiMemo.Create;
  Begin
  Inherited Create;
  RightMargin := 72;
  MaxLine := 79;
  Clear;
  End;


Procedure TTuiMemo.Clear;
  Begin
  SetLength(Lines, 1);
  Lines[0] := '';
  Row := 0;
  Col := 0;
  HasSel := False;
  Modified := False;
  Overwrite := False;
  Typing := False;
  SetLength(Undos, 0);
  End;


Function TTuiMemo.LineCount: Integer;
  Begin
  LineCount := Length(Lines);
  End;


Procedure TTuiMemo.InsertLineAt(Index: Integer; Const S: AnsiString);
  Var
    I: Integer;
  Begin
  SetLength(Lines, Length(Lines) + 1);
  For I := High(Lines) Downto Index + 1 Do
    Lines[I] := Lines[I - 1];
  Lines[Index] := S;
  End;


Procedure TTuiMemo.DeleteLineAt(Index: Integer);
  Var
    I: Integer;
  Begin
  For I := Index To High(Lines) - 1 Do
    Lines[I] := Lines[I + 1];
  SetLength(Lines, Length(Lines) - 1);
  If Length(Lines) = 0 Then
    Begin
    SetLength(Lines, 1);
    Lines[0] := '';
    End;
  End;


Function Expand(Const S: AnsiString): AnsiString;
  {tabs to blanks (columns of 8)}
  Var
    I: Integer;
  Begin
  Expand := '';
  For I := 1 To Length(S) Do
    If S[I] = #9 Then
      Begin
      Expand := Expand + ' ';
      While Length(Expand) Mod 8 <> 0 Do
        Expand := Expand + ' ';
      End
    Else
      Expand := Expand + S[I];
  End;


Function TTuiMemo.Load(Const FN: String): Boolean;
  Var
    F: File;
    Buf: Array[0..4095] Of Byte;
    N, I: LongInt;
    Cur: AnsiString;
    Prev: Char;
    Cnt: Integer;
  Begin
  Load := False;
  Clear;
  mfAssign(F, FN);
  mfReset(F, 1);
  If IOResult <> 0 Then
    Exit;
  Cur := '';
  Cnt := 0;
  Prev := #0;
  SetLength(Lines, 0);
  Repeat
    BlockRead(F, Buf, SizeOf(Buf), N);
    If IOResult <> 0 Then
      Break;
    For I := 0 To N - 1 Do
      Begin
      If Buf[I] = 26 Then
        Continue;
      If (Buf[I] = 10) And (Prev = #13) Then
        Begin
        Prev := #10;
        Continue;
        End;
      If (Buf[I] = 13) Or (Buf[I] = 10) Then
        Begin
        SetLength(Lines, Cnt + 1);
        Lines[Cnt] := Expand(Cur);
        Inc(Cnt);
        Cur := '';
        End
      Else
        Cur := Cur + Chr(Buf[I]);
      Prev := Chr(Buf[I]);
      End;
  Until N = 0;
  Close(F);
  If IOResult <> 0 Then;
  SetLength(Lines, Cnt + 1);
  Lines[Cnt] := Expand(Cur);
  Modified := False;
  Load := True;
  End;


Function TTuiMemo.Save(Const FN: String): Boolean;
  Var
    F: File;
    I, Last: Integer;
    S: AnsiString;
  Begin
  Save := False;
  Last := High(Lines);
  If (Last >= 0) And (Lines[Last] = '') Then
    Dec(Last);                           {the last line break ends the file}
  mfAssign(F, FN);
  mfRewrite(F, 1);
  If IOResult <> 0 Then
    Exit;
  For I := 0 To Last Do
    Begin
    S := Lines[I] + #13#10;
    BlockWrite(F, S[1], Length(S));
    End;
  Close(F);
  Save := IOResult = 0;
  If Result Then
    Modified := False;
  End;


{------------------------------------------------ undo}

Procedure TTuiMemo.Snap(Var S: TMemoSnap);
  Begin
  S.Lines := System.Copy(Lines);
  S.Row := Row;
  S.Col := Col;
  End;


Procedure TTuiMemo.Restore(Const S: TMemoSnap);
  Begin
  Lines := System.Copy(S.Lines);
  Row := S.Row;
  Col := S.Col;
  HasSel := False;
  End;


Procedure TTuiMemo.Mark;
  Var
    N: Integer;
  Begin
  N := Length(Undos);
  If N >= 100 Then
    Begin
    Undos := System.Copy(Undos, 1, N - 1);
    N := Length(Undos);
    End;
  SetLength(Undos, N + 1);
  Snap(Undos[N]);
  Modified := True;
  Typing := False;
  End;


Procedure TTuiMemo.Undo;
  Var
    N: Integer;
  Begin
  N := Length(Undos);
  If N = 0 Then
    Exit;
  Restore(Undos[N - 1]);
  SetLength(Undos, N - 1);
  Typing := False;
  Modified := True;
  End;


{------------------------------------------------ moving}

Procedure TTuiMemo.Extend_(Extend: Boolean);
  {call before the cursor moves}
  Begin
  Typing := False;
  If Extend Then
    Begin
    If Not HasSel Then
      Begin
      AnchorRow := Row;
      AnchorCol := Col;
      HasSel := True;
      End;
    End
  Else
    HasSel := False;
  End;


Procedure TTuiMemo.MoveTo(ARow, ACol: Integer; Extend: Boolean);
  Begin
  Extend_(Extend);
  If ARow < 0 Then ARow := 0;
  If ARow > High(Lines) Then ARow := High(Lines);
  If ACol < 0 Then ACol := 0;
  If ACol > Length(Lines[ARow]) Then ACol := Length(Lines[ARow]);
  Row := ARow;
  Col := ACol;
  If HasSel And (AnchorRow = Row) And (AnchorCol = Col) Then
    HasSel := False;
  End;


Procedure TTuiMemo.Left(Extend: Boolean);
  Begin
  If Col > 0 Then
    MoveTo(Row, Col - 1, Extend)
  Else If Row > 0 Then
    MoveTo(Row - 1, Length(Lines[Row - 1]), Extend)
  Else
    MoveTo(Row, Col, Extend);
  End;


Procedure TTuiMemo.Right(Extend: Boolean);
  Begin
  If Col < Length(Lines[Row]) Then
    MoveTo(Row, Col + 1, Extend)
  Else If Row < High(Lines) Then
    MoveTo(Row + 1, 0, Extend)
  Else
    MoveTo(Row, Col, Extend);
  End;


Procedure TTuiMemo.Up(Extend: Boolean);
  Begin
  MoveTo(Row - 1, Col, Extend);
  End;


Procedure TTuiMemo.Down(Extend: Boolean);
  Begin
  MoveTo(Row + 1, Col, Extend);
  End;


Procedure TTuiMemo.LineStart(Extend: Boolean);
  Begin
  MoveTo(Row, 0, Extend);
  End;


Procedure TTuiMemo.LineEnd(Extend: Boolean);
  Begin
  MoveTo(Row, Length(Lines[Row]), Extend);
  End;


Procedure TTuiMemo.WordLeft(Extend: Boolean);
  Var
    R, C: Integer;
  Begin
  R := Row;
  C := Col;
  If C = 0 Then
    Begin
    If R > 0 Then
      Begin
      Dec(R);
      C := Length(Lines[R]);
      End;
    End
  Else
    Begin
    While (C > 0) And (Lines[R][C] = ' ') Do
      Dec(C);
    While (C > 0) And (Lines[R][C] <> ' ') Do
      Dec(C);
    End;
  MoveTo(R, C, Extend);
  End;


Procedure TTuiMemo.WordRight(Extend: Boolean);
  Var
    R, C, L: Integer;
  Begin
  R := Row;
  C := Col;
  L := Length(Lines[R]);
  If C >= L Then
    Begin
    If R < High(Lines) Then
      Begin
      Inc(R);
      C := 0;
      End;
    End
  Else
    Begin
    While (C < L) And (Lines[R][C + 1] <> ' ') Do
      Inc(C);
    While (C < L) And (Lines[R][C + 1] = ' ') Do
      Inc(C);
    End;
  MoveTo(R, C, Extend);
  End;


Procedure TTuiMemo.DocStart(Extend: Boolean);
  Begin
  MoveTo(0, 0, Extend);
  End;


Procedure TTuiMemo.DocEnd(Extend: Boolean);
  Begin
  MoveTo(High(Lines), Length(Lines[High(Lines)]), Extend);
  End;


{------------------------------------------------ selection}

Procedure TTuiMemo.SelectNone;
  Begin
  HasSel := False;
  End;


Function TTuiMemo.SelStartPos(Var R, C: Integer): Boolean;
  Begin
  SelStartPos := HasSel;
  If Not HasSel Then
    Exit;
  If (AnchorRow < Row) Or ((AnchorRow = Row) And (AnchorCol < Col)) Then
    Begin
    R := AnchorRow;
    C := AnchorCol;
    End
  Else
    Begin
    R := Row;
    C := Col;
    End;
  End;


Function TTuiMemo.InSelection(R, C: Integer): Boolean;
  Var
    R1, C1, R2, C2: Integer;
  Begin
  InSelection := False;
  If Not HasSel Then
    Exit;
  SelStartPos(R1, C1);
  If (R1 = AnchorRow) And (C1 = AnchorCol) Then
    Begin
    R2 := Row;
    C2 := Col;
    End
  Else
    Begin
    R2 := AnchorRow;
    C2 := AnchorCol;
    End;
  InSelection := ((R > R1) Or ((R = R1) And (C >= C1))) And ((R < R2) Or ((R = R2) And (C < C2)));
  End;


Function TTuiMemo.SelectedText: AnsiString;
  Var
    R1, C1, R2, C2, I: Integer;
  Begin
  SelectedText := '';
  If Not SelStartPos(R1, C1) Then
    Exit;
  If (R1 = AnchorRow) And (C1 = AnchorCol) Then
    Begin
    R2 := Row;
    C2 := Col;
    End
  Else
    Begin
    R2 := AnchorRow;
    C2 := AnchorCol;
    End;
  If R1 = R2 Then
    SelectedText := System.Copy(Lines[R1], C1 + 1, C2 - C1)
  Else
    Begin
    SelectedText := System.Copy(Lines[R1], C1 + 1, MaxInt);
    For I := R1 + 1 To R2 - 1 Do
      SelectedText := SelectedText + #13#10 + Lines[I];
    SelectedText := SelectedText + #13#10 + System.Copy(Lines[R2], 1, C2);
    End;
  End;


Procedure TTuiMemo.DeleteSelection;
  Var
    R1, C1, R2, C2, I, N: Integer;
    Tail: AnsiString;
  Begin
  If Not SelStartPos(R1, C1) Then
    Exit;
  If (R1 = AnchorRow) And (C1 = AnchorCol) Then
    Begin
    R2 := Row;
    C2 := Col;
    End
  Else
    Begin
    R2 := AnchorRow;
    C2 := AnchorCol;
    End;
  Tail := System.Copy(Lines[R2], C2 + 1, MaxInt);
  Lines[R1] := System.Copy(Lines[R1], 1, C1) + Tail;
  N := R2 - R1;
  If N > 0 Then
    Begin
    For I := R2 + 1 To High(Lines) Do
      Lines[I - N] := Lines[I];
    SetLength(Lines, Length(Lines) - N);
    End;
  Row := R1;
  Col := C1;
  HasSel := False;
  End;


Procedure TTuiMemo.CopySel;
  Begin
  If HasSel Then
    TuiMemoClip := SelectedText;
  End;


Procedure TTuiMemo.Cut;
  Begin
  If Not HasSel Then
    Exit;
  TuiMemoClip := SelectedText;
  Mark;
  DeleteSelection;
  End;


Procedure TTuiMemo.Paste;
  Begin
  If TuiMemoClip = '' Then
    Exit;
  Mark;
  If HasSel Then
    DeleteSelection;
  InsertText(TuiMemoClip);
  End;


{------------------------------------------------ editing}

Procedure TTuiMemo.InsertChar(Ch: Char);
  Begin
  If HasSel Then
    Begin
    Mark;
    DeleteSelection;
    End
  Else If Not Typing Then
    Mark;
  Typing := True;
  If Overwrite And (Col < Length(Lines[Row])) Then
    Lines[Row][Col + 1] := Ch
  Else
    Insert(Ch, Lines[Row], Col + 1);
  Inc(Col);
  Modified := True;
  End;


Procedure TTuiMemo.InsertText(Const S: AnsiString);
  {inside an edit: no Mark here}
  Var
    I: Integer;
    Tail: AnsiString;
  Begin
  I := 1;
  While I <= Length(S) Do
    Begin
    If (S[I] = #13) Or (S[I] = #10) Then
      Begin
      If (S[I] = #13) And (I < Length(S)) And (S[I + 1] = #10) Then
        Inc(I);
      Tail := System.Copy(Lines[Row], Col + 1, MaxInt);
      Lines[Row] := System.Copy(Lines[Row], 1, Col);
      InsertLineAt(Row + 1, Tail);
      Inc(Row);
      Col := 0;
      End
    Else If S[I] >= ' ' Then
      Begin
      Insert(S[I], Lines[Row], Col + 1);
      Inc(Col);
      End;
    Inc(I);
    End;
  Modified := True;
  End;


Procedure TTuiMemo.NewLine;
  Begin
  Mark;
  If HasSel Then
    DeleteSelection;
  InsertText(#13#10);
  End;


Procedure TTuiMemo.Backspace;
  Begin
  If HasSel Then
    Begin
    Mark;
    DeleteSelection;
    Exit;
    End;
  If (Col = 0) And (Row = 0) Then
    Exit;
  Mark;
  If Col > 0 Then
    Begin
    Delete(Lines[Row], Col, 1);
    Dec(Col);
    End
  Else
    Begin
    Col := Length(Lines[Row - 1]);
    Lines[Row - 1] := Lines[Row - 1] + Lines[Row];
    DeleteLineAt(Row);
    Dec(Row);
    End;
  End;


Procedure TTuiMemo.DeleteChar;
  Begin
  If HasSel Then
    Begin
    Mark;
    DeleteSelection;
    Exit;
    End;
  If (Col >= Length(Lines[Row])) And (Row >= High(Lines)) Then
    Exit;
  Mark;
  If Col < Length(Lines[Row]) Then
    Delete(Lines[Row], Col + 1, 1)
  Else
    Begin
    Lines[Row] := Lines[Row] + Lines[Row + 1];
    DeleteLineAt(Row + 1);
    End;
  End;


Procedure TTuiMemo.DeleteLine;
  Begin
  Mark;
  HasSel := False;
  DeleteLineAt(Row);
  If Row > High(Lines) Then
    Row := High(Lines);
  Col := 0;
  End;


Procedure TTuiMemo.DeleteWord;
  Var
    L, E: Integer;
  Begin
  If HasSel Then
    Begin
    Mark;
    DeleteSelection;
    Exit;
    End;
  L := Length(Lines[Row]);
  If Col >= L Then
    Begin
    DeleteChar;
    Exit;
    End;
  Mark;
  E := Col;
  While (E < L) And (Lines[Row][E + 1] <> ' ') Do
    Inc(E);
  While (E < L) And (Lines[Row][E + 1] = ' ') Do
    Inc(E);
  Delete(Lines[Row], Col + 1, E - Col);
  End;


Procedure TTuiMemo.Tab;
  Var
    N: Integer;
  Begin
  N := 8 - (Col Mod 8);
  While N > 0 Do
    Begin
    InsertChar(' ');
    Dec(N);
    End;
  End;


Function TTuiMemo.Wrap: Boolean;
  Var
    Sp, P: Integer;
    Tail: AnsiString;
  Begin
  Wrap := False;
  If Col <= RightMargin Then
    Exit;
  Sp := 0;
  P := Col;
  While P > 1 Do
    Begin
    Dec(P);
    If (Lines[Row][P] = ' ') And (P - 1 <= RightMargin) Then
      Begin
      Sp := P;
      Break;
      End;
    End;
  If Sp > 0 Then
    Begin                                {the blank becomes the line break}
    Tail := System.Copy(Lines[Row], Sp + 1, MaxInt);
    Lines[Row] := System.Copy(Lines[Row], 1, Sp - 1);
    InsertLineAt(Row + 1, Tail);
    Col := Col - Sp;
    Inc(Row);
    Wrap := True;
    End
  Else If Col >= MaxLine Then
    Begin                                {a word longer than a line: broken before the last character}
    Tail := System.Copy(Lines[Row], Col, MaxInt);
    Lines[Row] := System.Copy(Lines[Row], 1, Col - 1);
    InsertLineAt(Row + 1, Tail);
    Col := 1;
    Inc(Row);
    Wrap := True;
    End;
  End;


Procedure TTuiMemo.QuoteLines(Const Q: AnsiString);
  Var
    R1, R2, C1, I: Integer;
  Begin
  Mark;
  If HasSel Then
    Begin
    SelStartPos(R1, C1);
    If (R1 = AnchorRow) And (C1 = AnchorCol) Then R2 := Row Else R2 := AnchorRow;
    If (R2 > R1) And (((R2 = Row) And (Col = 0)) Or ((R2 = AnchorRow) And (AnchorCol = 0) And (R2 <> Row))) Then
      Dec(R2);                           {a selection that ends at the start of a line does not take that line}
    End
  Else
    Begin
    R1 := Row;
    R2 := Row;
    End;
  For I := R1 To R2 Do
    Lines[I] := Q + Lines[I];
  If (Row >= R1) And (Row <= R2) Then
    Inc(Col, Length(Q));
  HasSel := False;
  End;


Procedure TTuiMemo.UnquoteLines;
  Var
    R1, R2, C1, I, Q, Gap: Integer;
  Begin
  Mark;
  If HasSel Then
    Begin
    SelStartPos(R1, C1);
    If (R1 = AnchorRow) And (C1 = AnchorCol) Then R2 := Row Else R2 := AnchorRow;
    End
  Else
    Begin
    R1 := Row;
    R2 := Row;
    End;
  For I := R1 To R2 Do
    Begin
    Q := 1;
    While (Q <= 8) And (Q <= Length(Lines[I])) And (Lines[I][Q] <> '>') Do
      Inc(Q);
    If (Q <= Length(Lines[I])) And (Q <= 8) And (Lines[I][Q] = '>') Then
      Begin
      Gap := Q;
      If (Q < Length(Lines[I])) And (Lines[I][Q + 1] = ' ') Then
        Inc(Gap);
      Delete(Lines[I], 1, Gap);
      If I = Row Then
        Begin
        Dec(Col, Gap);
        If Col < 0 Then Col := 0;
        End;
      End;
    End;
  HasSel := False;
  End;


{------------------------------------------------ search}

Function TTuiMemo.Find(Const S: AnsiString): Boolean;
  Var
    R, P, StartCol: Integer;
    U, L: AnsiString;
  Begin
  Find := False;
  If S = '' Then
    Exit;
  LastFind := S;
  U := UpperCase(S);
  R := Row;
  StartCol := Col;
  If HasSel Then
    Begin
    SelStartPos(R, StartCol);
    Inc(StartCol);
    If StartCol > Length(Lines[R]) Then
      Begin
      StartCol := 0;
      Inc(R);
      End;
    End;
  While R <= High(Lines) Do
    Begin
    L := UpperCase(Lines[R]);
    P := Pos(U, System.Copy(L, StartCol + 1, MaxInt));
    If P > 0 Then
      Begin
      P := P + StartCol;
      AnchorRow := R;
      AnchorCol := P - 1;
      Row := R;
      Col := P - 1 + Length(S);
      HasSel := True;
      Typing := False;
      Find := True;
      Exit;
      End;
    StartCol := 0;
    Inc(R);
    End;
  End;


Function TTuiMemo.ReplaceAll(Const S, T: AnsiString): Integer;
  Var
    R, P, From: Integer;
    U, L: AnsiString;
  Begin
  ReplaceAll := 0;
  If S = '' Then
    Exit;
  U := UpperCase(S);
  Mark;
  For R := 0 To High(Lines) Do
    Begin
    From := 0;
    Repeat
      L := UpperCase(Lines[R]);
      P := Pos(U, System.Copy(L, From + 1, MaxInt));
      If P = 0 Then
        Break;
      P := P + From;
      Lines[R] := System.Copy(Lines[R], 1, P - 1) + T + System.Copy(Lines[R], P + Length(S), MaxInt);
      From := P - 1 + Length(T);
      Inc(Result);
    Until False;
    End;
  HasSel := False;
  If Col > Length(Lines[Row]) Then
    Col := Length(Lines[Row]);
  End;


End.
