{ SPDX-License-Identifier: GPL-3.0-or-later }
Unit TuiList;   {mktui: a scrolling list of numbered things: pick one, edit one after another, or mark several}

{$I Tui.Def}

{
     The items are not stored here: the list asks the program for the text of item I (GetText) when it draws it, so a list of ten thousand records costs what the window shows.  Items are numbered
     0 .. Count - 1.  Three ways to use it:

         TuiPickList(Ui, 'Language', N, @Text, Chosen)       one item: Enter or a double click chooses, Esc cancels
         TuiRunList(Ui, 'Areas', N, @Text, @Edit)            Enter or a double click calls Edit(Index); the list is drawn again; Esc leaves
         TuiMarkList(Ui, 'Offline types', N, @Text, Marked)  Space or a click marks, Enter is OK, Esc cancels
         TuiChecks(Ui, 'Types', ['a', 'b'], Marked)          the same over a few fixed names

     For more (the keys Ins and Del, Tab to move to a related item, a footer of your own) use TTuiList directly: set the fields and call Run.

     Keys: Up / Down, PgUp / PgDn, Home / End, the wheel; typing letters jumps to the next item that starts with them (the letters are forgotten after a second).  The mouse: a click selects (marks, in a
     list of marks), a double click chooses / edits.  A list longer than the window shows a scroll bar at the right.  The window is as wide as the longest of the first hundred items (or Width) and as high
     as the list, within the screen; a screen smaller than 18 x 7 shows "Terminal too small".
}

Interface

Uses TuiCell, TuiKeys, TuiScreen, TuiTheme, TuiUi;

Type
  TTuiListMode = (lmPick, lmRun, lmMark);
  TTuiItemText = Function(Index: Integer): String Of Object;
  TTuiItemProc = Procedure(Index: Integer) Of Object;
  TTuiListKey = Function(Index: Integer; Const K: TTuiKey): Boolean Of Object;     {True: the key was used (the list is drawn again; Count may have changed)}
  TTuiListNav = Function(Index: Integer; Forward: Boolean): Integer Of Object;     {Tab / Shift-Tab: the item to go to}
  TTuiCellText = Function(Row, Col: Integer): String Of Object;                    {a table: the text of one cell}
  TTuiAlign = (taLeft, taRight, taCenter);

  TTuiColumn = Record
    Caption: String;
    Width: Integer;                     {columns; 0 = as wide as the caption and the first hundred rows need (at most 40)}
    Align: TTuiAlign;
    End;

  TTuiList = Class
    Title: String;
    Mode: TTuiListMode;
    Count: Integer;
    Sel: Integer;                       {the item under the bar (where Run starts, and where it ended)}
    Width: Integer;                     {columns for an item; 0 = measured}
    Footer: String;                     {the line of keys under the list; '' = by the mode}
    Marked: Array Of Boolean;           {lmMark: one flag per item (the list makes it as long as Count)}
    GetText: TTuiItemText;
    OnActivate: TTuiItemProc;           {lmRun: Enter or a double click}
    OnKey: TTuiListKey;                 {a key the list does not use itself: Ins, Del, F-keys ...}
    OnNav: TTuiListNav;                 {Tab and Shift-Tab (when given)}
    Columns: Array Of TTuiColumn;       {a table: with columns the rows come from GetCell, not GetText}
    GetCell: TTuiCellText;
    KeyCol: Integer;                    {the column that type-ahead looks at (0 = the first)}
    SortCol: Integer;                   {the column that is sorted, -1 = none: its caption shows an arrow}
    SortDesc: Boolean;
    OnHeader: TTuiItemProc;             {a click on a caption (Index = the column): the program sorts and the list is drawn again}
    Constructor Create(Const ATitle: String; AMode: TTuiListMode; ACount: Integer; AGetText: TTuiItemText);
    Function  AddColumn(Const ACaption: String; AWidth: Integer = 0; AAlign: TTuiAlign = taLeft): Integer;
    Function  Run(Ui: TTuiUi): Boolean;        {lmPick: an item was chosen; lmMark: OK; lmRun: always True}
    Private
    Top, HLeft: Integer;
    Typed: String;
    TypedAt: QWord;
    Function  ItemText(I: Integer): String;
    End;

Function TuiPickList(Ui: TTuiUi; Const Title: String; Count: Integer; GetText: TTuiItemText; Var Chosen: Integer): Boolean;
Procedure TuiRunList(Ui: TTuiUi; Const Title: String; Count: Integer; GetText: TTuiItemText; Edit: TTuiItemProc);
Function TuiMarkList(Ui: TTuiUi; Const Title: String; Count: Integer; GetText: TTuiItemText; Var Marked: Array Of Boolean): Boolean;
Function TuiChecks(Ui: TTuiUi; Const Title: String; Const Names: Array Of String; Var Marked: Array Of Boolean): Boolean;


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


Constructor TTuiList.Create(Const ATitle: String; AMode: TTuiListMode; ACount: Integer; AGetText: TTuiItemText);
  Begin
  Inherited Create;
  Title := ATitle;
  Mode := AMode;
  Count := ACount;
  GetText := AGetText;
  Sel := 0;
  Top := 0;
  SortCol := -1;
  End;


Function TTuiList.ItemText(I: Integer): String;
  Begin
  If Length(Columns) > 0 Then
    Begin
    If Assigned(GetCell) Then ItemText := GetCell(I, IMin(KeyCol, High(Columns))) Else ItemText := '';
    End
  Else If Assigned(GetText) Then
    ItemText := GetText(I)
  Else
    ItemText := '';
  End;


Function TTuiList.AddColumn(Const ACaption: String; AWidth: Integer; AAlign: TTuiAlign): Integer;
  Begin
  SetLength(Columns, Length(Columns) + 1);
  Columns[High(Columns)].Caption := ACaption;
  Columns[High(Columns)].Width := AWidth;
  Columns[High(Columns)].Align := AAlign;
  AddColumn := High(Columns);
  End;


Function Slice(Const T: String; Skip, Cols: Integer): String;      {the part of T from column Skip, Cols columns wide (a wide character cut by an edge becomes a space)}
  Var
    I, W, CW: Integer;
    U: LongWord;
    R: String;
  Begin
  R := '';
  I := 1;
  W := 0;
  While (I <= Length(T)) And (W < Skip + Cols) Do
    Begin
    U := TuiDecode(T, I);
    CW := TuiCharWidth(U);
    If W >= Skip Then
      Begin
      If W + CW > Skip + Cols Then
        R := R + ' '
      Else
        R := R + TuiEncode(U);
      End
    Else If W + CW > Skip Then
      R := R + ' ';
    Inc(W, CW);
    End;
  Slice := R;
  End;


Function PadAlign(Const T: String; Cols: Integer; A: TTuiAlign): String;
  Var
    S: String;
    N: Integer;
  Begin
  S := TuiTextCut(T, Cols);
  N := Cols - TuiTextWidth(S);
  Case A Of
    taRight: PadAlign := StringOfChar(' ', N) + S;
    taCenter: PadAlign := StringOfChar(' ', N Div 2) + S + StringOfChar(' ', N - N Div 2);
  Else
    PadAlign := S + StringOfChar(' ', N);
  End;
  End;


Function TTuiList.Run(Ui: TTuiUi): Boolean;
  Var
    S: TTuiScreen;
    K: TTuiKey;
    I, W, H, X, Y, Vis, MarkW, TextW, ThumbA, ThumbB, T, Q, Hdr, Y0, Total, C, V: Integer;
    ColW: Array Of Integer;
    Line: String;
    L: TTuiLook;
    Mark, F: String;
    Done, Small: Boolean;
    Now: QWord;
    Ch: String;

  Procedure SetCount;
    Begin
    If Mode = lmMark Then
      Begin
      If Length(Marked) < Count Then
        SetLength(Marked, Count);
      End;
    If Sel >= Count Then Sel := Count - 1;
    If Sel < 0 Then Sel := 0;
    End;

  Procedure Activate;
    Begin
    If Count = 0 Then
      Exit;
    Case Mode Of
      lmPick: Begin Run := True; Done := True; End;
      lmRun: If Assigned(OnActivate) Then OnActivate(Sel);
      lmMark: Marked[Sel] := Not Marked[Sel];
    End;
    End;

  Function StartsWith(Index: Integer; Const Prefix: String): Boolean;
    Begin
    StartsWith := LowerCase(Copy(ItemText(Index), 1, Length(Prefix))) = Prefix;
    End;

  Function Jump(Const Prefix: String; From: Integer): Boolean;      {the bar goes to the first item from From (round the list) that starts with Prefix}
    Var
      N, P: Integer;
    Begin
    Jump := False;
    For N := 0 To Count - 1 Do
      Begin
      P := (From + N) Mod Count;
      If StartsWith(P, Prefix) Then
        Begin
        Sel := P;
        Jump := True;
        Exit;
        End;
      End;
    End;

  Begin
  Run := False;
  S := Ui.S;
  Done := False;
  If Mode = lmMark Then
    SetLength(Marked, Count);
  SetCount;
  If Mode = lmMark Then MarkW := 4 Else MarkW := 0;
  Typed := '';
  HLeft := 0;
  If Length(Columns) > 0 Then Hdr := 2 Else Hdr := 0;
  While Not Done Do
    Begin
    Ui.Draw;
    Small := Ui.TooSmall(18, 7 + Hdr);
    If Small Then
      Begin
      S.Flush;
      If Not Ui.GetKey(K) Then Break;
      If (K.Kind = kkKey) And (K.Code = kEsc) Then Break;
      Continue;
      End;
    F := Footer;
    If F = '' Then
      Case Mode Of
        lmPick: F := 'Enter choose   Esc cancel';
        lmRun: F := 'Enter edit   Esc close';
        lmMark: F := 'Space mark   Enter ok   Esc cancel';
      End;
    Total := 0;
    If Length(Columns) > 0 Then
      Begin
      SetLength(ColW, Length(Columns));
      For C := 0 To High(Columns) Do
        Begin
        If Columns[C].Width > 0 Then
          ColW[C] := Columns[C].Width
        Else
          Begin
          ColW[C] := TuiTextWidth(Columns[C].Caption);
          If SortCol = C Then Inc(ColW[C], 2);
          For I := 0 To IMin(Count, 100) - 1 Do
            If Assigned(GetCell) Then
              ColW[C] := IMax(ColW[C], TuiTextWidth(GetCell(I, C)));
          If ColW[C] > 40 Then ColW[C] := 40;
          End;
        Inc(Total, ColW[C]);
        End;
      Inc(Total, 3 * High(Columns));
      TextW := Total;
      End
    Else
      Begin
      TextW := Width;
      If TextW <= 0 Then
        Begin
        TextW := 8;
        For I := 0 To IMin(Count, 100) - 1 Do
          TextW := IMax(TextW, TuiTextWidth(ItemText(I)));
        End;
      End;
    W := IMax(TextW + MarkW + 6, TuiTextWidth(Title) + 6);
    W := IMax(IMax(W, 18), TuiTextWidth(F) + 6);
    W := IMin(W, S.Cols);
    TextW := W - 6 - MarkW;
    If HLeft > Total - TextW Then HLeft := Total - TextW;
    If HLeft < 0 Then HLeft := 0;
    Vis := IMax(IMin(IMax(Count, 1), S.Rows - 7 - Hdr), 1);
    H := Vis + 5 + Hdr;
    X := (S.Cols - W) Div 2;
    Y := (S.Rows - H) Div 2;
    Y0 := Y + 1 + Hdr;                                       {the row of the first item}
    If Sel < Top Then Top := Sel;
    If Sel >= Top + Vis Then Top := Sel - Vis + 1;
    If Top > Count - Vis Then Top := Count - Vis;
    If Top < 0 Then Top := 0;
    Ui.Box(X, Y, W, H, Title);
    If Hdr > 0 Then
      Begin
      Line := '';
      For C := 0 To High(Columns) Do
        Begin
        If C > 0 Then Line := Line + ' ' + TuiEncode($2502) + ' ';
        If SortCol = C Then
          Begin
          If SortDesc Then Mark := TuiEncode($25BC) Else Mark := TuiEncode($25B2);
          Line := Line + PadAlign(TuiTextCut(Columns[C].Caption, ColW[C] - 2) + ' ' + Mark, ColW[C], Columns[C].Align);
          End
        Else
          Line := Line + PadAlign(Columns[C].Caption, ColW[C], Columns[C].Align);
        End;
      TuiFillLook(S, X + 2, Y + 1, W - 4, Theme.Title);
      TuiPutLook(S, X + 3 + MarkW, Y + 1, Slice(Line, HLeft, TextW), Theme.Title);
      For I := 2 To W - 3 Do
        S.Next.Put(X + I, Y + 2, $2500, Theme.Frame.Fg, Theme.Frame.Bg, Theme.Frame.Fl);
      End;
    If Count = 0 Then
      TuiPutLook(S, X + 3, Y0 + 1, '(none)', Theme.Disabled);
    For I := 0 To Vis - 1 Do
      Begin
      Q := Top + I;
      If Q >= Count Then Break;
      If Q = Sel Then L := Theme.Selected Else L := Theme.Normal;
      TuiFillLook(S, X + 2, Y0 + I, W - 4, L);
      If Mode = lmMark Then
        Begin
        If Marked[Q] Then Mark := '[x] ' Else Mark := '[ ] ';
        TuiPutLook(S, X + 3, Y0 + I, Mark, L);
        End;
      If Hdr > 0 Then
        Begin
        Line := '';
        For C := 0 To High(Columns) Do
          Begin
          If C > 0 Then Line := Line + ' ' + TuiEncode($2502) + ' ';
          If Assigned(GetCell) Then
            Line := Line + PadAlign(GetCell(Q, C), ColW[C], Columns[C].Align)
          Else
            Line := Line + StringOfChar(' ', ColW[C]);
          End;
        TuiPutLook(S, X + 3 + MarkW, Y0 + I, Slice(Line, HLeft, TextW), L);
        End
      Else
        TuiPutLook(S, X + 3 + MarkW, Y0 + I, TuiTextCut(ItemText(Q), TextW), L);
      End;
    If Count > Vis Then                                       {the scroll bar: a thumb in the right border column}
      Begin
      ThumbA := Top * Vis Div Count;
      ThumbB := (Top + Vis) * Vis Div Count;
      If ThumbB <= ThumbA Then ThumbB := ThumbA + 1;
      For I := 0 To Vis - 1 Do
        If (I >= ThumbA) And (I < ThumbB) Then
          S.Next.Put(X + W - 2, Y0 + I, $2588, Theme.Frame.Fg, Theme.Frame.Bg, Theme.Frame.Fl)
        Else
          S.Next.Put(X + W - 2, Y0 + I, $2591, Theme.Frame.Fg, Theme.Frame.Bg, Theme.Frame.Fl);
      End;
    TuiPutLook(S, X + 3, Y + H - 3, TuiTextCut(F, W - 6), Theme.Hint);
    S.SetCursor(0, 0, False);
    S.Flush;
    If Not Ui.GetKey(K) Then
      Break;
    If Assigned(OnKey) And (K.Kind = kkKey) And (K.Code <> kEsc) And (K.Code <> kEnter) And (K.Code <> kUp) And (K.Code <> kDown) And
       (K.Code <> kPgUp) And (K.Code <> kPgDn) And (K.Code <> kHome) And (K.Code <> kEnd) And (K.Code <> kTab) Then
      If OnKey(Sel, K) Then
        Begin
        SetCount;
        Continue;
        End;
    If K.Kind = kkKey Then
      Case K.Code Of
        kEsc: Begin If Mode = lmRun Then Run := True; Done := True; End;
        kEnter:
          If Mode = lmMark Then
            Begin Run := True; Done := True; End
          Else
            Activate;
        kUp: If Sel > 0 Then Dec(Sel);
        kDown: If Sel < Count - 1 Then Inc(Sel);
        kHome: Sel := 0;
        kEnd: Sel := IMax(Count - 1, 0);
        kLeft: If HLeft > 0 Then HLeft := IMax(HLeft - 8, 0);
        kRight: If (Hdr > 0) And (HLeft < Total - TextW) Then HLeft := IMin(HLeft + 8, Total - TextW);
        kPgUp: Sel := IMax(Sel - (Vis - 1), 0);
        kPgDn: Sel := IMax(IMin(Sel + (Vis - 1), Count - 1), 0);
        kTab:
          If Assigned(OnNav) And (Count > 0) Then
            Begin
            T := OnNav(Sel, K.Mods And kmShift = 0);
            If (T >= 0) And (T < Count) Then Sel := T;
            End;
      End
    Else If K.Kind = kkChar Then
      Begin
      If (K.Mods = 0) And (K.Ch = 32) And (Mode = lmMark) And (Count > 0) Then
        Marked[Sel] := Not Marked[Sel]
      Else If (K.Mods And (kmCtrl Or kmAlt) = 0) And (K.Ch > 32) And (Count > 0) Then
        Begin
        Now := GetTickCount64;
        If Now - TypedAt > 1000 Then
          Typed := '';
        TypedAt := Now;
        Ch := LowerCase(TuiEncode(K.Ch));
        Typed := Typed + Ch;
        If Not Jump(Typed, Sel) And (Typed <> Ch) Then
          Begin
          Typed := Ch;                                        {no item starts with all of them: start again with this letter, at the next item}
          Jump(Typed, Sel + 1);
          End;
        End;
      End
    Else If K.Kind = kkMouse Then
      Begin
      If K.Act = maWheelUp Then
        Sel := IMax(Sel - 3, 0)
      Else If K.Act = maWheelDown Then
        Sel := IMax(IMin(Sel + 3, Count - 1), 0)
      Else If (K.Act = maDown) And (Hdr > 0) And (K.MY = Y + 1) And (K.MX >= X + 3 + MarkW) And (K.MX < X + 3 + MarkW + TextW) Then
        Begin                                                {a click on a caption}
        V := K.MX - (X + 3 + MarkW) + HLeft;
        For C := 0 To High(Columns) Do
          Begin
          If V < ColW[C] Then
            Begin
            If Assigned(OnHeader) Then OnHeader(C);
            Break;
            End;
          Dec(V, ColW[C] + 3);
          If V < 0 Then Break;
          End;
        End
      Else If (K.Act = maDown) And (K.MX > X) And (K.MX < X + W - 1) And (K.MY >= Y0) And (K.MY < Y0 + Vis) And (Top + K.MY - Y0 < Count) Then
        Begin
        Sel := Top + K.MY - Y0;
        If Mode = lmMark Then
          Begin
          If K.Clicks < 2 Then Marked[Sel] := Not Marked[Sel];       {a double click is two clicks: it marks once}
          End
        Else If K.Clicks >= 2 Then
          Activate;
        End;
      End;
    End;
  S.SetCursor(0, 0, False);
  End;


Function TuiPickList(Ui: TTuiUi; Const Title: String; Count: Integer; GetText: TTuiItemText; Var Chosen: Integer): Boolean;
  Var
    L: TTuiList;
  Begin
  L := TTuiList.Create(Title, lmPick, Count, GetText);
  L.Sel := Chosen;
  TuiPickList := L.Run(Ui);
  If TuiPickList Then
    Chosen := L.Sel;
  L.Free;
  End;


Procedure TuiRunList(Ui: TTuiUi; Const Title: String; Count: Integer; GetText: TTuiItemText; Edit: TTuiItemProc);
  Var
    L: TTuiList;
  Begin
  L := TTuiList.Create(Title, lmRun, Count, GetText);
  L.OnActivate := Edit;
  L.Run(Ui);
  L.Free;
  End;


Function TuiMarkList(Ui: TTuiUi; Const Title: String; Count: Integer; GetText: TTuiItemText; Var Marked: Array Of Boolean): Boolean;
  Var
    L: TTuiList;
    I: Integer;
  Begin
  L := TTuiList.Create(Title, lmMark, Count, GetText);
  SetLength(L.Marked, Count);
  For I := 0 To IMin(Count, Length(Marked)) - 1 Do
    L.Marked[I] := Marked[I];
  TuiMarkList := L.Run(Ui);
  If TuiMarkList Then
    For I := 0 To IMin(Count, Length(Marked)) - 1 Do
      Marked[I] := L.Marked[I];
  L.Free;
  End;


Type
  TNames = Class
    Names: Array Of String;
    Function Text(Index: Integer): String;
    End;

Function TNames.Text(Index: Integer): String;
  Begin
  Text := Names[Index];
  End;


Function TuiChecks(Ui: TTuiUi; Const Title: String; Const Names: Array Of String; Var Marked: Array Of Boolean): Boolean;
  Var
    N: TNames;
    I: Integer;
  Begin
  N := TNames.Create;
  SetLength(N.Names, Length(Names));
  For I := 0 To High(Names) Do
    N.Names[I] := Names[I];
  TuiChecks := TuiMarkList(Ui, Title, Length(Names), @N.Text, Marked);
  N.Free;
  End;


End.
