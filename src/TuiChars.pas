{ SPDX-License-Identifier: GPL-3.0-or-later }
Unit TuiChars;   {mktui: the character picker}

{$I Tui.Def}

{
     A window with groups of characters (a list of the ones used last, then box drawing, blocks, shades, sextants, octants, Braille, arrows, shapes, symbols, Latin, Greek, Cyrillic ...), 16 to a row.
     Arrows move, PgUp / PgDn scroll, [ and ] (or Tab) change the group, U asks for a code point (U+2580 or 2580), Enter picks, a click picks, Esc leaves.  A search by name needs the Unicode names,
     which the library does not carry; a code point is what it asks for.  The window is 54 x 19; a smaller screen shows "Terminal too small".

     The list of the characters used last belongs to the program (a TTuiRecentChars it keeps between calls and in its settings file: ToText / FromText).
}

Interface

Uses Classes, TuiCell, TuiUi;

Const
  TuiMaxRecent = 48;
  TuiCharsW = 54;
  TuiCharsH = 19;

Type
  TTuiRecentChars = Class
    Items: Array[0..TuiMaxRecent - 1] Of LongWord;
    Count: Integer;
    Procedure Add(U: LongWord);                        {to the front of the list}
    Procedure Clear;
    Function  ToText: String;                          {hex code points, the last used first, with commas: 2588,2591}
    Procedure FromText(Const T: String);               {the inverse; what is not a code point is skipped}
    End;

Function TuiPickChar(Ui: TTuiUi; Recent: TTuiRecentChars; Var U: LongWord): Boolean;   {Recent may be Nil; U: where the picker starts; on True the character picked (and added to Recent)}
Function TuiParseCodePoint(Const T: String; Var U: LongWord): Boolean;                {'U+2580', 'u+2580', '2580', '0x2580'}


Implementation

Uses SysUtils, TuiKeys, TuiScreen, TuiTheme;

Type
  TGroup = Record
    Name: String;
    First, Last: LongWord;
    End;

Const
  NGroups = 17;
  Groups: Array[0..NGroups - 1] Of TGroup = (
    (Name: 'Recent'; First: 0; Last: 0),
    (Name: 'Box drawing'; First: $2500; Last: $257F),
    (Name: 'Blocks and shades'; First: $2580; Last: $259F),
    (Name: 'Sextants'; First: $1FB00; Last: $1FB3B),
    (Name: 'Octants'; First: $1CD00; Last: $1CDE5),
    (Name: 'Legacy computing'; First: $1FB3C; Last: $1FBEF),
    (Name: 'Braille'; First: $2800; Last: $28FF),
    (Name: 'Geometric shapes'; First: $25A0; Last: $25FF),
    (Name: 'Arrows'; First: $2190; Last: $21FF),
    (Name: 'Symbols'; First: $2600; Last: $26FF),
    (Name: 'Dingbats'; First: $2700; Last: $27BF),
    (Name: 'Mathematics'; First: $2200; Last: $22FF),
    (Name: 'Punctuation'; First: $2010; Last: $206F),
    (Name: 'Latin'; First: $A0; Last: $17F),
    (Name: 'Greek'; First: $370; Last: $3FF),
    (Name: 'Cyrillic'; First: $400; Last: $4FF),
    (Name: 'Combining marks'; First: $300; Last: $36F));
  Cols = 16;
  VisRows = 12;


Procedure TTuiRecentChars.Clear;
  Begin
  Count := 0;
  End;


Procedure TTuiRecentChars.Add(U: LongWord);
  Var
    I, J: Integer;
  Begin
  For I := 0 To Count - 1 Do
    If Items[I] = U Then
      Begin
      For J := I Downto 1 Do
        Items[J] := Items[J - 1];
      Items[0] := U;
      Exit;
      End;
  If Count < TuiMaxRecent Then
    Inc(Count);
  For J := Count - 1 Downto 1 Do
    Items[J] := Items[J - 1];
  Items[0] := U;
  End;


Function TTuiRecentChars.ToText: String;
  Var
    I: Integer;
  Begin
  ToText := '';
  For I := 0 To Count - 1 Do
    Begin
    If I > 0 Then ToText := ToText + ',';
    ToText := ToText + IntToHex(Items[I], 4);
    End;
  End;


Procedure TTuiRecentChars.FromText(Const T: String);
  Var
    R: TStringList;
    J: Integer;
    U: LongWord;
  Begin
  Clear;
  R := TStringList.Create;
  Try
    R.CommaText := T;
    For J := R.Count - 1 Downto 0 Do                    {the text has the last used first: add the oldest first}
      If TuiParseCodePoint(R[J], U) Then
        Add(U);
  Finally
    R.Free;
  End;
  End;


Function TuiParseCodePoint(Const T: String; Var U: LongWord): Boolean;
  Var
    S: String;
    I, V: Integer;
    N: Int64;
  Begin
  TuiParseCodePoint := False;
  S := UpperCase(Trim(T));
  If Copy(S, 1, 2) = 'U+' Then Delete(S, 1, 2)
  Else If Copy(S, 1, 2) = '0X' Then Delete(S, 1, 2);
  If (S = '') Or (Length(S) > 6) Then
    Exit;
  N := 0;
  For I := 1 To Length(S) Do
    Begin
    Case S[I] Of
      '0'..'9': V := Ord(S[I]) - 48;
      'A'..'F': V := Ord(S[I]) - 55;
    Else
      Exit;
    End;
    N := N * 16 + V;
    End;
  If (N < 32) Or (N > $10FFFF) Or ((N >= $D800) And (N <= $DFFF)) Then
    Exit;
  U := N;
  TuiParseCodePoint := True;
  End;


Function TuiPickChar(Ui: TTuiUi; Recent: TTuiRecentChars; Var U: LongWord): Boolean;
  Var
    K: TTuiKey;
    G, Sel, Top, N, I, R, C, X, Y, W, NRecent: Integer;
    L: TTuiLook;
    Cp: LongWord;
    T, Cell: String;


  Function GroupSize(Gr: Integer): Integer;
    Begin
    If Gr = 0 Then
      GroupSize := NRecent
    Else
      GroupSize := Groups[Gr].Last - Groups[Gr].First + 1;
    End;


  Function GroupChar(Gr, Ix: Integer): LongWord;
    Begin
    If Gr = 0 Then
      GroupChar := Recent.Items[Ix]
    Else
      GroupChar := Groups[Gr].First + LongWord(Ix);
    End;


  Procedure Chosen(V: LongWord);
    Begin
    U := V;
    If Recent <> Nil Then
      Recent.Add(U);
    TuiPickChar := True;
    End;


  Begin
  TuiPickChar := False;
  NRecent := 0;
  If Recent <> Nil Then
    NRecent := Recent.Count;
  G := 1;
  Sel := 0;
  If NRecent > 0 Then
    G := 0
  Else
    For I := 1 To NGroups - 1 Do                    {no recent list yet: start in the group of the character given, when it is in one}
      If (U >= Groups[I].First) And (U <= Groups[I].Last) Then
        Begin
        G := I;
        Sel := U - Groups[I].First;
        End;
  Top := 0;
  While True Do
    Begin
    If Recent <> Nil Then
      NRecent := Recent.Count;
    N := GroupSize(G);
    If Sel >= N Then Sel := N - 1;
    If Sel < 0 Then Sel := 0;
    If Sel Div Cols < Top Then Top := Sel Div Cols;
    If Sel Div Cols >= Top + VisRows Then Top := Sel Div Cols - VisRows + 1;
    Ui.Draw;
    If Ui.TooSmall(TuiCharsW, TuiCharsH) Then
      Begin
      Ui.S.Flush;
      If Not Ui.GetKey(K) Then
        Exit;
      If (K.Kind = kkKey) And (K.Code = kEsc) Then
        Exit;
      Continue;
      End;
    X := (Ui.S.Cols - TuiCharsW) Div 2;
    Y := (Ui.S.Rows - TuiCharsH) Div 2;
    Ui.Box(X, Y, TuiCharsW, TuiCharsH, 'Character');
    T := '[ ' + Groups[G].Name + ' ]';
    If N > 0 Then
      T := T + '   U+' + IntToHex(GroupChar(G, Sel), 4);
    TuiPutLook(Ui.S, X + 3, Y + 2, T, Theme.Normal);
    For R := 0 To VisRows - 1 Do
      For C := 0 To Cols - 1 Do
        Begin
        I := (Top + R) * Cols + C;
        If I >= N Then
          Break;
        Cp := GroupChar(G, I);
        If I = Sel Then L := Theme.Selected Else L := Theme.Normal;
        W := TuiCharWidth(Cp);
        Case W Of
          0: Cell := ' ' + TuiEncode($25CC) + TuiEncode(Cp);
          2: Cell := ' ' + TuiEncode(Cp);
        Else
          Cell := ' ' + TuiEncode(Cp) + ' ';
        End;
        TuiPutLook(Ui.S, X + 3 + C * 3, Y + 4 + R, Cell, L);
        End;
    If N = 0 Then
      TuiPutLook(Ui.S, X + 3, Y + 4, 'nothing here yet: pick characters and they are kept', Theme.Normal);
    TuiPutLook(Ui.S, X + 3, Y + TuiCharsH - 3, 'Enter pick   [ ] group   U code point   Esc', Theme.Hint);
    Ui.S.SetCursor(0, 0, False);
    Ui.S.Flush;
    If Not Ui.GetKey(K) Then
      Exit;
    Case K.Kind Of
      kkKey:
        Case K.Code Of
          kEsc: Exit;
          kEnter:
            If N > 0 Then
              Begin
              Chosen(GroupChar(G, Sel));
              Exit;
              End;
          kLeft: Dec(Sel);
          kRight: Inc(Sel);
          kUp: Dec(Sel, Cols);
          kDown: Inc(Sel, Cols);
          kHome: Sel := 0;
          kEnd: Sel := N - 1;
          kPgUp: Dec(Sel, Cols * VisRows);
          kPgDn: Inc(Sel, Cols * VisRows);
          kTab: Begin G := (G + 1) Mod NGroups; Sel := 0; Top := 0; End;
        End;
      kkChar:
        If K.Mods = 0 Then
          Case K.Ch Of
            Ord('['): Begin G := (G + NGroups - 1) Mod NGroups; Sel := 0; Top := 0; End;
            Ord(']'): Begin G := (G + 1) Mod NGroups; Sel := 0; Top := 0; End;
            Ord('u'), Ord('U'), Ord('/'):
              Begin
              T := 'U+';
              If Ui.Input('Code point (hex)', T, 8) Then
                If TuiParseCodePoint(T, Cp) Then
                  Begin
                  Chosen(Cp);
                  Exit;
                  End;
              End;
          End;
      kkMouse:
        Begin
        If K.Act = maWheelUp Then
          Dec(Sel, Cols * 3)
        Else If K.Act = maWheelDown Then
          Inc(Sel, Cols * 3)
        Else If (K.Act = maDown) And (K.MX >= X + 3) And (K.MX < X + 3 + Cols * 3) And (K.MY >= Y + 4) And (K.MY < Y + 4 + VisRows) Then
          Begin
          I := (Top + K.MY - Y - 4) * Cols + (K.MX - X - 3) Div 3;
          If I < N Then
            Begin
            Chosen(GroupChar(G, I));
            Exit;
            End;
          End;
        End;
    End;
    If Sel < 0 Then Sel := 0;
    If (N > 0) And (Sel >= N) Then Sel := N - 1;
    End;
  End;


End.
