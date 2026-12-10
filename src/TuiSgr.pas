{ SPDX-License-Identifier: GPL-3.0-or-later }
Unit TuiSgr;   {mktui: the SGR colour sequences of a cell look, cut to the colour depth of the terminal}

{$I Tui.Def}

{
     Depth: 0 = 16 colours, 1 = 256, 2 = 24 bit.  A colour the terminal has not is the nearest of those it has (MKExtColor); the cells keep their colour.
     Used by the screen (TuiScreen) and by programs that write a look to a file (mkdraw8's .utf format).
}

Interface

Uses TuiCell;

Function TuiColCode(C: TTuiColour; Back: Boolean; Depth: Byte): String;       {the parameters of one colour for SGR (30..37, 90..97, 38;5;n, 38;2;r;g;b ...); '' for the default colour}
Function TuiSgrOf(Fg, Bg: TTuiColour; Flags: Byte; Depth: Byte): String;      {ESC[0;...m for a look}


Implementation

Uses SysUtils, MKExtColor;

Const
  Esc = #27;


Function TuiColCode(C: TTuiColour; Back: Boolean; Depth: Byte): String;
  Var
    K: Byte;
    N, R, G, B: Byte;
    Base: Integer;
  Begin
  TuiColCode := '';
  K := TuiKind(C);
  If K = ckDefault Then
    Exit;
  If K = ckRgb Then
    Begin
    R := (C Shr 16) And $FF;
    G := (C Shr 8) And $FF;
    B := C And $FF;
    Case Depth Of
      0: N := Nearest16(R, G, B);
      1: N := RgbTo256(R, G, B);
    Else
      Begin
      If Back Then
        TuiColCode := '48;2;' + IntToStr(R) + ';' + IntToStr(G) + ';' + IntToStr(B)
      Else
        TuiColCode := '38;2;' + IntToStr(R) + ';' + IntToStr(G) + ';' + IntToStr(B);
      Exit;
      End;
    End;
    End
  Else
    Begin
    N := C And $FF;
    If (Depth = 0) And (N >= 16) Then
      Begin
      Index256Rgb(N, R, G, B);
      N := Nearest16(R, G, B);
      End;
    End;
  If Back Then
    Base := 40
  Else
    Base := 30;
  If N < 8 Then
    TuiColCode := IntToStr(Base + N)
  Else If N < 16 Then
    TuiColCode := IntToStr(Base + 60 + N - 8)
  Else If Back Then
    TuiColCode := '48;5;' + IntToStr(N)
  Else
    TuiColCode := '38;5;' + IntToStr(N);
  End;


Function TuiSgrOf(Fg, Bg: TTuiColour; Flags: Byte; Depth: Byte): String;
  Var
    S, T: String;
  Begin
  S := '0';
  If Flags And cfBold <> 0 Then S := S + ';1';
  If Flags And cfDim <> 0 Then S := S + ';2';
  If Flags And cfItalic <> 0 Then S := S + ';3';
  If Flags And cfUnderline <> 0 Then S := S + ';4';
  If Flags And cfBlink <> 0 Then S := S + ';5';
  If Flags And cfReverse <> 0 Then S := S + ';7';
  T := TuiColCode(Fg, False, Depth);
  If T <> '' Then S := S + ';' + T;
  T := TuiColCode(Bg, True, Depth);
  If T <> '' Then S := S + ';' + T;
  If S = '0' Then
    TuiSgrOf := Esc + '[0m'
  Else
    TuiSgrOf := Esc + '[' + S + 'm';
  End;


End.
