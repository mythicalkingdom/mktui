#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
"""layercheck.py: mktui uses only itself, mkrtl and the Free Pascal run-time library (layering: mkrtl <- mktui <- programs),
and a unit uses only units of a lower layer (no cycles).  Every unit in src/ must be listed in LAYERS.
usage: layercheck.py      (MKRTL from the environment, else ../mkrtl)   exit 1 when a rule is broken"""
import glob, os, re, sys

here = os.path.dirname(os.path.abspath(__file__))
top = os.path.join(here, '..')
src = os.path.join(top, 'src')
rtl = os.environ.get('MKRTL') or os.path.join(top, '..', 'mkrtl')
rtl = os.path.join(rtl, 'src') if not rtl.endswith('src') else rtl

# layer of each mktui unit: 1 = TuiCell, TuiSgr ... 5 = TuiForm ... (see HANDOFF / PLAN.md); add a unit here when it is created
LAYERS = {
    'tuiver': 1,
    'tuimemo': 1,
    'tuicell': 1,
    'tuisgr': 2,
    'tuikeys': 2,
    'tuiterm': 3,
    'tuikeymap': 3,
    'tuiscreen': 4,
    'tuitheme': 5,
    'tuiedit': 6,
    'tuiui': 7,
    'tuichars': 8,
    'tuifiles': 8,
    'tuiconf': 8,
    'tuiattr': 8,
    'tuiform': 9,
    'tuilist': 9,
    'tuimenubar': 10,
}
# units of the Free Pascal run-time library and packages that mktui may use
FPC = set('''system sysutils classes strutils math types dateutils objpas ctypes baseunix unix unixtype unixutil termio errors dos
windows winsock2 messages contnrs fgl character unicode charset lazutf8 syncobjs cthreads'''.split())

def strip(t):
    t = re.sub(r'\(\*.*?\*\)', ' ', t, flags=re.S)
    t = re.sub(r'\{.*?\}', ' ', t, flags=re.S)
    t = re.sub(r"'(?:[^'\n]|'')*'", "''", t)
    return re.sub(r'//[^\n]*', ' ', t)

def uses(t):
    out = []
    for m in re.finditer(r'\buses\b(.*?);', strip(t), re.S | re.I):
        out += [u.strip().lower() for u in m.group(1).split(',') if u.strip()]
    return out

mine = {os.path.splitext(os.path.basename(f))[0].lower() for f in glob.glob(os.path.join(src, '*.pas'))}
test_units = {os.path.splitext(os.path.basename(f))[0].lower() for f in glob.glob(os.path.join(top, 'tests', 'Tui*.pas'))} - {'tuitest'}   # helper units of the tests (the model terminal): programs may use them
base = {os.path.splitext(os.path.basename(f))[0].lower() for f in glob.glob(os.path.join(rtl, '*.pas'))}
if not base:
    print('layercheck: no mkrtl units in %s (set MKRTL)' % rtl); sys.exit(2)
bad = 0
def err(s):
    global bad; print(s); bad += 1

for f in sorted(glob.glob(os.path.join(src, '*.pas')) + glob.glob(os.path.join(top, 'examples', '*.pas')) + glob.glob(os.path.join(top, 'tests', '*.pas'))):
    name = os.path.splitext(os.path.basename(f))[0].lower()
    isunit = os.path.dirname(f) == src
    if isunit and name not in LAYERS:
        err('%s: unit not listed in LAYERS (tools/layercheck.py)' % os.path.basename(f))
    mylayer = LAYERS.get(name, 99)                   # programs (examples, tests) may use every layer
    for u in uses(open(f, encoding='utf-8', errors='replace').read()):
        if u in mine:
            if isunit and LAYERS.get(u, 99) >= mylayer:
                err('%s: uses %s of the same or a higher layer' % (os.path.basename(f), u))
        elif u in base or u in FPC or (u in test_units and not isunit):
            pass
        else:
            err('%s: uses %s, which is neither mktui, mkrtl nor an allowed run-time unit' % (os.path.basename(f), u))
print('layercheck: %d problem(s)' % bad)
sys.exit(1 if bad else 0)
