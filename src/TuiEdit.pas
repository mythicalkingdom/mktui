{ SPDX-License-Identifier: GPL-3.0-or-later }
Unit TuiEdit;   {mktui: the line editor inside Input and the fields of a form: UTF-8 text edited by characters, drawn in columns}

{$I Tui.Def}

{
     TTuiEdit keeps the text as code points, so the cursor moves by characters and a wide character takes two columns.  It does not read keys itself: the caller hands it a key (Key) and draws it
     (Draw); that way the same editor serves a window of its own (Input) and a field among others (TuiForm).  Typing, paste, Left / Right, Home / End, Backspace, Delete and Ctrl-U are handled;
     Enter, Esc, Tab and the rest are left to the caller.  Control characters are never inserted.
}

Interface

Uses TuiCell, TuiKeys, TuiScreen, TuiTheme;

Type
  TTuiEdit = Class
    MaxChars: Integer;                                       {the most characters (code points)}
    Filter: String;                                          {the characters that may be typed (UTF-8); '' = any}
    Mask: Boolean;                                           {Draw shows * for every character}
    Constructor Create(AMaxChars: Integer);
    Procedure SetText(Const S: String);                      {the text; the cursor goes to the end}
    Function  Text: String;
    Function  Count: Integer;                                {characters}
    Function  Key(Const K: TTuiKey): Boolean;                {True when the key was an editing key and has been used}
    Procedure Draw(S: TTuiScreen; X, Y, W: Integer; Const L: TTuiLook; Focused: Boolean);   {W columns at X, Y; Focused: the screen cursor is put in it}
    Private
    Chars: Array Of LongWord;
    N, Pos, Left: Integer;
    Allowed: Array Of LongWord;
    Procedure Ins(U: LongWord);
    Procedure Del(At: Integer);
    Function  ColsOf(A, B: Integer): Integer;
    Function  Ok(U: LongWord): Boolean;
    End;


Implementation

Constructor TTuiEdit.Create(AMaxChars: Integer);
  Begin
  Inherited Create;
  MaxChars := AMaxChars;
  Filter := '';
  Mask := False;
  N := 0;
  Pos := 0;
  Left := 0;
  End;


Procedure TTuiEdit.SetText(Const S: String);
  Var
    I: Integer;
  Begin
  N := 0;
  SetLength(Chars, 0);
  I := 1;
  While I <= Length(S) Do
    Begin
    If N >= MaxChars Then
      Break;
    SetLength(Chars, N + 1);
    Chars[N] := TuiDecode(S, I);
    Inc(N);
    End;
  Pos := N;
  Left := 0;
  End;


Function TTuiEdit.Text: String;
  Var
    J: Integer;
  Begin
  Text := '';
  For J := 0 To N - 1 Do
    Text := Text + TuiEncode(Chars[J]);
  End;


Function TTuiEdit.Count: Integer;
  Begin
  Count := N;
  End;


Function TTuiEdit.ColsOf(A, B: Integer): Integer;
  Var
    T, Sum: Integer;
  Begin
  Sum := 0;
  For T := A To B - 1 Do
    If Mask Then Inc(Sum) Else Inc(Sum, TuiCharWidth(Chars[T]));
  ColsOf := Sum;
  End;


Function TTuiEdit.Ok(U: LongWord): Boolean;
  Var
    I, J: Integer;
  Begin
  If Filter = '' Then
    Begin
    Ok := True;
    Exit;
    End;
  If Length(Allowed) = 0 Then
    Begin
    I := 1;
    J := 0;
    While I <= Length(Filter) Do
      Begin
      SetLength(Allowed, J + 1);
      Allowed[J] := TuiDecode(Filter, I);
      Inc(J);
      End;
    End;
  Ok := False;
  For I := 0 To High(Allowed) Do
    If Allowed[I] = U Then
      Ok := True;
  End;


Procedure TTuiEdit.Ins(U: LongWord);
  Var
    T: Integer;
  Begin
  If (N >= MaxChars) Or (U < 32) Or Not Ok(U) Then
    Exit;
  SetLength(Chars, N + 1);
  For T := N DownTo Pos + 1 Do
    Chars[T] := Chars[T - 1];
  Chars[Pos] := U;
  Inc(N);
  Inc(Pos);
  End;


Procedure TTuiEdit.Del(At: Integer);
  Var
    T: Integer;
  Begin
  If (At < 0) Or (At >= N) Then
    Exit;
  For T := At To N - 2 Do
    Chars[T] := Chars[T + 1];
  Dec(N);
  SetLength(Chars, N);
  End;


Function TTuiEdit.Key(Const K: TTuiKey): Boolean;
  Var
    J: Integer;
  Begin
  Key := True;
  If K.Kind = kkChar Then
    Begin
    If K.Mods And (kmCtrl Or kmAlt) = 0 Then
      Ins(K.Ch)
    Else If (K.Mods = kmCtrl) And (K.Ch = Ord('u')) Then
      Begin N := 0; Pos := 0; Left := 0; SetLength(Chars, 0); End
    Else
      Key := False;
    End
  Else If K.Kind = kkPaste Then
    Begin
    J := 1;
    While J <= Length(K.Text) Do
      Ins(TuiDecode(K.Text, J));
    End
  Else If K.Kind = kkKey Then
    Case K.Code Of
      kLeft: If Pos > 0 Then Dec(Pos);
      kRight: If Pos < N Then Inc(Pos);
      kHome: Pos := 0;
      kEnd: Pos := N;
      kBack: If Pos > 0 Then Begin Del(Pos - 1); Dec(Pos); End;
      kDel: Del(Pos);
    Else
      Key := False;
    End
  Else
    Key := False;
  End;


Procedure TTuiEdit.Draw(S: TTuiScreen; X, Y, W: Integer; Const L: TTuiLook; Focused: Boolean);
  Var
    J, Used, CW: Integer;
    Shown: String;
  Begin
  If Pos < Left Then
    Left := Pos;
  If Left > N Then
    Left := N;
  CW := 1;
  If Pos < N Then
    Begin
    CW := ColsOf(Pos, Pos + 1);
    If CW < 1 Then CW := 1;
    End;
  While (Left < Pos) And (ColsOf(Left, Pos) + CW > W) Do
    Inc(Left);                                          {the cursor and the character under it show}
  Shown := '';
  Used := 0;
  For J := Left To N - 1 Do
    Begin
    If Mask Then CW := 1 Else CW := TuiCharWidth(Chars[J]);
    If Used + CW > W Then
      Break;
    Inc(Used, CW);
    If Mask Then Shown := Shown + '*' Else Shown := Shown + TuiEncode(Chars[J]);
    End;
  TuiFillLook(S, X, Y, W, L);
  TuiPutLook(S, X, Y, Shown, L);
  If Focused Then
    S.SetCursor(X + ColsOf(Left, Pos), Y, True);
  End;


End.
