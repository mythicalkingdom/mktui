#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
"""examples/tuidemo through a pseudo terminal with a UTF-8, 24 bit terminal (tests/tuiterm.py): what is drawn at several sizes, keys, mouse, a resize (with and without the
mouse on), the colour depths, the terminal put back on exit and on signals, the refusals.  The pattern for the script tests of any program that uses mktui.
usage: tuidemotest.py <build dir>"""
import fcntl, os, pty, select, signal, struct, subprocess, sys, termios, time
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from tuiterm import Term

build = os.path.abspath(sys.argv[1])
fails = 0


def check(name, ok, extra=''):
    global fails
    print(('ok   ' if ok else 'FAIL ') + 'tuidemo: ' + name + ('' if ok else '  ' + str(extra)[:300]))
    if not ok:
        fails += 1


class Session:
    def __init__(self, args=(), rows=24, cols=80, env=None):
        e = {'TERM': 'xterm-256color', 'LANG': 'C.UTF-8', 'LC_ALL': 'C.UTF-8', 'COLORTERM': 'truecolor', 'PATH': os.environ['PATH']}
        if env is not None:
            e.update(env)
            e = {k: v for k, v in e.items() if v is not None}
        self.pid, self.fd = pty.fork()
        if self.pid == 0:
            os.environ.clear()
            os.environ.update(e)
            os.execv(os.path.join(build, 'tuidemo'), ['tuidemo'] + list(args))
        fcntl.ioctl(self.fd, termios.TIOCSWINSZ, struct.pack('HHHH', rows, cols, 0, 0))
        self.t = Term(rows, cols)
        self.raw = b''
        self.status = None
        self.drain(0.8)

    def drain(self, t=0.3):
        end = time.time() + t
        while time.time() < end:
            r, _, _ = select.select([self.fd], [], [], 0.05)
            if r:
                try:
                    d = os.read(self.fd, 65536)
                except OSError:
                    break
                if not d:
                    break
                self.raw += d
                self.t.feed(d)
        return self

    def send(self, data, wait=0.3):
        os.write(self.fd, data if isinstance(data, bytes) else data.encode('utf-8'))
        return self.drain(wait)

    def resize(self, rows, cols):
        fcntl.ioctl(self.fd, termios.TIOCSWINSZ, struct.pack('HHHH', rows, cols, 0, 0))
        os.kill(self.pid, signal.SIGWINCH)
        self.t = Term(rows, cols)                 # the program draws the whole new frame (a clear, then every cell)
        return self.drain(0.5)

    def wait(self, t=3.0):
        end = time.time() + t
        while time.time() < end:
            p, st = os.waitpid(self.pid, os.WNOHANG)
            if p:
                self.drain(0.2)
                self.status = os.waitstatus_to_exitcode(st)
                return self.status
            self.drain(0.05)
        return None

    def kill(self):
        try:
            os.kill(self.pid, signal.SIGKILL)
            os.waitpid(self.pid, 0)
        except OSError:
            pass


def find(t, text):
    for y in range(t.rows):
        i = t.row(y).find(text)
        if i >= 0:
            return y, i
    return None


# ---------------------------------------------------------------- the first screen
s = Session()
t = s.t
check('the alternate screen, autowrap off, mouse and paste reports are switched on', ('h', 1049) in t.modes and ('l', 7) in t.modes and ('h', 1000) in t.modes and ('h', 1006) in t.modes and ('h', 2004) in t.modes, t.modes)
check('the title is bold white on blue', t.text(1, 2, 10) == 'mktui demo' and t.g[1][2].fg == ('i', 15) and t.g[1][2].bg == ('i', 4) and t.g[1][2].fl & 1, t.g[1][2])
check('wide characters take two cells, the mark joins its letter, a block',
      t.g[3][8].t == '漢' and t.g[3][9].t == '' and t.g[3][10].t == '字' and t.g[3][20].t == 'e\u0301' and t.g[3][30].t == '█', (t.row(3), t.g[3][20], t.g[3][30]))
check('the size line', 'size 80x24  depth 2  resizes 0' in t.row(5), t.row(5))
check('the colour bar is 24 bit and runs from green to red', t.g[6][2].bg == ('rgb', 0, 255, 128) and t.g[6][65].bg == ('rgb', 255, 0, 128), (t.g[6][2].bg, t.g[6][65].bg))
check('the cursor is shown at 2,4', t.cursor is True and (t.cx, t.cy) == (2, 4), (t.cursor, t.cx, t.cy))
check('the status line is black on light grey', t.g[22][2].fg == ('i', 0) and t.g[22][2].bg == ('i', 7) and t.row(22).strip() == 'q or Esc ends', t.row(22))

# ---------------------------------------------------------------- keys and mouse
s.send('x')
check('a character', 'last: char x (U+0078)' in s.t.row(4), s.t.row(4))
s.send('\x1b[1;5A')
check('Ctrl-Up', 'last: key Ctrl+1' in s.t.row(4), s.t.row(4))
s.send('漢')
check('a wide character', 'last: char 漢 (U+6F22)' in s.t.row(4), s.t.row(4))
s.send('\x1b[<0;5;3M')
check('a mouse press (SGR) is the cell, 0 based', 'last: mouse action 1 button 1 at 4,2' in s.t.row(4), s.t.row(4))
s.send('\x1b[<64;5;3M')
check('the mouse wheel', 'last: mouse action 4' in s.t.row(4), s.t.row(4))
s.send('\x1b[200~pasted text\x1b[201~')
check('a paste is one event', 'last: paste of 11 bytes' in s.t.row(4), s.t.row(4))
s.send('\x1bx')
check('Alt-x', 'last: char Alt+x' in s.t.row(4), s.t.row(4))
s.send('\x1b')
check('a lone Esc ends the program (told from a sequence by the wait)', s.wait() == 0)
tail = s.raw[-200:]
check('the terminal is put back: cursor on, autowrap on, mouse off, main screen', all(m in tail for m in (b'?25h', b'?7h', b'?1000l', b'?1006l', b'?1049l')), tail)
s.kill()

# ---------------------------------------------------------------- sizes and a resize
for rows, cols in ((12, 40), (60, 200)):
    s = Session(rows=rows, cols=cols)
    check('%dx%d: drawn' % (cols, rows), 'size %dx%d' % (cols, rows) in s.t.row(5) and s.t.text(1, 2, 10) == 'mktui demo' and s.t.row(rows - 2).strip() == 'q or Esc ends', s.t.row(5))
    s.send('q'); s.wait(); s.kill()
s = Session(rows=6, cols=20)
check('20x6: too small is said, nothing past the screen', s.t.row(0).startswith('Terminal too small') and s.t.cursor is False, s.t.row(0))
s.send('q'); s.wait(); s.kill()

for args, label in (((), 'with the mouse on'), (('-nomouse',), 'with the mouse off')):
    s = Session(args=args)
    s.resize(30, 100)
    check('a resize is followed %s' % label, 'size 100x30  depth 2  resizes 1' in s.t.row(5) and s.t.row(28).strip() == 'q or Esc ends', s.t.row(5))
    s.resize(10, 50)
    check('... and again, smaller %s' % label, 'size 50x10  depth 2  resizes 2' in s.t.row(5) and s.t.row(8).strip() == 'q or Esc ends', s.t.row(5))
    s.send('q'); s.wait(); s.kill()

# ---------------------------------------------------------------- colour depths
s = Session(env={'COLORTERM': None, 'TERM': 'xterm'})
check('without COLORTERM and with TERM=xterm the colours are cut to 16', s.t.g[6][10].bg[0] == 'i' and s.t.g[6][10].bg[1] < 16 and 'depth 0' in s.t.row(5), (s.t.g[6][10].bg, s.t.row(5)))
s.send('q'); s.wait(); s.kill()
s = Session(env={'COLORTERM': None, 'TERM': 'xterm-256color'})
check('with TERM=xterm-256color the bar is 256 colour indexes', s.t.g[6][10].bg[0] == 'i' and s.t.g[6][10].bg[1] >= 16 and 'depth 1' in s.t.row(5), (s.t.g[6][10].bg, s.t.row(5)))
s.send('q'); s.wait(); s.kill()

# ---------------------------------------------------------------- the widgets in a real terminal
s = Session()
s.send('m')
t = s.t
y = find(t, 'Menu')
check('the menu opens over the base screen: framed, centred, the wide item two cells per character',
      y is not None and t.g[y[0]][y[1] - 3].t == '\u250c' and find(t, 'two 漢字') is not None and find(t, 'mktui demo') is not None, y)
mrow, mcol = find(t, 'one')
check('the first item is white on black (selected)', t.g[mrow][mcol].fg == ('i', 15) and t.g[mrow][mcol].bg == ('i', 0) and t.g[mrow + 1][mcol].bg == ('i', 7))
s.send('\x1b[B')
check('Down moves the selection', t.g[mrow][mcol].bg == ('i', 7) and t.g[mrow + 1][mcol].bg == ('i', 0))
s.send('\r')
check('Enter chooses: back on the base screen with the result', find(s.t, 'Menu') is None and 'last: menu: 1' in s.t.row(4), s.t.row(4))
s.send('m')
s.send('\x1b')
check('Esc closes the menu only: the program is still there', 'last: menu: -1' in s.t.row(4) and s.wait(0.3) is None, s.t.row(4))
s.send('i')
s.send('漢字a')
check('Input: the cursor is after two wide characters and a letter (5 cells in the field)', s.t.cursor is True and s.t.cx == s.t.g[s.t.cy][0:80].index(s.t.g[s.t.cy][s.t.cx]) and find(s.t, 'Type something') is not None, (s.t.cx, s.t.cy))
fy, fx = find(s.t, '漢字a')[0], find(s.t, '漢字a')[1]
check('Input: the typed text is in the field and the cursor is at its end', s.t.cy == fy and s.t.cx == fx + 5, (s.t.cx, s.t.cy, fx, fy))
s.send('\r')
check('Input: Enter gives the text to the program', 'last: input: 漢字a' in s.t.row(4), s.t.row(4))
s.send('a')
s.send('y')
check('Ask: y', 'last: ask: Y' in s.t.row(4), s.t.row(4))
s.send('m')
s.resize(30, 100)
my = find(s.t, 'Menu')
check('a resize with the menu open: the menu is drawn again, centred in the new size', my is not None and abs(my[1] - 3 - (100 - 14) // 2) <= 1 and 'size 100x30' in s.t.row(5), my)
s.resize(5, 20)
check('too small for the menu: the notice, then the menu is back after a resize', 'Terminal too small' in s.t.row(0) or 'Terminal too' in s.t.row(0), s.t.row(0))
s.resize(24, 80)
check('... back at 80x24 the menu is open again', find(s.t, 'Menu') is not None, s.t.row(10))
s.send('\x1b')
s.send('q'); s.wait(); s.kill()

s = Session(rows=24, cols=80)
s.send('c')
cy = find(s.t, 'Colour')
check('the colour picker opens with its 16 x 16 grid', cy is not None and s.t.g[2][24].bg == ('i', 0) and s.t.g[3][24].bg == ('i', 16) and s.t.g[2][24 + 2 * 15].bg == ('i', 15) and s.t.g[17][24].bg == ('i', 240), cy)
s.send('\x1b')
check('Esc leaves the picker', 'last: colour cancelled' in s.t.row(4), s.t.row(4))
s.send('q'); s.wait(); s.kill()

# ---------------------------------------------------------------- signals: the terminal is put back
for name, sig in (('SIGTERM', signal.SIGTERM), ('SIGHUP', signal.SIGHUP)):
    s = Session()
    os.kill(s.pid, sig)
    rc = s.wait()
    check('%s puts the terminal back and ends the program' % name, rc == 1 and all(m in s.raw[-200:] for m in (b'?1049l', b'?25h', b'?1000l')), (rc, s.raw[-80:]))
    s.kill()

# ---------------------------------------------------------------- refusals
s = Session(env={'LANG': 'C', 'LC_ALL': 'C'})
rc = s.wait()
check('a locale that is not UTF-8 is refused with 2 before the screen is touched', rc == 2 and b'?1049h' not in s.raw and b'not UTF-8' in s.raw, (rc, s.raw[:80]))
s.kill()
p = subprocess.run([os.path.join(build, 'tuidemo')], stdin=subprocess.DEVNULL, stdout=subprocess.PIPE, stderr=subprocess.PIPE, env={'LANG': 'C.UTF-8', 'PATH': os.environ['PATH']})
check('no terminal is refused with 2', p.returncode == 2 and b'not a terminal' in p.stdout, (p.returncode, p.stdout))

print('failures: %d' % fails)
sys.exit(1 if fails else 0)
