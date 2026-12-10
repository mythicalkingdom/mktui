{ SPDX-License-Identifier: GPL-3.0-or-later }
Unit TuiTheme;   {mktui: the colours of the chrome: one record of looks, one global theme}

{$I Tui.Def}

{
     A look is a foreground, a background and the flags of a cell.  The default theme uses fixed palette indexes (black on light grey, the selection white on black) so the
     chrome looks the same on every terminal whatever its own colour scheme.  A program changes the theme once (TuiThemeSet from its settings file, or by assigning to Theme) and
     the widgets (TuiUi, TuiForm) take every colour from it.

     Settings text of a look: "fg bg flags", for example "i:15 i:4 bu": a colour is default, i:N (palette index) or rgb:RRGGBB, the flags are letters
     b bold, d dim, i italic, u underline, k blink, r reverse, or - for none (TuiColourText / TuiParseColour in TuiCell).
}

Interface

Uses TuiCell, TuiScreen;

Type
  TTuiLook = Record
    Fg, Bg: TTuiColour;
    Fl: Byte;
    End;
  PTuiLook = ^TTuiLook;

  TTuiTheme = Record
    Normal: TTuiLook;                   {text in a window, the empty part of a menu}
    Frame: TTuiLook;                    {the border of a window}
    Title: TTuiLook;                    {the title in the border}
    Selected: TTuiLook;                 {the selected item of the list that has the focus}
    SelectedInactive: TTuiLook;         {the selected item of a list that has not}
    Field: TTuiLook;                    {a line to type}
    FieldFocus: TTuiLook;               {the line to type that has the focus}
    Disabled: TTuiLook;                 {an item that cannot be used}
    Hint: TTuiLook;                     {the line of keys under a window, a status line}
    Shadow: TTuiLook;                   {the shadow of a window (used where a program asks for one)}
    Hotkey: TTuiLook;                   {the letter of a menu item or button that selects it}
    Error: TTuiLook;                    {a message that something is wrong (a field that does not pass its check)}
    End;

Var
  Theme: TTuiTheme;

Const
  TuiThemeRoles = 'normal frame title selected selectedinactive field fieldfocus disabled hint shadow hotkey error';

Function  TuiLook(Fg, Bg: TTuiColour; Fl: Byte): TTuiLook;
Procedure TuiThemeDefault;                                                       {Theme becomes the default theme}
Function  TuiThemeSet(Const Role, Value: String): Boolean;                       {one role from settings text (see above); False for an unknown role or bad text (Theme not changed)}
Function  TuiThemeGet(Const Role: String): String;                               {the settings text of a role; '' for an unknown role}
Procedure TuiPutLook(S: TTuiScreen; X, Y: Integer; Const Text: String; Const L: TTuiLook);   {UTF-8 text in a look}
Procedure TuiFillLook(S: TTuiScreen; X, Y, W: Integer; Const L: TTuiLook);       {W blank cells in a look}
Procedure TuiPutCaption(S: TTuiScreen; X, Y, MaxW: Integer; Const Caption: String; Const L, Hot: TTuiLook);   {a caption (TuiCaptionParts) in look L with its marked character in look Hot, cut to MaxW columns}


Implementation

Uses SysUtils;

Function TuiLook(Fg, Bg: TTuiColour; Fl: Byte): TTuiLook;
  Begin
  TuiLook.Fg := Fg;
  TuiLook.Bg := Bg;
  TuiLook.Fl := Fl;
  End;


Procedure TuiThemeDefault;
  Begin
  Theme.Normal := TuiLook(TuiIndex(0), TuiIndex(7), 0);
  Theme.Frame := TuiLook(TuiIndex(0), TuiIndex(7), 0);
  Theme.Title := TuiLook(TuiIndex(0), TuiIndex(7), cfBold);
  Theme.Selected := TuiLook(TuiIndex(15), TuiIndex(0), 0);
  Theme.SelectedInactive := TuiLook(TuiIndex(15), TuiIndex(8), 0);
  Theme.Field := TuiLook(TuiIndex(0), TuiIndex(15), 0);
  Theme.FieldFocus := TuiLook(TuiIndex(0), TuiIndex(15), 0);
  Theme.Disabled := TuiLook(TuiIndex(8), TuiIndex(7), 0);
  Theme.Hint := TuiLook(TuiIndex(0), TuiIndex(7), 0);
  Theme.Shadow := TuiLook(TuiIndex(8), TuiIndex(0), 0);
  Theme.Hotkey := TuiLook(TuiIndex(1), TuiIndex(7), cfBold);
  Theme.Error := TuiLook(TuiIndex(15), TuiIndex(1), cfBold);
  End;


Function RoleLook(Const Role: String): PTuiLook;
  Var
    R: String;
  Begin
  R := LowerCase(Role);
  RoleLook := Nil;
  If R = 'normal' Then RoleLook := @Theme.Normal
  Else If R = 'frame' Then RoleLook := @Theme.Frame
  Else If R = 'title' Then RoleLook := @Theme.Title
  Else If R = 'selected' Then RoleLook := @Theme.Selected
  Else If R = 'selectedinactive' Then RoleLook := @Theme.SelectedInactive
  Else If R = 'field' Then RoleLook := @Theme.Field
  Else If R = 'fieldfocus' Then RoleLook := @Theme.FieldFocus
  Else If R = 'disabled' Then RoleLook := @Theme.Disabled
  Else If R = 'hint' Then RoleLook := @Theme.Hint
  Else If R = 'shadow' Then RoleLook := @Theme.Shadow
  Else If R = 'hotkey' Then RoleLook := @Theme.Hotkey
  Else If R = 'error' Then RoleLook := @Theme.Error;
  End;


Const
  FlagLetters = 'bdiukr';
  FlagBits: Array[1..6] Of Byte = (cfBold, cfDim, cfItalic, cfUnderline, cfBlink, cfReverse);


Function TuiThemeSet(Const Role, Value: String): Boolean;
  Var
    P: PTuiLook;
    F: Array[0..2] Of String;
    I, N, K: Integer;
    L: TTuiLook;
  Begin
  TuiThemeSet := False;
  P := RoleLook(Role);
  If P = Nil Then
    Exit;
  For I := 0 To 2 Do
    F[I] := '';
  N := 0;
  For I := 1 To Length(Value) Do
    If Value[I] = ' ' Then
      Begin
      If (I > 1) And (Value[I - 1] <> ' ') Then
        Inc(N);
      End
    Else If N <= 2 Then
      F[N] := F[N] + Value[I]
    Else
      Exit;                                           {more than three fields}
  If (F[0] = '') Or (F[1] = '') Then
    Exit;
  If Not (TuiParseColour(F[0], L.Fg) And TuiParseColour(F[1], L.Bg)) Then
    Exit;
  L.Fl := 0;
  If F[2] <> '-' Then
    For I := 1 To Length(F[2]) Do
      Begin
      K := Pos(F[2][I], FlagLetters);
      If K = 0 Then
        Exit;
      L.Fl := L.Fl Or FlagBits[K];
      End;
  P^ := L;
  TuiThemeSet := True;
  End;


Function TuiThemeGet(Const Role: String): String;
  Var
    P: PTuiLook;
    I: Integer;
    Fl: String;
  Begin
  TuiThemeGet := '';
  P := RoleLook(Role);
  If P = Nil Then
    Exit;
  Fl := '';
  For I := 1 To 6 Do
    If P^.Fl And FlagBits[I] <> 0 Then
      Fl := Fl + FlagLetters[I];
  If Fl = '' Then
    Fl := '-';
  TuiThemeGet := TuiColourText(P^.Fg) + ' ' + TuiColourText(P^.Bg) + ' ' + Fl;
  End;


Procedure TuiPutLook(S: TTuiScreen; X, Y: Integer; Const Text: String; Const L: TTuiLook);
  Begin
  S.PutText(X, Y, Text, L.Fg, L.Bg, L.Fl);
  End;


Procedure TuiPutCaption(S: TTuiScreen; X, Y, MaxW: Integer; Const Caption: String; Const L, Hot: TTuiLook);
  Var
    P, Before, Mark, After: String;
    A, N, W: Integer;
  Begin
  TuiCaptionParts(Caption, P, A, N);
  If A = 0 Then
    Begin
    TuiPutLook(S, X, Y, TuiTextCut(P, MaxW), L);
    Exit;
    End;
  Before := Copy(P, 1, A - 1);
  Mark := Copy(P, A, N);
  After := Copy(P, A + N, Length(P));
  W := TuiTextWidth(Before);
  If W + TuiTextWidth(Mark) > MaxW Then
    Begin
    TuiPutLook(S, X, Y, TuiTextCut(Before, MaxW), L);
    Exit;
    End;
  TuiPutLook(S, X, Y, Before, L);
  TuiPutLook(S, X + W, Y, Mark, Hot);
  Inc(W, TuiTextWidth(Mark));
  TuiPutLook(S, X + W, Y, TuiTextCut(After, MaxW - W), L);
  End;


Procedure TuiFillLook(S: TTuiScreen; X, Y, W: Integer; Const L: TTuiLook);
  Begin
  If W > 0 Then
    S.PutText(X, Y, StringOfChar(' ', W), L.Fg, L.Bg, L.Fl);
  End;


Initialization
  TuiThemeDefault;

End.
