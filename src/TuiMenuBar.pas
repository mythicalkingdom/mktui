{ SPDX-License-Identifier: GPL-3.0-or-later }
Unit TuiMenuBar;   {mktui: a menu bar: titles in a row, drop-down menus with hot keys, shortcuts shown at the right, check marks, separators}

{$I Tui.Def}

{
     The program draws the bar as part of its base layer (Draw) and hands keys to it: Opens(K) says which menu a key opens (F10 the first; Alt + the letter of a title; a click on a title), Run
     opens it over the program and returns the Id of the item chosen (-1 when the user closed it with Esc, or clicked elsewhere).  The program then does what the Id means.  Nothing is called back.

         Bar := TTuiMenuBar.Create;
         M := Bar.AddMenu('~F~ile');
         Bar.AddItem(M, '~O~pen ...', 'Ctrl+O', cmOpen);
         Bar.AddSeparator(M);
         Bar.AddItem(M, 'E~x~it', 'Alt+X', cmQuit);
         ...
         (in the loop)  M := Bar.Opens(K);  If M >= 0 Then Case Bar.Run(Ui, M) Of cmOpen: ...; cmQuit: ...; End;

     In a drop-down: Up / Down (disabled items and separators are skipped), Home / End, Left / Right to the next menu, Enter or Space chooses, the underlined letter chooses that item, Esc or F10 closes.  The mouse:
     a click on an item chooses it, on another title opens that menu, anywhere else closes; the wheel moves the selection.  A caption marks its hot key with ~ ~.  A bar wider than the screen is cut; a drop-down
     taller than the screen scrolls.
}

Interface

Uses TuiCell, TuiKeys, TuiScreen, TuiTheme, TuiUi;

Type
  TTuiMenuItem = Record
    Caption: String;                    {~x~ marks the hot key}
    Shortcut: String;                   {shown at the right (the program handles the key itself)}
    Hint: String;                       {shown on the last row of the screen while the item is selected ('' = nothing)}
    Id: Integer;                        {what Run returns}
    Disabled: Boolean;
    Checked: Boolean;                   {a check mark before the caption}
    Separator: Boolean;
    End;

  TTuiMenu = Record
    Caption: String;
    Items: Array Of TTuiMenuItem;
    End;

  TTuiMenuBar = Class
    Menus: Array Of TTuiMenu;
    Row: Integer;                       {the row of the bar (0 = the top)}
    Last: Integer;                      {the menu Run was last in}
    Constructor Create;
    Function  AddMenu(Const Caption: String): Integer;
    Function  AddItem(Menu: Integer; Const Caption, Shortcut: String; Id: Integer): Integer;
    Procedure AddSeparator(Menu: Integer);
    Function  Find(Id: Integer; Var Menu, Item: Integer): Boolean;      {where the item with this Id is}
    Procedure SetChecked(Id: Integer; Checked: Boolean);
    Procedure SetDisabled(Id: Integer; Disabled: Boolean);
    Procedure SetHint(Id: Integer; Const Hint: String);
    Procedure Draw(S: TTuiScreen; Active: Integer = -1);                {the bar (Active: the title shown as open)}
    Function  Opens(Const K: TTuiKey): Integer;                         {the menu this key opens, -1 when none}
    Function  Run(Ui: TTuiUi; Menu: Integer): Integer;                  {the id of the item chosen, -1 when closed}
    Private
    Function  TitleX(S: TTuiScreen; M: Integer): Integer;
    Function  TitleW(M: Integer): Integer;
    End;


Implementation

Uses TuiForm;      {TuiPlainCaption, TuiHotkeyOf}

Function IMax(A, B: Integer): Integer;
  Begin
  If A > B Then IMax := A Else IMax := B;
  End;


Function IMin(A, B: Integer): Integer;
  Begin
  If A < B Then IMin := A Else IMin := B;
  End;


Constructor TTuiMenuBar.Create;
  Begin
  Inherited Create;
  Row := 0;
  Last := 0;
  End;


Function TTuiMenuBar.AddMenu(Const Caption: String): Integer;
  Begin
  SetLength(Menus, Length(Menus) + 1);
  Menus[High(Menus)].Caption := Caption;
  AddMenu := High(Menus);
  End;


Function TTuiMenuBar.AddItem(Menu: Integer; Const Caption, Shortcut: String; Id: Integer): Integer;
  Var
    N: Integer;
  Begin
  N := Length(Menus[Menu].Items);
  SetLength(Menus[Menu].Items, N + 1);
  Finalize(Menus[Menu].Items[N]);
  FillChar(Menus[Menu].Items[N], SizeOf(Menus[Menu].Items[N]), 0);
  Menus[Menu].Items[N].Caption := Caption;
  Menus[Menu].Items[N].Shortcut := Shortcut;
  Menus[Menu].Items[N].Id := Id;
  AddItem := N;
  End;


Procedure TTuiMenuBar.AddSeparator(Menu: Integer);
  Var
    N: Integer;
  Begin
  N := AddItem(Menu, '', '', -1);
  Menus[Menu].Items[N].Separator := True;
  End;


Function TTuiMenuBar.Find(Id: Integer; Var Menu, Item: Integer): Boolean;
  Var
    M, I: Integer;
  Begin
  Find := False;
  For M := 0 To High(Menus) Do
    For I := 0 To High(Menus[M].Items) Do
      If Not Menus[M].Items[I].Separator And (Menus[M].Items[I].Id = Id) Then
        Begin
        Menu := M;
        Item := I;
        Find := True;
        Exit;
        End;
  End;


Procedure TTuiMenuBar.SetChecked(Id: Integer; Checked: Boolean);
  Var
    M, I: Integer;
  Begin
  If Find(Id, M, I) Then
    Menus[M].Items[I].Checked := Checked;
  End;


Procedure TTuiMenuBar.SetHint(Id: Integer; Const Hint: String);
  Var
    M, I: Integer;
  Begin
  If Find(Id, M, I) Then
    Menus[M].Items[I].Hint := Hint;
  End;


Procedure TTuiMenuBar.SetDisabled(Id: Integer; Disabled: Boolean);
  Var
    M, I: Integer;
  Begin
  If Find(Id, M, I) Then
    Menus[M].Items[I].Disabled := Disabled;
  End;


Function TTuiMenuBar.TitleW(M: Integer): Integer;
  Begin
  TitleW := TuiTextWidth(TuiPlainCaption(Menus[M].Caption)) + 2;
  End;


Function TTuiMenuBar.TitleX(S: TTuiScreen; M: Integer): Integer;
  Var
    I, X: Integer;
  Begin
  X := 1;
  For I := 0 To M - 1 Do
    Inc(X, TitleW(I));
  TitleX := X;
  End;


Procedure DrawCap(S: TTuiScreen; X, Y, MaxW: Integer; Const Caption: String; Const L, H: TTuiLook);
  Var
    I, W, Used: Integer;
    Hot, Done: Boolean;
    Seg: String;
  Begin
  Hot := False;
  Used := 0;
  Seg := '';
  For I := 1 To Length(Caption) + 1 Do
    Begin
    Done := I > Length(Caption);
    If Done Or (Caption[I] = '~') Then
      Begin
      If Seg <> '' Then
        Begin
        If Used + TuiTextWidth(Seg) > MaxW Then
          Seg := TuiTextFit(Seg, MaxW - Used);
        W := TuiTextWidth(Seg);
        If Hot Then TuiPutLook(S, X + Used, Y, Seg, H) Else TuiPutLook(S, X + Used, Y, Seg, L);
        Inc(Used, W);
        Seg := '';
        End;
      If Not Done Then
        Hot := Not Hot;
      End
    Else
      Seg := Seg + Caption[I];
    End;
  End;


Procedure TTuiMenuBar.Draw(S: TTuiScreen; Active: Integer);
  Var
    M, X, W: Integer;
    L, H: TTuiLook;
  Begin
  TuiFillLook(S, 0, Row, S.Cols, Theme.Normal);
  For M := 0 To High(Menus) Do
    Begin
    X := TitleX(S, M);
    W := TitleW(M);
    If X >= S.Cols Then
      Break;
    If M = Active Then
      Begin L := Theme.Selected; H := Theme.Selected; End
    Else
      Begin L := Theme.Normal; H := Theme.Hotkey; End;
    TuiFillLook(S, X, Row, IMin(W, S.Cols - X), L);
    DrawCap(S, X + 1, Row, IMin(W - 2, S.Cols - X - 1), Menus[M].Caption, L, H);
    End;
  End;


Function TTuiMenuBar.Opens(Const K: TTuiKey): Integer;
  Var
    M: Integer;
    Hot: LongWord;
  Begin
  Opens := -1;
  If Length(Menus) = 0 Then
    Exit;
  If (K.Kind = kkKey) And (K.Code = kF10) And (K.Mods = 0) Then
    Opens := 0
  Else If (K.Kind = kkChar) And (K.Mods And kmAlt <> 0) And (K.Mods And kmCtrl = 0) Then
    Begin
    Hot := K.Ch;
    If (Hot >= Ord('A')) And (Hot <= Ord('Z')) Then
      Inc(Hot, 32);
    For M := 0 To High(Menus) Do
      If TuiHotkeyOf(Menus[M].Caption) = Hot Then
        Begin
        Opens := M;
        Exit;
        End;
    End
  Else If (K.Kind = kkMouse) And (K.Act = maDown) And (K.MY = Row) Then
    Begin
    For M := 0 To High(Menus) Do
      If (K.MX >= TitleX(Nil, M)) And (K.MX < TitleX(Nil, M) + TitleW(M)) Then
        Begin
        Opens := M;
        Exit;
        End;
    End;
  End;


Function TTuiMenuBar.Run(Ui: TTuiUi; Menu: Integer): Integer;
  Var
    S: TTuiScreen;
    K: TTuiKey;
    M, Sel, Top, Vis, I, J, W, H, X, Y, CapW, ShW, N, Hit, Q: Integer;
    L, Hk: TTuiLook;
    Done: Boolean;
    Hot: LongWord;

  Function Usable(Mn, It: Integer): Boolean;
    Begin
    Usable := Not Menus[Mn].Items[It].Separator And Not Menus[Mn].Items[It].Disabled;
    End;

  Function FirstUsable(Mn, From, Dir: Integer): Integer;       {the first usable item from From in the direction Dir, wrapping; -1 when none}
    Var
      T, C: Integer;
    Begin
    FirstUsable := -1;
    C := Length(Menus[Mn].Items);
    If C = 0 Then
      Exit;
    For T := 0 To C - 1 Do
      Begin
      I := ((From + T * Dir) Mod C + C) Mod C;
      If Usable(Mn, I) Then
        Begin
        FirstUsable := I;
        Exit;
        End;
      End;
    End;

  Begin
  Run := -1;
  If (Menu < 0) Or (Menu > High(Menus)) Then
    Exit;
  S := Ui.S;
  M := Menu;
  Sel := FirstUsable(M, 0, 1);
  Top := 0;
  Done := False;
  While Not Done Do
    Begin
    Last := M;
    Ui.Draw;
    Draw(S, M);
    N := Length(Menus[M].Items);
    CapW := 0;
    ShW := 0;
    For I := 0 To N - 1 Do
      Begin
      CapW := IMax(CapW, TuiTextWidth(TuiPlainCaption(Menus[M].Items[I].Caption)));
      ShW := IMax(ShW, TuiTextWidth(Menus[M].Items[I].Shortcut));
      End;
    W := CapW + 5;                                       {the frame, a column for the check mark, a space, the caption, a space, the frame}
    If ShW > 0 Then
      Inc(W, ShW + 2);
    W := IMax(W, 10);
    W := IMin(W, S.Cols);
    Vis := IMin(N, S.Rows - Row - 3);
    If Vis < 1 Then
      Begin
      S.Flush;
      If Not Ui.GetKey(K) Then Break;
      If (K.Kind = kkKey) And ((K.Code = kEsc) Or (K.Code = kF10)) Then Break;
      Continue;
      End;
    H := Vis + 2;
    X := IMin(TitleX(S, M), IMax(S.Cols - W, 0));
    Y := Row + 1;
    If Sel >= 0 Then
      Begin
      If Sel < Top Then Top := Sel;
      If Sel >= Top + Vis Then Top := Sel - Vis + 1;
      End;
    If Top > N - Vis Then Top := N - Vis;
    If Top < 0 Then Top := 0;
    Ui.Box(X, Y, W, H, '');
    For I := 0 To Vis - 1 Do
      Begin
      Q := Top + I;
      If Menus[M].Items[Q].Separator Then
        Begin
        TuiFillLook(S, X + 1, Y + 1 + I, W - 2, Theme.Normal);
        For J := 1 To W - 2 Do
          S.Next.Put(X + J, Y + 1 + I, $2500, Theme.Frame.Fg, Theme.Frame.Bg, Theme.Frame.Fl);
        Continue;
        End;
      If Menus[M].Items[Q].Disabled Then
        Begin L := Theme.Disabled; Hk := Theme.Disabled; End
      Else If Q = Sel Then
        Begin L := Theme.Selected; Hk := Theme.Selected; End
      Else
        Begin L := Theme.Normal; Hk := Theme.Hotkey; End;
      TuiFillLook(S, X + 1, Y + 1 + I, W - 2, L);
      If Menus[M].Items[Q].Checked Then
        TuiPutLook(S, X + 1, Y + 1 + I, TuiEncode($2713), L);
      DrawCap(S, X + 3, Y + 1 + I, W - 5, Menus[M].Items[Q].Caption, L, Hk);
      If (Menus[M].Items[Q].Shortcut <> '') And (TuiTextWidth(TuiPlainCaption(Menus[M].Items[Q].Caption)) + 3 + TuiTextWidth(Menus[M].Items[Q].Shortcut) + 1 <= W - 2) Then
        TuiPutLook(S, X + W - 1 - TuiTextWidth(Menus[M].Items[Q].Shortcut) - 1, Y + 1 + I, Menus[M].Items[Q].Shortcut, L);
      End;
    If (Sel >= 0) And (Menus[M].Items[Sel].Hint <> '') And (S.Rows > Row + 2) Then
      Begin
      TuiFillLook(S, 0, S.Rows - 1, S.Cols, Theme.Hint);
      TuiPutLook(S, 1, S.Rows - 1, TuiTextCut(Menus[M].Items[Sel].Hint, S.Cols - 2), Theme.Hint);
      End;
    S.SetCursor(0, 0, False);
    S.Flush;
    If Not Ui.GetKey(K) Then
      Break;
    If K.Kind = kkKey Then
      Case K.Code Of
        kEsc, kF10: Done := True;
        kEnter:
          If Sel >= 0 Then
            Begin Run := Menus[M].Items[Sel].Id; Done := True; End;
        kUp: If Sel >= 0 Then Sel := FirstUsable(M, Sel - 1, -1);
        kDown: If Sel >= 0 Then Sel := FirstUsable(M, Sel + 1, 1);
        kHome: Sel := FirstUsable(M, 0, 1);
        kEnd: Sel := FirstUsable(M, N - 1, -1);
        kLeft: Begin M := (M - 1 + Length(Menus)) Mod Length(Menus); Sel := FirstUsable(M, 0, 1); Top := 0; End;
        kRight: Begin M := (M + 1) Mod Length(Menus); Sel := FirstUsable(M, 0, 1); Top := 0; End;
      End
    Else If K.Kind = kkChar Then
      Begin
      If (K.Mods = 0) And (K.Ch = 32) And (Sel >= 0) Then
        Begin Run := Menus[M].Items[Sel].Id; Done := True; End
      Else If K.Mods And kmCtrl = 0 Then
        Begin
        Hot := K.Ch;
        If (Hot >= Ord('A')) And (Hot <= Ord('Z')) Then Inc(Hot, 32);
        For I := 0 To N - 1 Do
          If Usable(M, I) And (TuiHotkeyOf(Menus[M].Items[I].Caption) = Hot) Then
            Begin Run := Menus[M].Items[I].Id; Done := True; Break; End;
        End;
      End
    Else If K.Kind = kkMouse Then
      Begin
      If K.Act = maWheelUp Then
        Begin If Sel >= 0 Then Sel := FirstUsable(M, Sel - 1, -1); End
      Else If K.Act = maWheelDown Then
        Begin If Sel >= 0 Then Sel := FirstUsable(M, Sel + 1, 1); End
      Else If K.Act = maDown Then
        Begin
        Hit := -1;
        If (K.MX > X) And (K.MX < X + W - 1) And (K.MY > Y) And (K.MY < Y + 1 + Vis) Then
          Hit := Top + K.MY - Y - 1;
        If Hit >= 0 Then
          Begin
          If Usable(M, Hit) Then
            Begin Run := Menus[M].Items[Hit].Id; Done := True; End;
          End
        Else
          Begin
          Hit := Opens(K);
          If (Hit >= 0) And (Hit <> M) Then
            Begin M := Hit; Sel := FirstUsable(M, 0, 1); Top := 0; End
          Else If (Hit < 0) Or (Hit = M) Then
            Done := True;
          End;
        End;
      End;
    End;
  End;


End.
