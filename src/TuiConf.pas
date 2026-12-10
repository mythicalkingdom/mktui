{ SPDX-License-Identifier: GPL-3.0-or-later }
Unit TuiConf;   {mktui: a settings file of lines key=value for any program}

{$I Tui.Def}

{
     ~/.config/<name> ($XDG_CONFIG_HOME/<name>; %APPDATA%\<name> on Windows); an environment variable names another file (default NAME_CONFIG, the name in capitals).
     Lines are key=value; keys are not case sensitive; a line that is not key=value is kept as it is and not looked at.  A file that cannot be read gives an empty list: the program
     uses its defaults.  Save writes the lines in the order they were read, new keys at the end, so a key of another version of the program (or an edit by hand) survives.
     The colours of the theme are kept under theme.<role> (TuiTheme).
}

Interface

Uses Classes;

Type
  TTuiConf = Class
    Path: String;                                         {'' when there is no place for the file (no HOME, no APPDATA)}
    Lines: TStringList;
    Constructor Create(Const AppName: String; Const EnvVar: String = '');   {the path from the name; EnvVar '' is NAME_CONFIG}
    Constructor CreateAt(Const APath: String);            {a file at this path}
    Destructor Destroy; Override;
    Function  Load: Boolean;                              {False when the file is not there or cannot be read (Lines is empty then)}
    Function  Save: Boolean;                              {makes the folder when needed; False when it cannot write}
    Function  Has(Const Key: String): Boolean;
    Function  Get(Const Key, Default: String): String;
    Procedure SetValue(Const Key, Value: String);         {an old line of the key is changed, a new key is added at the end}
    Function  GetInt(Const Key: String; Default: Integer): Integer;
    Procedure SetInt(Const Key: String; Value: Integer);
    Procedure Delete(Const Key: String);
    Procedure LoadTheme;                                  {every theme.<role> that is there and valid is set in Theme}
    Procedure SaveTheme;                                  {every role of Theme as theme.<role>}
    End;

Function TuiSettingsPath(Const AppName: String; Const EnvVar: String = ''): String;


Implementation

Uses SysUtils, MKFile, TuiTheme;

Function TuiSettingsPath(Const AppName: String; Const EnvVar: String = ''): String;
  Var
    D, E: String;
  Begin
  E := EnvVar;
  If E = '' Then
    E := UpperCase(AppName) + '_CONFIG';
  D := GetEnvironmentVariable(E);
  If D <> '' Then
    Begin
    TuiSettingsPath := D;
    Exit;
    End;
  {$IFDEF MSWINDOWS}
  D := GetEnvironmentVariable('APPDATA');
  If D = '' Then
    Begin
    TuiSettingsPath := '';
    Exit;
    End;
  TuiSettingsPath := IncludeTrailingPathDelimiter(D) + AppName;
  {$ELSE}
  D := GetEnvironmentVariable('XDG_CONFIG_HOME');
  If D = '' Then
    Begin
    D := GetEnvironmentVariable('HOME');
    If D = '' Then
      Begin
      TuiSettingsPath := '';
      Exit;
      End;
    D := IncludeTrailingPathDelimiter(D) + '.config';
    End;
  TuiSettingsPath := IncludeTrailingPathDelimiter(D) + AppName;
  {$ENDIF}
  End;


Constructor TTuiConf.Create(Const AppName: String; Const EnvVar: String = '');
  Begin
  CreateAt(TuiSettingsPath(AppName, EnvVar));
  End;


Constructor TTuiConf.CreateAt(Const APath: String);
  Begin
  Inherited Create;
  Path := APath;
  Lines := TStringList.Create;
  End;


Destructor TTuiConf.Destroy;
  Begin
  Lines.Free;
  Inherited Destroy;
  End;


Function TTuiConf.Load: Boolean;
  Begin
  Load := False;
  Lines.Clear;
  If (Path = '') Or (Not mfFileExists(Path)) Then
    Exit;
  Try
    mfLoadList(Lines, Path);
    Load := True;
  Except
    Lines.Clear;
  End;
  End;


Function TTuiConf.Save: Boolean;
  Var
    D: String;
  Begin
  Save := False;
  If Path = '' Then
    Exit;
  D := ExtractFileDir(Path);
  If (D <> '') And (Not mfDirExists(D)) Then
    If Not mfForceDirs(D) Then
      Exit;
  Try
    mfSaveList(Lines, Path);
    Save := True;
  Except
  End;
  End;


Function KeyOf(Const Line: String): String;               {the lower case key of a line; '' for a line that is not key=value}
  Var
    P: Integer;
  Begin
  P := Pos('=', Line);
  If P < 2 Then
    KeyOf := ''
  Else
    KeyOf := LowerCase(Trim(Copy(Line, 1, P - 1)));
  End;


Function Find(L: TStringList; Const Key: String): Integer;
  Var
    I: Integer;
    K: String;
  Begin
  K := LowerCase(Trim(Key));
  For I := 0 To L.Count - 1 Do
    If KeyOf(L[I]) = K Then
      Begin
      Find := I;
      Exit;
      End;
  Find := -1;
  End;


Function TTuiConf.Has(Const Key: String): Boolean;
  Begin
  Has := Find(Lines, Key) >= 0;
  End;


Function TTuiConf.Get(Const Key, Default: String): String;
  Var
    I: Integer;
  Begin
  I := Find(Lines, Key);
  If I < 0 Then
    Get := Default
  Else
    Get := Trim(Copy(Lines[I], Pos('=', Lines[I]) + 1, Length(Lines[I])));
  End;


Procedure TTuiConf.SetValue(Const Key, Value: String);
  Var
    I: Integer;
    L: String;
  Begin
  L := Trim(Key) + '=' + Value;
  I := Find(Lines, Key);
  If I < 0 Then
    Lines.Add(L)
  Else
    Lines[I] := L;
  End;


Function TTuiConf.GetInt(Const Key: String; Default: Integer): Integer;
  Begin
  GetInt := StrToIntDef(Get(Key, ''), Default);
  End;


Procedure TTuiConf.SetInt(Const Key: String; Value: Integer);
  Begin
  SetValue(Key, IntToStr(Value));
  End;


Procedure TTuiConf.Delete(Const Key: String);
  Var
    I: Integer;
  Begin
  I := Find(Lines, Key);
  If I >= 0 Then
    Lines.Delete(I);
  End;


Procedure TTuiConf.LoadTheme;
  Var
    R: TStringList;
    I: Integer;
  Begin
  R := TStringList.Create;
  Try
    R.Delimiter := ' ';
    R.StrictDelimiter := True;
    R.DelimitedText := TuiThemeRoles;
    For I := 0 To R.Count - 1 Do
      If Has('theme.' + R[I]) Then
        TuiThemeSet(R[I], Get('theme.' + R[I], ''));
  Finally
    R.Free;
  End;
  End;


Procedure TTuiConf.SaveTheme;
  Var
    R: TStringList;
    I: Integer;
  Begin
  R := TStringList.Create;
  Try
    R.Delimiter := ' ';
    R.StrictDelimiter := True;
    R.DelimitedText := TuiThemeRoles;
    For I := 0 To R.Count - 1 Do
      SetValue('theme.' + R[I], TuiThemeGet(R[I]));
  Finally
    R.Free;
  End;
  End;


End.
