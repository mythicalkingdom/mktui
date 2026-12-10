{ SPDX-License-Identifier: GPL-3.0-or-later }
Unit TuiScreen;   {mktui: the screen: a frame of cells, written to a UTF-8 terminal as the changes since the last frame}

{$I Tui.Def}

{
     The program draws into Next (a TTuiGrid the size of the terminal: a picture through ShowGrid, text through PutText).  Render
     compares Next with Last (what the terminal shows) and returns the escape sequences that make the terminal show Next: for every run of changed
     cells a cursor position, the colours where they change, the text.  The cursor is positioned again after a wide character or a character with
     combining marks, so a terminal that measures one of them differently cannot shift the rest of the row.  The terminal is not asked for anything.

     Render does not touch the terminal; Open / Close / Flush / ReadByte do, through TuiTerm.  Colours are cut to what the terminal has
     (Depth: 0 16 colours, 1 256, 2 24 bit; the cells keep their colour).  Open uses the alternate screen with autowrap off; Close and an exit of the program put the terminal back.
}

Interface

Uses TuiCell;

Type
  TTuiScreen = Class
    Cols, Rows: Integer;
    Depth: Byte;
    Next, Last: TTuiGrid;
    CurX, CurY: Integer;
    CurVisible: Boolean;
    Mouse: Boolean;                                                             {Open also switches the mouse and paste reports on}
    Constructor Create(ACols, ARows: Integer; ADepth: Byte);
    Destructor Destroy; Override;
    Procedure Clear;                                                            {Next: every cell empty}
    Procedure ShowGrid(G: TTuiGrid; OffX, OffY, ScrX, ScrY, CW, CH: Integer);    {a rectangle of G (from OffX, OffY) at ScrX, ScrY of the frame}
    Procedure PutText(X, Y: Integer; Const S: String; Fg, Bg: TTuiColour; Flags: Byte);   {UTF-8 text}
    Procedure SetCursor(X, Y: Integer; Visible: Boolean);
    Function  Render: String;                                                   {the sequences for the changes (''  when there are none); Last becomes Next}
    Procedure Resize(ACols, ARows: Integer);                                    {the terminal has another size: new frames, the next Render draws everything}
    Procedure Invalidate;                                                       {the terminal shows something else: the next Render clears it and draws everything}
    Function  Open: Boolean;                                                    {the terminal in raw mode on the alternate screen}
    Procedure Close;
    Procedure Flush;                                                            {Render and write it}
    Private
    Valid: Boolean;
    PenOk: Boolean;
    PenFg, PenBg: TTuiColour;
    PenFl: Byte;
    LastCurX, LastCurY: Integer;
    LastCurVisible, LastCurValid: Boolean;
    End;


Implementation

Uses SysUtils, TuiSgr, TuiTerm;

Const
  Esc = #27;


Constructor TTuiScreen.Create(ACols, ARows: Integer; ADepth: Byte);
  Begin
  Inherited Create;
  Cols := ACols;
  Rows := ARows;
  Depth := ADepth;
  Next := TTuiGrid.Create(Cols, Rows);
  Last := TTuiGrid.Create(Cols, Rows);
  CurX := 0;
  CurY := 0;
  CurVisible := False;
  Mouse := False;
  Valid := False;
  LastCurValid := False;
  End;


Destructor TTuiScreen.Destroy;
  Begin
  Close;
  Next.Free;
  Last.Free;
  Inherited Destroy;
  End;


Procedure TTuiScreen.Clear;
  Begin
  Next.Clear;
  End;


Procedure TTuiScreen.ShowGrid(G: TTuiGrid; OffX, OffY, ScrX, ScrY, CW, CH: Integer);
  Begin
  Next.CopyFrom(G, OffX, OffY, CW, CH, ScrX, ScrY);
  End;


Procedure TTuiScreen.PutText(X, Y: Integer; Const S: String; Fg, Bg: TTuiColour; Flags: Byte);
  Var
    I: Integer;
    U: LongWord;
  Begin
  I := 1;
  While I <= Length(S) Do
    Begin
    U := TuiDecode(S, I);
    If TuiCharWidth(U) = 0 Then
      Next.AddMark(X - 1, Y, U)
    Else
      Begin
      Next.Put(X, Y, U, Fg, Bg, Flags);
      Inc(X, TuiCharWidth(U));
      End;
    End;
  End;


Procedure TTuiScreen.SetCursor(X, Y: Integer; Visible: Boolean);
  Begin
  CurX := X;
  CurY := Y;
  CurVisible := Visible;
  End;


Procedure TTuiScreen.Resize(ACols, ARows: Integer);
  Begin
  Cols := ACols;
  Rows := ARows;
  Next.Free;
  Last.Free;
  Next := TTuiGrid.Create(Cols, Rows);
  Last := TTuiGrid.Create(Cols, Rows);
  Invalidate;
  End;


Procedure TTuiScreen.Invalidate;
  Begin
  Valid := False;
  LastCurValid := False;
  End;


Function TTuiScreen.Render: String;
  Var
    X, Y: Integer;
    R, Body: String;
    C: PTuiCell;
    Again: Boolean;                     {a cursor position is needed before the next cell of the run}


  Function Differs(AX, AY: Integer): Boolean;
    Begin
    Differs := Not Next.Same(AX, AY, Last, AX, AY);
    End;


  Function Cup(AX, AY: Integer): String;
    Begin
    Cup := Esc + '[' + IntToStr(AY + 1) + ';' + IntToStr(AX + 1) + 'H';
    End;


  Begin
  Body := '';
  If Not Valid Then
    Begin
    Body := Esc + '[0m' + Esc + '[2J';
    Last.Clear;
    PenOk := True;
    PenFg := 0;
    PenBg := 0;
    PenFl := 0;
    Valid := True;
    End;
  For Y := 0 To Rows - 1 Do
    Begin
    X := 0;
    While X < Cols Do
      Begin
      C := Next.At(X, Y);
      If (C^.Width = 0) Or Not Differs(X, Y) Then
        Begin
        Inc(X);
        Continue;
        End;
      Body := Body + Cup(X, Y);                                         {a run of changed cells}
      Again := False;
      While X < Cols Do
        Begin
        C := Next.At(X, Y);
        If C^.Width = 0 Then
          Begin
          Inc(X);                                                       {the right half of a wide character: the terminal has moved over it}
          Continue;
          End;
        If Not Differs(X, Y) Then
          Break;
        If Again Then
          Body := Body + Cup(X, Y);
        If (Not PenOk) Or (C^.Fg <> PenFg) Or (C^.Bg <> PenBg) Or (C^.Flags <> PenFl) Then
          Begin
          Body := Body + TuiSgrOf(C^.Fg, C^.Bg, C^.Flags, Depth);
          PenOk := True;
          PenFg := C^.Fg;
          PenBg := C^.Bg;
          PenFl := C^.Flags;
          End;
        Body := Body + Next.CellText(X, Y);
        Again := (C^.Width = 2) Or (C^.Mark <> 0);
        Inc(X);
        End;
      End;
    End;
  If Body <> '' Then
    Begin
    Last.Clear;
    Last.CopyFrom(Next, 0, 0, Cols, Rows, 0, 0);
    R := Esc + '[?2026h' + Esc + '[?25l' + Body;
    If CurVisible Then
      R := R + Cup(CurX, CurY) + Esc + '[?25h';
    R := R + Esc + '[?2026l';
    LastCurX := CurX;
    LastCurY := CurY;
    LastCurVisible := CurVisible;
    LastCurValid := True;
    End
  Else If (Not LastCurValid) Or (CurVisible <> LastCurVisible) Or (CurVisible And ((CurX <> LastCurX) Or (CurY <> LastCurY))) Then
    Begin
    If CurVisible Then
      R := Cup(CurX, CurY) + Esc + '[?25h'
    Else
      R := Esc + '[?25l';
    LastCurX := CurX;
    LastCurY := CurY;
    LastCurVisible := CurVisible;
    LastCurValid := True;
    End
  Else
    R := '';
  Render := R;
  End;


Function TTuiScreen.Open: Boolean;
  Begin
  Open := TuiTermOpen(Mouse);
  If Open Then
    Invalidate;
  End;


Procedure TTuiScreen.Close;
  Begin
  TuiTermClose;
  Invalidate;
  End;


Procedure TTuiScreen.Flush;
  Begin
  TuiWrite(Render);
  End;


End.
