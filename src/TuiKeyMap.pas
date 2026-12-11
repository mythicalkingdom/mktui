{ SPDX-License-Identifier: GPL-3.0-or-later }
Unit TuiKeyMap;   {mktui: the names of keys ("Ctrl+S", "Shift+F2") and a table from keys to commands}
{$I Tui.Def}
{
     TuiKeyName makes the text of a key, TuiParseKey reads it back; TuiKeyEqual tells whether two keys are the same binding.  TTuiBindings is a table of
     keys to command numbers (the program's own: Ids are yours), so that one table serves the key handler, the menu shortcut text, a help screen and a user's
     own key file.  Several keys may run one command.  A key that arrives as a character (a letter with Ctrl or Alt) is matched without regard to case.
}
Interface

Uses TuiKeys;

Function TuiKeyName(Const K: TTuiKey): String;                             {'Ctrl+S', 'Alt+X', 'Shift+F2', 'Ctrl+Shift+Left', 'Enter', 'Space', 'a'; '' for a mouse or other event}
Function TuiParseKey(Const S: String; Var K: TTuiKey): Boolean;            {the reverse; case does not matter; also '^S', 'Del', 'Delete', 'PageUp', 'Return', 'Escape', 'BS'}
Function TuiKeyEqual(Const A, B: TTuiKey): Boolean;

Type
  TTuiBinding = Record
    Key: TTuiKey;
    Id: Integer;
    Name: String;                       {a name for the command ('save'), for a user's key file; '' = none}
    Help: String;                       {a line for a help screen}
    End;

  TTuiBindings = Class
    Items: Array Of TTuiBinding;
    Function  Add(Const KeyText: String; Id: Integer; Const Name: String = ''; Const Help: String = ''): Boolean;   {False: the key text is not a key, or the key is bound already (nothing is added)}
    Function  AddKey(Const K: TTuiKey; Id: Integer; Const Name: String = ''; Const Help: String = ''): Boolean;
    Function  Find(Const K: TTuiKey): Integer;                  {the command of a key, -1 when it is not bound}
    Function  KeyText(Id: Integer): String;                     {the first key of a command, as text ('' when it has none): menu shortcut text}
    Function  KeysText(Id: Integer): String;                    {all its keys: 'F10, Alt+M'}
    Function  IdOf(Const Name: String): Integer;                {the command with that name (case does not matter), -1 when there is none}
    Function  Rebind(Id: Integer; Const KeyTexts: String): Boolean;      {replace the keys of a command by those in the text, separated by commas; False (nothing changed) if one is not a key or is another command's}
    Function  RebindName(Const Name, KeyTexts: String): Boolean;
    Function  Load(Const Lines: Array Of String): Integer;      {a user's key file: lines 'name = Ctrl+S, F2' (# starts a comment); returns the number of lines that were not used}
    Procedure Remove(Id: Integer);
    Function  Count: Integer;
    End;

Implementation

Uses SysUtils, TuiCell;

Const
  KeyNames: Array[1..14] Of String = ('Up', 'Down', 'Right', 'Left', 'Home', 'End', 'PgUp', 'PgDn', 'Ins', 'Del', 'Backspace', 'Enter', 'Tab', 'Esc');


Function Fold(U: LongWord): LongWord;
  Begin
  If (U >= Ord('A')) And (U <= Ord('Z')) Then Fold := U + 32 Else Fold := U;
  End;


Function TuiKeyName(Const K: TTuiKey): String;
  Var
    P: String;
  Begin
  P := '';
  If K.Mods And kmCtrl <> 0 Then P := P + 'Ctrl+';
  If K.Mods And kmAlt <> 0 Then P := P + 'Alt+';
  If K.Mods And kmShift <> 0 Then P := P + 'Shift+';
  Case K.Kind Of
    kkKey:
      If (K.Code >= kUp) And (K.Code <= kEsc) Then
        TuiKeyName := P + KeyNames[K.Code]
      Else If (K.Code >= kF1) And (K.Code <= kF12) Then
        TuiKeyName := P + 'F' + IntToStr(K.Code - kF1 + 1)
      Else
        TuiKeyName := '';
    kkChar:
      If K.Ch = 32 Then
        TuiKeyName := P + 'Space'
      Else If (K.Mods And (kmCtrl Or kmAlt) <> 0) Then
        TuiKeyName := P + UpperCase(TuiEncode(K.Ch))       {Ctrl+S, Alt+X: a letter in capitals}
      Else
        TuiKeyName := P + TuiEncode(K.Ch);
  Else
    TuiKeyName := '';
  End;
  End;


Function TuiParseKey(Const S: String; Var K: TTuiKey): Boolean;
  Var
    T, L, Rest: String;
    M: Byte;
    I, N: Integer;
    Found: Boolean;
    U: LongWord;
  Begin
  TuiParseKey := False;
  FillChar(K, SizeOf(K), 0);
  T := Trim(S);
  If T = '' Then Exit;
  M := 0;
  If (Length(T) >= 2) And (T[1] = '^') And (Length(T) = 2) Then
    Begin
    M := kmCtrl;
    T := Copy(T, 2, 1);
    End;
  Repeat
    Found := False;
    L := LowerCase(T);
    If (Copy(L, 1, 5) = 'ctrl+') And (Length(T) > 5) Then Begin M := M Or kmCtrl; Delete(T, 1, 5); Found := True; End
    Else If (Copy(L, 1, 4) = 'alt+') And (Length(T) > 4) Then Begin M := M Or kmAlt; Delete(T, 1, 4); Found := True; End
    Else If (Copy(L, 1, 6) = 'shift+') And (Length(T) > 6) Then Begin M := M Or kmShift; Delete(T, 1, 6); Found := True; End;
  Until Not Found;
  L := LowerCase(T);
  K.Kind := kkKey;
  K.Mods := M;
  For I := 1 To 14 Do
    If L = LowerCase(KeyNames[I]) Then
      Begin
      K.Code := I;
      TuiParseKey := True;
      Exit;
      End;
  If L = 'delete' Then K.Code := kDel
  Else If L = 'insert' Then K.Code := kIns
  Else If L = 'pageup' Then K.Code := kPgUp
  Else If L = 'pagedown' Then K.Code := kPgDn
  Else If (L = 'back') Or (L = 'bs') Then K.Code := kBack
  Else If L = 'return' Then K.Code := kEnter
  Else If L = 'escape' Then K.Code := kEsc;
  If K.Code <> 0 Then
    Begin
    TuiParseKey := True;
    Exit;
    End;
  If (L[1] = 'f') And (Length(L) >= 2) And (Length(L) <= 3) Then
    Begin
    N := StrToIntDef(Copy(L, 2, 2), 0);
    If (N >= 1) And (N <= 12) Then
      Begin
      K.Code := kF1 + N - 1;
      TuiParseKey := True;
      Exit;
      End;
    End;
  K.Kind := kkChar;
  If L = 'space' Then
    U := 32
  Else
    Begin
    I := 1;
    U := TuiDecode(T, I);
    If (I <= Length(T)) Or (U = 0) Then
      Begin
      K.Kind := kkNone;
      Exit;
      End;
    End;
  If M And (kmCtrl Or kmAlt) <> 0 Then
    Begin
    U := Fold(U);
    M := M And (kmCtrl Or kmAlt);                    {Shift is not told apart on a character}
    If M And kmCtrl <> 0 Then
      Begin                                          {a terminal sends these control keys as the same byte: Ctrl+M is Enter ...}
      K.Kind := kkKey;
      K.Mods := M And Not kmCtrl;
      Case U Of
        Ord('i'): K.Code := kTab;
        Ord('m'): K.Code := kEnter;
        Ord('j'):
          If TuiCtrlJIsKey Then
            Begin K.Kind := kkChar; K.Mods := M; End         {Ctrl+J is its own key}
          Else
            K.Code := kEnter;
        Ord('h'): K.Code := kBack;
        Ord('['): K.Code := kEsc;
      Else
        K.Kind := kkChar;
        K.Mods := M;
        If U = Ord('@') Then U := 32;                {... and Ctrl+@ is Ctrl+Space}
      End;
      If K.Kind = kkKey Then
        Begin
        TuiParseKey := True;
        Exit;
        End;
      End;
    End
  Else If M And kmShift <> 0 Then
    Begin
    If (U >= Ord('a')) And (U <= Ord('z')) Then Dec(U, 32);
    M := 0;
    End;
  K.Ch := U;
  K.Mods := M;
  TuiParseKey := True;
  End;


Function TuiKeyEqual(Const A, B: TTuiKey): Boolean;
  Begin
  TuiKeyEqual := False;
  If A.Kind <> B.Kind Then Exit;
  Case A.Kind Of
    kkKey: TuiKeyEqual := (A.Code = B.Code) And (A.Mods = B.Mods);
    kkChar:
      If (A.Mods Or B.Mods) And (kmCtrl Or kmAlt) <> 0 Then
        TuiKeyEqual := (Fold(A.Ch) = Fold(B.Ch)) And ((A.Mods And (kmCtrl Or kmAlt)) = (B.Mods And (kmCtrl Or kmAlt)))
      Else
        TuiKeyEqual := A.Ch = B.Ch;
  End;
  End;


Function TTuiBindings.Count: Integer;
  Begin
  Count := Length(Items);
  End;


Function TTuiBindings.Find(Const K: TTuiKey): Integer;
  Var
    I: Integer;
  Begin
  Find := -1;
  For I := 0 To High(Items) Do
    If TuiKeyEqual(Items[I].Key, K) Then
      Begin
      Find := Items[I].Id;
      Exit;
      End;
  End;


Function TTuiBindings.AddKey(Const K: TTuiKey; Id: Integer; Const Name, Help: String): Boolean;
  Var
    I: Integer;
  Begin
  AddKey := False;
  If (K.Kind <> kkKey) And (K.Kind <> kkChar) Then Exit;
  For I := 0 To High(Items) Do
    If TuiKeyEqual(Items[I].Key, K) Then Exit;
  I := Length(Items);
  SetLength(Items, I + 1);
  Items[I].Key := K;
  Items[I].Id := Id;
  Items[I].Name := Name;
  Items[I].Help := Help;
  AddKey := True;
  End;


Function TTuiBindings.Add(Const KeyText: String; Id: Integer; Const Name, Help: String): Boolean;
  Var
    K: TTuiKey;
  Begin
  Add := TuiParseKey(KeyText, K) And AddKey(K, Id, Name, Help);
  End;


Function TTuiBindings.KeyText(Id: Integer): String;
  Var
    I: Integer;
  Begin
  KeyText := '';
  For I := 0 To High(Items) Do
    If Items[I].Id = Id Then
      Begin
      KeyText := TuiKeyName(Items[I].Key);
      Exit;
      End;
  End;


Function TTuiBindings.KeysText(Id: Integer): String;
  Var
    I: Integer;
  Begin
  KeysText := '';
  For I := 0 To High(Items) Do
    If Items[I].Id = Id Then
      Begin
      If KeysText <> '' Then KeysText := KeysText + ', ';
      KeysText := KeysText + TuiKeyName(Items[I].Key);
      End;
  End;


Function TTuiBindings.IdOf(Const Name: String): Integer;
  Var
    I: Integer;
  Begin
  IdOf := -1;
  If Name = '' Then Exit;
  For I := 0 To High(Items) Do
    If SameText(Items[I].Name, Name) Then
      Begin
      IdOf := Items[I].Id;
      Exit;
      End;
  End;


Procedure TTuiBindings.Remove(Id: Integer);
  Var
    I, J: Integer;
  Begin
  J := 0;
  For I := 0 To High(Items) Do
    If Items[I].Id <> Id Then
      Begin
      Items[J] := Items[I];
      Inc(J);
      End;
  SetLength(Items, J);
  End;


Function TTuiBindings.Rebind(Id: Integer; Const KeyTexts: String): Boolean;
  Var
    Keys: Array Of TTuiKey;
    I, J, P, N: Integer;
    Part, Name, Help: String;
    K: TTuiKey;
    Old: Array Of TTuiBinding;
  Begin
  Rebind := False;
  Name := '';
  Help := '';
  For I := 0 To High(Items) Do
    If Items[I].Id = Id Then
      Begin
      Name := Items[I].Name;
      Help := Items[I].Help;
      Break;
      End;
  N := 0;
  Part := KeyTexts;
  Repeat
    Part := TrimLeft(Part);
    If Part = '' Then Exit;
    P := 2;                                           {a comma is a separator, except as the key itself (',' or 'Alt+,')}
    While (P <= Length(Part)) And ((Part[P] <> ',') Or (Part[P - 1] = '+')) Do
      Inc(P);
    If Not TuiParseKey(Copy(Part, 1, P - 1), K) Then Exit;
    J := Find(K);
    If (J >= 0) And (J <> Id) Then Exit;
    SetLength(Keys, N + 1);
    Keys[N] := K;
    Inc(N);
    Delete(Part, 1, P);
  Until Part = '';
  Old := Copy(Items, 0, Length(Items));
  Remove(Id);
  For I := 0 To N - 1 Do
    If Not AddKey(Keys[I], Id, Name, Help) Then
      Begin
      Items := Old;                                   {a key twice in the text}
      Exit;
      End;
  Rebind := True;
  End;


Function TTuiBindings.RebindName(Const Name, KeyTexts: String): Boolean;
  Var
    Id: Integer;
  Begin
  Id := IdOf(Name);
  RebindName := (Id >= 0) And Rebind(Id, KeyTexts);
  End;


Function TTuiBindings.Load(Const Lines: Array Of String): Integer;
  Var
    I, P: Integer;
    S: String;
  Begin
  Load := 0;
  For I := 0 To High(Lines) Do
    Begin
    S := Lines[I];
    P := Pos('#', S);
    If P > 0 Then S := Copy(S, 1, P - 1);
    S := Trim(S);
    If S = '' Then Continue;
    P := Pos('=', S);
    If (P < 2) Or Not RebindName(Trim(Copy(S, 1, P - 1)), Trim(Copy(S, P + 1, Length(S)))) Then
      Inc(Load);
    End;
  End;


End.
