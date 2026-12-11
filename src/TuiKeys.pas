{ SPDX-License-Identifier: GPL-3.0-or-later }
Unit TuiKeys;   {mktui: the keys and the mouse of a UTF-8 terminal: bytes become events}

{$I Tui.Def}

{
     The bytes of the terminal become events: a character (a Unicode code point, with Ctrl and Alt), a key (arrows, Home, End, PgUp, PgDn, Ins, Del, Backspace, Enter, Tab, Esc,
     F1..F12, with Shift, Ctrl and Alt), a mouse report (SGR form: press, release, drag, wheel; the cell, 0 based), a paste (bracketed paste: the text as one event) and a
     resize (SIGWINCH).  A lone Esc is told from the start of a key sequence by the caller (TuiTerm waits 40 ms for the next byte, then asks Next with AtEnd).

     TTuiKeyParser takes bytes and gives events; there is no terminal in this unit (tests feed it).  TuiTerm reads the terminal and uses it.
     The keys come from the xterm / VT100 / Linux console / rxvt / fixterms sequences, with Unicode text.
}

Interface

Const
  kmShift = 1;                          {Mods}
  kmAlt = 2;
  kmCtrl = 4;

  kUp = 1; kDown = 2; kRight = 3; kLeft = 4; kHome = 5; kEnd = 6; kPgUp = 7; kPgDn = 8; kIns = 9; kDel = 10;
  kBack = 11; kEnter = 12; kTab = 13; kEsc = 14;
  kF1 = 21; kF2 = 22; kF3 = 23; kF4 = 24; kF5 = 25; kF6 = 26; kF7 = 27; kF8 = 28; kF9 = 29; kF10 = 30; kF11 = 31; kF12 = 32;

  maDown = 1;                           {mouse actions}
  maUp = 2;
  maDrag = 3;
  maWheelUp = 4;
  maWheelDown = 5;

Type
  TTuiKeyKind = (kkNone, kkChar, kkKey, kkMouse, kkPaste, kkResize, kkReport);

  TTuiKey = Record
    Kind: TTuiKeyKind;
    Ch: LongWord;                       {kkChar: the character (a Ctrl-letter is the letter, with kmCtrl)}
    Code: Word;                         {kkKey: kUp .. kF12}
    Mods: Byte;                         {kmShift, kmAlt, kmCtrl}
    MX, MY: Integer;                    {kkMouse: the cell, 0 based; kkReport: Code 1 = an answer to the query of a mode (MX the mode, MY 0 unknown, 1 set, 2 reset, 3 and 4 fixed), Code 2 = the size of a cell in pixels (MX wide, MY high)}
    FX, FY: Integer;                    {kkMouse: where in the cell, 0..999 (500 when the terminal reports cells only)}
    Btn: Byte;                          {kkMouse: 1 left, 2 middle, 3 right}
    Act: Byte;                          {kkMouse: maDown ...}
    Clicks: Byte;                       {kkMouse, maDown: 1, or 2 for the second press of the same button in the same cell within 400 ms (TuiTerm counts)}
    Text: String;                       {kkPaste: the pasted text (UTF-8)}
    End;

  TTuiKeyParser = Object
    CtrlJIsKey: Boolean;                {byte 10 (what Ctrl+J sends) is the key Ctrl+J (kkChar 'j', kmCtrl) and not Enter; Init takes it from TuiCtrlJIsKey.  Enter is byte 13 either way}
    Buf: String;
    InPaste: Boolean;
    PasteText: String;
    Procedure Init;
    Procedure Feed(Const S: String);
    Function  Next(Var K: TTuiKey; AtEnd: Boolean): Boolean;     {an event; False when the bytes are not enough (AtEnd: nothing more is coming: a lone Esc is an Esc)}
    Function  Pending: Boolean;                                  {bytes are held (the start of a sequence)}
    End;


Var
  TuiCtrlJIsKey: Boolean = False;       {set it once, before the terminal is opened: a program with its own Ctrl+J command (go to line, WordStar / QEdit / JOE style) says True.  Default False: LF is Enter, as before.
                                         A terminal in raw mode sends 13 for Enter and 10 for Ctrl+J; text pasted without bracketed paste and scripted input also use 10.  Windows has no separate Ctrl+J}

Implementation

Uses TuiCell;

Const
  Esc = #27;
  PasteEnd = #27'[201~';


Procedure TTuiKeyParser.Init;
  Begin
  CtrlJIsKey := TuiCtrlJIsKey;
  Buf := '';
  InPaste := False;
  PasteText := '';
  End;


Procedure TTuiKeyParser.Feed(Const S: String);
  Begin
  Buf := Buf + S;
  End;


Function TTuiKeyParser.Pending: Boolean;
  Begin
  Pending := (Buf <> '') Or InPaste;
  End;


Function ModsOf(M: Integer): Byte;
  Begin
  Dec(M);
  If M < 0 Then M := 0;
  ModsOf := M And 7;
  End;


Function KeyOfTilde(N: Integer): Word;
  Begin
  Case N Of
    1, 7: KeyOfTilde := kHome;
    2: KeyOfTilde := kIns;
    3: KeyOfTilde := kDel;
    4, 8: KeyOfTilde := kEnd;
    5: KeyOfTilde := kPgUp;
    6: KeyOfTilde := kPgDn;
    11..15: KeyOfTilde := kF1 + (N - 11);
    17..21: KeyOfTilde := kF6 + (N - 17);
    23: KeyOfTilde := kF11;
    24: KeyOfTilde := kF12;
  Else
    KeyOfTilde := 0;
  End;
  End;


Function KeyOfFinal(F: Char): Word;
  Begin
  Case F Of
    'A': KeyOfFinal := kUp;
    'B': KeyOfFinal := kDown;
    'C': KeyOfFinal := kRight;
    'D': KeyOfFinal := kLeft;
    'H': KeyOfFinal := kHome;
    'F': KeyOfFinal := kEnd;
    'P': KeyOfFinal := kF1;
    'Q': KeyOfFinal := kF2;
    'R': KeyOfFinal := kF3;
    'S': KeyOfFinal := kF4;
  Else
    KeyOfFinal := 0;
  End;
  End;


Function TTuiKeyParser.Next(Var K: TTuiKey; AtEnd: Boolean): Boolean;
  Var
    I, J, E, N, Cnt: Integer;
    B: Byte;
    P: Array[0..3] Of Integer;
    Fin: Char;
    Priv: Boolean;
    Cp: LongWord;
    Mods: Byte;
    PreCh: Char;
    Inter: String;


  Procedure Reset;
    Begin
    FillChar(K, SizeOf(K), 0);
    K.Text := '';
    End;


  Function Utf8Len(First: Byte): Integer;
    Begin
    If First < $80 Then Utf8Len := 1
    Else If (First >= $C2) And (First <= $DF) Then Utf8Len := 2
    Else If (First >= $E0) And (First <= $EF) Then Utf8Len := 3
    Else If (First >= $F0) And (First <= $F4) Then Utf8Len := 4
    Else Utf8Len := 1;
    End;


  Function TakeChar(Start: Integer; Var Used: Integer; Var U: LongWord): Boolean;   {the character at Buf[Start]; False when its bytes are not all there}
    Var
      L, Q: Integer;
    Begin
    L := Utf8Len(Ord(Buf[Start]));
    If Start + L - 1 > Length(Buf) Then
      Begin
      If Not AtEnd Then
        Begin
        TakeChar := False;
        Exit;
        End;
      L := Length(Buf) - Start + 1;
      End;
    Q := Start;
    U := TuiDecode(Buf, Q);
    Used := Q - Start;
    TakeChar := True;
    End;


  Begin
  Next := False;
  Reset;
  If InPaste Then
    Begin
    E := Pos(PasteEnd, Buf);
    If E > 0 Then
      Begin
      PasteText := PasteText + Copy(Buf, 1, E - 1);
      Delete(Buf, 1, E + Length(PasteEnd) - 1);
      InPaste := False;
      K.Kind := kkPaste;
      K.Text := PasteText;
      PasteText := '';
      Next := True;
      End
    Else If Length(Buf) > Length(PasteEnd) Then
      Begin                                           {keep the last bytes: they may be the start of the end marker}
      PasteText := PasteText + Copy(Buf, 1, Length(Buf) - Length(PasteEnd) + 1);
      Delete(Buf, 1, Length(Buf) - Length(PasteEnd) + 1);
      End;
    Exit;
    End;
  If Buf = '' Then
    Exit;
  B := Ord(Buf[1]);
  If B = 27 Then
    Begin
    If Length(Buf) = 1 Then
      Begin
      If AtEnd Then
        Begin
        Delete(Buf, 1, 1);
        K.Kind := kkKey;
        K.Code := kEsc;
        Next := True;
        End;
      Exit;
      End;
    If Buf[2] = Esc Then
      Begin
      Delete(Buf, 1, 1);
      K.Kind := kkKey;
      K.Code := kEsc;
      Next := True;
      Exit;
      End;
    If (Buf[2] = '[') Or (Buf[2] = 'O') Then
      Begin
      I := 3;
      Priv := False;
      PreCh := #0;
      Inter := '';
      If (I <= Length(Buf)) And (Buf[2] = '[') And (Buf[I] In ['<', '?', '>', '=']) Then
        Begin
        Priv := Buf[I] = '<';
        PreCh := Buf[I];
        Inc(I);
        End;
      FillChar(P, SizeOf(P), 0);
      Cnt := 0;
      While (I <= Length(Buf)) And (Buf[I] In ['0'..'9', ';']) Do
        Begin
        If Buf[I] = ';' Then
          Begin
          If Cnt < 3 Then Inc(Cnt);
          End
        Else
          P[Cnt] := P[Cnt] * 10 + (Ord(Buf[I]) - 48);
        Inc(I);
        End;
      If (I <= Length(Buf)) And (Buf[2] = '[') And (Buf[I] = '[') Then
        Begin                                         {Linux console: ESC [ [ A .. E = F1 .. F5}
        If I + 1 > Length(Buf) Then
          Begin
          If AtEnd Then Delete(Buf, 1, Length(Buf));
          Exit;
          End;
        N := Ord(Buf[I + 1]) - Ord('A');
        Delete(Buf, 1, I + 1);
        If (N >= 0) And (N <= 4) Then
          Begin
          K.Kind := kkKey;
          K.Code := kF1 + N;
          Next := True;
          End;
        Exit;
        End;
      While (I <= Length(Buf)) And (Buf[I] In [' '..'/']) Do
        Begin
        Inter := Inter + Buf[I];                      {intermediate bytes}
        Inc(I);
        End;
      If I > Length(Buf) Then
        Begin
        If AtEnd Then
          Begin
          If Length(Buf) = 2 Then
            Begin                                     {ESC [ or ESC O and nothing more: Alt+[ or Alt+O}
            K.Kind := kkChar;
            K.Ch := Ord(Buf[2]);
            K.Mods := kmAlt;
            Next := True;
            End;
          Delete(Buf, 1, Length(Buf));                {otherwise cut off: forget it}
          End;
        Exit;
        End;
      Fin := Buf[I];
      J := I;
      Delete(Buf, 1, J);
      Mods := 0;
      If Priv Then
        Begin                                         {SGR mouse: ESC [ < button ; column ; row M / m}
        If (Fin = 'M') Or (Fin = 'm') Then
          Begin
          K.Kind := kkMouse;
          K.MX := P[1] - 1;
          K.MY := P[2] - 1;
          K.FX := 500;
          K.FY := 500;
          K.Mods := 0;
          If P[0] And 4 <> 0 Then K.Mods := K.Mods Or kmShift;
          If P[0] And 8 <> 0 Then K.Mods := K.Mods Or kmAlt;
          If P[0] And 16 <> 0 Then K.Mods := K.Mods Or kmCtrl;
          If P[0] And 64 <> 0 Then
            Begin
            If P[0] And 1 = 0 Then K.Act := maWheelUp Else K.Act := maWheelDown;
            End
          Else
            Begin
            K.Btn := (P[0] And 3) + 1;
            If K.Btn > 3 Then K.Btn := 0;
            If Fin = 'm' Then
              K.Act := maUp
            Else If P[0] And 32 <> 0 Then
              K.Act := maDrag
            Else
              K.Act := maDown;
            End;
          Next := True;
          End
        Else
          Next := Next(K, AtEnd);
        Exit;
        End;
      If Cnt >= 1 Then
        Mods := ModsOf(P[1]);
      If (Fin = 'y') And (PreCh = '?') And (Pos('$', Inter) > 0) Then
        Begin                                         {the answer to a query of a mode: ESC [ ? mode ; value $ y}
        K.Kind := kkReport;
        K.Code := 1;
        K.MX := P[0];
        K.MY := P[1];
        Next := True;
        Exit;
        End;
      If (Fin = 't') And (PreCh = #0) And (P[0] = 6) And (Cnt >= 2) Then
        Begin                                         {the size of a cell: ESC [ 6 ; height ; width t}
        K.Kind := kkReport;
        K.Code := 2;
        K.MX := P[2];
        K.MY := P[1];
        Next := True;
        Exit;
        End;
      If (Fin = '~') And (P[0] = 200) Then
        Begin
        InPaste := True;
        PasteText := '';
        Next := Next(K, AtEnd);                       {the text may already be there}
        Exit;
        End;
      If Fin = '~' Then
        N := KeyOfTilde(P[0])
      Else If Fin = 'Z' Then
        Begin
        N := kTab;
        Mods := Mods Or kmShift;
        End
      Else If Fin = 'u' Then
        Begin                                         {CSI code ; mods u (the fixterms / kitty form)}
        If P[0] = 27 Then
          Begin K.Kind := kkKey; K.Code := kEsc; K.Mods := Mods; Next := True; End
        Else If P[0] = 13 Then
          Begin K.Kind := kkKey; K.Code := kEnter; K.Mods := Mods; Next := True; End
        Else If P[0] = 9 Then
          Begin K.Kind := kkKey; K.Code := kTab; K.Mods := Mods; Next := True; End
        Else If P[0] = 127 Then
          Begin K.Kind := kkKey; K.Code := kBack; K.Mods := Mods; Next := True; End
        Else If P[0] >= 32 Then
          Begin K.Kind := kkChar; K.Ch := P[0]; K.Mods := Mods; Next := True; End;
        Exit;
        End
      Else
        N := KeyOfFinal(Fin);
      If N <> 0 Then
        Begin
        K.Kind := kkKey;
        K.Code := N;
        K.Mods := Mods;
        Next := True;
        End
      Else
        Next := Next(K, AtEnd);                       {a sequence that means nothing: dropped, go on with what follows}
      Exit;
      End;
    { ESC and a character: Alt }
    If Not TakeChar(2, I, Cp) Then
      Exit;
    Delete(Buf, 1, 1 + I);
    Mods := kmAlt;
    If Cp = 127 Then
      Begin K.Kind := kkKey; K.Code := kBack; K.Mods := Mods; End
    Else If Cp = 13 Then
      Begin K.Kind := kkKey; K.Code := kEnter; K.Mods := Mods; End
    Else If Cp = 9 Then
      Begin K.Kind := kkKey; K.Code := kTab; K.Mods := Mods; End
    Else If (Cp >= 1) And (Cp <= 26) Then
      Begin K.Kind := kkChar; K.Ch := Cp + 96; K.Mods := Mods Or kmCtrl; End
    Else If (Cp >= 28) And (Cp <= 31) Then
      Begin K.Kind := kkChar; K.Ch := Cp + 64; K.Mods := Mods Or kmCtrl; End      {Ctrl+\ ] ^ _ with Alt}
    Else
      Begin K.Kind := kkChar; K.Ch := Cp; K.Mods := Mods; End;
    Next := True;
    Exit;
    End;
  Case B Of
    13: Begin K.Kind := kkKey; K.Code := kEnter; End;
    10:
      If CtrlJIsKey Then
        Begin K.Kind := kkChar; K.Ch := Ord('j'); K.Mods := kmCtrl; End
      Else
        Begin K.Kind := kkKey; K.Code := kEnter; End;
    9: Begin K.Kind := kkKey; K.Code := kTab; End;
    8, 127: Begin K.Kind := kkKey; K.Code := kBack; End;
    0: Begin K.Kind := kkChar; K.Ch := 32; K.Mods := kmCtrl; End;
    1..7, 11, 12, 14..26:
      Begin
      K.Kind := kkChar;
      K.Ch := B + 96;
      K.Mods := kmCtrl;
      End;
    28..31: Begin K.Kind := kkChar; K.Ch := B + 64; K.Mods := kmCtrl; End;      {Ctrl+\ ] ^ _}
  Else
    Begin
    If Not TakeChar(1, I, Cp) Then
      Exit;
    Delete(Buf, 1, I);
    K.Kind := kkChar;
    K.Ch := Cp;
    Next := True;
    Exit;
    End;
  End;
  Delete(Buf, 1, 1);
  Next := True;
  End;


End.
