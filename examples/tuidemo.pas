{ SPDX-License-Identifier: GPL-3.0-or-later }
Program TuiDemo;   {mktui: the smallest real program: a screen, keys, mouse, resize; q or Esc ends it}

{$I Tui.Def}

Uses SysUtils, TuiCell, TuiKeys, TuiTerm, TuiScreen, TuiTheme, TuiUi;

Type
  TDemo = Class
    Procedure Draw;
    End;

Var
  S: TTuiScreen;
  Ui: TTuiUi;
  Demo: TDemo;
  K: TTuiKey;
  Text: String;
  Col: TTuiColour;
  Cols, Rows, Depth, Resizes: Integer;
  Last, Info: String;
  Done: Boolean;


Function Describe(Const K: TTuiKey): String;
  Var
    M: String;
  Begin
  M := '';
  If K.Mods And kmCtrl <> 0 Then M := M + 'Ctrl+';
  If K.Mods And kmAlt <> 0 Then M := M + 'Alt+';
  If K.Mods And kmShift <> 0 Then M := M + 'Shift+';
  Case K.Kind Of
    kkChar: Describe := 'char ' + M + TuiEncode(K.Ch) + ' (U+' + IntToHex(K.Ch, 4) + ')';
    kkKey: Describe := 'key ' + M + IntToStr(K.Code);
    kkMouse: Describe := 'mouse action ' + IntToStr(K.Act) + ' button ' + IntToStr(K.Btn) + ' at ' + IntToStr(K.MX) + ',' + IntToStr(K.MY);
    kkPaste: Describe := 'paste of ' + IntToStr(Length(K.Text)) + ' bytes';
    kkResize: Describe := 'resize';
  Else
    Describe := 'other';
  End;
  End;


Procedure TDemo.Draw;
  Var
    X, Y, W: Integer;
  Begin
  S.Clear;
  Cols := S.Cols;
  Rows := S.Rows;
  If (Cols < 24) Or (Rows < 8) Then
    Begin
    S.PutText(0, 0, TuiTextCut('Terminal too small', Cols), TuiIndex(0), TuiIndex(7), 0);
    S.SetCursor(0, 0, False);
    Exit;
    End;
  S.PutText(2, 1, 'mktui demo', TuiIndex(15), TuiIndex(4), cfBold);
  S.PutText(2, 3, 'wide: ' + TuiEncode($6F22) + TuiEncode($5B57) + '  mark: e' + TuiEncode($301) + '  block: ' + TuiEncode($2588), 0, 0, 0);
  S.PutText(2, 4, TuiTextCut('last: ' + Last, Cols - 4), 0, 0, 0);
  S.PutText(2, 5, 'size ' + IntToStr(Cols) + 'x' + IntToStr(Rows) + '  depth ' + IntToStr(Depth) + '  resizes ' + IntToStr(Resizes), 0, 0, 0);
  W := Cols - 4;
  If W > 64 Then W := 64;
  For X := 0 To W - 1 Do                                 {a 24 bit colour bar}
    S.Next.Put(2 + X, 6, 32, 0, TuiRgb(X * 255 Div (W - 1), 255 - X * 255 Div (W - 1), 128), 0);
  S.PutText(2, Rows - 3, 'm menu  i input  a ask  t text  c colour', TuiIndex(0), TuiIndex(7), 0);
  S.PutText(2, Rows - 2, 'q or Esc ends', TuiIndex(0), TuiIndex(7), 0);
  S.SetCursor(2, 4, True);
  End;


Begin
  If Not TuiTermUtf8 And TuiTermLocaleSet Then
    Begin
    WriteLn('tuidemo: the locale is not UTF-8');
    Halt(2);
    End;
  If Not TuiTermSize(Cols, Rows) Then
    Begin
    WriteLn('tuidemo: not a terminal');
    Halt(2);
    End;
  Depth := TuiTermDepth;
  S := TTuiScreen.Create(Cols, Rows, Depth);
  S.Mouse := ParamStr(1) <> '-nomouse';
  If Not S.Open Then
    Begin
    WriteLn('tuidemo: cannot open the terminal');
    Halt(2);
    End;
  Resizes := 0;
  Last := '(none yet)';
  Text := '';
  Col := TuiIndex(4);
  Demo := TDemo.Create;
  Ui := TTuiUi.Create(S, @Demo.Draw);
  Done := False;
  While Not Done Do
    Begin
    Demo.Draw;
    S.Flush;
    If Not Ui.GetKey(K) Then
      Break;                                              {the terminal is gone}
    Last := Describe(K);
    Case K.Kind Of
      kkResize:
        Begin
        Inc(Resizes);                                   {Ui.GetKey has made the screen again}
        Cols := S.Cols;
        Rows := S.Rows;
        End;
      kkChar:
        If K.Mods = 0 Then
          Case K.Ch Of
            Ord('q'): Done := True;
            Ord('m'): Last := 'menu: ' + IntToStr(Ui.Menu('Menu', ['one', 'two ' + TuiEncode($6F22) + TuiEncode($5B57), 'three'], 0));
            Ord('i'): If Ui.Input('Type something', Text, 40) Then Last := 'input: ' + Text Else Last := 'input cancelled';
            Ord('a'): Last := 'ask: ' + Ui.Ask('Really?', 'YN');
            Ord('t'): Ui.Message('Text', 'a page of text' + #10 + 'second line');
            Ord('c'): If Ui.PickColour('Colour', Col) Then Last := 'colour: ' + TuiColourText(Col) Else Last := 'colour cancelled';
          End;
      kkKey: Done := K.Code = kEsc;
    End;
    End;
  S.Close;
  Ui.Free;
  Demo.Free;
  S.Free;
End.
