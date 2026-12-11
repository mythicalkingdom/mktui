{ SPDX-License-Identifier: GPL-3.0-or-later }
Unit TuiForm;   {mktui: a form: a window of labelled fields (text, number, hex, character, yes/no, choice, buttons) edited in place, with checks}

{$I Tui.Def}

{
     A form is data: the program adds fields (AddString, AddNumber, ...), calls Run, and reads the values back from Fields[].  Run is modal like the other widgets (TuiUi): it draws over the
     base layer of the Ui, reads keys, follows a resize, and returns True for OK (Enter on a field, or the OK button) and False for Esc or Cancel; on False every field has the value it had
     before Run.

     Keys: Tab / Down next field, Shift-Tab / Up the one before, PgDn / PgUp a page; Enter on a field = OK (all fields are checked first); Esc = Cancel; F2 = the field's OnPick (a chooser); Space
     = the same on a read-only field, toggles a yes/no, steps a choice (Left / Right / + / - too); Alt + the underlined letter of a label goes to that field (presses a button); text fields edit as Input
     does (TuiEdit).  Mouse: a click focuses a field (toggles a yes/no, steps a choice, presses a button); the wheel scrolls a form taller than the screen.

     Checks: a field is checked when the focus leaves it and, for every field, when OK is chosen.  A number must be in Min..Max, a hex field must be hex digits; the field's Check function may refuse
     the value with a message.  A failed check keeps the focus in that field and shows the message (theme role Error) until the next key.

     Layout: by default the labels are in a column on the left, the fields in a column next to it, one row each, in two or three columns of fields when the screen is not high enough for one, and
     scrolling when it is still not.  Place() puts a field at a position of its own (Row 1 is the first row inside the window; the window is then WinW wide).  Nothing assumes a screen size: a screen
     smaller than the least the form needs shows "Terminal too small" (Esc leaves).
}

Interface

Uses TuiCell, TuiKeys, TuiScreen, TuiTheme, TuiEdit, TuiUi;

Type
  TTuiFieldKind = (tfLabel, tfString, tfNumber, tfHex, tfChar, tfYesNo, tfChoice, tfButton);
  TTuiForm = Class;
  TTuiFieldProc = Procedure(Form: TTuiForm; Index: Integer) Of Object;
  TTuiFieldCheck = Function(Form: TTuiForm; Index: Integer): String Of Object;       {'' = the value is good, else the message}

  TTuiField = Record
    Kind: TTuiFieldKind;
    Caption: String;                    {the label; ~x~ underlines x as the hotkey (Alt+x); a button's text}
    Hint: String;                       {shown under the fields while the field has the focus}
    Text: String;                       {tfString, tfChar}
    Value: Int64;                       {tfNumber, tfHex, tfYesNo (0 or 1), tfChoice (Min + the number of the name)}
    MaxLen: Integer;                    {tfString: the most characters}
    Min, Max: Int64;                    {tfNumber: the range; tfChoice: Min is the value of the first name}
    Digits: Integer;                    {tfHex: the digits; tfNumber: leading zeros up to this many digits}
    Width: Integer;                     {columns of the field; 0 = by the kind}
    Filter: String;                     {the characters that may be typed (UTF-8); '' = any}
    Names: Array Of String;             {tfChoice}
    ReadOnly: Boolean;                  {no typing; with OnPick the field can still be chosen (F2 / Space), without it Tab skips it}
    Hidden: Boolean;                    {shown as stars unless it has the focus}
    Disabled: Boolean;                  {shown dimmed; Tab skips it}
    OnPick: TTuiFieldProc;              {F2 (Space on a read-only field, Enter or a click on a button): a chooser, an action}
    OnLeave: TTuiFieldProc;             {the focus has left the field and its value was good}
    Check: TTuiFieldCheck;
    Row, Col, FRow, FCol: Integer;      {Place(): the label's place and the field's, 0 = automatic}
    End;

  TTuiForm = Class
    Title: String;
    Fields: Array Of TTuiField;
    Focus: Integer;                     {the field that has the focus (where Run starts, and where it ended)}
    WinW: Integer;                      {with Place(): the width of the window; 0 = by the fields}
    OKCaption, CancelCaption: String;
    EnterMoves: Boolean;                {Enter goes to the next field (on OK it accepts, on Cancel it cancels); Ctrl+S and F10 accept from any field.  Default True; False: Enter accepts the form from any field}
    ConfirmCancel: Boolean;             {Esc and Cancel ask 'Discard the changes?' when a value was changed (an untouched form closes at once).  Default True}
    Ui: TTuiUi;                         {set by Run: for the procedures of the fields (they may open widgets)}
    Constructor Create(Const ATitle: String);
    Destructor Destroy; Override;
    Function  AddLabel(Const Caption: String): Integer;
    Function  AddString(Const Caption, Text: String; MaxLen: Integer; Const Hint: String): Integer;
    Function  AddNumber(Const Caption: String; Value, Min, Max: Int64; Const Hint: String): Integer;
    Function  AddHex(Const Caption: String; Value: Int64; Digits: Integer; Const Hint: String): Integer;
    Function  AddChar(Const Caption, Text: String; Const Hint: String): Integer;
    Function  AddYesNo(Const Caption: String; Value: Boolean; Const Hint: String): Integer;
    Function  AddChoice(Const Caption: String; Const Names: Array Of String; Value, First: Int64; Const Hint: String): Integer;
    Function  AddButton(Const Caption: String; Proc: TTuiFieldProc; Const Hint: String): Integer;
    Procedure Place(Index, Row, Col, FRow, FCol: Integer);
    Function  Shown(Index: Integer): String;                     {the text of a field as it is shown (not while it is being edited)}
    Function  Run(AUi: TTuiUi): Boolean;
    Private
    S: TTuiScreen;
    Edit: TTuiEdit;                     {the editor of the field that has the focus, when it is a text field}
    Editing: Integer;
    Error: String;
    Top: Integer;
    Follow: Boolean;                    {the window is to scroll so that the focused field shows (after the focus moved; not after the wheel)}
    { the layout of the last draw }
    Fits, Absolute: Boolean;
    NeedW, NeedH, WX, WY, WW, WH, VisRows, NCols, RowsPer: Integer;
    LabX, LabY, FldX, FldY, FldW: Array Of Integer;
    BtnY, OKX, OKWd, CanX, CanWd: Integer;
    Function  Focusable(I: Integer): Boolean;
    Function  EditKind(I: Integer): Boolean;
    Function  FieldWidth(I: Integer): Integer;
    Procedure Layout;
    Procedure Enter(I: Integer);
    Function  Leave(I: Integer): Boolean;                        {the focus leaves: the text is taken over and checked}
    Function  Verify(I: Integer): String;
    Procedure SetFocus(I: Integer);
    Function  MoveFocus(Delta: Integer): Boolean;
    Procedure DrawCaption(X, Y, MaxW: Integer; Const Caption: String; Const L, H: TTuiLook);
    Procedure DrawAll;
    Procedure Press(I: Integer);
    Procedure Step(I, Delta: Integer);
    Function  AtPoint(X, Y: Integer): Integer;
    End;

Implementation

Uses SysUtils;

Function IMax(A, B: Integer): Integer;
  Begin
  If A > B Then IMax := A Else IMax := B;
  End;


Function IMin(A, B: Integer): Integer;
  Begin
  If A < B Then IMin := A Else IMin := B;
  End;


Constructor TTuiForm.Create(Const ATitle: String);
  Begin
  Inherited Create;
  Title := ATitle;
  Focus := 0;
  OKCaption := 'OK';
  CancelCaption := 'Cancel';
  EnterMoves := True;
  ConfirmCancel := True;
  Editing := -1;
  End;


Destructor TTuiForm.Destroy;
  Begin
  Edit.Free;
  Inherited Destroy;
  End;


Function NewField(K: TTuiFieldKind; Const Caption, Hint: String): TTuiField;
  Begin
  Finalize(Result);
  FillChar(Result, SizeOf(Result), 0);
  Result.Kind := K;
  Result.Caption := Caption;
  Result.Hint := Hint;
  End;


Function Add(F: TTuiForm; Const R: TTuiField): Integer;
  Begin
  SetLength(F.Fields, Length(F.Fields) + 1);
  F.Fields[High(F.Fields)] := R;
  Add := High(F.Fields);
  End;


Function TTuiForm.AddLabel(Const Caption: String): Integer;
  Begin
  AddLabel := Add(Self, NewField(tfLabel, Caption, ''));
  End;


Function TTuiForm.AddString(Const Caption, Text: String; MaxLen: Integer; Const Hint: String): Integer;
  Var
    R: TTuiField;
  Begin
  R := NewField(tfString, Caption, Hint);
  R.Text := Text;
  R.MaxLen := MaxLen;
  AddString := Add(Self, R);
  End;


Function TTuiForm.AddNumber(Const Caption: String; Value, Min, Max: Int64; Const Hint: String): Integer;
  Var
    R: TTuiField;
  Begin
  R := NewField(tfNumber, Caption, Hint);
  R.Value := Value;
  R.Min := Min;
  R.Max := Max;
  AddNumber := Add(Self, R);
  End;


Function TTuiForm.AddHex(Const Caption: String; Value: Int64; Digits: Integer; Const Hint: String): Integer;
  Var
    R: TTuiField;
  Begin
  R := NewField(tfHex, Caption, Hint);
  R.Value := Value;
  R.Digits := Digits;
  AddHex := Add(Self, R);
  End;


Function TTuiForm.AddChar(Const Caption, Text: String; Const Hint: String): Integer;
  Var
    R: TTuiField;
  Begin
  R := NewField(tfChar, Caption, Hint);
  R.Text := Text;
  R.MaxLen := 1;
  AddChar := Add(Self, R);
  End;


Function TTuiForm.AddYesNo(Const Caption: String; Value: Boolean; Const Hint: String): Integer;
  Var
    R: TTuiField;
  Begin
  R := NewField(tfYesNo, Caption, Hint);
  R.Value := Ord(Value);
  AddYesNo := Add(Self, R);
  End;


Function TTuiForm.AddChoice(Const Caption: String; Const Names: Array Of String; Value, First: Int64; Const Hint: String): Integer;
  Var
    R: TTuiField;
    I: Integer;
  Begin
  R := NewField(tfChoice, Caption, Hint);
  SetLength(R.Names, Length(Names));
  For I := 0 To High(Names) Do
    R.Names[I] := Names[I];
  R.Min := First;
  R.Value := Value;
  AddChoice := Add(Self, R);
  End;


Function TTuiForm.AddButton(Const Caption: String; Proc: TTuiFieldProc; Const Hint: String): Integer;
  Var
    R: TTuiField;
  Begin
  R := NewField(tfButton, Caption, Hint);
  R.OnPick := Proc;
  AddButton := Add(Self, R);
  End;


Procedure TTuiForm.Place(Index, Row, Col, FRow, FCol: Integer);
  Begin
  Fields[Index].Row := Row;
  Fields[Index].Col := Col;
  Fields[Index].FRow := FRow;
  Fields[Index].FCol := FCol;
  End;


{ ------------------------------------------------------------------ what a field shows }

Function TTuiForm.Shown(Index: Integer): String;
  Var
    V: Int64;
  Begin
  Shown := '';
  Case Fields[Index].Kind Of
    tfString, tfChar: Shown := Fields[Index].Text;
    tfNumber:
      Begin
      Shown := IntToStr(Fields[Index].Value);
      While Length(Shown) < Fields[Index].Digits Do
        Shown := '0' + Shown;
      End;
    tfHex: Shown := IntToHex(Fields[Index].Value, IMax(Fields[Index].Digits, 1));
    tfYesNo: If Fields[Index].Value <> 0 Then Shown := '[x]' Else Shown := '[ ]';
    tfChoice:
      Begin
      V := Fields[Index].Value - Fields[Index].Min;
      If (V >= 0) And (V < Length(Fields[Index].Names)) Then
        Shown := Fields[Index].Names[V];
      End;
    tfButton: Shown := '[ ' + TuiPlainCaption(Fields[Index].Caption) + ' ]';
  End;
  End;


Function TTuiForm.EditKind(I: Integer): Boolean;
  Begin
  EditKind := (Fields[I].Kind In [tfString, tfNumber, tfHex, tfChar]) And Not Fields[I].ReadOnly And Not Fields[I].Disabled;
  End;


Function TTuiForm.Focusable(I: Integer): Boolean;
  Begin
  If (I < 0) Or (I > High(Fields)) Then
    Begin
    Focusable := True;                                  {the buttons OK and Cancel}
    Exit;
    End;
  Focusable := (Fields[I].Kind <> tfLabel) And Not Fields[I].Disabled And
    Not (Fields[I].ReadOnly And Not Assigned(Fields[I].OnPick) And (Fields[I].Kind <> tfButton));
  End;


Function TTuiForm.FieldWidth(I: Integer): Integer;
  Var
    W, K, T: Integer;
    A, B: String;
  Begin
  If Fields[I].Width > 0 Then
    Begin
    FieldWidth := Fields[I].Width;
    Exit;
    End;
  W := 0;
  Case Fields[I].Kind Of
    tfString: W := IMax(IMin(Fields[I].MaxLen, 40), 4) + 1;                {a column for the cursor after the last character}
    tfNumber:
      Begin
      A := IntToStr(Fields[I].Max);
      B := IntToStr(Fields[I].Min);
      If Length(B) > Length(A) Then A := B;
      W := IMax(Length(A), Fields[I].Digits) + 1;
      End;
    tfHex: W := IMax(Fields[I].Digits, 1) + 1;
    tfChar: W := 2;
    tfYesNo: W := 3;
    tfChoice:
      Begin
      W := 1;
      For K := 0 To High(Fields[I].Names) Do
        Begin
        T := TuiTextWidth(Fields[I].Names[K]);
        If T > W Then W := T;
        End;
      End;
    tfButton: W := TuiTextWidth(TuiPlainCaption(Fields[I].Caption)) + 4;
  End;
  FieldWidth := W;
  End;


{ ------------------------------------------------------------------ the layout }

Procedure TTuiForm.Layout;
  Var
    I, N, LW, FWmax, Cols, Rows, ColW, W, H, R, C, X0, T, MaxRow, Avail: Integer;
  Begin
  N := Length(Fields);
  SetLength(LabX, N);
  SetLength(LabY, N);
  SetLength(FldX, N);
  SetLength(FldY, N);
  SetLength(FldW, N);
  Absolute := (WinW > 0) And (N > 0) And (Fields[0].Row > 0);
  If Absolute Then
    Begin
    W := WinW;
    MaxRow := 1;
    LW := 0;
    For I := 0 To N - 1 Do
      Begin
      LabX[I] := Fields[I].Col;
      LabY[I] := Fields[I].Row;
      If Fields[I].FCol > 0 Then FldX[I] := Fields[I].FCol Else FldX[I] := Fields[I].Col;
      If Fields[I].FRow > 0 Then FldY[I] := Fields[I].FRow Else FldY[I] := Fields[I].Row;
      FldW[I] := FieldWidth(I);
      If Fields[I].Kind = tfLabel Then
        T := LabX[I] + TuiTextWidth(TuiPlainCaption(Fields[I].Caption)) + 2
      Else
        T := FldX[I] + FldW[I] + 2;
      If T > W Then W := T;
      If LabY[I] > MaxRow Then MaxRow := LabY[I];
      If FldY[I] > MaxRow Then MaxRow := FldY[I];
      End;
    H := MaxRow + 5;
    NCols := 1;
    RowsPer := MaxRow;
    VisRows := MaxRow;
    Top := 0;
    NeedW := IMax(W, 26);
    NeedH := H;
    WW := IMax(W, 26);
    WH := H;
    End
  Else
    Begin
    LW := 0;
    FWmax := 8;
    For I := 0 To N - 1 Do
      If Not (Fields[I].Kind In [tfLabel, tfButton]) Then
        Begin
        T := TuiTextWidth(TuiPlainCaption(Fields[I].Caption));
        If T > LW Then LW := T;
        T := FieldWidth(I);
        If T > FWmax Then FWmax := T;
        End;
    If LW > 0 Then
      Inc(LW);
    Avail := IMax(S.Rows - 5, 1);
    Cols := 1;
    While ((N + Cols - 1) Div Cols > Avail) And (Cols < 3) Do
      Inc(Cols);
    Rows := (N + Cols - 1) Div Cols;
    If Rows < 1 Then Rows := 1;
    ColW := LW + FWmax;
    W := Cols * ColW + (Cols - 1) * 2 + 4;
    W := IMax(W, IMax(44, TuiTextWidth(Title) + 6));
    If W > S.Cols Then W := S.Cols;
    If W > S.Cols Then
      Begin
      FWmax := FWmax - (W - S.Cols + Cols - 1) Div Cols;
      If FWmax < 6 Then FWmax := 6;
      ColW := LW + FWmax;
      W := IMax(Cols * ColW + (Cols - 1) * 2 + 4, 26);
      If W > S.Cols Then W := S.Cols;
      End;
    NeedW := IMax(LW + 6 + 4, 26);
    NeedH := IMin(N, 2) + 5;
    NCols := Cols;
    RowsPer := Rows;
    VisRows := IMin(Rows, Avail);
    H := VisRows + 5;
    WW := IMin(W, S.Cols);
    WH := H;
    If Top > RowsPer - VisRows Then Top := RowsPer - VisRows;
    If Top < 0 Then Top := 0;
    For I := 0 To N - 1 Do
      Begin
      If Cols = 1 Then
        Begin R := I; C := 0; End
      Else
        Begin R := I Mod Rows; C := I Div Rows; End;
      X0 := 2 + C * (ColW + 2);
      LabX[I] := X0;
      LabY[I] := 1 + R;
      FldY[I] := 1 + R;
      If Fields[I].Kind = tfButton Then
        Begin
        FldX[I] := X0;
        FldW[I] := FieldWidth(I);
        End
      Else
        Begin
        FldX[I] := X0 + LW;
        FldW[I] := IMin(FieldWidth(I), FWmax);
        End;
      End;
    End;
  If Absolute Then
    Begin
    WW := IMin(WW, S.Cols);
    End;
  Fits := (S.Cols >= NeedW) And (S.Rows >= NeedH) And (WW >= 20);
  WX := (S.Cols - WW) Div 2;
  WY := (S.Rows - WH) Div 2;
  If WX < 0 Then WX := 0;
  If WY < 0 Then WY := 0;
  BtnY := WY + WH - 2;
  OKWd := TuiTextWidth(TuiPlainCaption(OKCaption)) + 4;
  CanWd := TuiTextWidth(TuiPlainCaption(CancelCaption)) + 4;
  CanX := WX + WW - 2 - CanWd;
  OKX := CanX - 2 - OKWd;
  End;


{ ------------------------------------------------------------------ the focus }

Procedure TTuiForm.Enter(I: Integer);
  Var
    Chars: Integer;
    F: String;
  Begin
  Edit.Free;
  Edit := Nil;
  Editing := -1;
  If (I < 0) Or (I > High(Fields)) Or Not EditKind(I) Then
    Exit;
  F := Fields[I].Filter;
  Case Fields[I].Kind Of
    tfString:
      Begin
      Chars := Fields[I].MaxLen;
      If Chars <= 0 Then Chars := 255;
      End;
    tfNumber:
      Begin
      Chars := 20;
      If F = '' Then
        If Fields[I].Min < 0 Then F := '-0123456789' Else F := '0123456789';
      End;
    tfHex:
      Begin
      Chars := IMax(Fields[I].Digits, 16);
      If Fields[I].Digits > 0 Then Chars := Fields[I].Digits;
      If F = '' Then F := '0123456789ABCDEFabcdef';
      End;
  Else
    Chars := 1;
  End;
  Edit := TTuiEdit.Create(Chars);
  Edit.Filter := F;
  Edit.SetText(Shown(I));
  Editing := I;
  End;


Function TTuiForm.Verify(I: Integer): String;
  Begin
  Verify := '';
  If (Fields[I].Kind = tfNumber) And (Fields[I].Min <= Fields[I].Max) Then
    If (Fields[I].Value < Fields[I].Min) Or (Fields[I].Value > Fields[I].Max) Then
      Begin
      Verify := 'Must be from ' + IntToStr(Fields[I].Min) + ' to ' + IntToStr(Fields[I].Max);
      Exit;
      End;
  If Assigned(Fields[I].Check) Then
    Verify := Fields[I].Check(Self, I);
  End;


Function TTuiForm.Leave(I: Integer): Boolean;
  Var
    Msg, T: String;
    V: Int64;
  Begin
  Leave := True;
  If (I < 0) Or (I > High(Fields)) Then
    Exit;
  Msg := '';
  If (Editing = I) And Assigned(Edit) Then
    Begin
    T := Edit.Text;
    Case Fields[I].Kind Of
      tfString, tfChar: Fields[I].Text := T;
      tfNumber:
        If Not TryStrToInt64(T, V) Then
          Msg := 'Enter a number'
        Else
          Fields[I].Value := V;
      tfHex:
        If (T = '') Or Not TryStrToInt64('$' + T, V) Then
          Msg := 'Enter hex digits'
        Else
          Fields[I].Value := V;
    End;
    End;
  If Msg = '' Then
    Msg := Verify(I);
  If Msg <> '' Then
    Begin
    Error := TuiPlainCaption(Fields[I].Caption) + ': ' + Msg;
    If Fields[I].Caption = '' Then
      Error := Msg;
    Leave := False;
    Exit;
    End;
  Error := '';
  If Assigned(Fields[I].OnLeave) Then
    Fields[I].OnLeave(Self, I);
  End;


Procedure TTuiForm.SetFocus(I: Integer);
  Begin
  Focus := I;
  Follow := True;
  Enter(I);
  End;


Function TTuiForm.MoveFocus(Delta: Integer): Boolean;
  Var
    N, I, Tries: Integer;
  Begin
  MoveFocus := False;
  N := Length(Fields) + 2;
  I := Focus;
  Tries := 0;
  Repeat
    I := (I + Delta + N) Mod N;
    Inc(Tries);
  Until Focusable(I) Or (Tries > N);
  If Not Focusable(I) Then
    Exit;
  If Focus <= High(Fields) Then
    If Not Leave(Focus) Then
      Exit;
  SetFocus(I);
  MoveFocus := True;
  End;


Procedure TTuiForm.Step(I, Delta: Integer);
  Var
    N: Integer;
    V: Int64;
  Begin
  If Fields[I].Kind = tfYesNo Then
    Begin
    Fields[I].Value := 1 - Fields[I].Value;
    Exit;
    End;
  N := Length(Fields[I].Names);
  If (Fields[I].Kind <> tfChoice) Or (N = 0) Or Fields[I].ReadOnly Then
    Exit;
  V := (Fields[I].Value - Fields[I].Min + Delta) Mod N;
  If V < 0 Then
    Inc(V, N);
  Fields[I].Value := Fields[I].Min + V;
  End;


Procedure TTuiForm.Press(I: Integer);
  Begin
  If Assigned(Fields[I].OnPick) Then
    Begin
    Fields[I].OnPick(Self, I);
    If (Editing = I) And Assigned(Edit) Then
      Edit.SetText(Shown(I));
    End;
  End;


{ ------------------------------------------------------------------ drawing }

Procedure TTuiForm.DrawCaption(X, Y, MaxW: Integer; Const Caption: String; Const L, H: TTuiLook);
  Begin
  TuiPutCaption(S, X, Y, MaxW, Caption, L, H);
  End;


Procedure TTuiForm.DrawAll;
  Var
    I, N, Y, X, W, RowY: Integer;
    L, Lab: TTuiLook;
    Txt, Hint: String;
    Foc: Boolean;
    Btn: TTuiLook;
  Begin
  N := Length(Fields);
  Layout;
  If Not Fits Then
    Begin
    Ui.TooSmall(NeedW, NeedH);
    Exit;
    End;
  If Follow And (Focus <= High(Fields)) And Not Absolute Then
    Begin
    If LabY[Focus] - 1 < Top Then Top := LabY[Focus] - 1;
    If LabY[Focus] - 1 >= Top + VisRows Then Top := LabY[Focus] - VisRows;
    End;
  Follow := False;
  Ui.Draw;
  Ui.Box(WX, WY, WW, WH, Title);
  S.SetCursor(0, 0, False);
  For I := 0 To N - 1 Do
    Begin
    RowY := LabY[I] - Top;
    If (RowY < 1) Or ((RowY > VisRows) And Not Absolute) Then
      Continue;
    Foc := (Focus = I);
    If Fields[I].Disabled Then Lab := Theme.Disabled Else Lab := Theme.Normal;
    Y := WY + RowY;
    If Fields[I].Kind = tfLabel Then
      Begin
      DrawCaption(WX + LabX[I], Y, WW - LabX[I] - 2, Fields[I].Caption, Theme.Normal, Theme.Hotkey);
      Continue;
      End;
    If Fields[I].Kind = tfButton Then
      Begin
      If Foc Then Btn := Theme.Selected Else If Fields[I].Disabled Then Btn := Theme.Disabled Else Btn := Theme.Normal;
      X := WX + FldX[I];
      TuiPutLook(S, X, WY + FldY[I] - Top, '[ ', Btn);
      DrawCaption(X + 2, WY + FldY[I] - Top, FldW[I], Fields[I].Caption, Btn, Theme.Hotkey);
      TuiPutLook(S, X + FldW[I] - 2, WY + FldY[I] - Top, ' ]', Btn);
      Continue;
      End;
    If Fields[I].Caption <> '' Then
      Begin
      If Fields[I].Disabled Then
        DrawCaption(WX + LabX[I], Y, FldX[I] - LabX[I] - 1, Fields[I].Caption, Lab, Lab)
      Else
        DrawCaption(WX + LabX[I], Y, FldX[I] - LabX[I] - 1, Fields[I].Caption, Lab, Theme.Hotkey);
      End;
    X := WX + FldX[I];
    Y := WY + FldY[I] - Top;
    W := FldW[I];
    If Fields[I].Disabled Then
      L := Theme.Disabled
    Else If Foc Then
      L := Theme.FieldFocus
    Else If Fields[I].ReadOnly And Not Assigned(Fields[I].OnPick) Then
      L := Theme.Disabled
    Else
      L := Theme.Field;
    If Foc And (Editing = I) And Assigned(Edit) Then
      Edit.Draw(S, X, Y, W, L, True)
    Else
      Begin
      Txt := Shown(I);
      If Fields[I].Hidden And (Fields[I].Kind In [tfString, tfChar]) Then
        Txt := StringOfChar('*', TuiTextWidth(Txt));
      TuiFillLook(S, X, Y, W, L);
      TuiPutLook(S, X, Y, TuiTextCut(Txt, W), L);
      End;
    End;
  If Top > 0 Then
    S.Next.Put(WX + WW - 2, WY + 1, $2191, Theme.Frame.Fg, Theme.Frame.Bg, Theme.Frame.Fl);
  If (Top + VisRows < RowsPer) And Not Absolute Then
    S.Next.Put(WX + WW - 2, WY + VisRows, $2193, Theme.Frame.Fg, Theme.Frame.Bg, Theme.Frame.Fl);
  Y := WY + WH - 3;
  If Error <> '' Then
    Begin
    TuiFillLook(S, WX + 2, Y, WW - 4, Theme.Error);
    TuiPutLook(S, WX + 2, Y, TuiTextCut(Error, WW - 4), Theme.Error);
    End
  Else
    Begin
    Hint := '';
    If Focus <= High(Fields) Then
      Begin
      Hint := Fields[Focus].Hint;
      If Assigned(Fields[Focus].OnPick) And (Fields[Focus].Kind <> tfButton) Then
        Hint := Hint + '  (F2 = choose)';
      End;
    TuiFillLook(S, WX + 2, Y, WW - 4, Theme.Hint);
    TuiPutLook(S, WX + 2, Y, TuiTextCut(Hint, WW - 4), Theme.Hint);
    End;
  If Focus = N Then Btn := Theme.Selected Else Btn := Theme.Normal;
  TuiPutLook(S, OKX, BtnY, '[ ', Btn);
  DrawCaption(OKX + 2, BtnY, OKWd - 4, OKCaption, Btn, Theme.Hotkey);
  TuiPutLook(S, OKX + OKWd - 2, BtnY, ' ]', Btn);
  If Focus = N + 1 Then Btn := Theme.Selected Else Btn := Theme.Normal;
  TuiPutLook(S, CanX, BtnY, '[ ', Btn);
  DrawCaption(CanX + 2, BtnY, CanWd - 4, CancelCaption, Btn, Theme.Hotkey);
  TuiPutLook(S, CanX + CanWd - 2, BtnY, ' ]', Btn);
  If Not ((Focus <= High(Fields)) And (Editing = Focus)) Then
    S.SetCursor(0, 0, False);
  End;


Function TTuiForm.AtPoint(X, Y: Integer): Integer;
  Var
    I: Integer;
    RY: Integer;
  Begin
  AtPoint := -1;
  If (Y = BtnY) And (X >= OKX) And (X < OKX + OKWd) Then
    Begin AtPoint := Length(Fields); Exit; End;
  If (Y = BtnY) And (X >= CanX) And (X < CanX + CanWd) Then
    Begin AtPoint := Length(Fields) + 1; Exit; End;
  For I := 0 To High(Fields) Do
    Begin
    If Not Focusable(I) Then
      Continue;
    RY := WY + FldY[I] - Top;
    If (Y = RY) And (FldY[I] - Top >= 1) And (FldY[I] - Top <= VisRows) Then
      If ((X >= WX + FldX[I]) And (X < WX + FldX[I] + FldW[I])) Or
         ((Fields[I].Kind <> tfButton) And (X >= WX + LabX[I]) And (X < WX + FldX[I])) Then
        Begin
        AtPoint := I;
        Exit;
        End;
    End;
  End;


{ ------------------------------------------------------------------ the loop }

Function TTuiForm.Run(AUi: TTuiUi): Boolean;
  Var
    Saved: Array Of TTuiField;
    K: TTuiKey;
    N, I, J, Hit: Integer;
    Done, Accepted: Boolean;
    Hot: LongWord;


  Function Changed: Boolean;                        {a value differs from what Run started with (the text being edited counts)}
    Var
      Q: Integer;
      T: String;
      V: Int64;
      F: TTuiField;
    Begin
    Changed := False;
    For Q := 0 To N - 1 Do
      Begin
      F := Fields[Q];
      If (Editing = Q) And Assigned(Edit) Then
        Begin
        T := Edit.Text;
        If F.Kind In [tfString, tfChar] Then
          F.Text := T
        Else If (F.Kind = tfNumber) And TryStrToInt64(T, V) Then
          F.Value := V
        Else If (F.Kind = tfHex) And (T <> '') And TryStrToInt64('$' + T, V) Then
          F.Value := V;
        End;
      If (F.Text <> Saved[Q].Text) Or (F.Value <> Saved[Q].Value) Then
        Begin
        Changed := True;
        Exit;
        End;
      End;
    End;


  Function Discard: Boolean;                        {Esc or Cancel: may the form close without its changes?}
    Begin
    Discard := True;
    If ConfirmCancel And Changed Then
      Discard := Ui.Ask('Discard the changes? (Y/N)', 'YN', 'N') = 'Y';
    End;


  Function TryAccept: Boolean;
    Var
      Q: Integer;
      Msg: String;
    Begin
    TryAccept := False;
    If Focus <= High(Fields) Then
      If Not Leave(Focus) Then
        Exit;
    For Q := 0 To High(Fields) Do
      If (Fields[Q].Kind <> tfLabel) And Not Fields[Q].Disabled Then
        Begin
        Msg := Verify(Q);
        If Msg <> '' Then
          Begin
          SetFocus(Q);
          Error := TuiPlainCaption(Fields[Q].Caption) + ': ' + Msg;
          Exit;
          End;
        End;
    TryAccept := True;
    End;


  Procedure FocusTo(Q: Integer);                    {the focus goes to Q, if the field being left is good}
    Begin
    If Q = Focus Then
      Exit;
    If Focus <= High(Fields) Then
      If Not Leave(Focus) Then
        Exit;
    SetFocus(Q);
    End;


  Begin
  Run := False;
  If Length(Fields) = 0 Then
    Exit;
  Ui := AUi;
  S := Ui.S;
  N := Length(Fields);
  SetLength(Saved, N);
  For I := 0 To N - 1 Do
    Saved[I] := Fields[I];
  Error := '';
  Top := 0;
  If (Focus < 0) Or (Focus > N + 1) Or Not Focusable(Focus) Then
    Begin
    Focus := 0;
    While (Focus < N) And Not Focusable(Focus) Do
      Inc(Focus);
    End;
  SetFocus(Focus);
  Done := False;
  Accepted := False;
  While Not Done Do
    Begin
    DrawAll;
    S.Flush;
    If Not Ui.GetKey(K) Then
      Break;
    If Not Fits Then
      Begin
      If (K.Kind = kkKey) And (K.Code = kEsc) Then
        Done := Discard;
      Continue;
      End;
    If K.Kind = kkResize Then
      Continue;
    If K.Kind <> kkMouse Then
      Error := '';
    Case K.Kind Of
      kkPaste:
        If Assigned(Edit) Then
          Edit.Key(K);
      kkMouse:
        Begin
        If K.Act = maWheelUp Then
          Begin
          If Not Absolute Then
            Top := IMax(Top - 3, 0);
          End
        Else If K.Act = maWheelDown Then
          Begin
          If Not Absolute Then
            Top := IMax(IMin(Top + 3, RowsPer - VisRows), 0);
          End
        Else If K.Act = maDown Then
          Begin
          Hit := AtPoint(K.MX, K.MY);
          If Hit = N Then
            Begin
            If TryAccept Then Begin Accepted := True; Done := True; End;
            End
          Else If Hit = N + 1 Then
            Done := Discard
          Else If Hit >= 0 Then
            Begin
            FocusTo(Hit);
            If Focus = Hit Then
              Case Fields[Hit].Kind Of
                tfYesNo, tfChoice: Step(Hit, 1);
                tfButton: Press(Hit);
              End;
            End;
          End;
        End;
      kkKey:
        Case K.Code Of
          kEsc: Done := Discard;
          kF10:
            If EnterMoves And TryAccept Then
              Begin Accepted := True; Done := True; End;
          kEnter:
            If Focus = N + 1 Then
              Done := Discard
            Else If (Focus <= High(Fields)) And (Fields[Focus].Kind = tfButton) Then
              Press(Focus)
            Else If EnterMoves And (Focus <= High(Fields)) Then
              MoveFocus(1)
            Else If TryAccept Then
              Begin Accepted := True; Done := True; End;
          kTab:
            If K.Mods And kmShift <> 0 Then MoveFocus(-1) Else MoveFocus(1);
          kDown: MoveFocus(1);
          kUp: MoveFocus(-1);
          kPgDn, kPgUp:
            Begin
            For J := 1 To IMax(VisRows - 1, 1) Do
              If Not MoveFocus(1 - 2 * Ord(K.Code = kPgUp)) Then
                Break;
            End;
          kF2:
            If (Focus <= High(Fields)) Then
              Press(Focus);
          kLeft, kRight:
            If (Focus <= High(Fields)) And (Fields[Focus].Kind = tfChoice) Then
              Step(Focus, 1 - 2 * Ord(K.Code = kLeft))
            Else If Assigned(Edit) Then
              Edit.Key(K);
        Else
          If Assigned(Edit) Then
            Edit.Key(K);
        End;
      kkChar:
        Begin
        If (K.Mods And kmAlt <> 0) And (K.Mods And kmCtrl = 0) Then
          Begin
          Hot := K.Ch;
          If (Hot >= Ord('A')) And (Hot <= Ord('Z')) Then Inc(Hot, 32);
          For I := 0 To N - 1 Do
            If Focusable(I) And (TuiHotkeyOf(Fields[I].Caption) = Hot) Then
              Begin
              FocusTo(I);
              If (Focus = I) And (Fields[I].Kind = tfButton) Then Press(I);
              Break;
              End;
          End
        Else If EnterMoves And (K.Mods = kmCtrl) And ((K.Ch = Ord('s')) Or (K.Ch = Ord('S'))) Then
          Begin
          If TryAccept Then
            Begin Accepted := True; Done := True; End;
          End
        Else If Assigned(Edit) Then
          Begin
          If (Fields[Editing].Kind = tfChar) And (K.Mods And kmCtrl = 0) And (K.Ch >= 32) Then
            Edit.SetText('');                    {one character: a new one replaces the old}
          Edit.Key(K);
          End
        Else If (Focus <= High(Fields)) And (K.Mods And kmCtrl = 0) Then
          Case Fields[Focus].Kind Of
            tfYesNo:
              Case K.Ch Of
                32: Step(Focus, 1);
                Ord('y'), Ord('Y'): Fields[Focus].Value := 1;
                Ord('n'), Ord('N'): Fields[Focus].Value := 0;
              End;
            tfChoice:
              Case K.Ch Of
                32, Ord('+'): Step(Focus, 1);
                Ord('-'): Step(Focus, -1);
              End;
            tfButton: If K.Ch = 32 Then Press(Focus);
          Else
            If (K.Ch = 32) And Fields[Focus].ReadOnly Then
              Press(Focus);
          End;
        End;
    End;
    End;
  Edit.Free;
  Edit := Nil;
  Editing := -1;
  S.SetCursor(0, 0, False);
  Run := Accepted;
  If Not Accepted Then
    For I := 0 To N - 1 Do
      Fields[I] := Saved[I];
  End;


End.
