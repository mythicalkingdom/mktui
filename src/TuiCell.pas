{ SPDX-License-Identifier: GPL-3.0-or-later }
Unit TuiCell;   {mktui: the cell and the grid of a UTF-8 screen, colours, UTF-8 and the width of text on a terminal}

{$I Tui.Def}

{
     A cell is one column of the terminal: a Unicode character (0 = empty, shown as a space), a foreground and a background colour, flags (bold, dim, italic,
     underline, blink, reverse), the width of the character (1; 2 for a wide one, whose right half is a cell of width 0, a filler) and the combining marks
     that follow the character (an index into the marks of the grid).  A colour is a default, an index of the 256 colour palette (0..15 are the colours of
     the terminal's own theme) or a 24 bit RGB value: a file with SGR 31 must come back as SGR 31, not as a guessed RGB.

     The size of the grid is data (W, H): there is no default size.  This unit has no screen and no file in it.
}

Interface

Const
  ckDefault = 0;                        {kinds of colour: the bits 24 and 25 of a TTuiColour}
  ckIndex = 1;
  ckRgb = 2;

  cfBold = 1;                           {flags of a cell}
  cfDim = 2;
  cfItalic = 4;
  cfUnderline = 8;
  cfBlink = 16;
  cfReverse = 32;

  TuiMaxMarks = 8;                       {combining characters kept after one character}

Type
  TTuiColour = LongWord;                 {kind in the bits 24..25, the value in the low 24 bits: an index in the low 8, or $RRGGBB}

  TTuiCell = Record
    Ch: LongWord;                       {the Unicode character; 0 = empty (a space); 0 with Width 0 is the right half of a wide character}
    Fg, Bg: TTuiColour;
    Flags: Byte;
    Width: Byte;                        {1, 2, or 0 for the right half of a wide character}
    Mark: Word;                         {0, or 1 + the index of the combining marks in the grid's Marks}
    End;
  PTuiCell = ^TTuiCell;

  TTuiGrid = Class
    W, H: Integer;
    UserFlags: LongWord;                {for the program (a file format's flag, say): copied by TakeFrom, left alone by Clear; 0 at first}
    Cells: Array Of TTuiCell;
    Marks: Array Of String;             {UTF-8 of the combining characters of a cell (the same text is stored once)}
    Constructor Create(AW, AH: Integer);
    Procedure Clear;                                                       {every cell empty, default colours; the marks are dropped}
    Function  At(X, Y: Integer): PTuiCell;                                  {nil outside the grid}
    Function  Put(X, Y: Integer; U: LongWord; Fg, Bg: TTuiColour; Flags: Byte): Boolean;  {a character of width 0 is added to the cell before X; False: not drawn (outside, a wide one that does not fit)}
    Function  AddMark(X, Y: Integer; U: LongWord): Boolean;                {a combining character onto the character at X, Y (a filler: onto its left half)}
    Procedure Blank(X, Y: Integer; Fg, Bg: TTuiColour; Flags: Byte);        {an empty cell with these colours}
    Procedure EraseCell(X, Y: Integer; Bg: TTuiColour);                         {an empty cell with this background; the other half of a wide character becomes a space}
    Function  CellText(X, Y: Integer): String;                             {UTF-8: the character and its marks; '' for a filler; ' ' for an empty cell}
    Function  MarkText(Const C: TTuiCell): String;
    Function  IsBlank(Const C: TTuiCell): Boolean;                          {nothing to see: no character, default background, no underline / reverse, no marks}
    Function  Same(X, Y: Integer; Other: TTuiGrid; OX, OY: Integer): Boolean;   {the two cells look alike (the marks compared as text)}
    Procedure TakeFrom(Src: TTuiGrid);                                        {the same size, flags, cells and marks as Src}
    Procedure Repair(Y: Integer);                                          {a half of a wide character without its other half becomes a space}
    Procedure ShiftRow(Y, X, N: Integer);                                  {N > 0: the cells from X move N to the right (the end drops off, N empty cells appear at X); N < 0: the cells from X - N move left onto X}
    Procedure InsertRow(Y: Integer);                                       {an empty row at Y; the rows below move down, the last drops off}
    Procedure DeleteRow(Y: Integer);                                       {row Y goes; the rows below move up, an empty row appears at the end}
    Procedure CopyFrom(Src: TTuiGrid; SX, SY, CW, CH, DX, DY: Integer);     {a rectangle; a wide character cut by the edge becomes a space}
    Private
    Function  MarkIndex(Const S: String): Word;
    Procedure Break(X, Y: Integer);                                        {before the cell is overwritten: the other half of a wide character becomes a space}
    End;

Function TuiIndex(N: Byte): TTuiColour;
Function TuiRgb(R, G, B: Byte): TTuiColour;
Function TuiKind(C: TTuiColour): Byte;                                       {ckDefault, ckIndex, ckRgb}
Function TuiValue(C: TTuiColour): LongWord;
Procedure TuiToRgb(C: TTuiColour; DefR, DefG, DefB: Byte; Var R, G, B: Byte);  {an index through the xterm palette, a default as DefR..DefB}
Function TuiColourText(C: TTuiColour): String;                             {for a settings file: default, i:N (palette index) or rgb:RRGGBB}
Function TuiParseColour(Const T: String; Var C: TTuiColour): Boolean;     {the inverse; False (C not changed) for text that is none of them}
Function TuiEncode(U: LongWord): String;                                    {UTF-8}
Function TuiDecode(Const S: String; Var I: Integer): LongWord;              {the character at S[I], I moved past it; U+FFFD for an invalid sequence}
Function TuiCharWidth(U: LongWord): Integer;                               {columns on a terminal: 0 (combining, zero width), 1 or 2; 0 also for a control}
Function TuiTextWidth(Const S: String): Integer;                           {columns of UTF-8 text (controls count 0, combining marks 0, wide characters 2)}
Function TuiTextFit(Const S: String; Cols: Integer): String;               {the longest start of S (UTF-8) that fits in Cols columns; a wide character that would be cut is left out}
Function TuiTextCut(Const S: String; Cols: Integer): String;               {S cut to Cols columns, or S as it is}
Function TuiTextPad(Const S: String; Cols: Integer): String;               {S cut or padded with spaces to exactly Cols columns}
Function TuiTextTail(Const S: String; Cols: Integer): String;              {the longest end of S that fits in Cols columns (a long path: its last part)}
Procedure TuiCaptionParts(Const Caption: String; Var Plain: String; Var HotAt, HotLen: Integer);   {a caption with a hot key: ~x~ marks one character (Plain is the text without the marks; HotAt, HotLen: where the character is in Plain, bytes, 1 based; 0 when there is none); ~~ is a tilde; a ~ that is not part of a pair of marks around one character stays as it is}
Function TuiPlainCaption(Const Caption: String): String;                  {the caption without the marks}
Function TuiHotkeyOf(Const Caption: String): LongWord;                     {the marked character, in lower case (0 when there is none)}


Implementation

Uses SysUtils, MKExtColor;

{$I TuiWidth.Inc}


Function TuiIndex(N: Byte): TTuiColour;
  Begin
  TuiIndex := (ckIndex Shl 24) Or N;
  End;


Function TuiRgb(R, G, B: Byte): TTuiColour;
  Begin
  TuiRgb := (ckRgb Shl 24) Or (LongWord(R) Shl 16) Or (LongWord(G) Shl 8) Or B;
  End;


Function TuiKind(C: TTuiColour): Byte;
  Begin
  TuiKind := (C Shr 24) And 3;
  End;


Function TuiValue(C: TTuiColour): LongWord;
  Begin
  TuiValue := C And $FFFFFF;
  End;


Procedure TuiToRgb(C: TTuiColour; DefR, DefG, DefB: Byte; Var R, G, B: Byte);
  Begin
  Case TuiKind(C) Of
    ckIndex: Index256Rgb(C And $FF, R, G, B);
    ckRgb:
      Begin
      R := (C Shr 16) And $FF;
      G := (C Shr 8) And $FF;
      B := C And $FF;
      End;
  Else
    R := DefR;
    G := DefG;
    B := DefB;
  End;
  End;


Function TuiColourText(C: TTuiColour): String;
  Begin
  Case TuiKind(C) Of
    ckIndex: TuiColourText := 'i:' + IntToStr(C And $FF);
    ckRgb: TuiColourText := 'rgb:' + IntToHex(C And $FFFFFF, 6);
  Else
    TuiColourText := 'default';
  End;
  End;


Function TuiParseColour(Const T: String; Var C: TTuiColour): Boolean;
  Var
    N: Integer;
  Begin
  TuiParseColour := False;
  If T = 'default' Then
    C := 0
  Else If Copy(T, 1, 2) = 'i:' Then
    Begin
    N := StrToIntDef(Copy(T, 3, 9), -1);
    If (N < 0) Or (N > 255) Then Exit;
    C := TuiIndex(N);
    End
  Else If (Copy(T, 1, 4) = 'rgb:') And (Length(T) = 10) Then
    Begin
    N := StrToIntDef('$' + Copy(T, 5, 6), -1);
    If N < 0 Then Exit;
    C := TuiRgb((N Shr 16) And $FF, (N Shr 8) And $FF, N And $FF);
    End
  Else
    Exit;
  TuiParseColour := True;
  End;


Function TuiEncode(U: LongWord): String;
  Begin
  If U < $80 Then
    TuiEncode := Chr(U)
  Else If U < $800 Then
    TuiEncode := Chr($C0 Or (U Shr 6)) + Chr($80 Or (U And $3F))
  Else If U < $10000 Then
    TuiEncode := Chr($E0 Or (U Shr 12)) + Chr($80 Or ((U Shr 6) And $3F)) + Chr($80 Or (U And $3F))
  Else
    TuiEncode := Chr($F0 Or ((U Shr 18) And 7)) + Chr($80 Or ((U Shr 12) And $3F)) + Chr($80 Or ((U Shr 6) And $3F)) + Chr($80 Or (U And $3F));
  End;


Function TuiDecode(Const S: String; Var I: Integer): LongWord;
  Var
    B: Byte;
    N, K: Integer;
    Cp, Min: LongWord;
  Begin
  B := Ord(S[I]);
  Inc(I);
  If B < $80 Then
    Begin
    TuiDecode := B;
    Exit;
    End;
  If (B >= $C2) And (B <= $DF) Then
    Begin N := 1; Cp := B And $1F; Min := $80; End
  Else If (B >= $E0) And (B <= $EF) Then
    Begin N := 2; Cp := B And $0F; Min := $800; End
  Else If (B >= $F0) And (B <= $F4) Then
    Begin N := 3; Cp := B And $07; Min := $10000; End
  Else
    Begin
    TuiDecode := $FFFD;
    Exit;
    End;
  For K := 1 To N Do
    Begin
    If (I > Length(S)) Or ((Ord(S[I]) And $C0) <> $80) Then
      Begin
      TuiDecode := $FFFD;
      Exit;
      End;
    Cp := (Cp Shl 6) Or (Ord(S[I]) And $3F);
    Inc(I);
    End;
  If (Cp < Min) Or (Cp > $10FFFF) Or ((Cp >= $D800) And (Cp <= $DFFF)) Then
    Cp := $FFFD;
  TuiDecode := Cp;
  End;


Function InPairs(Const T: Array Of LongWord; N: Integer; U: LongWord): Boolean;   {binary search in (first, last) pairs}
  Var
    Lo, Hi, Mid: Integer;
  Begin
  InPairs := False;
  Lo := 0;
  Hi := N - 1;
  While Lo <= Hi Do
    Begin
    Mid := (Lo + Hi) Div 2;
    If U < T[Mid * 2] Then
      Hi := Mid - 1
    Else If U > T[Mid * 2 + 1] Then
      Lo := Mid + 1
    Else
      Begin
      InPairs := True;
      Exit;
      End;
    End;
  End;


Function TuiCharWidth(U: LongWord): Integer;
  Begin
  If (U < 32) Or ((U >= $7F) And (U < $A0)) Then
    TuiCharWidth := 0
  Else If U < $300 Then
    TuiCharWidth := 1
  Else If InPairs(TuiZero, TuiZeroCount, U) Then
    TuiCharWidth := 0
  Else If InPairs(TuiTwo, TuiTwoCount, U) Then
    TuiCharWidth := 2
  Else
    TuiCharWidth := 1;
  End;


Function TuiTextWidth(Const S: String): Integer;
  Var
    I, N: Integer;
  Begin
  N := 0;
  I := 1;
  While I <= Length(S) Do
    Inc(N, TuiCharWidth(TuiDecode(S, I)));
  TuiTextWidth := N;
  End;


Function TuiTextFit(Const S: String; Cols: Integer): String;
  Var
    I, J, N, W: Integer;
  Begin
  N := 0;
  I := 1;
  While I <= Length(S) Do
    Begin
    J := I;
    W := TuiCharWidth(TuiDecode(S, I));
    If N + W > Cols Then
      Begin
      I := J;
      Break;
      End;
    Inc(N, W);
    End;
  TuiTextFit := Copy(S, 1, I - 1);
  End;


Function TuiTextCut(Const S: String; Cols: Integer): String;
  Begin
  If TuiTextWidth(S) <= Cols Then
    TuiTextCut := S
  Else
    TuiTextCut := TuiTextFit(S, Cols);
  End;


Function TuiTextPad(Const S: String; Cols: Integer): String;
  Var
    T: String;
    W: Integer;
  Begin
  T := TuiTextFit(S, Cols);
  W := TuiTextWidth(T);
  If W < Cols Then
    T := T + StringOfChar(' ', Cols - W);
  TuiTextPad := T;
  End;


Procedure TuiCaptionParts(Const Caption: String; Var Plain: String; Var HotAt, HotLen: Integer);
  Var
    I, J, K: Integer;
    U: LongWord;
  Begin
  Plain := '';
  HotAt := 0;
  HotLen := 0;
  I := 1;
  While I <= Length(Caption) Do
    Begin
    If Caption[I] <> '~' Then
      Begin
      Plain := Plain + Caption[I];
      Inc(I);
      Continue;
      End;
    If (I < Length(Caption)) And (Caption[I + 1] = '~') Then
      Begin
      Plain := Plain + '~';                           {~~}
      Inc(I, 2);
      Continue;
      End;
    J := I + 1;
    If J <= Length(Caption) Then
      Begin
      K := J;
      U := TuiDecode(Caption, K);                     {K is past the one character}
      If (U <> 0) And (K <= Length(Caption)) And (Caption[K] = '~') And (HotAt = 0) Then
        Begin
        HotAt := Length(Plain) + 1;
        HotLen := K - J;
        Plain := Plain + Copy(Caption, J, K - J);
        I := K + 1;
        Continue;
        End;
      End;
    Plain := Plain + '~';                             {a ~ that marks nothing}
    Inc(I);
    End;
  End;


Function TuiPlainCaption(Const Caption: String): String;
  Var
    A, L: Integer;
  Begin
  TuiCaptionParts(Caption, TuiPlainCaption, A, L);
  End;


Function TuiHotkeyOf(Const Caption: String): LongWord;
  Var
    P: String;
    A, L, I: Integer;
    U: LongWord;
  Begin
  TuiHotkeyOf := 0;
  TuiCaptionParts(Caption, P, A, L);
  If A = 0 Then
    Exit;
  I := A;
  U := TuiDecode(P, I);
  If (U >= Ord('A')) And (U <= Ord('Z')) Then
    Inc(U, 32);
  TuiHotkeyOf := U;
  End;


Function TuiTextTail(Const S: String; Cols: Integer): String;
  Var
    I, J: Integer;
  Begin
  I := 1;
  While (I <= Length(S)) And (TuiTextWidth(Copy(S, I, Length(S))) > Cols) Do
    Begin
    J := I;
    TuiDecode(S, J);
    I := J;
    End;
  While I <= Length(S) Do                                {do not start at a combining mark}
    Begin
    J := I;
    If TuiCharWidth(TuiDecode(S, J)) <> 0 Then
      Break;
    I := J;
    End;
  TuiTextTail := Copy(S, I, Length(S));
  End;


Constructor TTuiGrid.Create(AW, AH: Integer);
  Begin
  Inherited Create;
  W := AW;
  H := AH;
  UserFlags := 0;
  SetLength(Cells, W * H);
  Clear;
  End;


Procedure TTuiGrid.Clear;
  Var
    I: Integer;
  Begin
  For I := 0 To W * H - 1 Do
    Begin
    Cells[I].Ch := 0;
    Cells[I].Fg := 0;
    Cells[I].Bg := 0;
    Cells[I].Flags := 0;
    Cells[I].Width := 1;
    Cells[I].Mark := 0;
    End;
  SetLength(Marks, 0);
  End;


Function TTuiGrid.At(X, Y: Integer): PTuiCell;
  Begin
  If (X < 0) Or (Y < 0) Or (X >= W) Or (Y >= H) Then
    At := Nil
  Else
    At := @Cells[Y * W + X];
  End;


Function TTuiGrid.MarkIndex(Const S: String): Word;   {1 + the index of S in Marks (added when it is new)}
  Var
    I: Integer;
  Begin
  For I := 0 To High(Marks) Do
    If Marks[I] = S Then
      Begin
      MarkIndex := I + 1;
      Exit;
      End;
  I := Length(Marks);
  SetLength(Marks, I + 1);
  Marks[I] := S;
  MarkIndex := I + 1;
  End;


Procedure TTuiGrid.Break(X, Y: Integer);
  Var
    C, D: PTuiCell;
  Begin
  C := At(X, Y);
  If C = Nil Then
    Exit;
  If C^.Width = 2 Then
    Begin
    D := At(X + 1, Y);
    If (D <> Nil) And (D^.Width = 0) Then
      Blank(X + 1, Y, D^.Fg, D^.Bg, D^.Flags);
    End
  Else If C^.Width = 0 Then
    Begin
    D := At(X - 1, Y);
    If (D <> Nil) And (D^.Width = 2) Then
      Blank(X - 1, Y, D^.Fg, D^.Bg, D^.Flags);
    End;
  End;


Procedure TTuiGrid.Blank(X, Y: Integer; Fg, Bg: TTuiColour; Flags: Byte);
  Var
    C: PTuiCell;
  Begin
  C := At(X, Y);
  If C = Nil Then
    Exit;
  C^.Ch := 0;
  C^.Fg := Fg;
  C^.Bg := Bg;
  C^.Flags := Flags;
  C^.Width := 1;
  C^.Mark := 0;
  End;


Procedure TTuiGrid.EraseCell(X, Y: Integer; Bg: TTuiColour);
  Begin
  Break(X, Y);
  Blank(X, Y, 0, Bg, 0);
  End;


Function TTuiGrid.Put(X, Y: Integer; U: LongWord; Fg, Bg: TTuiColour; Flags: Byte): Boolean;
  Var
    Wd: Integer;
    C: PTuiCell;
  Begin
  Put := False;
  If At(X, Y) = Nil Then
    Exit;
  If (U < 32) Or ((U >= $7F) And (U < $A0)) Then
    U := 32;
  Wd := TuiCharWidth(U);
  If Wd = 0 Then
    Begin
    Put := AddMark(X - 1, Y, U);
    Exit;
    End;
  If (Wd = 2) And (X + 1 >= W) Then
    Exit;
  Break(X, Y);
  If Wd = 2 Then
    Break(X + 1, Y);
  C := At(X, Y);
  If U = 32 Then
    C^.Ch := 0
  Else
    C^.Ch := U;
  C^.Fg := Fg;
  C^.Bg := Bg;
  C^.Flags := Flags;
  C^.Width := Wd;
  C^.Mark := 0;
  If Wd = 2 Then
    Begin
    C := At(X + 1, Y);
    C^.Ch := 0;
    C^.Fg := Fg;
    C^.Bg := Bg;
    C^.Flags := Flags;
    C^.Width := 0;
    C^.Mark := 0;
    End;
  Put := True;
  End;


Function TTuiGrid.AddMark(X, Y: Integer; U: LongWord): Boolean;
  Var
    C: PTuiCell;
    S: String;
  Begin
  AddMark := False;
  C := At(X, Y);
  If C = Nil Then
    Exit;
  If (C^.Width = 0) And (X > 0) Then
    Begin
    Dec(X);
    C := At(X, Y);
    End;
  S := MarkText(C^);
  If Length(S) > TuiMaxMarks * 4 Then
    Exit;
  If (C^.Ch = 0) And (C^.Width = 1) Then
    C^.Ch := 32;                              {a mark onto an empty cell: the mark is drawn on a space}
  C^.Mark := MarkIndex(S + TuiEncode(U));
  AddMark := True;
  End;


Function TTuiGrid.MarkText(Const C: TTuiCell): String;
  Begin
  If C.Mark = 0 Then
    MarkText := ''
  Else
    MarkText := Marks[C.Mark - 1];
  End;


Function TTuiGrid.CellText(X, Y: Integer): String;
  Var
    C: PTuiCell;
  Begin
  C := At(X, Y);
  CellText := '';
  If (C = Nil) Or (C^.Width = 0) Then
    Exit;
  If C^.Ch = 0 Then
    CellText := ' ' + MarkText(C^)
  Else
    CellText := TuiEncode(C^.Ch) + MarkText(C^);
  End;


Function TTuiGrid.IsBlank(Const C: TTuiCell): Boolean;
  Begin
  IsBlank := ((C.Ch = 0) Or (C.Ch = 32)) And (C.Width = 1) And (TuiKind(C.Bg) = ckDefault) And (C.Flags And (cfUnderline Or cfReverse) = 0) And (C.Mark = 0);
  End;


Function TTuiGrid.Same(X, Y: Integer; Other: TTuiGrid; OX, OY: Integer): Boolean;
  Var
    A, B: PTuiCell;
  Begin
  A := At(X, Y);
  B := Other.At(OX, OY);
  If (A = Nil) Or (B = Nil) Then
    Begin
    Same := (A = Nil) And (B = Nil);
    Exit;
    End;
  If IsBlank(A^) And IsBlank(B^) Then
    Begin
    Same := True;                              {a space shows nothing of its foreground, bold or italic}
    Exit;
    End;
  Same := (A^.Width = B^.Width) And (A^.Fg = B^.Fg) And (A^.Bg = B^.Bg) And (A^.Flags = B^.Flags) And
          ((A^.Ch = B^.Ch) Or ((A^.Ch <= 32) And (B^.Ch <= 32) And (A^.Width = 1))) And (MarkText(A^) = Other.MarkText(B^));
  End;


Procedure TTuiGrid.TakeFrom(Src: TTuiGrid);
  Begin
  W := Src.W;
  H := Src.H;
  UserFlags := Src.UserFlags;
  SetLength(Cells, Length(Src.Cells));
  If Length(Src.Cells) > 0 Then
    Move(Src.Cells[0], Cells[0], Length(Src.Cells) * SizeOf(TTuiCell));
  Marks := Copy(Src.Marks, 0, Length(Src.Marks));
  End;


Procedure TTuiGrid.Repair(Y: Integer);
  Var
    X: Integer;
    C: PTuiCell;
  Begin
  For X := 0 To W - 1 Do
    Begin
    C := At(X, Y);
    If C = Nil Then
      Exit;
    If (C^.Width = 0) And ((X = 0) Or (At(X - 1, Y)^.Width <> 2)) Then
      Blank(X, Y, C^.Fg, C^.Bg, C^.Flags)
    Else If (C^.Width = 2) And ((X = W - 1) Or (At(X + 1, Y)^.Width <> 0)) Then
      Blank(X, Y, C^.Fg, C^.Bg, C^.Flags);
    End;
  End;


Procedure TTuiGrid.ShiftRow(Y, X, N: Integer);
  Var
    I, M: Integer;
  Begin
  If (Y < 0) Or (Y >= H) Or (X < 0) Or (X >= W) Then
    Exit;
  If N > 0 Then
    Begin
    If N > W - X Then N := W - X;
    For I := W - 1 DownTo X + N Do
      Cells[Y * W + I] := Cells[Y * W + I - N];
    For I := X To X + N - 1 Do
      Blank(I, Y, 0, 0, 0);
    End
  Else If N < 0 Then
    Begin
    M := -N;
    If M > W - X Then M := W - X;
    For I := X To W - 1 - M Do
      Cells[Y * W + I] := Cells[Y * W + I + M];
    For I := W - M To W - 1 Do
      Blank(I, Y, 0, 0, 0);
    End;
  Repair(Y);
  End;


Procedure TTuiGrid.InsertRow(Y: Integer);
  Var
    I: Integer;
  Begin
  If (Y < 0) Or (Y >= H) Then
    Exit;
  For I := W * H - 1 DownTo (Y + 1) * W Do
    Cells[I] := Cells[I - W];
  For I := 0 To W - 1 Do
    Blank(I, Y, 0, 0, 0);
  End;


Procedure TTuiGrid.DeleteRow(Y: Integer);
  Var
    I: Integer;
  Begin
  If (Y < 0) Or (Y >= H) Then
    Exit;
  For I := Y * W To (H - 1) * W - 1 Do
    Cells[I] := Cells[I + W];
  For I := 0 To W - 1 Do
    Blank(I, H - 1, 0, 0, 0);
  End;


Procedure TTuiGrid.CopyFrom(Src: TTuiGrid; SX, SY, CW, CH, DX, DY: Integer);
  Var
    X, Y: Integer;
    S, D: PTuiCell;
    M: String;
  Begin
  For Y := 0 To CH - 1 Do
    For X := 0 To CW - 1 Do
      Begin
      S := Src.At(SX + X, SY + Y);
      D := At(DX + X, DY + Y);
      If (S = Nil) Or (D = Nil) Then
        Continue;
      M := Src.MarkText(S^);
      D^ := S^;
      If M <> '' Then
        D^.Mark := MarkIndex(M)
      Else
        D^.Mark := 0;
      If (S^.Width = 2) And (X = CW - 1) Then            {the left half is at the edge: its right half is not copied}
        Blank(DX + X, DY + Y, S^.Fg, S^.Bg, S^.Flags);
      If (S^.Width = 0) And (X = 0) Then
        Blank(DX + X, DY + Y, S^.Fg, S^.Bg, S^.Flags);
      End;
  End;


End.
