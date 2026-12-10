{ SPDX-License-Identifier: GPL-3.0-or-later }
Unit TuiUi;   {mktui: the small widgets: a line to type, a question, menus, a colour picker, a page of text, a message}

{$I Tui.Def}

{
     Every widget is a loop of its own: the base layer (what the program shows behind: its canvas, its status lines) is drawn by the Base procedure, the widget over it, the frame is
     written, a key is read.  A terminal that changes size is followed (the screen is made again, and what is open is drawn again).  The colours come from Theme (TuiTheme).

     Sizes: nothing assumes a screen size.  A widget is as wide as its text needs, up to the screen less two columns, and as high as its items need, up to the screen less six rows;
     the text is measured in columns (wide characters count 2, combining marks 0) and cut to the box.  A screen smaller than a widget's minimum shows "Terminal too small" in place of
     the widget; Esc leaves it, a resize brings the widget back.

     Mouse: a click on an item of a menu chooses it, the wheel scrolls (menus, pages of text).  A double click is counted by TuiTerm (K.Clicks) for the widgets that need one (lists of forms).
}

Interface

Uses TuiCell, TuiKeys, TuiScreen, TuiTheme, TuiEdit;

Type
  TTuiBaseProc = Procedure Of Object;

  TTuiUi = Class
    S: TTuiScreen;
    Base: TTuiBaseProc;
    Gone: Boolean;                                                {the keyboard has ended (the terminal is gone)}
    Constructor Create(AScreen: TTuiScreen; ABase: TTuiBaseProc);
    Function  GetKey(Var K: TTuiKey): Boolean;                    {waits; a resize is followed and given on as kkResize}
    Function  GetKeyTimed(Var K: TTuiKey; Ms: Integer): Integer;  {0 a key, 1 nothing came in Ms milliseconds, 2 the keyboard has ended}
    Procedure Draw;                                               {the base layer into the frame}
    Procedure Box(X, Y, W, H: Integer; Const Title: String);      {a framed, filled window in the frame}
    Function  TooSmall(NeedW, NeedH: Integer): Boolean;           {the screen is smaller: "Terminal too small" is drawn (the caller flushes and reads a key)}
    Function  Input(Const Title: String; Var Text: String; MaxChars: Integer): Boolean;   {MaxChars counts characters (code points)}
    Function  Ask(Const Question, Keys: String; Default: Char = #0): Char;   {one of Keys (capitals); Esc is #27; Enter is Default when there is one}
    Function  YesNo(Const Question: String; Default: Boolean): Boolean;   {Y, N, Enter is the default, Esc is no}
    Function  Menu(Const Title: String; Const Items: Array Of String; Sel: Integer): Integer;   {the index of the item; -1 for Esc}
    Function  MenuTwo(Const Title: String; Const Cats: Array Of String; Const Items: Array Of String; Var Cat, Sel: Integer): Integer;   {Items: 'cat|id|label|keys'}
    Function  PickColour(Const Title: String; Var C: TTuiColour): Boolean;
    Procedure ShowText(Const Title: String; Const Lines: Array Of String);   {a scrolling page; a letter or Enter or Esc ends it}
    Procedure Message(Const Title, Text: String);                 {a page of text (lines separated by LF) that waits for a key}
    Procedure Wait(Const Text: String);                           {a "please wait" box, drawn once and written; no key is read (the next Draw takes it away)}
    End;

Const
  TuiPickW = 38;                                                  {the colour picker}
  TuiPickH = 22;


Implementation

Uses SysUtils, TuiTerm, MKExtColor;

Function Max(A, B: Integer): Integer;
  Begin
  If A > B Then Max := A Else Max := B;
  End;


Function Min(A, B: Integer): Integer;
  Begin
  If A < B Then Min := A Else Min := B;
  End;


Constructor TTuiUi.Create(AScreen: TTuiScreen; ABase: TTuiBaseProc);
  Begin
  Inherited Create;
  S := AScreen;
  Base := ABase;
  Gone := False;
  End;


Function TTuiUi.GetKey(Var K: TTuiKey): Boolean;
  Var
    C, R: Integer;
  Begin
  GetKey := False;
  If Gone Then
    Exit;
  If Not TuiReadKey(K, -1) Then
    Begin
    Gone := True;
    Exit;
    End;
  If K.Kind = kkResize Then
    If TuiTermSize(C, R) Then
      S.Resize(C, R);
  GetKey := True;
  End;


Function TTuiUi.GetKeyTimed(Var K: TTuiKey; Ms: Integer): Integer;
  Var
    C, R: Integer;
  Begin
  GetKeyTimed := 2;
  If Gone Then
    Exit;
  If Not TuiReadKey(K, Ms) Then
    Begin
    If TuiKeyGone Then
      Gone := True
    Else
      GetKeyTimed := 1;
    Exit;
    End;
  If K.Kind = kkResize Then
    If TuiTermSize(C, R) Then
      S.Resize(C, R);
  GetKeyTimed := 0;
  End;


Procedure TTuiUi.Draw;
  Begin
  If Assigned(Base) Then
    Base;
  End;


Procedure TTuiUi.Box(X, Y, W, H: Integer; Const Title: String);
  Var
    I: Integer;
    F: TTuiLook;
  Begin
  F := Theme.Frame;
  For I := 0 To H - 1 Do
    TuiFillLook(S, X, Y + I, W, Theme.Normal);
  For I := 1 To W - 2 Do
    Begin
    S.Next.Put(X + I, Y, $2500, F.Fg, F.Bg, F.Fl);
    S.Next.Put(X + I, Y + H - 1, $2500, F.Fg, F.Bg, F.Fl);
    End;
  S.Next.Put(X, Y, $250C, F.Fg, F.Bg, F.Fl);
  S.Next.Put(X + W - 1, Y, $2510, F.Fg, F.Bg, F.Fl);
  S.Next.Put(X, Y + H - 1, $2514, F.Fg, F.Bg, F.Fl);
  S.Next.Put(X + W - 1, Y + H - 1, $2518, F.Fg, F.Bg, F.Fl);
  For I := 1 To H - 2 Do
    Begin
    S.Next.Put(X, Y + I, $2502, F.Fg, F.Bg, F.Fl);
    S.Next.Put(X + W - 1, Y + I, $2502, F.Fg, F.Bg, F.Fl);
    End;
  If (Title <> '') And (W > 6) Then
    TuiPutLook(S, X + 2, Y, ' ' + TuiTextCut(Title, W - 6) + ' ', Theme.Title);
  End;


Function TTuiUi.TooSmall(NeedW, NeedH: Integer): Boolean;
  Var
    T: String;
  Begin
  TooSmall := (S.Cols < NeedW) Or (S.Rows < NeedH);
  If Not TooSmall Then
    Exit;
  TuiFillLook(S, 0, 0, S.Cols, Theme.Normal);
  TuiPutLook(S, 0, 0, TuiTextCut('Terminal too small', S.Cols), Theme.Normal);
  If S.Rows > 1 Then
    Begin
    TuiFillLook(S, 0, 1, S.Cols, Theme.Normal);
    T := 'needs ' + IntToStr(NeedW) + 'x' + IntToStr(NeedH) + ', Esc';
    TuiPutLook(S, 0, 1, TuiTextCut(T, S.Cols), Theme.Hint);
    End;
  S.SetCursor(0, 0, False);
  End;


{ a small screen: the notice is shown, a key is read; True when the widget is to end (Esc, or the keyboard has ended) }
Function Notice(Ui: TTuiUi; NeedW, NeedH: Integer; Var K: TTuiKey; Var Small: Boolean): Boolean;
  Begin
  Notice := False;
  Small := Ui.TooSmall(NeedW, NeedH);
  If Not Small Then
    Exit;
  Ui.S.Flush;
  If Not Ui.GetKey(K) Then
    Notice := True
  Else If (K.Kind = kkKey) And (K.Code = kEsc) Then
    Notice := True;
  End;


{ ------------------------------------------------------------------ a line to type }

Function TTuiUi.Input(Const Title: String; Var Text: String; MaxChars: Integer): Boolean;
  Var
    E: TTuiEdit;
    K: TTuiKey;
    W, X, Y, FieldW: Integer;
    Small: Boolean;
  Begin
  Input := False;
  E := TTuiEdit.Create(MaxChars);
  E.SetText(Text);
  While True Do
    Begin
    Draw;
    If Notice(Self, 24, 5, K, Small) Then
      Break;
    If Small Then
      Continue;
    W := Min(Max(S.Cols - 6, 24), 64);
    If W > S.Cols Then W := S.Cols;
    FieldW := W - 4;
    X := (S.Cols - W) Div 2;
    Y := Max(S.Rows Div 2 - 2, 0);
    If Y > S.Rows - 5 Then Y := S.Rows - 5;
    Box(X, Y, W, 5, Title);
    E.Draw(S, X + 2, Y + 2, FieldW, Theme.FieldFocus, True);
    TuiPutLook(S, X + 2, Y + 3, TuiTextCut('Enter ok   Esc cancel', FieldW), Theme.Hint);
    S.Flush;
    If Not GetKey(K) Then
      Break;
    If E.Key(K) Then
      Continue;
    If K.Kind = kkKey Then
      Case K.Code Of
        kEnter:
          Begin
          Text := E.Text;
          Input := True;
          Break;
          End;
        kEsc: Break;
      End;
    End;
  E.Free;
  S.SetCursor(0, 0, False);
  End;


{ ------------------------------------------------------------------ a question }

Function TTuiUi.Ask(Const Question, Keys: String; Default: Char = #0): Char;
  Var
    K: TTuiKey;
    W, X, Y: Integer;
    C: Char;
    Small: Boolean;
  Begin
  Ask := #27;
  While True Do
    Begin
    Draw;
    If Notice(Self, 14, 5, K, Small) Then
      Exit;
    If Small Then
      Continue;
    W := Min(Max(TuiTextWidth(Question) + 6, 30), S.Cols);
    X := (S.Cols - W) Div 2;
    Y := Max(S.Rows Div 2 - 2, 0);
    If Y > S.Rows - 5 Then Y := S.Rows - 5;
    Box(X, Y, W, 5, '');
    TuiPutLook(S, X + 3, Y + 2, TuiTextCut(Question, W - 6), Theme.Normal);
    S.SetCursor(0, 0, False);
    S.Flush;
    If Not GetKey(K) Then
      Exit;
    If (K.Kind = kkKey) And (K.Code = kEsc) Then
      Exit;
    If (K.Kind = kkKey) And (K.Code = kEnter) And (Default <> #0) Then
      Begin
      Ask := UpCase(Default);
      Exit;
      End;
    If (K.Kind = kkChar) And (K.Ch < 128) And (K.Mods And (kmCtrl Or kmAlt) = 0) Then
      Begin
      C := UpCase(Chr(K.Ch));
      If Pos(C, Keys) > 0 Then
        Begin
        Ask := C;
        Exit;
        End;
      End;
    End;
  End;


Function TTuiUi.YesNo(Const Question: String; Default: Boolean): Boolean;
  Var
    D: Char;
  Begin
  If Default Then D := 'Y' Else D := 'N';
  YesNo := Ask(Question, 'YN', D) = 'Y';
  End;


{ ------------------------------------------------------------------ a menu }

Function TTuiUi.Menu(Const Title: String; Const Items: Array Of String; Sel: Integer): Integer;
  Var
    K: TTuiKey;
    I, J, N, First, After, W, X, Y, H, Top, Vis: Integer;
    Hot: LongWord;
    L: TTuiLook;
    Small: Boolean;
  Begin
  Menu := -1;
  If High(Items) < 0 Then
    Exit;
  W := TuiTextWidth(Title) + 6;
  For I := 0 To High(Items) Do
    W := Max(W, TuiTextWidth(TuiPlainCaption(Items[I])) + 6);
  Top := 0;
  If Sel < 0 Then Sel := 0;
  If Sel > High(Items) Then Sel := High(Items);
  While True Do
    Begin
    Draw;
    If Notice(Self, 12, 7, K, Small) Then
      Exit;
    If Small Then
      Continue;
    Vis := Min(High(Items) + 1, S.Rows - 6);
    H := Vis + 4;
    W := Min(W, S.Cols - 2);
    X := (S.Cols - W) Div 2;
    Y := (S.Rows - H) Div 2;
    Box(X, Y, W, H, Title);
    If Sel < Top Then Top := Sel;
    If Sel >= Top + Vis Then Top := Sel - Vis + 1;
    If Top > High(Items) + 1 - Vis Then Top := High(Items) + 1 - Vis;
    For I := 0 To Vis - 1 Do
      Begin
      If I = Sel - Top Then L := Theme.Selected Else L := Theme.Normal;
      TuiFillLook(S, X + 2, Y + 2 + I, W - 4, L);
      If I = Sel - Top Then
        TuiPutCaption(S, X + 3, Y + 2 + I, W - 6, Items[Top + I], L, L)
      Else
        TuiPutCaption(S, X + 3, Y + 2 + I, W - 6, Items[Top + I], L, Theme.Hotkey);
      End;
    If Top > 0 Then
      S.Next.Put(X + W - 2, Y + 1, $2191, Theme.Frame.Fg, Theme.Frame.Bg, Theme.Frame.Fl);              {more above}
    If Top + Vis <= High(Items) Then
      S.Next.Put(X + W - 2, Y + H - 2, $2193, Theme.Frame.Fg, Theme.Frame.Bg, Theme.Frame.Fl);         {more below}
    S.SetCursor(0, 0, False);
    S.Flush;
    If Not GetKey(K) Then
      Exit;
    If K.Kind = kkKey Then
      Case K.Code Of
        kEsc: Exit;
        kEnter: Begin Menu := Sel; Exit; End;
        kUp: If Sel > 0 Then Dec(Sel);
        kDown: If Sel < High(Items) Then Inc(Sel);
        kHome: Sel := 0;
        kEnd: Sel := High(Items);
        kPgUp: Begin Dec(Sel, Vis); If Sel < 0 Then Sel := 0; End;
        kPgDn: Begin Inc(Sel, Vis); If Sel > High(Items) Then Sel := High(Items); End;
      End
    Else If K.Kind = kkChar Then
      Begin
      If K.Mods And (kmCtrl Or kmAlt) = 0 Then
        Begin
        Hot := K.Ch;
        If (Hot >= Ord('A')) And (Hot <= Ord('Z')) Then Inc(Hot, 32);
        N := 0;
        First := -1;
        After := -1;
        For J := 0 To High(Items) Do
          If TuiHotkeyOf(Items[J]) = Hot Then
            Begin
            Inc(N);
            If First < 0 Then First := J;
            If (J > Sel) And (After < 0) Then After := J;
            End;
        If N = 1 Then
          Begin
          Menu := First;                                  {the only item with that letter: chosen}
          Exit;
          End
        Else If N > 1 Then
          Begin
          If After >= 0 Then Sel := After Else Sel := First;      {several: the next one is selected, Enter chooses}
          End;
        End;
      End
    Else If K.Kind = kkMouse Then
      Begin
      If K.Act = maWheelUp Then
        Sel := Max(Sel - 3, 0)
      Else If K.Act = maWheelDown Then
        Sel := Min(Sel + 3, High(Items))
      Else If (K.Act = maDown) And (K.MX >= X) And (K.MX < X + W) And (K.MY >= Y + 2) And (K.MY < Y + 2 + Vis) Then
        Begin
        Menu := Top + K.MY - Y - 2;
        Exit;
        End;
      End;
    End;
  End;


{ ------------------------------------------------------------------ a menu of groups: the groups on the left, the items of the group on the right }

Function Field(Const S: String; N: Integer): String;      {the N'th (0 based) field of a string with | between the fields}
  Var
    I, K, P: Integer;
  Begin
  K := 0;
  P := 1;
  For I := 1 To Length(S) + 1 Do
    If (I > Length(S)) Or (S[I] = '|') Then
      Begin
      If K = N Then
        Begin
        Field := Copy(S, P, I - P);
        Exit;
        End;
      Inc(K);
      P := I + 1;
      End;
  Field := '';
  End;


Function TTuiUi.MenuTwo(Const Title: String; Const Cats: Array Of String; Const Items: Array Of String; Var Cat, Sel: Integer): Integer;
  Var
    K: TTuiKey;
    I, J, N, CatW, ItemW, W, H, X, Y, Rows, Top, CatTop, Focus, KeyW, LabW, Clip, First, After: Integer;
    Hot: LongWord;
    Idx: Array Of Integer;                      {the items of the group shown}
    L: TTuiLook;
    T, KeyT: String;
    Small: Boolean;

  Procedure Collect;
    Var
      JJ: Integer;
    Begin
    SetLength(Idx, 0);
    For JJ := 0 To High(Items) Do
      If StrToIntDef(Field(Items[JJ], 0), -1) = Cat Then
        Begin
        SetLength(Idx, Length(Idx) + 1);
        Idx[High(Idx)] := JJ;
        End;
    If Sel >= Length(Idx) Then Sel := Length(Idx) - 1;
    If Sel < 0 Then Sel := 0;
    End;

  Begin
  MenuTwo := -1;
  If High(Cats) < 0 Then
    Exit;
  CatW := TuiTextWidth(Title);
  For I := 0 To High(Cats) Do
    CatW := Max(CatW, TuiTextWidth(TuiPlainCaption(Cats[I])));
  LabW := 0;
  KeyW := 0;
  Rows := High(Cats) + 1;
  For I := 0 To High(Items) Do
    Begin
    LabW := Max(LabW, TuiTextWidth(TuiPlainCaption(Field(Items[I], 2))));
    KeyW := Max(KeyW, TuiTextWidth(Field(Items[I], 3)));
    N := 0;
    For J := 0 To High(Items) Do
      If Field(Items[J], 0) = Field(Items[I], 0) Then Inc(N);
    Rows := Max(Rows, N);
    End;
  If Cat < 0 Then Cat := 0;
  If Cat > High(Cats) Then Cat := High(Cats);
  Focus := 0;
  Top := 0;
  CatTop := 0;
  Collect;
  While True Do
    Begin
    Draw;
    If Notice(Self, CatW + 16, 7, K, Small) Then
      Exit;
    If Small Then
      Continue;
    ItemW := Min(LabW + KeyW + 3, S.Cols - 2 - CatW - 9);
    W := CatW + ItemW + 9;
    N := Min(Rows, S.Rows - 6);                 {rows of the lists that show}
    H := N + 4;
    X := (S.Cols - W) Div 2;
    Y := (S.Rows - H) Div 2;
    Box(X, Y, W, H, Title);
    If Focus = 1 Then
      Begin
      If Sel < Top Then Top := Sel;
      If Sel >= Top + N Then Top := Sel - N + 1;
      End
    Else
      Top := 0;
    If Cat < CatTop Then CatTop := Cat;
    If Cat >= CatTop + N Then CatTop := Cat - N + 1;
    Clip := ItemW - KeyW - 1;                   {the room of a label}
    For I := 0 To N - 1 Do
      Begin
      TuiPutLook(S, X + CatW + 5, Y + 2 + I, TuiEncode($2502), Theme.Frame);        {a vertical line}
      If CatTop + I <= High(Cats) Then
        Begin
        If CatTop + I = Cat Then
          If Focus = 0 Then L := Theme.Selected
          Else L := Theme.SelectedInactive
        Else
          L := Theme.Normal;
        TuiFillLook(S, X + 2, Y + 2 + I, CatW + 2, L);
        If CatTop + I = Cat Then
          TuiPutCaption(S, X + 3, Y + 2 + I, CatW, Cats[CatTop + I], L, L)
        Else
          TuiPutCaption(S, X + 3, Y + 2 + I, CatW, Cats[CatTop + I], L, Theme.Hotkey);
        End;
      If Top + I <= High(Idx) Then
        Begin
        If (Top + I = Sel) And (Focus = 1) Then L := Theme.Selected Else L := Theme.Normal;
        T := Field(Items[Idx[Top + I]], 2);
        KeyT := Field(Items[Idx[Top + I]], 3);
        TuiFillLook(S, X + CatW + 7, Y + 2 + I, ItemW, L);
        If (Top + I = Sel) And (Focus = 1) Then
          TuiPutCaption(S, X + CatW + 7, Y + 2 + I, Max(Clip, 1), T, L, L)
        Else
          TuiPutCaption(S, X + CatW + 7, Y + 2 + I, Max(Clip, 1), T, L, Theme.Hotkey);
        TuiPutLook(S, X + CatW + 7 + ItemW - TuiTextWidth(KeyT) - 1, Y + 2 + I, KeyT, L);
        End;
      End;
    S.SetCursor(0, 0, False);
    S.Flush;
    If Not GetKey(K) Then
      Exit;
    If K.Kind = kkKey Then
      Case K.Code Of
        kEsc: If Focus = 1 Then Focus := 0 Else Exit;
        kLeft: If Focus = 1 Then Focus := 0;
        kTab: If Focus = 1 Then Focus := 0 Else If Length(Idx) > 0 Then Focus := 1;
        kRight: If (Focus = 0) And (Length(Idx) > 0) Then Focus := 1;
        kEnter:
          If Focus = 0 Then
            Begin
            If Length(Idx) > 0 Then Focus := 1;
            End
          Else
            Begin
            MenuTwo := StrToIntDef(Field(Items[Idx[Sel]], 1), -1);
            Exit;
            End;
        kUp:
          If Focus = 0 Then
            Begin If Cat > 0 Then Begin Dec(Cat); Sel := 0; Collect; End; End
          Else If Sel > 0 Then Dec(Sel);
        kDown:
          If Focus = 0 Then
            Begin If Cat < High(Cats) Then Begin Inc(Cat); Sel := 0; Collect; End; End
          Else If Sel < High(Idx) Then Inc(Sel);
        kHome: If Focus = 0 Then Begin Cat := 0; Sel := 0; Collect; End Else Sel := 0;
        kEnd: If Focus = 0 Then Begin Cat := High(Cats); Sel := 0; Collect; End Else Sel := High(Idx);
      End
    Else If K.Kind = kkChar Then
      Begin
      If K.Mods And (kmCtrl Or kmAlt) = 0 Then
        Begin
        Hot := K.Ch;
        If (Hot >= Ord('A')) And (Hot <= Ord('Z')) Then Inc(Hot, 32);
        N := 0;
        First := -1;
        After := -1;
        If Focus = 1 Then
          Begin
          For J := 0 To High(Idx) Do                      {the items of the group shown}
            If TuiHotkeyOf(Field(Items[Idx[J]], 2)) = Hot Then
              Begin
              Inc(N);
              If First < 0 Then First := J;
              If (J > Sel) And (After < 0) Then After := J;
              End;
          If N = 1 Then
            Begin
            MenuTwo := StrToIntDef(Field(Items[Idx[First]], 1), -1);
            Exit;
            End
          Else If N > 1 Then
            Begin
            If After >= 0 Then Sel := After Else Sel := First;
            End;
          End
        Else
          Begin
          For J := 0 To High(Cats) Do                     {the groups: a letter goes to the group}
            If TuiHotkeyOf(Cats[J]) = Hot Then
              Begin
              Inc(N);
              If First < 0 Then First := J;
              If (J > Cat) And (After < 0) Then After := J;
              End;
          If N > 0 Then
            Begin
            If After >= 0 Then Cat := After Else Cat := First;
            Sel := 0;
            Collect;
            If N = 1 Then Focus := 1;                    {the only group with that letter: into its items}
            End;
          End;
        End;
      End
    Else If K.Kind = kkMouse Then
      Begin
      If (K.Act = maWheelUp) Or (K.Act = maWheelDown) Then
        Begin
        If K.Act = maWheelUp Then J := -1 Else J := 1;
        If Focus = 0 Then
          Begin
          If (Cat + J >= 0) And (Cat + J <= High(Cats)) Then Begin Inc(Cat, J); Sel := 0; Collect; End;
          End
        Else If (Sel + J >= 0) And (Sel + J <= High(Idx)) Then
          Inc(Sel, J);
        End
      Else If (K.Act = maDown) And (K.MY >= Y + 2) And (K.MY < Y + 2 + N) Then
        Begin
        If (K.MX >= X + 2) And (K.MX < X + CatW + 5) And (CatTop + K.MY - Y - 2 <= High(Cats)) Then
          Begin
          Cat := CatTop + K.MY - Y - 2;
          Sel := 0;
          Collect;
          Focus := 0;
          End
        Else If (K.MX >= X + CatW + 7) And (K.MX < X + W - 2) And (Top + K.MY - Y - 2 <= High(Idx)) Then
          Begin
          Sel := Top + K.MY - Y - 2;
          MenuTwo := StrToIntDef(Field(Items[Idx[Sel]], 1), -1);
          Exit;
          End;
        End;
      End;
    End;
  End;


{ ------------------------------------------------------------------ a page of text }

Procedure TTuiUi.ShowText(Const Title: String; Const Lines: Array Of String);
  Var
    K: TTuiKey;
    I, W, X, Y, H, Top, Vis: Integer;
    Small: Boolean;
  Begin
  W := TuiTextWidth(Title) + 6;
  For I := 0 To High(Lines) Do
    W := Max(W, TuiTextWidth(Lines[I]) + 6);
  Top := 0;
  While True Do
    Begin
    Draw;
    If Notice(Self, 12, 7, K, Small) Then
      Exit;
    If Small Then
      Continue;
    Vis := Min(High(Lines) + 1, S.Rows - 6);
    H := Vis + 4;
    W := Min(W, S.Cols - 2);
    If Top > High(Lines) + 1 - Vis Then Top := Max(High(Lines) + 1 - Vis, 0);      {after a resize}
    X := (S.Cols - W) Div 2;
    Y := (S.Rows - H) Div 2;
    Box(X, Y, W, H, Title);
    For I := 0 To Vis - 1 Do
      TuiPutLook(S, X + 3, Y + 2 + I, TuiTextCut(Lines[Top + I], W - 6), Theme.Normal);
    If Top > 0 Then
      S.Next.Put(X + W - 2, Y + 1, $2191, Theme.Frame.Fg, Theme.Frame.Bg, Theme.Frame.Fl);
    If Top + Vis <= High(Lines) Then
      S.Next.Put(X + W - 2, Y + H - 2, $2193, Theme.Frame.Fg, Theme.Frame.Bg, Theme.Frame.Fl);
    S.SetCursor(0, 0, False);
    S.Flush;
    If Not GetKey(K) Then
      Exit;
    If K.Kind = kkKey Then
      Case K.Code Of
        kUp: If Top > 0 Then Dec(Top);
        kDown: If Top + Vis <= High(Lines) Then Inc(Top);
        kPgUp: Begin Dec(Top, Vis); If Top < 0 Then Top := 0; End;
        kPgDn: Begin Inc(Top, Vis); If Top + Vis > High(Lines) + 1 Then Top := High(Lines) + 1 - Vis; End;
        kHome: Top := 0;
        kEnd: Top := Max(High(Lines) + 1 - Vis, 0);
      Else
        Exit;
      End
    Else If K.Kind = kkChar Then
      Exit
    Else If (K.Kind = kkMouse) And (K.Act = maWheelUp) Then
      Top := Max(Top - 3, 0)
    Else If (K.Kind = kkMouse) And (K.Act = maWheelDown) Then
      Top := Max(Min(Top + 3, High(Lines) + 1 - Vis), 0);
    End;
  End;


Procedure TTuiUi.Message(Const Title, Text: String);
  Var
    L: Array Of String;
    I, P, N: Integer;
  Begin
  SetLength(L, 0);
  N := 0;
  P := 1;
  For I := 1 To Length(Text) + 1 Do
    If (I > Length(Text)) Or (Text[I] = #10) Then
      Begin
      SetLength(L, N + 1);
      L[N] := Copy(Text, P, I - P);
      Inc(N);
      P := I + 1;
      End;
  ShowText(Title, L);
  End;


Procedure TTuiUi.Wait(Const Text: String);
  Var
    W, X, Y: Integer;
  Begin
  Draw;
  If TooSmall(14, 5) Then
    Begin
    S.Flush;
    Exit;
    End;
  W := Min(Max(TuiTextWidth(Text) + 6, 20), S.Cols);
  X := (S.Cols - W) Div 2;
  Y := Max(S.Rows Div 2 - 2, 0);
  If Y > S.Rows - 5 Then Y := S.Rows - 5;
  Box(X, Y, W, 5, '');
  TuiPutLook(S, X + 3, Y + 2, TuiTextCut(Text, W - 6), Theme.Normal);
  S.SetCursor(0, 0, False);
  S.Flush;
  End;


{ ------------------------------------------------------------------ the colour picker }

Function HexVal(C: Char): Integer;
  Begin
  If (C >= '0') And (C <= '9') Then HexVal := Ord(C) - 48
  Else If (C >= 'a') And (C <= 'f') Then HexVal := Ord(C) - 87
  Else If (C >= 'A') And (C <= 'F') Then HexVal := Ord(C) - 55
  Else HexVal := -1;
  End;


Function TTuiUi.PickColour(Const Title: String; Var C: TTuiColour): Boolean;
  Var
    K: TTuiKey;
    Sel, Mode, X, Y, I, Row, Col, Cx, Cy: Integer;
    Rgb: LongWord;
    R, G, B: Byte;
    Hex: String;
    InHex: Boolean;
    Fg: TTuiColour;
    Info: String;
    Small: Boolean;


  Function Lum(N: Integer): Integer;
    Var
      R1, G1, B1: Byte;
    Begin
    Index256Rgb(N, R1, G1, B1);
    Lum := (R1 * 3 + G1 * 6 + B1) Div 10;
    End;


  Begin
  PickColour := False;
  Mode := 0;
  Sel := 0;
  Rgb := 0;
  InHex := False;
  Hex := '';
  Case TuiKind(C) Of
    ckIndex: Sel := C And $FF;
    ckDefault: Mode := 1;
    ckRgb:
      Begin
      Mode := 2;
      Rgb := C And $FFFFFF;
      Sel := RgbTo256((Rgb Shr 16) And $FF, (Rgb Shr 8) And $FF, Rgb And $FF);
      End;
  End;
  While True Do
    Begin
    Draw;
    If Notice(Self, TuiPickW, TuiPickH, K, Small) Then
      Exit;
    If Small Then
      Continue;
    X := (S.Cols - TuiPickW) Div 2;
    Y := 0;
    If S.Rows >= TuiPickH + 3 Then
      Y := 1;
    Box(X, Y, TuiPickW, TuiPickH, Title);
    For Row := 0 To 15 Do
      For Col := 0 To 15 Do
        Begin
        I := Row * 16 + Col;
        Cx := X + 3 + Col * 2;
        Cy := Y + 2 + Row;
        If (Mode = 0) And (I = Sel) Then
          Begin
          If Lum(I) > 128 Then Fg := TuiIndex(0) Else Fg := TuiIndex(15);
          S.PutText(Cx, Cy, '[]', Fg, TuiIndex(I), cfBold);
          End
        Else
          S.PutText(Cx, Cy, '  ', 0, TuiIndex(I), 0);
        End;
    Case Mode Of
      0: Begin Index256Rgb(Sel, R, G, B); Info := 'index ' + IntToStr(Sel) + '   #' + IntToHex(R, 2) + IntToHex(G, 2) + IntToHex(B, 2); End;
      1: Info := 'the default colour of the terminal';
      2: Info := '#' + IntToHex(Rgb, 6) + '  (24 bit)';
    End;
    If InHex Then
      Info := 'RGB: #' + Hex + '_';
    TuiFillLook(S, X + 3, Y + 19, TuiPickW - 6, Theme.Normal);
    TuiPutLook(S, X + 3, Y + 19, TuiTextCut(Info, TuiPickW - 6), Theme.Normal);
    If InHex Then
      TuiPutLook(S, X + 3, Y + 20, '0-9 a-f  Enter ok  Esc back', Theme.Hint)
    Else
      TuiPutLook(S, X + 3, Y + 20, 'arrows  Enter ok  D default  # RGB', Theme.Hint);
    S.SetCursor(0, 0, False);
    S.Flush;
    If Not GetKey(K) Then
      Exit;
    If InHex Then
      Begin
      If (K.Kind = kkKey) And (K.Code = kEsc) Then
        InHex := False
      Else If (K.Kind = kkKey) And (K.Code = kBack) Then
        Delete(Hex, Length(Hex), 1)
      Else If (K.Kind = kkKey) And (K.Code = kEnter) Then
        Begin
        If Length(Hex) = 6 Then
          Begin
          Rgb := 0;
          For I := 1 To 6 Do
            Rgb := Rgb * 16 + LongWord(HexVal(Hex[I]));
          Mode := 2;
          Sel := RgbTo256((Rgb Shr 16) And $FF, (Rgb Shr 8) And $FF, Rgb And $FF);
          InHex := False;
          End;
        End
      Else If (K.Kind = kkChar) And (K.Ch < 128) And (HexVal(Chr(K.Ch)) >= 0) And (Length(Hex) < 6) Then
        Hex := Hex + Chr(K.Ch);
      Continue;
      End;
    If K.Kind = kkKey Then
      Case K.Code Of
        kEsc: Exit;
        kEnter:
          Begin
          Case Mode Of
            0: C := TuiIndex(Sel);
            1: C := 0;
            2: C := TuiRgb((Rgb Shr 16) And $FF, (Rgb Shr 8) And $FF, Rgb And $FF);
          End;
          PickColour := True;
          Exit;
          End;
        kLeft: Begin Mode := 0; If Sel > 0 Then Dec(Sel); End;
        kRight: Begin Mode := 0; If Sel < 255 Then Inc(Sel); End;
        kUp: Begin Mode := 0; If Sel >= 16 Then Dec(Sel, 16); End;
        kDown: Begin Mode := 0; If Sel < 240 Then Inc(Sel, 16); End;
        kHome: Begin Mode := 0; Sel := 0; End;
        kEnd: Begin Mode := 0; Sel := 255; End;
      End
    Else If K.Kind = kkChar Then
      Begin
      If (K.Mods = 0) And ((K.Ch = Ord('d')) Or (K.Ch = Ord('D'))) Then
        Mode := 1
      Else If (K.Mods = 0) And (K.Ch = Ord('#')) Then
        Begin InHex := True; Hex := ''; End;
      End
    Else If (K.Kind = kkMouse) And (K.Act = maWheelUp) And (Sel >= 16) Then
      Begin Mode := 0; Dec(Sel, 16); End
    Else If (K.Kind = kkMouse) And (K.Act = maWheelDown) And (Sel < 240) Then
      Begin Mode := 0; Inc(Sel, 16); End
    Else If (K.Kind = kkMouse) And (K.Act = maDown) And (K.MX >= X + 3) And (K.MX < X + 3 + 32) And (K.MY >= Y + 2) And (K.MY < Y + 18) Then
      Begin
      Mode := 0;
      Sel := (K.MY - Y - 2) * 16 + (K.MX - X - 3) Div 2;
      End;
    End;
  End;


End.
