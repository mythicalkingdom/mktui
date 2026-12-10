{ SPDX-License-Identifier: GPL-3.0-or-later }
Program TuiMini;   {mktui: the smallest menu driven program (the first example of docs/GUIDE.md)}

{$I Tui.Def}

Uses SysUtils, TuiTerm, TuiScreen, TuiUi;

Var
  S: TTuiScreen;
  Ui: TTuiUi;
  Cols, Rows, Choice: Integer;
  Name: String;

Begin
  If Not TuiTermSize(Cols, Rows) Then
    Begin
    WriteLn('tuimini: not a terminal');
    Halt(2);
    End;
  S := TTuiScreen.Create(Cols, Rows, TuiTermDepth);
  If Not S.Open Then
    Halt(2);
  Ui := TTuiUi.Create(S, Nil);                       {Nil: nothing behind the widgets}
  Name := 'world';
  Repeat
    Choice := Ui.Menu('tuimini', ['Say hello', 'Change the name', 'Quit'], 0);
    Case Choice Of
      0: Ui.Message('Hello', 'Hello, ' + Name + '!');
      1: Ui.Input('Your name', Name, 30);
      2, -1: If Ui.YesNo('Quit?', True) Then Break;
    End;
  Until False;
  S.Close;
  Ui.Free;
  S.Free;
End.
