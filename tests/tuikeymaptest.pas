{ SPDX-License-Identifier: GPL-3.0-or-later }
Program TuiKeyMapTest;   {mktui: key names, parsing, the table of bindings}
{$I Tui.Def}
Uses SysUtils, TuiKeys, TuiKeyMap;

Var
  Fails, Oks: Integer;
  B: TTuiBindings;
  K, K2: TTuiKey;
  P: TTuiKeyParser;

Procedure Check(Name: String; Ok: Boolean; Extra: String = '');
  Begin
  If Ok Then
    Begin
    Inc(Oks);
    Writeln('ok   ', Name);
    End
  Else
    Begin
    Inc(Fails);
    Writeln('FAIL ', Name, '  [', Extra, ']');
    End;
  End;


Function Parse(S: String): TTuiKey;
  Begin
  If Not TuiParseKey(S, Result) Then
    Result.Kind := kkNone;
  End;


Function Typed(Bytes: String): TTuiKey;      { what the terminal parser makes of some bytes }
  Begin
  P.Init;
  P.Feed(Bytes);
  If Not P.Next(Result, True) Then
    Result.Kind := kkNone;
  End;


Function Round(S: String): String;
  Var
    K: TTuiKey;
  Begin
  If TuiParseKey(S, K) Then Round := TuiKeyName(K) Else Round := '?';
  End;


Begin
  Fails := 0;
  Oks := 0;
  Check('name: Ctrl+S', Round('Ctrl+S') = 'Ctrl+S', Round('Ctrl+S'));
  Check('name: case and order do not matter on input, the output is fixed (Ctrl+Alt+Shift)', Round('shift+alt+CTRL+left') = 'Ctrl+Alt+Shift+Left', Round('shift+alt+CTRL+left'));
  Check('name: ^S is Ctrl+S', Round('^s') = 'Ctrl+S');
  Check('name: F keys', (Round('f1') = 'F1') and (Round('F12') = 'F12') and (Round('shift+f5') = 'Shift+F5') and (Round('F13') = '?'));
  Check('name: the other keys and their long names', (Round('Delete') = 'Del') and (Round('Insert') = 'Ins') and (Round('PageUp') = 'PgUp') and (Round('pagedown') = 'PgDn') and
        (Round('Return') = 'Enter') and (Round('Escape') = 'Esc') and (Round('BS') = 'Backspace') and (Round('Tab') = 'Tab') and (Round('Home') = 'Home') and (Round('End') = 'End'));
  Check('name: Space and a character', (Round('space') = 'Space') and (Round('Ctrl+Space') = 'Ctrl+Space') and (Round('a') = 'a') and (Round('A') = 'A') and (Round('Shift+a') = 'A'), Round('Shift+a'));
  Check('name: Alt+X in capitals, Ctrl+Alt+Q', (Round('alt+x') = 'Alt+X') and (Round('ctrl+alt+q') = 'Ctrl+Alt+Q'));
  Check('name: the plus key and Ctrl++', (Round('+') = '+') and (Round('Ctrl++') = 'Ctrl++') and (Round('Alt+,') = 'Alt+,'), Round('Ctrl++'));
  Check('name: a character beyond ASCII (UTF-8)', Round(#$C3#$A9) = #$C3#$A9);
  Check('parse: nonsense is refused', (Not TuiParseKey('', K)) and (Not TuiParseKey('Ctrl+', K)) and (Not TuiParseKey('Hyper+X', K)) and (Not TuiParseKey('ab', K)) and (Not TuiParseKey('Ctrl+Foo', K)));
  Check('name: a mouse event has no name', TuiKeyName(Typed(#27'[<0;5;5M')) = '');

  Check('canonical: Ctrl+I is Tab, Ctrl+M and Ctrl+J are Enter, Ctrl+H is Backspace, Ctrl+[ is Esc, Ctrl+@ is Ctrl+Space',
        (Round('Ctrl+I') = 'Tab') and (Round('^m') = 'Enter') and (Round('Ctrl+J') = 'Enter') and (Round('Ctrl+H') = 'Backspace') and (Round('Ctrl+[') = 'Esc') and (Round('Ctrl+@') = 'Ctrl+Space'), Round('Ctrl+@'));
  Check('canonical: with Alt kept (Ctrl+Alt+M is Alt+Enter)', Round('Ctrl+Alt+M') = 'Alt+Enter', Round('Ctrl+Alt+M'));
  Check('canonical: the bytes of a terminal match them', TuiKeyEqual(Typed(#9), Parse('Ctrl+I')) and TuiKeyEqual(Typed(#13), Parse('Ctrl+M')) and TuiKeyEqual(Typed(#10), Parse('Ctrl+J')) and
        TuiKeyEqual(Typed(#8), Parse('Ctrl+H')) and TuiKeyEqual(Typed(#0), Parse('Ctrl+@')) and TuiKeyEqual(Typed(#27#13), Parse('Ctrl+Alt+M')));
  Check('keys: Ctrl+\ ] ^ _ (bytes 1C..1F) arrive (they were dropped)',
        TuiKeyEqual(Typed(#$1C), Parse('Ctrl+\')) and TuiKeyEqual(Typed(#$1D), Parse('Ctrl+]')) and TuiKeyEqual(Typed(#$1E), Parse('Ctrl+^')) and TuiKeyEqual(Typed(#$1F), Parse('Ctrl+_')) and
        (TuiKeyName(Typed(#$1D)) = 'Ctrl+]'), TuiKeyName(Typed(#$1D)));
  Check('keys: Alt+] and Alt+\ (ESC and a byte 1D / 5D)', TuiKeyEqual(Typed(#27']'), Parse('Alt+]')) and TuiKeyEqual(Typed(#27#$1D), Parse('Ctrl+Alt+]')));
  Check('keys: Alt+[ and Alt+O (ESC [ and ESC O with nothing after) arrive (they were dropped)', TuiKeyEqual(Typed(#27'['), Parse('Alt+[')) and TuiKeyEqual(Typed(#27'O'), Parse('Alt+O')), TuiKeyName(Typed(#27'[')));
  Check('keys: ESC [ A is still the Up arrow, ESC O P still F1', TuiKeyEqual(Typed(#27'[A'), Parse('Up')) and TuiKeyEqual(Typed(#27'OP'), Parse('F1')));
  Check('keys: Alt+F1..F12, Shift+F1..F12, Ctrl+Shift+F1, Ctrl+Alt+F8 (a table of the xterm forms)',
        TuiKeyEqual(Typed(#27'[1;3P'), Parse('Alt+F1')) and TuiKeyEqual(Typed(#27'[15;3~'), Parse('Alt+F5')) and TuiKeyEqual(Typed(#27'[24;3~'), Parse('Alt+F12')) and
        TuiKeyEqual(Typed(#27'[1;2P'), Parse('Shift+F1')) and TuiKeyEqual(Typed(#27'[24;2~'), Parse('Shift+F12')) and TuiKeyEqual(Typed(#27'[1;6P'), Parse('Ctrl+Shift+F1')) and
        TuiKeyEqual(Typed(#27'[19;7~'), Parse('Ctrl+Alt+F8')));
  Check('keys: Ctrl + arrows, Home, End, PgUp, PgDn; Alt+Left; Shift / Ctrl + Ins / Del',
        TuiKeyEqual(Typed(#27'[1;5A'), Parse('Ctrl+Up')) and TuiKeyEqual(Typed(#27'[1;5D'), Parse('Ctrl+Left')) and TuiKeyEqual(Typed(#27'[1;5H'), Parse('Ctrl+Home')) and TuiKeyEqual(Typed(#27'[1;5F'), Parse('Ctrl+End')) and
        TuiKeyEqual(Typed(#27'[5;5~'), Parse('Ctrl+PgUp')) and TuiKeyEqual(Typed(#27'[6;5~'), Parse('Ctrl+PgDn')) and TuiKeyEqual(Typed(#27'[1;3D'), Parse('Alt+Left')) and
        TuiKeyEqual(Typed(#27'[2;2~'), Parse('Shift+Ins')) and TuiKeyEqual(Typed(#27'[3;2~'), Parse('Shift+Del')) and TuiKeyEqual(Typed(#27'[2;5~'), Parse('Ctrl+Ins')) and TuiKeyEqual(Typed(#27'[3;5~'), Parse('Ctrl+Del')));
  Check('keys: Ctrl+Enter, Ctrl+Tab, Ctrl+Backspace in the CSI u form (what a terminal with the kitty protocol sends)',
        TuiKeyEqual(Typed(#27'[13;5u'), Parse('Ctrl+Enter')) and TuiKeyEqual(Typed(#27'[9;5u'), Parse('Ctrl+Tab')) and TuiKeyEqual(Typed(#27'[127;5u'), Parse('Ctrl+Backspace')));

  { what the terminal gives matches what the text says }
  Check('equal: the byte for Ctrl+S matches "Ctrl+S"', TuiKeyEqual(Typed(#19), Parse('Ctrl+S')), TuiKeyName(Typed(#19)));
  Check('equal: Alt+x (ESC x) matches "Alt+X"', TuiKeyEqual(Typed(#27'x'), Parse('Alt+X')), TuiKeyName(Typed(#27'x')));
  Check('equal: Alt+X in capitals too', TuiKeyEqual(Typed(#27'X'), Parse('Alt+x')));
  Check('equal: the Up arrow, F2, Shift+Tab, Ctrl+Left',
        TuiKeyEqual(Typed(#27'[A'), Parse('Up')) and TuiKeyEqual(Typed(#27'OQ'), Parse('F2')) and TuiKeyEqual(Typed(#27'[Z'), Parse('Shift+Tab')) and TuiKeyEqual(Typed(#27'[1;5D'), Parse('Ctrl+Left')),
        TuiKeyName(Typed(#27'[Z')));
  Check('equal: Enter, Esc, Backspace', TuiKeyEqual(Typed(#13), Parse('Enter')) and TuiKeyEqual(Typed(#127), Parse('Backspace')) and TuiKeyEqual(Typed(#9), Parse('Tab')));
  Check('equal: a plain letter: case counts (a is not A)', (Not TuiKeyEqual(Typed('a'), Parse('A'))) and TuiKeyEqual(Typed('A'), Parse('Shift+a')));
  Check('equal: different mods, different keys, different kinds', (Not TuiKeyEqual(Parse('Ctrl+S'), Parse('Alt+S'))) and (Not TuiKeyEqual(Parse('F1'), Parse('F2'))) and (Not TuiKeyEqual(Parse('Up'), Parse('Shift+Up'))) and (Not TuiKeyEqual(Parse('Home'), Parse('h'))));

  B := TTuiBindings.Create;
  Check('table: Add', B.Add('Ctrl+S', 10, 'save', 'Save the file') and B.Add('F10', 20, 'menu') and B.Add('Alt+M', 20) and B.Add('Ctrl+Q', 30, 'quit'));
  Check('table: Add refuses a bad key and a key that is bound', (Not B.Add('Foo+X', 40)) and (Not B.Add('ctrl+s', 40)) and (B.Count = 4));
  Check('table: Find with what the terminal gives', (B.Find(Typed(#19)) = 10) and (B.Find(Typed(#27'[21~')) = 20) and (B.Find(Typed(#27'm')) = 20) and (B.Find(Typed(#17)) = 30) and (B.Find(Typed('x')) = -1));
  Check('table: KeyText and KeysText (the shortcut text for a menu)', (B.KeyText(10) = 'Ctrl+S') and (B.KeysText(20) = 'F10, Alt+M') and (B.KeyText(99) = '') and (B.KeyText(20) = 'F10'));
  Check('table: IdOf by name', (B.IdOf('SAVE') = 10) and (B.IdOf('quit') = 30) and (B.IdOf('nothing') = -1) and (B.IdOf('') = -1));
  Check('table: Id 0 is a command like another', B.Add('F3', 0) and (B.Find(Parse('F3')) = 0));
  Check('rebind: a command gets new keys (the old ones go)', B.Rebind(10, 'F2, Ctrl+Alt+S') and (B.KeysText(10) = 'F2, Ctrl+Alt+S') and (B.Find(Parse('Ctrl+S')) = -1) and (B.IdOf('save') = 10), B.KeysText(10));
  Check('rebind: a key of another command is refused and nothing changes', (Not B.Rebind(10, 'F4, F10')) and (B.KeysText(10) = 'F2, Ctrl+Alt+S') and (B.Find(Parse('F4')) = -1));
  Check('rebind: a bad key or a key twice is refused and nothing changes', (Not B.Rebind(10, 'F4, nonsense')) and (Not B.Rebind(10, 'F4, F4')) and (B.KeysText(10) = 'F2, Ctrl+Alt+S'));
  Check('rebind: a command keeps its own key in the new list', B.Rebind(10, 'F2, F6') and (B.KeysText(10) = 'F2, F6'));
  Check('rebind: by name; an unknown name is refused', B.RebindName('Quit', 'Ctrl+X') and (B.Find(Parse('Ctrl+X')) = 30) and (Not B.RebindName('nope', 'F9')));
  Check('rebind: a comma key', B.Rebind(30, 'Ctrl+X, ,, Alt+,') and (B.Find(Parse(',')) = 30) and (B.Find(Parse('Alt+,')) = 30), B.KeysText(30));
  Check('load: a key file (comments, blank lines); the lines that were not used are counted',
        B.Load(['# my keys', '', 'save = F5 # here', 'quit = Alt+Q', 'unknown = F9', 'menu = F10, Alt+M', 'broken line', 'save = nonsense']) = 3);
  Check('load: and what it set', (B.KeysText(10) = 'F5') and (B.Find(Parse('Alt+Q')) = 30) and (B.KeysText(20) = 'F10, Alt+M'), B.KeysText(10));
  B.Remove(30);
  Check('remove: all the keys of a command', (B.Find(Parse('Alt+Q')) = -1) and (B.IdOf('quit') = -1));
  B.Free;

  { ---- TuiCtrlJIsKey: Ctrl+J as its own key }
  Check('CtrlJIsKey off (default): byte 10 is Enter, Ctrl+J parses as Enter', (not TuiCtrlJIsKey) and (Typed(#10).Kind = kkKey) and (Typed(#10).Code = kEnter) and (Round('Ctrl+J') = 'Enter'), Round('Ctrl+J'));
  TuiCtrlJIsKey := True;
  Check('CtrlJIsKey on: byte 10 is Ctrl+J, byte 13 is still Enter', (Typed(#10).Kind = kkChar) and (Typed(#10).Ch = Ord('j')) and (Typed(#10).Mods = kmCtrl) and (Typed(#13).Kind = kkKey) and (Typed(#13).Code = kEnter));
  Check('CtrlJIsKey on: Ctrl+J parses as Ctrl+J and matches the byte; Ctrl+M is still Enter', (Round('Ctrl+J') = 'Ctrl+J') and TuiKeyEqual(Typed(#10), Parse('Ctrl+J')) and (Round('Ctrl+M') = 'Enter'), Round('Ctrl+J'));
  Check('CtrlJIsKey on: Ctrl+Alt+J keeps both modifiers', Round('Ctrl+Alt+J') = 'Ctrl+Alt+J', Round('Ctrl+Alt+J'));
  P.Init; P.CtrlJIsKey := False; P.Feed(#10);
  Check('CtrlJIsKey: the flag of one parser can differ from the global', P.Next(K2, True) and (K2.Kind = kkKey) and (K2.Code = kEnter));
  TuiCtrlJIsKey := False;

  If Fails = 0 Then Writeln('failures: 0') Else Writeln('failures: ', Fails);
  If Fails <> 0 Then Halt(1);
End.
