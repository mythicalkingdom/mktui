# SPDX-License-Identifier: GPL-3.0-or-later
"""A small UTF-8 terminal with 16 / 256 / 24 bit colours, for the tests of mktui and its programs (tests/tuidemotest.py).  Characters of width 2 take two cells (the second
is ''), combining marks join the cell before them; colours are None (default), ('i', n) (SGR 30-37 / 90-97 / 38;5;n) or ('rgb', r, g, b); autowrap can be
switched off (?7l).  It is written from the xterm control sequences, not from the code of mkdraw8: it is the second opinion about what the program draws."""
import re, unicodedata

CSI = re.compile(r'\x1b\[([0-9;:?<>=]*)([ -/]*)([@-~])')


def width(ch):
    c = unicodedata.category(ch)
    if c in ('Mn', 'Me') or (c == 'Cf' and ch not in '­') or 0x1160 <= ord(ch) <= 0x11FF:
        return 0
    return 2 if unicodedata.east_asian_width(ch) in ('W', 'F') else 1


class Cell:
    __slots__ = ('t', 'fg', 'bg', 'fl')

    def __init__(self, t=' ', fg=None, bg=None, fl=0):
        self.t, self.fg, self.bg, self.fl = t, fg, bg, fl

    def key(self):
        return (self.t, self.fg, self.bg, self.fl)

    def __repr__(self):
        return 'Cell%r' % (self.key(),)


class Term:
    BOLD, DIM, ITALIC, UNDER, BLINK, REVERSE = 1, 2, 4, 8, 16, 32

    def __init__(self, rows=30, cols=100):
        self.rows, self.cols = rows, cols
        self.g = [[Cell() for _ in range(cols)] for _ in range(rows)]
        self.cy = self.cx = 0
        self.fg = self.bg = None
        self.fl = 0
        self.wrap = True
        self.pending = False
        self.cursor = True
        self.sync = 0
        self.modes = []                      # every private mode set or reset: ('h' | 'l', n)
        self.sgrs = []                       # every SGR parameter list
        self.buf = ''

    # ---- input
    def feed(self, data):
        self.buf += data.decode('utf-8', 'replace') if isinstance(data, bytes) else data
        s, i = self.buf, 0
        while i < len(s):
            c = s[i]
            if c == '\x1b':
                if i + 1 >= len(s):
                    break
                if s[i + 1] == '[':
                    m = CSI.match(s, i)
                    if not m:
                        if re.match(r'\x1b\[[0-9;:?<>=]*[ -/]*$', s[i:]):
                            break
                        i += 2
                        continue
                    self.csi(m.group(1), m.group(3))
                    i = m.end()
                    continue
                if s[i + 1] in '()':
                    if i + 2 >= len(s):
                        break
                    i += 3
                    continue
                i += 2
                continue
            i += 1
            if c == '\r':
                self.cx, self.pending = 0, False
            elif c == '\n':
                self.cy = min(self.rows - 1, self.cy + 1)
            elif c == '\b':
                self.cx = max(0, self.cx - 1)
            elif c == '\t':
                self.cx = min(self.cols - 1, (self.cx // 8 + 1) * 8)
            elif ord(c) < 32 or 0x7F <= ord(c) < 0xA0:
                pass
            else:
                self.put(c)
        self.buf = s[i:]

    def put(self, c):
        w = width(c)
        if w == 0:
            x = self.cx - (0 if self.pending else 1)
            x = min(self.cols - 1, max(0, x))
            while x > 0 and self.g[self.cy][x].t == '':
                x -= 1
            self.g[self.cy][x].t += c
            return
        if self.pending or self.cx + w > self.cols:
            if self.wrap:
                self.cx = 0
                self.cy = min(self.rows - 1, self.cy + 1)
            else:
                self.cx = self.cols - w
            self.pending = False
        row = self.g[self.cy]
        self.clear_half(self.cy, self.cx)
        if w == 2:
            self.clear_half(self.cy, self.cx + 1)
        row[self.cx] = Cell(c, self.fg, self.bg, self.fl)
        if w == 2:
            row[self.cx + 1] = Cell('', self.fg, self.bg, self.fl)
        self.cx += w
        if self.cx >= self.cols:
            self.cx = self.cols - 1 if not self.wrap else self.cols
            self.pending = self.wrap
            if not self.wrap:
                self.cx = self.cols - 1

    def clear_half(self, y, x):
        row = self.g[y]
        if x >= self.cols:
            return
        if row[x].t == '' and x > 0:
            row[x - 1] = Cell(' ', row[x - 1].fg, row[x - 1].bg, 0)
        elif x + 1 < self.cols and row[x + 1].t == '' and width(row[x].t[:1] or ' ') == 2:
            row[x + 1] = Cell(' ', row[x + 1].fg, row[x + 1].bg, 0)

    def csi(self, p, f):
        priv = p[:1] if p[:1] in '?<>=' else ''
        if priv:
            p = p[1:]
        a = [int(x) if x.isdigit() else 0 for x in re.split('[;:]', p)] if p else []
        n = a[0] if a and a[0] else 1
        if priv == '?' and f in 'hl':
            for m in a:
                self.modes.append((f, m))
                if m == 7:
                    self.wrap = f == 'h'
                elif m == 25:
                    self.cursor = f == 'h'
                elif m == 2026:
                    self.sync += 1 if f == 'h' else -1
            return
        if priv:
            return
        if f in 'Hf':
            self.cy = min(self.rows - 1, (a[0] if a and a[0] else 1) - 1)
            self.cx = min(self.cols - 1, (a[1] if len(a) > 1 and a[1] else 1) - 1)
            self.pending = False
        elif f == 'J' and (a[0] if a else 0) == 2:
            self.g = [[Cell() for _ in range(self.cols)] for _ in range(self.rows)]
        elif f == 'K':
            for x in range(self.cx if not a or a[0] == 0 else 0, self.cols if not a or a[0] in (0, 2) else self.cx + 1):
                self.g[self.cy][x] = Cell(' ', None, self.bg, 0)
        elif f == 'A':
            self.cy = max(0, self.cy - n)
        elif f == 'B':
            self.cy = min(self.rows - 1, self.cy + n)
        elif f == 'C':
            self.cx = min(self.cols - 1, self.cx + n)
        elif f == 'D':
            self.cx = max(0, self.cx - n)
        elif f == 'm':
            self.sgr(a if a else [0])

    def sgr(self, a):
        self.sgrs.append(list(a))
        i = 0
        while i < len(a):
            n = a[i]
            if n == 0:
                self.fg = self.bg = None
                self.fl = 0
            elif n in (1, 2, 3, 4, 5, 7):
                self.fl |= {1: 1, 2: 2, 3: 4, 4: 8, 5: 16, 7: 32}[n]
            elif n == 22:
                self.fl &= ~3
            elif n == 23:
                self.fl &= ~4
            elif n == 24:
                self.fl &= ~8
            elif n == 25:
                self.fl &= ~16
            elif n == 27:
                self.fl &= ~32
            elif 30 <= n <= 37:
                self.fg = ('i', n - 30)
            elif 90 <= n <= 97:
                self.fg = ('i', n - 90 + 8)
            elif 40 <= n <= 47:
                self.bg = ('i', n - 40)
            elif 100 <= n <= 107:
                self.bg = ('i', n - 100 + 8)
            elif n == 39:
                self.fg = None
            elif n == 49:
                self.bg = None
            elif n in (38, 48):
                if i + 2 < len(a) and a[i + 1] == 5:
                    c = ('i', a[i + 2])
                    i += 2
                elif i + 4 < len(a) and a[i + 1] == 2:
                    c = ('rgb', a[i + 2], a[i + 3], a[i + 4])
                    i += 4
                else:
                    break
                if n == 38:
                    self.fg = c
                else:
                    self.bg = c
            i += 1

    # ---- output
    def row(self, y):
        return ''.join(c.t for c in self.g[y])

    def text(self, y, x, n):
        return ''.join(c.t for c in self.g[y][x:x + n])
