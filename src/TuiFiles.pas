{ SPDX-License-Identifier: GPL-3.0-or-later }
Unit TuiFiles;   {mktui: a file chooser: folders and files in a menu}

{$I Tui.Def}

Interface

Uses TuiUi;

Function TuiChooseFile(Ui: TTuiUi; Const Title, StartDir, Exts: String; Var Path: String; ShowHidden: Boolean = False): Boolean;
{ A menu of the folder: "[ type a name ]", "..", the folders, the files with one of the extensions Exts (lower case, with the dot, separated by commas; '' is all files).  Enter on a folder goes in;
  on a file it is the answer; "[ type a name ]" asks for a path (for a save the name of a new file).  Names that start with a dot are left out unless ShowHidden.
  Windows: at the top of a drive ".." is "[ drives ]" and opens a menu of the drives (written for Windows 10, not tried there yet). }


Implementation

Uses SysUtils, Classes, {$IFDEF MSWINDOWS}Windows, {$ENDIF}MKFile, TuiCell;

{$IFDEF MSWINDOWS}
Function PickDrive(Ui: TTuiUi; Var Dir: String): Boolean;
  Var
    Mask: DWORD;
    I: Integer;
    Items: Array Of String;
    N: Integer;
  Begin
  PickDrive := False;
  Mask := GetLogicalDrives;
  SetLength(Items, 0);
  For I := 0 To 25 Do
    If Mask And (DWORD(1) Shl I) <> 0 Then
      Begin
      SetLength(Items, Length(Items) + 1);
      Items[High(Items)] := Chr(65 + I) + ':\';
      End;
  N := Ui.Menu('Drive', Items, 0);
  If N < 0 Then
    Exit;
  Dir := ExcludeTrailingPathDelimiter(Items[N]);
  PickDrive := True;
  End;
{$ENDIF}


Function TuiChooseFile(Ui: TTuiUi; Const Title, StartDir, Exts: String; Var Path: String; ShowHidden: Boolean = False): Boolean;
  Var
    Dir, T, Up: String;
    Dirs, Files: TStringList;
    Items: Array Of String;
    SR: TSearchRec;
    I, N, Sel: Integer;
    AtTop: Boolean;
  Begin
  TuiChooseFile := False;
  Dir := mfExpand(StartDir);
  If Not mfDirExists(Dir) Then
    Dir := mfExpand('.');
  Dir := ExcludeTrailingPathDelimiter(Dir);
  Sel := 0;
  Dirs := TStringList.Create;
  Files := TStringList.Create;
  Try
    While True Do
      Begin
      Dirs.Clear;
      Files.Clear;
      If mfFindFirst(Dir + PathDelim + '*', faAnyFile, SR) = 0 Then
        Begin
        Repeat
          If (SR.Name <> '.') And (SR.Name <> '..') And (ShowHidden Or (SR.Name[1] <> '.')) Then
            Begin
            If SR.Attr And faDirectory <> 0 Then
              Dirs.Add(SR.Name)
            Else If (Exts = '') Or (Pos(',' + LowerCase(ExtractFileExt(SR.Name)) + ',', ',' + Exts + ',') > 0) Then
              Files.Add(SR.Name);
            End;
        Until mfFindNext(SR) <> 0;
        mfFindClose(SR);
        End;
      Dirs.Sort;
      Files.Sort;
      Up := ExtractFileDir(Dir);
      AtTop := (Up = '') Or (Up = Dir);
      SetLength(Items, 2 + Dirs.Count + Files.Count);
      Items[0] := '[ type a name ]';
      {$IFDEF MSWINDOWS}
      If AtTop Then Items[1] := '[ drives ]' Else
      {$ENDIF}
      Items[1] := '..';
      For I := 0 To Dirs.Count - 1 Do
        Items[2 + I] := Dirs[I] + PathDelim;
      For I := 0 To Files.Count - 1 Do
        Items[2 + Dirs.Count + I] := Files[I];
      T := Title + ': ' + Dir;
      If TuiTextWidth(T) > 50 Then
        T := Title + ': ...' + TuiTextTail(Dir, 41);
      N := Ui.Menu(T, Items, Sel);
      If N < 0 Then
        Exit;
      Sel := 0;
      If N = 0 Then
        Begin
        T := Dir + PathDelim;
        If Ui.Input(Title, T, 250) And (T <> '') Then
          Begin
          Path := T;
          TuiChooseFile := True;
          End;
        Exit;
        End
      Else If N = 1 Then
        Begin
        {$IFDEF MSWINDOWS}
        If AtTop Then
          PickDrive(Ui, Dir)
        Else
        {$ENDIF}
        If Not AtTop Then Dir := ExcludeTrailingPathDelimiter(Up);
        End
      Else If N < 2 + Dirs.Count Then
        Dir := Dir + PathDelim + Dirs[N - 2]
      Else
        Begin
        Path := Dir + PathDelim + Files[N - 2 - Dirs.Count];
        TuiChooseFile := True;
        Exit;
        End;
      End;
  Finally
    Dirs.Free;
    Files.Free;
  End;
  End;


End.
