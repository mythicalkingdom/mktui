{ SPDX-License-Identifier: GPL-3.0-or-later }
Program TuiHello;   {skeleton check: builds with mktui's and mkrtl's unit paths on Linux, Windows and arm64}

{$I Tui.Def}

Uses TuiVer, MKExtColor;

Begin
  WriteLn('mktui ', TuiVersion, ' (mkrtl: 24 bit colour 255,128,0 = 256 colour index ', RgbTo256(255, 128, 0), ')');
End.
