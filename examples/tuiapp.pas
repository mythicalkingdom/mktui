{ SPDX-License-Identifier: GPL-3.0-or-later }
Program TuiApp;   {mktui: a menu driven program with a settings "form", a file chooser and a settings file (the full example of docs/GUIDE.md)}

{$I Tui.Def}

Uses SysUtils, TuiCell, TuiKeys, TuiTerm, TuiScreen, TuiTheme, TuiUi, TuiForm, TuiFiles, TuiConf;

Type
  TApp = Class
    S: TTuiScreen;
    Ui: TTuiUi;
    Conf: TTuiConf;
    Name: String;                                    {the settings}
    Loud: Boolean;
    Accent: TTuiColour;
    LastFile: String;
    Pending: TTuiColour;                             {the colour the settings form is working on}
    Constructor Create(AScreen: TTuiScreen);
    Destructor Destroy; Override;
    Procedure DrawBase;                              {what is behind every widget}
    Procedure LoadSettings;
    Procedure SaveSettings;
    Procedure PickAccent(Form: TTuiForm; Index: Integer);
    Procedure SettingsForm;
    Procedure PickFile;
    Procedure About;
    Function  Quit: Boolean;
    Procedure Run;
    End;


Constructor TApp.Create(AScreen: TTuiScreen);
  Begin
  Inherited Create;
  S := AScreen;
  Ui := TTuiUi.Create(S, @DrawBase);
  Conf := TTuiConf.Create('tuiapp');                 {~/.config/tuiapp, or %APPDATA%\tuiapp; the environment variable TUIAPP_CONFIG names another file}
  Name := 'world';
  Loud := False;
  Accent := TuiIndex(4);
  LastFile := '';
  LoadSettings;
  End;


Destructor TApp.Destroy;
  Begin
  Conf.Free;
  Ui.Free;
  Inherited Destroy;
  End;


Procedure TApp.LoadSettings;
  Begin
  Conf.Load;                                         {no file: the defaults above stay}
  Name := Conf.Get('name', Name);
  Loud := Conf.GetInt('loud', Ord(Loud)) <> 0;
  TuiParseColour(Conf.Get('accent', ''), Accent);    {bad or missing text leaves Accent as it is}
  LastFile := Conf.Get('lastfile', '');
  Conf.LoadTheme;                                    {theme.<role> lines: the user can restyle the program without a rebuild}
  End;


Procedure TApp.SaveSettings;
  Begin
  Conf.SetValue('name', Name);
  Conf.SetInt('loud', Ord(Loud));
  Conf.SetValue('accent', TuiColourText(Accent));
  Conf.SetValue('lastfile', LastFile);
  Conf.Save;
  End;


Procedure TApp.DrawBase;
  Begin
  S.Clear;
  TuiFillLook(S, 0, 0, S.Cols, TuiLook(TuiIndex(15), Accent, cfBold));
  TuiPutLook(S, 1, 0, TuiTextCut('tuiapp', S.Cols - 2), TuiLook(TuiIndex(15), Accent, cfBold));
  If S.Rows > 2 Then
    Begin
    TuiFillLook(S, 0, S.Rows - 1, S.Cols, Theme.Hint);
    TuiPutLook(S, 1, S.Rows - 1, TuiTextCut('Up Down Enter choose   Esc back', S.Cols - 2), Theme.Hint);
    End;
  End;


{ the colour field: F2 or Space on it opens the colour picker (the form calls this) }
Procedure TApp.PickAccent(Form: TTuiForm; Index: Integer);
  Begin
  If Ui.PickColour('Title bar colour', Pending) Then
    Form.Fields[Index].Text := TuiColourText(Pending);
  End;


Procedure TApp.SettingsForm;
  Var
    F: TTuiForm;
    I: Integer;
  Begin
  Pending := Accent;
  F := TTuiForm.Create('Settings');
  F.AddString('~N~ame', Name, 30, 'Used in the greeting');
  F.AddYesNo('~L~oud', Loud, 'Space or Y / N: greet in capitals');
  I := F.AddString('~C~olour', TuiColourText(Accent), 20, 'The title bar');
  F.Fields[I].ReadOnly := True;                     {shown, not typed: the picker sets it}
  F.Fields[I].OnPick := @PickAccent;
  If F.Run(Ui) Then                                 {OK: the values are in the fields; Esc: they are as they were}
    Begin
    Name := F.Fields[0].Text;
    Loud := F.Fields[1].Value <> 0;
    Accent := Pending;
    SaveSettings;
    End;
  F.Free;
  End;


Procedure TApp.PickFile;
  Var
    P: String;
  Begin
  P := LastFile;
  If Not TuiChooseFile(Ui, 'Choose a file', GetCurrentDir, '.txt,.pas,.md', P) Then
    Exit;
  LastFile := P;
  SaveSettings;
  Ui.Message('You chose', P);
  End;


Procedure TApp.About;
  Begin
  Ui.ShowText('About tuiapp', ['A small program made with mktui.', '', 'Settings are kept in', TuiTextTail(Conf.Path, 40)]);
  End;


Function TApp.Quit: Boolean;
  Begin
  Quit := Ui.YesNo('Really quit?', True);
  End;


Procedure TApp.Run;
  Var
    Greeting: String;
    Sel: Integer;
  Begin
  Sel := 0;
  Repeat
    Sel := Ui.Menu('Main menu', ['Greeting', 'Settings', 'Choose a file', 'About', 'Quit'], Sel);
    Case Sel Of
      0:
        Begin
        Greeting := 'Hello, ' + Name;
        If Loud Then Greeting := UpperCase(Greeting) + '!';
        Ui.Message('Greeting', Greeting);
        End;
      1: SettingsForm;
      2: PickFile;
      3: About;
      4, -1: If Quit Then Break;
    End;
    If Ui.Gone Then Break;                           {the terminal went away}
  Until False;
  End;


Var
  Scr: TTuiScreen;
  App: TApp;
  Cols, Rows: Integer;

Begin
  If Not TuiTermSize(Cols, Rows) Then
    Begin
    WriteLn('tuiapp: not a terminal');
    Halt(2);
    End;
  If Not TuiTermUtf8 And TuiTermLocaleSet Then
    Begin
    WriteLn('tuiapp: the locale is not UTF-8');
    Halt(2);
    End;
  Scr := TTuiScreen.Create(Cols, Rows, TuiTermDepth);
  Scr.Mouse := True;                                 {clicks and the wheel (off unless asked for)}
  If Not Scr.Open Then
    Begin
    WriteLn('tuiapp: cannot open the terminal');
    Halt(2);
    End;
  App := TApp.Create(Scr);
  App.Run;
  Scr.Close;
  App.Free;
  Scr.Free;
End.
