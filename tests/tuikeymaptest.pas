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

  If Fails = 0 Then Writeln('failures: 0') Else Writeln('failures: ', Fails);
  If Fails <> 0 Then Halt(1);
End.
