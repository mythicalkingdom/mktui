{ SPDX-License-Identifier: GPL-3.0-or-later }
program tuifilestest;
{$I Tui.Def}
{ mktui: tests of the file chooser (TuiFiles), the character picker (TuiChars) and the settings file (TuiConf) with the scripted terminal and a folder made for the test.
  The environment variable TUIFILESTEST_CONFIG is set by build.sh to a path (the settings path test). }
uses SysUtils, Classes, TuiCell, TuiKeys, TuiTerm, TuiScreen, TuiTheme, TuiUi, TuiChars, TuiFiles, TuiConf, TuiModel;

const
  Esc = #27;
  KDown = Esc + '[B'; KRight = Esc + '[C'; KEnter = #13;

type
  THelper = class
    Scr: TTuiScreen;
    procedure Draw;
  end;

var
  Fails: Integer;
  H: THelper;
  Scr: TTuiScreen;
  Ui: TTuiUi;
  MInfo: TModelInfo;
  Root: String;

procedure Check(Name: String; Ok: Boolean; Extra: String); overload;
begin
  if Ok then writeln('ok   ', Name) else begin writeln('FAIL ', Name, '  [', Extra, ']'); Inc(Fails); end;
end;

procedure Check(Name: String; Ok: Boolean); overload;
begin
  Check(Name, Ok, '');
end;

procedure THelper.Draw;
begin
  Scr.Clear;
  Scr.PutText(0, 0, 'BASE', TuiIndex(2), 0, 0);
end;

procedure Start(Keys: String; C, R: Integer);
begin
  TuiScript(Keys, C, R);
  Scr := TTuiScreen.Create(C, R, 2);
  Scr.Open;
  H := THelper.Create;
  H.Scr := Scr;
  Ui := TTuiUi.Create(Scr, @H.Draw);
end;

procedure Finish;
begin
  Scr.Close;
  Ui.Free; H.Free; Scr.Free;
  TuiScriptEnd;
end;

function RowText(G: TTuiGrid; Y: Integer): String;
var X: Integer;
begin
  RowText := '';
  for X := 0 to G.W - 1 do RowText := RowText + G.CellText(X, Y);
end;

function Screen: String;       { all rows of the frame, one after the other }
var Y: Integer;
begin
  Screen := '';
  for Y := 0 to Scr.Next.H - 1 do Screen := Screen + RowText(Scr.Next, Y) + #10;
end;

function ModelSame: Boolean;
var M: TTuiGrid; X, Y: Integer;
begin
  M := TTuiGrid.Create(Scr.Cols, Scr.Rows);
  FillChar(MInfo, SizeOf(MInfo), 0);
  ModelFeed(M, TuiScriptOutput, MInfo);
  ModelSame := True;
  for Y := 0 to M.H - 1 do
    for X := 0 to M.W - 1 do
      if not M.Same(X, Y, Scr.Next, X, Y) then ModelSame := False;
  M.Free;
end;

procedure RemoveTree(const D: String);
var SR: TSearchRec;
begin
  if FindFirst(D + '/*', faAnyFile, SR) = 0 then
  begin
    repeat
      if (SR.Name <> '.') and (SR.Name <> '..') then
        if SR.Attr and faDirectory <> 0 then RemoveTree(D + '/' + SR.Name) else DeleteFile(D + '/' + SR.Name);
    until FindNext(SR) <> 0;
    FindClose(SR);
  end;
  RemoveDir(D);
end;

procedure Touch(const Name: String);
var T: TextFile;
begin
  AssignFile(T, Name); Rewrite(T); WriteLn(T, 'x'); CloseFile(T);
end;

var
  P, S, T: String;
  I: Integer;
  U: LongWord;
  Rc: TTuiRecentChars;
  Cf, Cf2: TTuiConf;
  L: TStringList;
  Ok: Boolean;

begin
  Root := IncludeTrailingPathDelimiter(GetTempDir) + 'tuifilestest-' + IntToStr(GetProcessID);
  ForceDirectories(Root + '/sub');
  Touch(Root + '/a.utf'); Touch(Root + '/b.txt'); Touch(Root + '/.hid.utf'); Touch(Root + '/' + TuiEncode($6F22) + TuiEncode($5B57) + '.utf'); Touch(Root + '/sub/c.utf');

  { ---- the file chooser }
  Start(Esc, 80, 24);
  P := 'unchanged';
  Check('files: Esc gives False and leaves Path alone', (not TuiChooseFile(Ui, 'Open', Root, '.utf', P)) and (P = 'unchanged'));
  Check('files: the list has the folders and the files with the extension, not the others, not the hidden', (Pos('sub' + PathDelim, Screen) > 0) and (Pos('a.utf', Screen) > 0) and (Pos(TuiEncode($6F22) + TuiEncode($5B57) + '.utf', Screen) > 0)
    and (Pos('b.txt', Screen) = 0) and (Pos('.hid.utf', Screen) = 0) and (Pos('[ type a name ]', Screen) > 0) and ModelSame);
  Finish;
  Start(Esc, 80, 24);
  TuiChooseFile(Ui, 'Open', Root, '', P, True);
  Check('files: with no filter and ShowHidden every file is there', (Pos('b.txt', Screen) > 0) and (Pos('.hid.utf', Screen) > 0));
  Finish;
  Start(KDown + KDown + KDown + KEnter, 80, 24);
  Check('files: the third Down and Enter is a.utf', TuiChooseFile(Ui, 'Open', Root, '.utf', P) and (P = Root + '/a.utf'), P);
  Finish;
  Start(KDown + KDown + KEnter + KDown + KDown + KEnter, 80, 24);
  Check('files: into a folder, then its file', TuiChooseFile(Ui, 'Open', Root, '.utf', P) and (P = Root + '/sub/c.utf'), P);
  Finish;
  Start(KDown + KDown + KEnter + KDown + KEnter + Esc, 80, 24);
  Check('files: ".." goes back up: the list of the parent again (then Esc)', (not TuiChooseFile(Ui, 'Open', Root, '.utf', P)) and (Pos('a.utf', Screen) > 0) and (Pos('c.utf', Screen) = 0));
  Finish;
  Start(KEnter + 'new.utf' + KEnter, 80, 24);
  Check('files: [ type a name ] asks for a path that starts with the folder', TuiChooseFile(Ui, 'Save', Root, '.utf', P) and (P = Root + '/new.utf'), P);
  Finish;
  Start(Esc, 60, 20);
  T := Root;
  for I := 1 to 6 do T := T + '/' + TuiEncode($6F22) + 'folderfolder';
  ForceDirectories(T);
  TuiChooseFile(Ui, 'Open', T, '.utf', P);
  Check('files: a long path is cut in the title (columns, from the left), the box stays on the screen', (Pos('...', Screen) > 0) and (Pos(TuiEncode($250C), Screen) > 0) and (Pos(TuiEncode($2510), RowText(Scr.Next, 7)) > 0) and ModelSame, Screen);
  Finish;

  { ---- the character picker }
  Check('code point: forms', TuiParseCodePoint('U+2580', U) and (U = $2580) and TuiParseCodePoint('u+2580', U) and TuiParseCodePoint('2580', U) and TuiParseCodePoint('0x2580', U) and (U = $2580));
  Check('code point: refused (control, surrogate, too big, empty, not hex, too long)', not (TuiParseCodePoint('1F', U) or TuiParseCodePoint('D800', U) or TuiParseCodePoint('110000', U) or TuiParseCodePoint('', U) or TuiParseCodePoint('xyz', U) or TuiParseCodePoint('1234567', U)));
  Rc := TTuiRecentChars.Create;
  Rc.Add(65); Rc.Add(66); Rc.Add(67); Rc.Add(65);
  Check('recent: the last used is first, a repeat moves to the front, no duplicates', (Rc.Count = 3) and (Rc.Items[0] = 65) and (Rc.Items[1] = 67) and (Rc.Items[2] = 66) and (Rc.ToText = '0041,0043,0042'));
  Rc.FromText('0058,zz,0059,0057');
  Check('recent: FromText keeps the order and skips what is not a code point', (Rc.Count = 3) and (Rc.Items[0] = $58) and (Rc.Items[1] = $59) and (Rc.Items[2] = $57), Rc.ToText);
  Rc.Clear;
  for I := 0 to 59 do Rc.Add($2500 + I);
  Check('recent: 48 at most', (Rc.Count = 48) and (Rc.Items[0] = $2500 + 59));
  Rc.Clear;
  Start(KRight + KRight + KEnter, 80, 24);
  U := 0;
  Check('picker: with no recent list it starts in the box drawing group: two Right and Enter give the third (U+2502)', TuiPickChar(Ui, Rc, U) and (U = $2502) and (Rc.Count = 1) and (Rc.Items[0] = $2502));
  Finish;
  Start(KEnter, 80, 24);
  U := $2588;
  Check('picker: it starts at the character given when it is in a group (full block)', TuiPickChar(Ui, nil, U) and (U = $2588));
  Finish;
  Start(Esc, 80, 24);
  Check('picker: with a recent list it starts there: the list is shown, with U+ of the selected', (not TuiPickChar(Ui, Rc, U)) and (Pos('[ Recent ]   U+2502', Screen) > 0) and ModelSame);
  Finish;
  Start('u' + '2580' + KEnter, 80, 24);
  Check('picker: U asks for a code point', TuiPickChar(Ui, Rc, U) and (U = $2580) and (Rc.Items[0] = $2580));
  Finish;
  Start(Esc + '[<0;20;7M', 80, 24);
  U := 0;
  Check('picker: a click picks the character under it (the second of the box drawing group)', TuiPickChar(Ui, nil, U) and (U = $2501), IntToStr(U));
  Finish;
  Start(Esc, 40, 10);
  Check('picker: too small: Esc, the notice', (not TuiPickChar(Ui, nil, U)) and (Pos('needs 54x19', Screen) > 0));
  Finish;
  Rc.Free;

  { ---- the settings file }
  Check('conf: the environment variable names the file (the default name is the app in capitals + _CONFIG)', TuiSettingsPath('tuifilestest') = GetEnvironmentVariable('TUIFILESTEST_CONFIG'), TuiSettingsPath('tuifilestest'));
  Check('conf: another name, no variable: the config folder of the user (or nothing)', (TuiSettingsPath('nosuchappxyz') = '') or (Pos('nosuchappxyz', TuiSettingsPath('nosuchappxyz')) > 0));
  Cf := TTuiConf.CreateAt(Root + '/conf/dir/settings');
  Check('conf: no file yet: Load is False and the list is empty', (not Cf.Load) and (Cf.Lines.Count = 0) and (Cf.Get('pen', 'dflt') = 'dflt') and (Cf.GetInt('n', 7) = 7));
  Cf.SetValue('Pen', 'i:3'); Cf.SetInt('Cursor', 4); Cf.SetValue('dir', '/a b/' + TuiEncode($6F22));
  Check('conf: Save makes the folders', Cf.Save and FileExists(Root + '/conf/dir/settings'));
  Cf.Free;
  Cf := TTuiConf.CreateAt(Root + '/conf/dir/settings');
  Check('conf: Load reads it back, keys not case sensitive, UTF-8 values as they are', Cf.Load and (Cf.Get('PEN', '') = 'i:3') and (Cf.GetInt('cursor', 0) = 4) and (Cf.Get('Dir', '') = '/a b/' + TuiEncode($6F22)) and Cf.Has('pen') and not Cf.Has('nokey'));
  Cf.Free;
  L := TStringList.Create;
  L.Add('# a note'); L.Add('Other = 7 '); L.Add('junk line'); L.Add('theme.selected=i:3 i:4 u'); L.Add('theme.hint=nonsense'); L.Add('=novalue');
  L.SaveToFile(Root + '/conf/old');
  L.Free;
  Cf := TTuiConf.CreateAt(Root + '/conf/old');
  Cf.Load;
  Check('conf: spaces around = and the value are trimmed', Cf.Get('other', '') = '7');
  Cf.SetValue('other', '8'); Cf.SetValue('added', '1'); Cf.Delete('nokey');
  Cf.Save;
  L := TStringList.Create;
  L.LoadFromFile(Root + '/conf/old');
  Check('conf: Save keeps lines it does not know, in place; a changed key keeps its line; a new key is last', (L[0] = '# a note') and (L[1] = 'other=8') and (L[2] = 'junk line') and (L[L.Count - 1] = 'added=1'), L.Text);
  L.Free;
  Cf.Delete('other');
  Check('conf: Delete', not Cf.Has('other'));
  TuiThemeDefault;
  Cf.LoadTheme;
  Check('conf: theme.<role> is read into Theme; bad text and unknown roles change nothing', (TuiThemeGet('selected') = 'i:3 i:4 u') and (TuiThemeGet('hint') = 'i:0 i:7 -'));
  TuiThemeSet('frame', 'rgb:010203 i:9 bk');
  Cf.SaveTheme;
  Cf.Save;
  TuiThemeDefault;
  Cf2 := TTuiConf.CreateAt(Root + '/conf/old');
  Cf2.Load;
  Cf2.LoadTheme;
  Check('conf: SaveTheme and LoadTheme round trip every role', (TuiThemeGet('frame') = 'rgb:010203 i:9 bk') and (TuiThemeGet('selected') = 'i:3 i:4 u') and (TuiThemeGet('shadow') = 'i:8 i:0 -'));
  TuiThemeDefault;
  Cf.Free; Cf2.Free;

  Check('text tail: the end of a string that fits, never starting at a combining mark', (TuiTextTail('abcdef', 3) = 'def') and (TuiTextTail('ab' + TuiEncode($6F22) + 'c', 3) = TuiEncode($6F22) + 'c') and (TuiTextTail('a' + TuiEncode($301) + 'bc', 2) = 'bc') and (TuiTextTail('abc', 9) = 'abc'));

  RemoveTree(Root);
  if Fails = 0 then writeln('failures: 0') else writeln('failures: ', Fails);
  if Fails <> 0 then Halt(1);
end.
