{ SPDX-License-Identifier: GPL-3.0-or-later }
Program TuiBar;   {mktui: a program with a menu bar, a form and a file chooser (the example of "Menu bars" in docs/GUIDE.md)}

{$I Tui.Def}

Uses SysUtils, TuiCell, TuiKeys, TuiTerm, TuiScreen, TuiTheme, TuiUi, TuiForm, TuiMenuBar, TuiFiles;

Const
  cmOpen = 1; cmQuit = 2; cmSettings = 3; cmWrap = 4; cmAbout = 5;

Type
  TApp = Class
    S: TTuiScreen;
    Ui: TTuiUi;
    Bar: TTuiMenuBar;
    Title: String;                                   {the settings}
    Wrap: Boolean;
    FileName: String;
    Constructor Create(AScreen: TTuiScreen);
    Destructor Destroy; Override;
    Procedure Draw;                                  {the base layer: the bar, the text}
    Procedure Settings;
    Procedure Command(Id: Integer);
    Procedure Run;
    End;


Constructor TApp.Create(AScreen: TTuiScreen);
  Var
    M: Integer;
  Begin
  Inherited Create;
  S := AScreen;
  Ui := TTuiUi.Create(S, @Draw);
  Title := 'Untitled';
  Wrap := True;
  FileName := '(no file)';
  Bar := TTuiMenuBar.Create;
  M := Bar.AddMenu('~F~ile');
  Bar.AddItem(M, '~O~pen ...', 'Ctrl+O', cmOpen);
  Bar.AddSeparator(M);
  Bar.AddItem(M, 'E~x~it', 'Alt+X', cmQuit);
  M := Bar.AddMenu('~O~ptions');
  Bar.AddItem(M, '~S~ettings ...', '', cmSettings);
  Bar.AddItem(M, '~W~ord wrap', '', cmWrap);
  M := Bar.AddMenu('~H~elp');
  Bar.AddItem(M, '~A~bout', 'F1', cmAbout);
  Bar.SetChecked(cmWrap, Wrap);
  End;


Destructor TApp.Destroy;
  Begin
  Bar.Free;
  Ui.Free;
  Inherited Destroy;
  End;


Procedure TApp.Draw;
  Begin
  S.Clear;
  Bar.Draw(S);
  S.PutText(2, 2, TuiTextCut('Title: ' + Title, S.Cols - 4), 0, 0, 0);
  S.PutText(2, 3, TuiTextCut('File:  ' + FileName, S.Cols - 4), 0, 0, 0);
  If Wrap Then S.PutText(2, 4, 'Word wrap is on', 0, 0, 0) Else S.PutText(2, 4, 'Word wrap is off', 0, 0, 0);
  S.PutText(2, S.Rows - 1, 'F10 menu   Alt+letter   Alt+X quit', TuiIndex(0), TuiIndex(7), 0);
  S.SetCursor(0, 0, False);
  End;


Procedure TApp.Settings;
  Var
    F: TTuiForm;
  Begin
  F := TTuiForm.Create('Settings');
  F.AddString('~T~itle', Title, 30, 'Shown on the main screen');
  F.AddYesNo('~W~ord wrap', Wrap, 'Space or Y / N');
  If F.Run(Ui) Then
    Begin
    Title := F.Fields[0].Text;
    Wrap := F.Fields[1].Value <> 0;
    Bar.SetChecked(cmWrap, Wrap);
    End;
  F.Free;
  End;


Procedure TApp.Command(Id: Integer);
  Begin
  Case Id Of
    cmOpen: TuiChooseFile(Ui, 'Open', GetCurrentDir, '.txt,.pas,.md', FileName);
    cmSettings: Settings;
    cmWrap: Begin Wrap := Not Wrap; Bar.SetChecked(cmWrap, Wrap); End;
    cmAbout: Ui.Message('About', 'tuibar, a small program made with mktui.');
  End;
  End;


Procedure TApp.Run;
  Var
    K: TTuiKey;
    M, Id: Integer;
  Begin
  While True Do
    Begin
    Draw;
    S.Flush;
    If Not Ui.GetKey(K) Then
      Break;
    M := Bar.Opens(K);                               {F10, Alt+letter, a click on a title}
    If M >= 0 Then
      Begin
      Id := Bar.Run(Ui, M);
      If Id = cmQuit Then Break;
      Command(Id);
      End
    Else If (K.Kind = kkChar) And (K.Mods = kmCtrl) And (K.Ch = Ord('o')) Then
      Command(cmOpen)
    Else If (K.Kind = kkChar) And (K.Mods = kmAlt) And (K.Ch = Ord('x')) Then
      Break
    Else If (K.Kind = kkKey) And (K.Code = kF1) Then
      Command(cmAbout);
    End;
  End;


Var
  Scr: TTuiScreen;
  App: TApp;
  Cols, Rows: Integer;

Begin
  If Not TuiTermSize(Cols, Rows) Then
    Begin
    WriteLn('tuibar: not a terminal');
    Halt(2);
    End;
  Scr := TTuiScreen.Create(Cols, Rows, TuiTermDepth);
  Scr.Mouse := True;
  If Not Scr.Open Then
    Halt(2);
  App := TApp.Create(Scr);
  App.Run;
  Scr.Close;
  App.Free;
  Scr.Free;
End.
