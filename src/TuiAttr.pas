{ SPDX-License-Identifier: GPL-3.0-or-later }
Unit TuiAttr;   {mktui: the colour picker for a DOS text attribute (16 foreground colours by 8 backgrounds)}

{$I Tui.Def}

{
     Programs that keep colours the DOS way (one byte: bits 0..3 the foreground, bits 4..6 the background, as in the screens and menus of a BBS) can show them with TuiAttrColour and let the user
     choose with TuiPickAttr.  The DOS colour numbers (0 black, 1 blue, 2 green, 3 cyan, 4 red, 5 magenta, 6 brown, 7 grey ...) are not the ANSI ones (1 is red): TuiDosColour converts to the
     palette index mktui draws with.  Bit 7 (blink, or a bright background) is not offered and is kept as it was.

     The picker is a grid of 16 columns (foreground) by 8 rows (background); each cell shows "*" in its own colours.  Arrow keys, Home / End, a click move, Enter (or a double click) takes it, Esc
     leaves.  Under the grid: a sample of text in the colours chosen and the numbers.
}

Interface

Uses TuiCell, TuiKeys, TuiScreen, TuiTheme, TuiUi;

Function TuiDosColour(N: Integer): TTuiColour;              {DOS colour 0..15 as a colour to draw with}
Function TuiAttrFg(Attr: Byte): TTuiColour;
Function TuiAttrBg(Attr: Byte): TTuiColour;
Function TuiPickAttr(Ui: TTuiUi; Const Title: String; Var Attr: Byte): Boolean;


Implementation

Uses SysUtils;

Const
  DosToIndex: Array[0..15] Of Byte = (0, 4, 2, 6, 1, 5, 3, 7, 8, 12, 10, 14, 9, 13, 11, 15);
  CellW = 3;
  GridW = 16 * CellW;
  WinW = GridW + 6;
  WinH = 8 + 7;


Function TuiDosColour(N: Integer): TTuiColour;
  Begin
  TuiDosColour := TuiIndex(DosToIndex[N And 15]);
  End;


Function TuiAttrFg(Attr: Byte): TTuiColour;
  Begin
  TuiAttrFg := TuiDosColour(Attr And 15);
  End;


Function TuiAttrBg(Attr: Byte): TTuiColour;
  Begin
  TuiAttrBg := TuiDosColour((Attr Shr 4) And 7);
  End;


Function TuiPickAttr(Ui: TTuiUi; Const Title: String; Var Attr: Byte): Boolean;
  Var
    S: TTuiScreen;
    K: TTuiKey;
    Fg, Bg, X, Y, Row, Col, CX, CY: Integer;
    Done: Boolean;
    Info: String;
  Begin
  TuiPickAttr := False;
  S := Ui.S;
  Fg := Attr And 15;
  Bg := (Attr Shr 4) And 7;
  Done := False;
  While Not Done Do
    Begin
    Ui.Draw;
    If Ui.TooSmall(WinW, WinH) Then
      Begin
      S.Flush;
      If Not Ui.GetKey(K) Then Break;
      If (K.Kind = kkKey) And (K.Code = kEsc) Then Break;
      Continue;
      End;
    X := (S.Cols - WinW) Div 2;
    Y := (S.Rows - WinH) Div 2;
    Ui.Box(X, Y, WinW, WinH, Title);
    For Row := 0 To 7 Do
      For Col := 0 To 15 Do
        Begin
        CX := X + 3 + Col * CellW;
        CY := Y + 1 + Row;
        If (Row = Bg) And (Col = Fg) Then
          Begin
          S.PutText(CX, CY, '[', TuiDosColour(Col), TuiDosColour(Row), cfBold);
          S.PutText(CX + 1, CY, '*', TuiDosColour(Col), TuiDosColour(Row), cfBold);
          S.PutText(CX + 2, CY, ']', TuiDosColour(Col), TuiDosColour(Row), cfBold);
          End
        Else
          S.PutText(CX, CY, ' * ', TuiDosColour(Col), TuiDosColour(Row), 0);
        End;
    S.PutText(X + 3, Y + 10, ' Sample text ', TuiDosColour(Fg), TuiDosColour(Bg), 0);
    Info := 'foreground ' + IntToStr(Fg) + '  background ' + IntToStr(Bg) + '  attribute ' + IntToStr(Fg + Bg * 16) + ' ($' + IntToHex(Fg + Bg * 16, 2) + ')';
    TuiPutLook(S, X + 3, Y + 12, TuiTextCut(Info, WinW - 6), Theme.Normal);
    TuiPutLook(S, X + 3, Y + 13, 'arrows move  Enter ok  Esc cancel', Theme.Hint);
    S.SetCursor(0, 0, False);
    S.Flush;
    If Not Ui.GetKey(K) Then
      Break;
    If K.Kind = kkKey Then
      Case K.Code Of
        kEsc: Done := True;
        kEnter:
          Begin
          Attr := (Attr And $80) Or Byte(Fg) Or Byte(Bg Shl 4);
          TuiPickAttr := True;
          Done := True;
          End;
        kLeft: If Fg > 0 Then Dec(Fg);
        kRight: If Fg < 15 Then Inc(Fg);
        kUp: If Bg > 0 Then Dec(Bg);
        kDown: If Bg < 7 Then Inc(Bg);
        kHome: Begin Fg := 0; Bg := 0; End;
        kEnd: Begin Fg := 15; Bg := 7; End;
      End
    Else If K.Kind = kkMouse Then
      Begin
      If (K.Act = maDown) And (K.MX >= X + 3) And (K.MX < X + 3 + GridW) And (K.MY >= Y + 1) And (K.MY < Y + 9) Then
        Begin
        Fg := (K.MX - X - 3) Div CellW;
        Bg := K.MY - Y - 1;
        If K.Clicks >= 2 Then
          Begin
          Attr := (Attr And $80) Or Byte(Fg) Or Byte(Bg Shl 4);
          TuiPickAttr := True;
          Done := True;
          End;
        End
      Else If K.Act = maWheelUp Then
        Begin If Bg > 0 Then Dec(Bg); End
      Else If K.Act = maWheelDown Then
        Begin If Bg < 7 Then Inc(Bg); End;
      End;
    End;
  S.SetCursor(0, 0, False);
  End;


End.
