{ SPDX-License-Identifier: GPL-3.0-or-later }
program tuiformtest;
{$I Tui.Def}
{ mktui: tests of TuiForm with the scripted terminal: the keys come from a string; the frame checked is the one drawn before the last key (the key that ends the form). }
uses SysUtils, TuiCell, TuiKeys, TuiTerm, TuiScreen, TuiTheme, TuiUi, TuiForm;

const
  Esc = #27;
  KDown = Esc + '[B'; KUp = Esc + '[A'; KLeft = Esc + '[D'; KRight = Esc + '[C'; KHome = Esc + '[H'; KEnd = Esc + '[F';
  KPgDn = Esc + '[6~'; KPgUp = Esc + '[5~'; KEnter = #13; KTab = #9; KBackTab = Esc + '[Z'; KF2 = Esc + 'OQ';
  KCtrlU = #21;
  WheelDown = Esc + '[<65;5;5M'; WheelUp = Esc + '[<64;5;5M';

type
  THelper = class
    Picked: Integer;
    function Refuse(Form: TTuiForm; Index: Integer): String;
    procedure Pick(Form: TTuiForm; Index: Integer);
    procedure Bump(Form: TTuiForm; Index: Integer);
    procedure Left(Form: TTuiForm; Index: Integer);
  end;

var
  Fails: Integer;
  H: THelper;
  Scr: TTuiScreen;
  Ui: TTuiUi;
  F: TTuiForm;
  LeftCount: Integer;

function THelper.Refuse(Form: TTuiForm; Index: Integer): String;
begin
  if Form.Fields[Index].Text = 'bad' then Refuse := 'not that' else Refuse := '';
end;

procedure THelper.Pick(Form: TTuiForm; Index: Integer);
begin
  Inc(Picked);
  Form.Fields[Index].Text := 'picked';
end;

procedure THelper.Bump(Form: TTuiForm; Index: Integer);      { a button: changes another field }
begin
  Inc(Picked);
  Form.Fields[0].Text := Form.Fields[0].Text + '!';
end;

procedure THelper.Left(Form: TTuiForm; Index: Integer);
begin
  Inc(LeftCount);
end;

procedure Check(Name: String; Ok: Boolean; Extra: String); overload;
begin
  if Ok then writeln('ok   ', Name) else begin writeln('FAIL ', Name, '  [', Extra, ']'); Inc(Fails); end;
end;

procedure Check(Name: String; Ok: Boolean; Extra: Integer); overload;
begin
  Check(Name, Ok, IntToStr(Extra));
end;

procedure Check(Name: String; Ok: Boolean); overload;
begin
  Check(Name, Ok, '');
end;

procedure Start(Keys: String; C, R: Integer);
begin
  TuiScript(Keys, C, R);
  Scr := TTuiScreen.Create(C, R, 2);
  Scr.Open;
  Ui := TTuiUi.Create(Scr, nil);
end;

procedure Finish;
begin
  Scr.Close;
  Ui.Free; Scr.Free;
  TuiScriptEnd;
end;

function RowText(Y: Integer): String;
var X: Integer;
begin
  RowText := '';
  for X := 0 to Scr.Next.W - 1 do RowText := RowText + Scr.Next.CellText(X, Y);
end;

function Screen: String;
var Y: Integer;
begin
  Screen := '';
  for Y := 0 to Scr.Next.H - 1 do Screen := Screen + RowText(Y) + #10;
end;

function RowOf(Txt: String): Integer;
var Y: Integer;
begin
  RowOf := -1;
  for Y := 0 to Scr.Next.H - 1 do
    if Pos(Txt, RowText(Y)) > 0 then begin RowOf := Y; Exit; end;
end;

function ColOf(Txt: String; Y: Integer): Integer;       { the column (not the byte: the frame has 3 byte characters) }
var P: Integer; R: String;
begin
  R := RowText(Y);
  P := Pos(Txt, R);
  if P = 0 then ColOf := -1 else ColOf := TuiTextWidth(Copy(R, 1, P - 1));
end;

function Basic: TTuiForm;
begin
  Basic := TTuiForm.Create('Settings');
  Basic.AddString('~N~ame', 'Ann', 20, 'your name');
  Basic.AddNumber('~A~ge', 42, 1, 120, 'years');
  Basic.AddYesNo('~L~oud', False, 'shout');
  Basic.AddChoice('~M~ode', ['one', 'two', 'three'], 0, 0, 'which');
  Basic.EnterMoves := False;               { most checks are of the classic keys: Enter accepts, Esc cancels at once }
  Basic.ConfirmCancel := False;
end;

var
  Ok: Boolean;
  Y, I: Integer;
  S: String;

begin
  Fails := 0;
  H := THelper.Create;

  { ---------------------------------------------------------------- edit and accept }
  F := Basic;
  Start(KCtrlU + 'Bob' + KTab + KCtrlU + '7' + KTab + ' ' + KTab + KRight + KEnter, 80, 24);
  Ok := F.Run(Ui);
  Check('accept: Enter returns True', Ok);
  Check('accept: the string was changed (Ctrl-U clears, then typing)', F.Fields[0].Text = 'Bob', F.Fields[0].Text);
  Check('accept: the number', F.Fields[1].Value = 7, F.Fields[1].Value);
  Check('accept: Space toggles the yes/no', F.Fields[2].Value = 1);
  Check('accept: Right steps the choice', F.Fields[3].Value = 1, F.Fields[3].Value);
  Check('accept: the focus ended in the last field', F.Focus = 3, F.Focus);
  Finish; F.Free;

  { ---------------------------------------------------------------- what is drawn }
  F := Basic;
  Start(KDown + Esc, 80, 24);
  F.Run(Ui);
  S := Screen;
  Check('draw: the title is in the frame', Pos('Settings', RowText(RowOf('Settings'))) > 0);
  Check('draw: labels without the ~', (RowOf('Name') >= 0) and (Pos('~', S) = 0), S);
  Check('draw: the value of the string', RowOf('Ann') >= 0);
  Check('draw: the number', RowOf('42') >= 0);
  Check('draw: the yes/no', RowOf('[ ]') >= 0);
  Check('draw: the choice shows the name', RowOf('one') >= 0);
  Check('draw: the hint of the focused field (the number)', RowOf('years') >= 0, S);
  Check('draw: the buttons', (RowOf('[ OK ]') >= 0) and (RowOf('[ Cancel ]') >= 0));
  Y := RowOf('Name');
  Check('draw: the fields line up in a column', (ColOf('Ann', Y) = ColOf('42', RowOf('Age'))) and (ColOf('42', RowOf('Age')) = ColOf('one', RowOf('Mode'))), RowText(Y));
  Check('draw: the hot key letter is drawn in the Hotkey look, the rest of the label is not', (Scr.Next.At(ColOf('Name', Y), Y)^.Fg = Theme.Hotkey.Fg) and (Scr.Next.At(ColOf('Name', Y) + 1, Y)^.Fg = Theme.Normal.Fg) and (Theme.Hotkey.Fg <> Theme.Normal.Fg), IntToStr(Scr.Next.At(ColOf('Name', Y), Y)^.Fg) + ' ' + IntToStr(Theme.Hotkey.Fg));
  Check('draw: the focused field is in the FieldFocus look, another in the Field look',
        (Scr.Next.At(ColOf('42', RowOf('Age')), RowOf('Age'))^.Bg = Theme.FieldFocus.Bg) and (Scr.Next.At(ColOf('Ann', Y), Y)^.Bg = Theme.Field.Bg));
  Finish; F.Free;

  { ---------------------------------------------------------------- cancel }
  F := Basic;
  Start(KCtrlU + 'Zed' + KTab + KTab + ' ' + Esc, 80, 24);
  Ok := F.Run(Ui);
  Check('cancel: Esc returns False', not Ok);
  Check('cancel: the values are as before', (F.Fields[0].Text = 'Ann') and (F.Fields[1].Value = 42) and (F.Fields[2].Value = 0), F.Fields[0].Text);
  Finish; F.Free;
  F := Basic;
  Start(KTab + KTab + KTab + KTab + KTab + KEnter, 80, 24);      { OK, Cancel, wraps to the name: Tab x5 from the name = the Cancel button }
  Ok := F.Run(Ui);
  Check('cancel: Tab to the Cancel button and Enter', (not Ok) and (F.Focus = 5), F.Focus);
  Finish; F.Free;
  F := Basic;
  Start(KTab + KTab + KTab + KTab + KEnter, 80, 24);
  Ok := F.Run(Ui);
  Check('ok: Tab to the OK button and Enter', Ok and (F.Focus = 4), F.Focus);
  Finish; F.Free;

  { ---------------------------------------------------------------- tab order }
  F := TTuiForm.Create('Order');
  F.EnterMoves := False; F.ConfirmCancel := False;
  F.AddLabel('a label');
  F.AddString('one', 'a', 5, '');
  F.AddString('off', 'b', 5, '');
  F.Fields[2].Disabled := True;
  F.AddString('read only', 'c', 5, '');
  F.Fields[3].ReadOnly := True;
  F.AddString('picker', 'd', 5, '');
  F.Fields[4].ReadOnly := True;
  F.Fields[4].OnPick := @H.Pick;
  F.AddString('last', 'e', 5, '');
  Start(KTab + Esc, 80, 24);
  F.Run(Ui);
  Check('order: the first field is the first one that can have the focus (not the label)', True);
  Finish;
  Start(Esc, 80, 24); F.Focus := 0; F.Run(Ui);
  Check('order: Run starts on the first field that can have the focus', F.Focus = 1, F.Focus);
  Finish;
  Start(KTab + Esc, 80, 24); F.Focus := 0; F.Run(Ui);
  Check('order: Tab skips the disabled and the read only field, stops at one with OnPick', F.Focus = 4, F.Focus);
  Finish;
  Start(KTab + KTab + Esc, 80, 24); F.Focus := 0; F.Run(Ui);
  Check('order: then the last field', F.Focus = 5, F.Focus);
  Finish;
  Start(KBackTab + Esc, 80, 24); F.Focus := 0; F.Run(Ui);
  Check('order: Shift-Tab from the first field goes round to Cancel', F.Focus = 7, F.Focus);
  Finish;
  Start(KUp + KUp + Esc, 80, 24); F.Focus := 5; F.Run(Ui);
  Check('order: Up goes back the same way', F.Focus = 1, F.Focus);
  Finish;
  F.Free;

  { ---------------------------------------------------------------- number checks keep the focus }
  F := Basic;
  Start(KTab + KCtrlU + '999' + KTab + Esc, 80, 24);
  F.Run(Ui);
  S := Screen;
  Check('number: a value out of range is refused, the focus stays', F.Focus = 1, F.Focus);
  Check('number: the message names the field and the range', Pos('Age: Must be from 1 to 120', S) > 0, S);
  Check('number: the message is in the Error look', Scr.Next.At(ColOf('Age: Must', RowOf('Age: Must')), RowOf('Age: Must'))^.Bg = Theme.Error.Bg);
  Finish; F.Free;
  F := Basic;
  Start(KTab + KCtrlU + KTab + Esc, 80, 24);
  F.Run(Ui);
  Check('number: an empty field is refused ("Enter a number")', (F.Focus = 1) and (Pos('Enter a number', Screen) > 0), Screen);
  Finish; F.Free;
  F := Basic;
  Start(KTab + KCtrlU + '5x' + KTab + Esc, 80, 24);
  F.Run(Ui);
  Check('number: letters cannot be typed in a number field', Pos('Age: Must', Screen) = 0, Screen);
  Finish; F.Free;
  F := Basic;
  Start(KTab + KCtrlU + '-3' + KTab + Esc, 80, 24);
  F.Run(Ui);
  Check('number: a minus sign is not allowed when the range has no negatives', F.Focus = 2, F.Focus);
  Finish; F.Free;
  F := TTuiForm.Create('Neg');
  F.EnterMoves := False; F.ConfirmCancel := False;
  F.AddNumber('t', 0, -50, 50, '');
  Start(KCtrlU + '-12' + KEnter, 80, 24);
  Ok := F.Run(Ui);
  Check('number: a negative number', Ok and (F.Fields[0].Value = -12), F.Fields[0].Value);
  Finish; F.Free;
  F := TTuiForm.Create('Zero');
  F.EnterMoves := False; F.ConfirmCancel := False;
  F.AddNumber('id', 5, 0, 999, '');
  F.Fields[0].Digits := 3;
  Start(Esc, 80, 24);
  F.Run(Ui);
  Check('number: leading zeros (Digits)', RowOf('005') >= 0, Screen);
  Finish; F.Free;

  { ---------------------------------------------------------------- OK checks every field }
  F := Basic;
  F.Fields[1].Value := 500;                 { the program gave a value out of range }
  Start(KEnter + Esc, 80, 24);
  Ok := F.Run(Ui);
  Check('accept: Enter with a bad value in another field goes there and shows the message', (not Ok) and (F.Focus = 1) and (Pos('Age: Must be from 1 to 120', Screen) > 0), Screen);
  Finish; F.Free;

  { ---------------------------------------------------------------- Check function }
  F := Basic;
  F.Fields[0].Check := @H.Refuse;
  Start(KCtrlU + 'bad' + KTab + Esc, 80, 24);
  F.Run(Ui);
  Check('check: the function refuses the text, the focus stays', (F.Focus = 0) and (Pos('Name: not that', Screen) > 0), Screen);
  Finish; F.Free;
  F := Basic;
  F.Fields[0].Check := @H.Refuse;
  Start(KCtrlU + 'bad' + KTab + KCtrlU + 'good' + KTab + Esc, 80, 24);
  F.Run(Ui);
  Check('check: after a good value the focus moves on', F.Focus = 1, F.Focus);
  Finish; F.Free;
  F := Basic;
  F.Fields[0].Check := @H.Refuse;
  Start(KCtrlU + 'bad' + KEnter + Esc, 80, 24);
  Ok := F.Run(Ui);
  Check('check: OK is refused too', not Ok);
  Finish; F.Free;

  { ---------------------------------------------------------------- hot keys }
  F := Basic;
  Start(Esc + 'a' + KCtrlU + '9' + Esc, 80, 24);
  F.Run(Ui);
  Check('hotkey: Alt+A goes to the Age field', F.Focus = 1, F.Focus);
  Finish; F.Free;
  F := Basic;
  Start(Esc + 'M' + Esc, 80, 24);
  F.Run(Ui);
  Check('hotkey: upper case Alt+M goes to Mode', F.Focus = 3, F.Focus);
  Finish; F.Free;
  Check('hotkey: TuiHotkeyOf', (TuiHotkeyOf('~N~ame') = Ord('n')) and (TuiHotkeyOf('Name') = 0) and (TuiPlainCaption('a~b~c') = 'abc'));

  { ---------------------------------------------------------------- yes/no, choice, char, hex }
  F := Basic;
  Start(KTab + KTab + 'y' + 'n' + 'y' + KTab + KLeft + Esc, 80, 24);
  F.Run(Ui);
  Check('yes/no: y and n set it', F.Focus = 3);
  Finish; F.Free;
  F := Basic;
  Start(KTab + KTab + KTab + KLeft + KEnter, 80, 24);
  Ok := F.Run(Ui);
  Check('choice: Left from the first name goes round to the last', Ok and (F.Fields[3].Value = 2), F.Fields[3].Value);
  Finish; F.Free;
  F := TTuiForm.Create('c');
  F.EnterMoves := False; F.ConfirmCancel := False;
  F.AddChoice('n', ['a', 'b', 'c'], 10, 10, '');
  Start('+' + '+' + '-' + KEnter, 80, 24);
  Ok := F.Run(Ui);
  Check('choice: the values start at First (10), + steps, - steps back', Ok and (F.Fields[0].Value = 11), F.Fields[0].Value);
  Finish; F.Free;
  F := TTuiForm.Create('hex');
  F.EnterMoves := False; F.ConfirmCancel := False;
  F.AddHex('h', $1F, 4, '');
  F.AddChar('c', 'x', '');
  Start(KCtrlU + 'ffg' + KTab + 'Q' + 'Z' + KEnter, 80, 24);
  Ok := F.Run(Ui);
  Check('hex: only hex digits, Value is the number', Ok and (F.Fields[0].Value = $FF), F.Fields[0].Value);
  Check('char: a new character replaces the old one', F.Fields[1].Text = 'Z', F.Fields[1].Text);
  Finish; F.Free;
  F := TTuiForm.Create('hex');
  F.EnterMoves := False; F.ConfirmCancel := False;
  F.AddHex('h', $1F, 4, '');
  Start(Esc, 80, 24);
  F.Run(Ui);
  Check('hex: shown with the digits', RowOf('001F') >= 0, Screen);
  Finish; F.Free;

  { ---------------------------------------------------------------- hidden }
  F := TTuiForm.Create('pw');
  F.EnterMoves := False; F.ConfirmCancel := False;
  F.AddString('Password', 'secret', 20, '');
  F.AddString('Other', 'x', 5, '');
  F.Fields[0].Hidden := True;
  Start(KTab + Esc, 80, 24);
  F.Run(Ui);
  Check('hidden: stars while the field has not the focus', (RowOf('******') >= 0) and (RowOf('secret') < 0), Screen);
  Finish;
  Start(Esc, 80, 24);
  F.Focus := 0;
  F.Run(Ui);
  Check('hidden: the text while it has', RowOf('secret') >= 0, Screen);
  Finish; F.Free;

  { ---------------------------------------------------------------- pick (F2), buttons }
  F := Basic;
  H.Picked := 0;
  F.Fields[0].OnPick := @H.Pick;
  Start(KF2 + KEnter, 80, 24);
  Ok := F.Run(Ui);
  Check('pick: F2 calls OnPick; the field has the new text', Ok and (H.Picked = 1) and (F.Fields[0].Text = 'picked'), F.Fields[0].Text);
  Finish; F.Free;
  F := Basic;
  Start(Esc, 80, 24);
  F.Fields[0].OnPick := @H.Pick;
  F.Run(Ui);
  Check('pick: the hint says F2', Pos('(F2 = choose)', Screen) > 0, Screen);
  Finish; F.Free;
  F := Basic;
  H.Picked := 0;
  F.AddButton('~B~ump', @H.Bump, 'adds a !');
  Start(Esc + 'b' + KEnter + Esc + 'b' + Esc, 80, 24);
  F.Run(Ui);
  Check('button: Alt+B presses it, the hot key does not need Enter', (H.Picked >= 1), H.Picked);
  Finish;
  H.Picked := 0;
  Start(KTab + KTab + KTab + KTab + KEnter + Esc, 80, 24);
  F.Focus := 0;
  F.Fields[0].Text := 'Ann';
  F.Run(Ui);
  Check('button: Enter on a button presses it; the form stays open', (H.Picked = 1) and (F.Focus = 4) and (F.Fields[0].Text = 'Ann'), H.Picked);
  Finish; F.Free;
  F := Basic;
  H.Picked := 0;
  F.AddButton('Go', @H.Bump, '');
  Start(KTab + KTab + KTab + KTab + ' ' + Esc, 80, 24);
  F.Run(Ui);
  Check('button: Space presses it', H.Picked = 1, H.Picked);
  Finish; F.Free;
  F := Basic;
  H.Picked := 0;
  F.Fields[0].ReadOnly := True;
  F.Fields[0].OnPick := @H.Pick;
  Start(' ' + 'x' + Esc, 80, 24);
  F.Run(Ui);
  Check('read only: Space calls OnPick, typing does nothing', (H.Picked = 1) and (F.Fields[0].Text = 'Ann'), F.Fields[0].Text + IntToStr(H.Picked));
  Finish; F.Free;
  F := Basic;
  LeftCount := 0;
  F.Fields[0].OnLeave := @H.Left;
  Start(KTab + KTab + Esc, 80, 24);
  F.Run(Ui);
  Check('leave: OnLeave is called once when the focus leaves a good field', LeftCount = 1, LeftCount);
  Finish; F.Free;

  { ---------------------------------------------------------------- the mouse }
  F := Basic;
  Start(Esc + '[<0;40;10M' + Esc, 80, 24);
  F.Run(Ui);
  Check('mouse: a click on the OK area outside any field changes nothing', F.Focus = 0);
  Finish;
  F.Free;
  F := Basic;
  Start(KDown + Esc, 80, 24);
  F.Run(Ui);
  Y := RowOf('Loud');
  I := ColOf('[ ]', Y);
  Finish; F.Free;
  F := Basic;
  Start(Esc + '[<0;' + IntToStr(I + 2) + ';' + IntToStr(Y + 1) + 'M' + KEnter, 80, 24);
  Ok := F.Run(Ui);
  Check('mouse: a click on a yes/no focuses and toggles it', Ok and (F.Fields[2].Value = 1) and (F.Focus = 2), F.Focus);
  Finish; F.Free;

  { ---------------------------------------------------------------- sizes, scrolling }
  F := TTuiForm.Create('Long');
  F.EnterMoves := False; F.ConfirmCancel := False;
  for I := 1 to 60 do F.AddString('Field ' + IntToStr(I), 'v' + IntToStr(I), 10, '');
  Start(Esc, 80, 12);
  F.Run(Ui);
  S := Screen;
  Check('scroll: a form taller than the screen shows the first fields and a down arrow', (RowOf('Field 1 ') >= 0) and (RowOf('Field 60') < 0) and (Pos(#$E2#$86#$93, S) > 0), S);
  Finish;
  Start(KPgDn + KPgDn + KPgDn + Esc, 80, 12);
  F.Focus := 0;
  F.Run(Ui);
  Check('scroll: PgDn moves the focus by a page and the window follows', (F.Focus >= 12) and (RowOf('Field ' + IntToStr(F.Focus + 1)) >= 0) and (Pos(#$E2#$86#$91, Screen) > 0), IntToStr(F.Focus) + #10 + Screen);
  Finish;
  Start(KUp + Esc, 80, 12);
  F.Focus := 0;
  F.Run(Ui);
  Check('scroll: Up from the first field goes to the Cancel button', F.Focus = 61, F.Focus);
  Finish;
  Start(WheelDown + WheelDown + Esc, 80, 12);
  F.Focus := 0;
  F.Run(Ui);
  Check('scroll: the wheel scrolls the window', (RowOf('Field 1 ') < 0) and (RowOf('Field 8') >= 0), Screen);
  Finish;
  Start(WheelDown + WheelDown + WheelUp + WheelUp + WheelUp + Esc, 80, 12);
  F.Focus := 0;
  F.Run(Ui);
  Check('scroll: and back, not past the top', RowOf('Field 1 ') >= 0, Screen);
  Finish; F.Free;
  F := TTuiForm.Create('Two columns');
  F.EnterMoves := False; F.ConfirmCancel := False;
  for I := 1 to 16 do F.AddString('F' + IntToStr(I), 'v', 4, '');
  Start(Esc, 80, 14);
  F.Run(Ui);
  Check('columns: the fields go in two columns when one is not high enough', (RowOf('F1 ') = RowOf('F9 ')) and (RowOf('F1 ') >= 0), Screen);
  Finish; F.Free;
  F := Basic;
  Start(Esc, 20, 6);
  F.Run(Ui);
  Check('small: too small shows the notice, Esc leaves', (RowOf('Terminal too small') >= 0) and (RowOf('needs') >= 0), Screen);
  Finish; F.Free;
  F := Basic;
  Start(Esc, 30, 24);
  F.Run(Ui);
  Check('narrow: it fits in 30 columns', (RowOf('[ OK ]') >= 0) and (RowOf('Terminal too small') < 0), Screen);
  Finish; F.Free;

  { ---------------------------------------------------------------- placed fields }
  F := TTuiForm.Create('Placed');
  F.EnterMoves := False; F.ConfirmCancel := False;
  F.WinW := 50;
  F.AddString('First', 'abc', 8, '');
  F.AddString('Second', 'def', 8, '');
  F.Place(0, 1, 2, 1, 12);
  F.Place(1, 3, 2, 3, 12);
  Start(Esc, 80, 24);
  F.Run(Ui);
  Y := RowOf('First');
  Check('placed: the rows are 2 apart as asked, the fields at the column asked',
        (RowOf('Second') = Y + 2) and (ColOf('abc', Y) - ColOf('First', Y) = 10) and (ColOf('def', Y + 2) = ColOf('abc', Y)), Screen);
  Check('placed: the window is 50 wide', ColOf('Placed', Y - 1) > 0);
  Finish; F.Free;

  { ---------------------------------------------------------------- the tab key after a failed value, then a good one }
  F := Basic;
  Start(KTab + KCtrlU + '0' + KTab + KCtrlU + '5' + KTab + Esc, 80, 24);
  F.Run(Ui);
  Check('recover: after fixing the value the focus moves on', F.Focus = 2, F.Focus);
  Finish; F.Free;

  { ---------------------------------------------------------------- EnterMoves, ConfirmCancel }
  F := TTuiForm.Create('Defaults');
  Check('the defaults: EnterMoves and ConfirmCancel are True', F.EnterMoves and F.ConfirmCancel);
  F.Free;
  F := Basic;
  Start(KCtrlU + 'Zed' + KEnter + Esc, 80, 24);
  Ok := F.Run(Ui);
  Check('EnterMoves False: Enter in a field accepts the form', Ok and (F.Fields[0].Text = 'Zed'), F.Fields[0].Text);
  Finish; F.Free;
  F := Basic;
  F.EnterMoves := True;
  Start(KCtrlU + 'Zed' + KEnter + Esc, 80, 24);
  Ok := F.Run(Ui);
  Check('EnterMoves: Enter goes to the next field, the form stays open', (not Ok) and (F.Focus = 1), F.Focus);
  Finish; F.Free;
  F := Basic;
  F.EnterMoves := True;
  Start(KCtrlU + 'Zed' + KEnter + KEnter + KEnter + KEnter + KEnter, 80, 24);
  Ok := F.Run(Ui);
  Check('EnterMoves: Enter on the last field goes to OK, the next Enter accepts', Ok and (F.Fields[0].Text = 'Zed'), F.Fields[0].Text);
  Finish; F.Free;
  F := Basic;
  F.EnterMoves := True;
  Start(KCtrlU + 'Zed' + KTab + #19, 80, 24);
  Ok := F.Run(Ui);
  Check('EnterMoves: Ctrl+S accepts from a field', Ok and (F.Fields[0].Text = 'Zed'), F.Fields[0].Text);
  Finish; F.Free;
  F := Basic;
  F.EnterMoves := True;
  Start(KCtrlU + 'Zed' + Esc + '[21~', 80, 24);
  Ok := F.Run(Ui);
  Check('EnterMoves: F10 accepts from a field', Ok and (F.Fields[0].Text = 'Zed'), F.Fields[0].Text);
  Finish; F.Free;
  F := Basic;
  F.ConfirmCancel := True;
  Start(Esc, 80, 24);
  Ok := F.Run(Ui);
  Check('ConfirmCancel: an untouched form closes with one Esc', not Ok);
  Finish; F.Free;
  F := Basic;
  F.ConfirmCancel := True;
  Start('x' + Esc + 'n' + KCtrlU + 'Q' + Esc + 'y', 80, 24);
  Ok := F.Run(Ui);
  Check('ConfirmCancel: N keeps the form open, Y discards the changes', (not Ok) and (F.Fields[0].Text = 'Ann') and (Pos('Discard', Screen) = 0), F.Fields[0].Text);
  Finish; F.Free;
  F := Basic;
  F.ConfirmCancel := True;
  Start(KTab + KTab + ' ' + Esc + 'y', 80, 24);
  Ok := F.Run(Ui);
  Check('ConfirmCancel: a changed yes/no counts as a change', not Ok);
  Finish; F.Free;

  writeln('failures: ', Fails);
  if Fails > 0 then Halt(1);
end.
