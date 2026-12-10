#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
"""examples/tuimini and examples/tuiapp (the samples of docs/GUIDE.md) through a pseudo terminal: the menus, the form, the settings file.
usage: tuiexamplestest.py <build dir> <work dir>"""
import fcntl, os, pty, select, shutil, struct, sys, termios, time
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from tuiterm import Term

build = os.path.abspath(sys.argv[1])
work = os.path.abspath(sys.argv[2])
fails = 0
ENTER, ESC, DOWN = '\r', '\x1b', '\x1b[B'


def check(name, ok, extra=''):
    global fails
    print(('ok   ' if ok else 'FAIL ') + 'examples: ' + name + ('' if ok else '  ' + str(extra)[:300]))
    if not ok:
        fails += 1


class Session:
    def __init__(self, prog, env=None, rows=24, cols=80):
        e = {'TERM': 'xterm-256color', 'LANG': 'C.UTF-8', 'LC_ALL': 'C.UTF-8', 'COLORTERM': 'truecolor', 'PATH': os.environ['PATH']}
        e.update(env or {})
        self.pid, self.fd = pty.fork()
        if self.pid == 0:
            os.environ.clear()
            os.environ.update(e)
            os.chdir(work)
            os.execv(os.path.join(build, prog), [prog])
        fcntl.ioctl(self.fd, termios.TIOCSWINSZ, struct.pack('HHHH', rows, cols, 0, 0))
        self.t = Term(rows, cols)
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
                self.t.feed(d)
        return self

    def send(self, data, wait=0.3):
        os.write(self.fd, data.encode('utf-8'))
        return self.drain(wait)

    def screen(self):
        return '\n'.join(self.t.row(y) for y in range(self.t.rows))

    def wait(self, t=3.0):
        end = time.time() + t
        while time.time() < end:
            p, st = os.waitpid(self.pid, os.WNOHANG)
            if p:
                self.status = os.waitstatus_to_exitcode(st)
                return self.status
            self.drain(0.05)
        return None


shutil.rmtree(work, ignore_errors=True)
os.makedirs(work)
open(os.path.join(work, 'notes.txt'), 'w').write('x\n')

# ---------------------------------------------------------------- tuimini
s = Session('tuimini')
check('mini: the menu', 'Say hello' in s.screen() and 'Change the name' in s.screen(), s.screen())
s.send(ENTER)
check('mini: Say hello', 'Hello, world!' in s.screen(), s.screen())
s.send(ENTER)
s.send(DOWN + ENTER)
s.send('Ann' + ENTER)
s.send(ESC)                               # Esc asks "Quit?"
check('mini: Esc asks', 'Quit?' in s.screen(), s.screen())
s.send('n')
s.send(ENTER)
check('mini: the new name', 'Hello, worldAnn!' in s.screen(), s.screen())     # Input starts from the old text, the typing is added to it
s.send(ENTER)
s.send(ESC)
s.send('y')
check('mini: ends with status 0 and the screen is given back', s.wait() == 0 and ('l', 1049) in s.t.modes, (s.status, s.t.modes))

# ---------------------------------------------------------------- tuiapp
conf = os.path.join(work, 'conf', 'tuiapp')
env = {'TUIAPP_CONFIG': conf}
s = Session('tuiapp', env)
sc = s.screen()
check('app: the title bar is white on blue and the main menu is there', 'tuiapp' in s.t.row(0) and s.t.g[0][1].bg == ('i', 4) and 'Settings' in sc and 'Choose a file' in sc, sc)
check('app: the hint line', 'Esc back' in s.t.row(23), s.t.row(23))
s.send(ENTER)
check('app: Greeting', 'Hello, world' in s.screen(), s.screen())
s.send(ENTER)
s.send(DOWN + ENTER)                      # Settings
check('app: the form shows the values', 'Name:     world' in s.screen() and 'Loud:     no' in s.screen(), s.screen())
s.send(ENTER)                             # Name
s.send('\x15' + 'Bob' + ENTER)            # Ctrl-U clears the line
check('app: the name changed', 'Name:     Bob' in s.screen(), s.screen())
s.send(DOWN + ENTER)                      # Loud
check('app: the question', 'Greet loudly?' in s.screen(), s.screen())
s.send('y')
check('app: Loud is yes', 'Loud:     yes' in s.screen(), s.screen())
s.send(DOWN + DOWN + ENTER)               # Done
check('app: the settings were saved', os.path.isfile(conf) and 'name=Bob' in open(conf).read() and 'loud=1' in open(conf).read(), open(conf).read() if os.path.isfile(conf) else 'no file')
s.send('\x1b[A' + ENTER)                 # the menu keeps its place: up to Greeting
check('app: a loud greeting', 'HELLO, BOB!' in s.screen(), s.screen())
s.send(ENTER)
s.send(DOWN + DOWN + ENTER)               # Choose a file (Greeting was Sel 0)
check('app: the file chooser lists notes.txt', 'notes.txt' in s.screen(), s.screen())
s.send(ESC)
s.send(DOWN + ENTER)                      # About (the menu keeps its place)
check('app: About shows the settings path', 'About tuiapp' in s.screen() and 'tuiapp' in s.screen(), s.screen())
s.send(ENTER)
s.send(ESC)
s.send('y')
check('app: ends with status 0', s.wait() == 0, s.status)

s = Session('tuiapp', env)
s.send(DOWN + ENTER)
check('app: the next run reads the settings', 'Name:     Bob' in s.screen() and 'Loud:     yes' in s.screen(), s.screen())
s.send(ESC)
s.send(ESC)
s.send('y')
check('app: ends again', s.wait() == 0, s.status)

print('failures: %d' % fails)
sys.exit(1 if fails else 0)
