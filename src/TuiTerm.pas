{ SPDX-License-Identifier: GPL-3.0-or-later }
Unit TuiTerm;   {mktui: the terminal: raw mode, reading keys, writing, size, colour depth; a scripted terminal for tests}

{$I Tui.Def}

{
     The one place that knows the system.  Linux and the other Unix systems: MKFdIO (poll, read, write, terminal modes) and the signals SIGWINCH, SIGTERM and SIGHUP.
     Windows 10 1809 or later (Windows Terminal, the console host): the console is switched to UTF-8, virtual terminal output and input and window input (own code: MKFdIO's console
     mode is code page 437 without mouse and size events); the output is the same escape sequences as on Unix, the keys come as the same sequences, so TuiKeys parses both.

     A resize is followed in every case (the hook is set by TuiTermOpen, not by the mouse switch).  A closed terminal (hang up, a closed console window) restores the terminal; a program that ends
     without closing it does too (an exit procedure).

     Tests: TuiScript puts a script in place of the keyboard and the screen: ReadKey reads the bytes of the script (it reports TuiKeyGone when they are used up), everything written goes to
     TuiScriptOutput, the size is the one given.  No terminal is needed.
}

Interface

Uses TuiKeys;

Var
  TuiKeyGone: Boolean;                                              {TuiReadKey ended because the terminal is gone (and not because the time was up)}

Function  TuiTermOpen(Mouse: Boolean): Boolean;                     {raw mode, alternate screen, autowrap off, cursor off, resize hook; Mouse: also the mouse and paste reports}
Procedure TuiTermClose;                                             {the terminal as it was}
Function  TuiTermIsOpen: Boolean;
Procedure TuiWrite(Const S: String);                                {bytes to the terminal (a console on Windows)}
Function  TuiReadKey(Var K: TTuiKey; TimeoutMs: Integer): Boolean;  {False after the time (-1: wait for ever) or when the terminal is gone (TuiKeyGone)}
Function  TuiReadRaw(TimeoutMs: Integer): Integer;                  {one byte: -1 after the time; for the answers of the terminal}
Function  TuiTermSize(Var Cols, Rows: Integer): Boolean;            {of the terminal of the program}
Function  TuiTermDepth: Byte;                                       {colours of the terminal (COLORTERM, TERM): 0 = 16, 1 = 256, 2 = 24 bit}
Function  TuiTermUtf8: Boolean;                                     {the locale says UTF-8 (LC_ALL, LC_CTYPE, LANG); always on Windows}
Function  TuiTermLocaleSet: Boolean;                                {the locale says something (so a probe is not needed to tell it is not UTF-8)}
Function  TuiProbeUtf8: Integer;                                    {the terminal in raw mode: 2 it shows UTF-8, 1 it shows CP437, 0 no answer (CR, the bytes C3 A9 and ESC[6n; the column of the answer says)}

Procedure TuiKeysOn;                                                {the mouse and paste reports on}
Procedure TuiKeysOff;
Procedure TuiQueryPixelMouse;                                       {asks whether the terminal has the pixel mouse (mode 1016) and how big a cell is; the answers come as kkReport}
Procedure TuiSetPixelMouse(CellW, CellH: Integer);                  {mode 1016 on: from now on TuiReadKey gives the cell and the place in it}
Function  TuiPixelMouseOn: Boolean;

Procedure TuiScript(Const Input: String; Cols, Rows: Integer);      {tests: the bytes to read instead of the keyboard, the size of the screen; the output is collected}
Procedure TuiScriptAdd(Const Input: String);                        {more bytes for the script}
Procedure TuiScriptEnd;                                             {back to the real terminal}
Function  TuiScripted: Boolean;
Function  TuiScriptOutput: String;                                  {what was written since the script began or since TuiScriptTake}
Function  TuiScriptTake: String;                                    {the same, and forgets it}
Procedure TuiScriptSize(Cols, Rows: Integer);                       {the screen of the script has another size: the next TuiReadKey gives kkResize}


Implementation

Uses {$IFDEF UNIX}BaseUnix, {$ELSE}Windows, {$ENDIF}SysUtils, TuiCell, MKFdIO, MKExtColor;   {SysUtils after Windows: its GetEnvironmentVariable is the one wanted}

Const
  Esc = #27;

Var
  Parser: TTuiKeyParser;
  Resized: Boolean = False;
  PixelW: Integer = 0;
  PixelH: Integer = 0;
  GOpen: Boolean = False;
  GMouse: Boolean = False;
  { the script }
  ScriptOn: Boolean = False;
  ScriptIn: String = '';
  ScriptOut: String = '';
  ScriptCols: Integer = 80;
  ScriptRows: Integer = 24;


{ ------------------------------------------------------------------ the system: Plat... }

{$IFDEF UNIX}
Var
  Saved: TFdTty;

Procedure OnWinch(Sig: LongInt); cdecl;
  Begin
  Resized := True;
  End;


Procedure RestoreTty; Forward;

Procedure OnSignal(Sig: LongInt); cdecl;
  Begin
  RestoreTty;
  Halt(1);
  End;


Procedure PlatWrite(Const S: String);
  Var
    N, K: LongInt;
  Begin
  N := 0;
  While N < Length(S) Do
    Begin
    K := fdWrite(1, @S[N + 1], Length(S) - N);
    If K = -2 Then
      Continue;                                         {interrupted, or the terminal is not ready}
    If K <= 0 Then
      Break;
    Inc(N, K);
    End;
  End;


Function PlatWait(TimeoutMs: Integer): Boolean;         {a byte is there to read (False after the time or after a signal)}
  Begin
  PlatWait := fdWait(0, TimeoutMs);
  End;


Function PlatRead(Var B; N: Integer): LongInt;          {> 0 how many bytes, 0 the terminal is gone, -1 try again (a signal)}
  Var
    K: LongInt;
  Begin
  K := fdRead(0, @B, N);
  If K = -2 Then
    PlatRead := -1
  Else If K < 0 Then
    PlatRead := 0
  Else
    PlatRead := K;
  End;


Function PlatOpen: Boolean;
  Begin
  PlatOpen := False;
  If Not (fdIsTerminal(0) And fdIsTerminal(1)) Then
    Exit;
  If Not fdTtyRaw(0, Saved) Then
    Exit;
  FpSignal(SIGTERM, SignalHandler(@OnSignal));
  FpSignal(SIGHUP, SignalHandler(@OnSignal));
  FpSignal(SIGWINCH, SignalHandler(@OnWinch));
  PlatOpen := True;
  End;


Procedure PlatClose;
  Begin
  fdTtyRestore(0, Saved);
  End;


Function PlatSize(Var Cols, Rows: Integer): Boolean;
  Var
    C, R: Word;
  Begin
  PlatSize := fdTtySize(1, C, R);
  If PlatSize Then
    Begin
    Cols := C;
    Rows := R;
    End;
  End;

{$ELSE}
{ Windows 10 1809 or later: virtual terminal input (keys and mouse come as the same escape sequences as on Unix) and window input (a change of the size comes as an event).
  The characters are read as console input records (UTF-16) and given on as UTF-8.  NOT checked on the old console host (see README: Not verified). }
Var
  HIn: THandle = 0;
  HOut: THandle = 0;
  Pend: String = '';                                {UTF-8 bytes read from the console and not given on yet}
  HiSur: Word = 0;                                  {the first half of a surrogate pair}

Const
  ModeProcessedOut = $0001;
  ModeVtOut = $0004;
  ModeNoAutoReturn = $0008;
  ModeWindowIn = $0008;
  ModeMouseIn = $0010;
  ModeExtended = $0080;                              {with no QuickEdit bit: the console's own selection by mouse is off}
  ModeVtIn = $0200;

Var
  OldIn, OldOut: DWORD;
  OldCpIn, OldCpOut: UINT;
  IsOpen: Boolean = False;


Procedure RestoreTty; Forward;

Function CtrlHandler(CtrlType: DWORD): WINBOOL; stdcall;      {Ctrl-C is a key (no processed input); a closed window, a logoff or a shutdown restore the console}
  Begin
  If CtrlType <> CTRL_C_EVENT Then
    RestoreTty;
  CtrlHandler := False;                                       {the default handler goes on: the program ends}
  End;


Procedure PlatWrite(Const S: String);
  Var
    N: DWORD;
    P, L: Integer;
  Begin
  P := 1;
  While P <= Length(S) Do
    Begin
    L := Length(S) - P + 1;
    If L > 16384 Then L := 16384;
    If Not WriteFile(HOut, S[P], L, N, Nil) Or (N = 0) Then
      Break;
    Inc(P, N);
    End;
  End;


Function PlatOpen: Boolean;
  Begin
  PlatOpen := False;
  If IsOpen Then
    Begin
    PlatOpen := True;
    Exit;
    End;
  HIn := GetStdHandle(STD_INPUT_HANDLE);
  HOut := GetStdHandle(STD_OUTPUT_HANDLE);
  If (HIn = 0) Or (HIn = INVALID_HANDLE_VALUE) Or (HOut = 0) Or (HOut = INVALID_HANDLE_VALUE) Then
    Exit;
  If Not GetConsoleMode(HIn, OldIn) Then
    Exit;                                           {not a console}
  If Not GetConsoleMode(HOut, OldOut) Then
    Exit;
  OldCpIn := GetConsoleCP;
  OldCpOut := GetConsoleOutputCP;
  If Not SetConsoleMode(HOut, ModeProcessedOut Or ModeVtOut Or ModeNoAutoReturn) Then
    Exit;                                           {a console host without virtual terminal processing (before Windows 10 1511)}
  If Not SetConsoleMode(HIn, ModeVtIn Or ModeWindowIn Or ModeMouseIn Or ModeExtended) Then
    Begin
    SetConsoleMode(HOut, OldOut);
    Exit;                                           {no virtual terminal input (before Windows 10 1809)}
    End;
  SetConsoleOutputCP(65001);
  SetConsoleCP(65001);
  SetConsoleCtrlHandler(@CtrlHandler, True);
  Pend := '';
  HiSur := 0;
  IsOpen := True;
  PlatOpen := True;
  End;


Procedure PlatClose;
  Begin
  If Not IsOpen Then
    Exit;
  IsOpen := False;
  SetConsoleCtrlHandler(@CtrlHandler, False);
  SetConsoleMode(HIn, OldIn);
  SetConsoleMode(HOut, OldOut);
  SetConsoleOutputCP(OldCpOut);
  SetConsoleCP(OldCpIn);
  End;


Function PlatSize(Var Cols, Rows: Integer): Boolean;
  Var
    Info: TConsoleScreenBufferInfo;
  Begin
  PlatSize := False;
  HOut := GetStdHandle(STD_OUTPUT_HANDLE);
  If Not GetConsoleScreenBufferInfo(HOut, Info) Then
    Exit;
  Cols := Info.srWindow.Right - Info.srWindow.Left + 1;
  Rows := Info.srWindow.Bottom - Info.srWindow.Top + 1;
  PlatSize := (Cols > 0) And (Rows > 0);
  End;


Procedure AddUtf8(U: LongWord);
  Begin
  Pend := Pend + TuiEncode(U);
  End;


Procedure TakeRecords;                              {the console input records that are waiting: characters to Pend, a size change to Resized}
  Var
    Rec: Array[0..63] Of TInputRecord;
    N: DWORD;
    I: Integer;
    W: Word;
  Begin
  N := 0;
  If Not ReadConsoleInputW(HIn, Rec[0], 64, N) Then
    Exit;
  For I := 0 To N - 1 Do
    Case Rec[I].EventType Of
      KEY_EVENT:
        If Rec[I].Event.KeyEvent.bKeyDown Then
          Begin
          W := Word(Rec[I].Event.KeyEvent.UnicodeChar);
          If W = 0 Then
            Continue;
          If (W >= $D800) And (W <= $DBFF) Then
            HiSur := W
          Else If (W >= $DC00) And (W <= $DFFF) Then
            Begin
            If HiSur <> 0 Then
              AddUtf8($10000 + ((LongWord(HiSur) - $D800) Shl 10) + (W - $DC00));
            HiSur := 0;
            End
          Else
            Begin
            HiSur := 0;
            AddUtf8(W);
            End;
          End;
      WINDOW_BUFFER_SIZE_EVENT: Resized := True;
    End;
  End;


Function PlatWait(TimeoutMs: Integer): Boolean;     {a byte is there to read (False after the time or after a change of the size)}
  Var
    T0: QWord;
    Left: Int64;
    R: DWORD;
  Begin
  PlatWait := True;
  T0 := GetTickCount64;
  While Pend = '' Do
    Begin
    If TimeoutMs < 0 Then
      Left := INFINITE
    Else
      Begin
      Left := TimeoutMs - Int64(GetTickCount64 - T0);
      If Left < 0 Then Left := 0;
      End;
    R := WaitForSingleObject(HIn, DWORD(Left));
    If R <> WAIT_OBJECT_0 Then
      Begin
      PlatWait := False;
      Exit;
      End;
    TakeRecords;
    If Resized And (Pend = '') Then
      Begin
      PlatWait := False;
      Exit;
      End;
    If (Pend = '') And (TimeoutMs >= 0) And (GetTickCount64 - T0 >= QWord(TimeoutMs)) Then
      Begin
      PlatWait := False;
      Exit;
      End;
    End;
  End;


Function PlatRead(Var B; N: Integer): LongInt;
  Begin
  If Pend = '' Then
    If Not PlatWait(0) Then
      Begin
      PlatRead := -1;
      Exit;
      End;
  If N > Length(Pend) Then N := Length(Pend);
  Move(Pend[1], B, N);
  Delete(Pend, 1, N);
  PlatRead := N;
  End;
{$ENDIF}


{ ------------------------------------------------------------------ the script (tests) and the three calls everything goes through }

Procedure WriteOut(Const S: String);
  Begin
  If S = '' Then
    Exit;
  If ScriptOn Then
    ScriptOut := ScriptOut + S
  Else
    PlatWrite(S);
  End;


Function WaitByte(TimeoutMs: Integer): Boolean;
  Begin
  If ScriptOn Then
    WaitByte := ScriptIn <> ''
  Else
    WaitByte := PlatWait(TimeoutMs);
  End;


Function ReadBytes(Var B; N: Integer): LongInt;     {> 0 how many, 0 the terminal is gone, -1 interrupted}
  Begin
  If ScriptOn Then
    Begin
    If ScriptIn = '' Then
      Begin
      ReadBytes := 0;
      Exit;
      End;
    If N > Length(ScriptIn) Then N := Length(ScriptIn);
    Move(ScriptIn[1], B, N);
    Delete(ScriptIn, 1, N);
    ReadBytes := N;
    End
  Else
    ReadBytes := PlatRead(B, N);
  End;


Procedure TuiScript(Const Input: String; Cols, Rows: Integer);
  Begin
  ScriptOn := True;
  ScriptIn := Input;
  ScriptOut := '';
  ScriptCols := Cols;
  ScriptRows := Rows;
  Resized := False;
  Parser.Init;
  End;


Procedure TuiScriptAdd(Const Input: String);
  Begin
  ScriptIn := ScriptIn + Input;
  End;


Procedure TuiScriptEnd;
  Begin
  ScriptOn := False;
  ScriptIn := '';
  Parser.Init;
  GOpen := False;
  GMouse := False;
  PixelW := 0;
  PixelH := 0;
  End;


Function TuiScripted: Boolean;
  Begin
  TuiScripted := ScriptOn;
  End;


Function TuiScriptOutput: String;
  Begin
  TuiScriptOutput := ScriptOut;
  End;


Function TuiScriptTake: String;
  Begin
  TuiScriptTake := ScriptOut;
  ScriptOut := '';
  End;


Procedure TuiScriptSize(Cols, Rows: Integer);
  Begin
  ScriptCols := Cols;
  ScriptRows := Rows;
  Resized := True;
  End;


{ ------------------------------------------------------------------ open and close }

Procedure RestoreTty;
  Begin
  If Not GOpen Then
    Exit;
  GOpen := False;
  If GMouse Then
    TuiKeysOff;
  GMouse := False;
  WriteOut(Esc + '[0m' + Esc + '[?25h' + Esc + '[?7h' + Esc + '[?1049l');
  If Not ScriptOn Then
    PlatClose;
  End;


Function TuiTermOpen(Mouse: Boolean): Boolean;
  Begin
  TuiTermOpen := False;
  If GOpen Then
    Exit;
  If ScriptOn Then
    Resized := False
  Else If Not PlatOpen Then
    Exit;
  GOpen := True;
  Parser.Init;
  WriteOut(Esc + '[?1049h' + Esc + '[?7l' + Esc + '[?25l');
  If Mouse Then
    Begin
    TuiKeysOn;
    GMouse := True;
    End;
  TuiTermOpen := True;
  End;


Procedure TuiTermClose;
  Begin
  RestoreTty;
  End;


Function TuiTermIsOpen: Boolean;
  Begin
  TuiTermIsOpen := GOpen;
  End;


Procedure TuiWrite(Const S: String);
  Begin
  WriteOut(S);
  End;


Function TuiTermSize(Var Cols, Rows: Integer): Boolean;
  Begin
  If ScriptOn Then
    Begin
    Cols := ScriptCols;
    Rows := ScriptRows;
    TuiTermSize := True;
    End
  Else
    TuiTermSize := PlatSize(Cols, Rows);
  End;


{ ------------------------------------------------------------------ the locale and the colours }

Function TuiTermDepth: Byte;
  Var
    C: String;
  Begin
  C := LowerCase(GetEnvironmentVariable('COLORTERM'));
  If (Pos('truecolor', C) > 0) Or (Pos('24bit', C) > 0) Then
    TuiTermDepth := 2
  {$IFDEF MSWINDOWS}
  Else If GetEnvironmentVariable('TERM') = '' Then
    TuiTermDepth := 2                               {Windows Terminal and the console host of Windows 10 have 24 bit colours}
  {$ENDIF}
  Else
    TuiTermDepth := TermColors(GetEnvironmentVariable('TERM'));
  End;


Function LocaleText: String;
  Begin
  LocaleText := GetEnvironmentVariable('LC_ALL');
  If LocaleText = '' Then
    LocaleText := GetEnvironmentVariable('LC_CTYPE');
  If LocaleText = '' Then
    LocaleText := GetEnvironmentVariable('LANG');
  End;


Function TuiTermUtf8: Boolean;
  Var
    S: String;
  Begin
  {$IFDEF MSWINDOWS}
  TuiTermUtf8 := True;                              {the console is set to code page 65001 by Open}
  {$ELSE}
  S := LowerCase(LocaleText);
  TuiTermUtf8 := (Pos('utf-8', S) > 0) Or (Pos('utf8', S) > 0);
  {$ENDIF}
  End;


Function TuiTermLocaleSet: Boolean;
  Begin
  TuiTermLocaleSet := LocaleText <> '';
  End;


{ ------------------------------------------------------------------ keys and mouse }

Procedure TuiKeysOn;
  Begin
  WriteOut(Esc + '[?1000h' + Esc + '[?1002h' + Esc + '[?1006h' + Esc + '[?2004h');
  End;


Procedure TuiKeysOff;
  Begin
  PixelW := 0;
  PixelH := 0;
  WriteOut(Esc + '[?1016l' + Esc + '[?2004l' + Esc + '[?1006l' + Esc + '[?1002l' + Esc + '[?1000l');
  End;


Procedure TuiQueryPixelMouse;
  Begin
  WriteOut(Esc + '[?1016$p' + Esc + '[16t');
  End;


Procedure TuiSetPixelMouse(CellW, CellH: Integer);
  Begin
  If (CellW < 1) Or (CellH < 1) Then
    Exit;
  PixelW := CellW;
  PixelH := CellH;
  WriteOut(Esc + '[?1016h');
  End;


Function TuiPixelMouseOn: Boolean;
  Begin
  TuiPixelMouseOn := PixelW > 0;
  End;


Var
  ClickX: Integer = -1;
  ClickY: Integer = -1;
  ClickBtn: Byte = 0;
  ClickAt: QWord = 0;
  ClickN: Byte = 0;

Procedure CellOfPixels(Var K: TTuiKey);            {a mouse report in pixels: the cell and the place in it; then the count of clicks}
  Var
    Now: QWord;
  Begin
  If (K.Kind = kkMouse) And (PixelW > 0) Then
    Begin
    If K.MX < 0 Then K.MX := 0;
    If K.MY < 0 Then K.MY := 0;
    K.FX := (K.MX Mod PixelW) * 1000 Div PixelW;
    K.FY := (K.MY Mod PixelH) * 1000 Div PixelH;
    K.MX := K.MX Div PixelW;
    K.MY := K.MY Div PixelH;
    End;
  If (K.Kind = kkMouse) And (K.Act = maDown) Then
    Begin
    Now := GetTickCount64;
    If (ClickN = 1) And (K.MX = ClickX) And (K.MY = ClickY) And (K.Btn = ClickBtn) And (Now - ClickAt <= 400) Then
      ClickN := 2
    Else
      ClickN := 1;
    ClickX := K.MX;
    ClickY := K.MY;
    ClickBtn := K.Btn;
    ClickAt := Now;
    K.Clicks := ClickN;
    End;
  End;


Function TuiReadKey(Var K: TTuiKey; TimeoutMs: Integer): Boolean;
  Var
    B: Array[0..4095] Of Byte;
    N: LongInt;
    S: String;
  Begin
  TuiReadKey := False;
  TuiKeyGone := False;
  FillChar(K, SizeOf(K), 0);
  K.Text := '';
  While True Do
    Begin
    If Resized Then
      Begin
      Resized := False;
      K.Kind := kkResize;
      TuiReadKey := True;
      Exit;
      End;
    If Parser.Next(K, False) Then
      Begin
      CellOfPixels(K);
      TuiReadKey := True;
      Exit;
      End;
    If Parser.Pending And (Not Parser.InPaste) And (Parser.Buf <> '') Then
      Begin                                       {the start of a sequence: the rest is due at once, else it was a lone Esc}
      If Not WaitByte(40) Then
        Begin
        If Resized Then
          Continue;
        If Parser.Next(K, True) Then
          Begin
          CellOfPixels(K);
          TuiReadKey := True;
          Exit;
          End;
        Continue;
        End;
      End
    Else If Not WaitByte(TimeoutMs) Then
      Begin
      If Resized Then
        Continue;
      If ScriptOn Then
        TuiKeyGone := True;                       {the script is used up}
      Exit;
      End;
    N := ReadBytes(B, SizeOf(B));
    If N < 0 Then
      Continue;                                   {interrupted}
    If N = 0 Then
      Begin
      TuiKeyGone := True;
      Exit;                                       {the terminal is gone}
      End;
    SetLength(S, N);
    Move(B, S[1], N);
    Parser.Feed(S);
    End;
  End;


Function TuiReadRaw(TimeoutMs: Integer): Integer;
  Var
    B: Byte;
  Begin
  TuiReadRaw := -1;
  If WaitByte(TimeoutMs) Then
    If ReadBytes(B, 1) = 1 Then
      TuiReadRaw := B;
  End;


Function TuiProbeUtf8: Integer;
  Var
    C, Col, Semi: Integer;
  Begin
  TuiProbeUtf8 := 0;
  WriteOut(#13#$C3#$A9 + Esc + '[6n');
  Repeat                                          {up to the ESC of the answer}
    C := TuiReadRaw(1000);
  Until (C < 0) Or (C = 27);
  If C < 0 Then
    Exit;
  If TuiReadRaw(200) <> Ord('[') Then
    Exit;
  Semi := 0;
  Col := 0;
  Repeat
    C := TuiReadRaw(200);
    If C = Ord(';') Then
      Inc(Semi)
    Else If (C >= Ord('0')) And (C <= Ord('9')) And (Semi = 1) Then
      Col := Col * 10 + (C - 48);
  Until (C < 0) Or (C = Ord('R'));
  If C <> Ord('R') Then
    Exit;
  If Col = 2 Then
    TuiProbeUtf8 := 2
  Else If Col = 3 Then
    TuiProbeUtf8 := 1;
  End;


Initialization
  Parser.Init;
  AddExitProc(@RestoreTty);

End.
