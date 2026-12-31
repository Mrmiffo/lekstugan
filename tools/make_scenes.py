# /// script
# requires-python = ">=3.11"
# dependencies = ["svgelements", "shapely>=2", "pillow>=10", "numpy>=2", "scipy>=1.13"]
# ///
"""Draws the pictures for the colouring game and the puzzles. Run: uv run tools/make_scenes.py [name ... or figures]

Each scene is written once, as flat shapes in 360 x 250 units, and becomes:
  games/coloring/art/<name>_lines.png   only the outlines
  games/coloring/art/<name>_areas.png   red: which area a pixel belongs to, green: how far it is to the edge of it
  games/coloring/stencil_data.gd        the colours, and where the numbers are
  games/puzzle/art/<name>.svg           the finished picture, in colour
and a small version of the first and the last, to choose from.
FIGURES are things lifted out of the scenes, without a background, for the words: games/words/art/<name>.svg
Shapes made with P, flat, E, R and C are areas to colour. T is only seen in the finished picture, L and ink only as ink.
All characters are our own.
"""
import math
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter
from scipy import ndimage
from shapely.geometry import LineString, Point, Polygon
from shapely.ops import unary_union
from svgelements import Matrix, Path as SvgPath

sys.path.insert(0, str(Path(__file__).parent))
from make_art import INK, ROOT, outline_of, shade, star, to_path

W, H, K = 360, 250, 4
LINE = 2.8
SMOOTH = 3  # drawn this much larger, then shrunk
COLORS = {
    'red': '#ef4b5f', 'orange': '#ff9a2e', 'yellow': '#ffd23f', 'green': '#6cc551', 'forest': '#2f9166',
    'sky': '#a6e0ff', 'blue': '#4a8df0', 'night': '#4b58ab', 'purple': '#a678ee', 'pink': '#ff8fc0', 'rose': '#ffd0e2',
    'brown': '#a9714b', 'dark': '#7a4f3a', 'skin': '#ffd9b3', 'tan': '#e9b87f', 'grey': '#bcc4d6', 'white': '#ffffff',
}


# --- Building blocks: lists of (kind, path, colour, line width) ---

def P(d, c): return [('area', d, c, LINE)]
def flat(d, c): return [('flat', d, c, LINE)]  # an area without shine: skies and hills
def T(d, c): return [('tint', d, c, 0)]
def L(d, w=LINE): return [('line', d, INK, w)]
def ink(d): return [('ink', d, INK, 0)]
def glint(d): return [('glint', d, '#ffffff', 0)]
def oval(x, y, rx, ry): return f'M{x - rx} {y} A{rx} {ry} 0 0 1 {x + rx} {y} A{rx} {ry} 0 0 1 {x - rx} {y}Z'
def E(x, y, rx, ry, c): return P(oval(x, y, rx, ry), c)


def box(x, y, w, h, q):
    q = min(q, w / 2, h / 2)
    return (f'M{x + q} {y} L{x + w - q} {y} Q{x + w} {y} {x + w} {y + q} L{x + w} {y + h - q} Q{x + w} {y + h} {x + w - q} {y + h} '
            f'L{x + q} {y + h} Q{x} {y + h} {x} {y + h - q} L{x} {y + q} Q{x} {y} {x + q} {y}Z')


def R(x, y, w, h, q, c): return P(box(x, y, w, h, q), c)


def samples(d):
    """Every piece of a path as points."""
    out = []
    for sub in SvgPath(d).as_subpaths():
        pts = []
        for seg in SvgPath(sub):
            if type(seg).__name__ in ('Move', 'Line', 'Close'):
                if seg.end is not None:
                    pts.append((seg.end.x, seg.end.y))
            else:
                pts += [(q.x, q.y) for q in (seg.point(i / 24) for i in range(1, 25))]
        if len(pts) > 1:
            out.append(pts)
    return out


def C(d, w, c):
    """A thick line as an area: arms, legs, tails and stems."""
    return P(to_path(unary_union([LineString(pts).buffer(w / 2) for pts in samples(d)])), c)


def blob(circles, c):
    return P(to_path(unary_union([Point(x, y).buffer(q, 24) for x, y, q in circles])), c)


def put(parts, x, y, s=1.0, turn=0.0, flip=False):
    by = Matrix(f'translate({x},{y}) rotate({turn}) scale({-s if flip else s},{s})')
    return [(kind, (SvgPath(d) * by).d(), c, w) for kind, d, c, w in parts]


# --- Things that are in several scenes ---

def bg(c): return flat(f'M-6 -6 L{W + 6} -6 L{W + 6} {H + 6} L-6 {H + 6}Z', c)


def ground(c, y=190, up=12):
    return flat(f'M-6 {y} Q{W * .22} {y - up * 1.6} {W * .5} {y - up * .3} Q{W * .78} {y + up} {W + 6} {y - up} L{W + 6} {H + 6} L-6 {H + 6}Z', c)


def cloud(x, y, s=1.0, c='white'):
    return blob([(x + a * s, y + b * s, q * s) for a, b, q in ((-24, 4, 11), (-8, -5, 15), (12, -3, 13), (27, 5, 10), (2, 6, 11))], c)


def stars(places, c='yellow', fat=.5):
    return [part for x, y, q in places for part in P(star(x, y, q, q * fat), c)]


def bits(places, c, q=1.6):
    """Small dots that are only in the finished picture."""
    return T(' '.join(oval(x, y, q, q) for x, y in places), c)


def sprinkle(seed, n, x0, y0, x1, y1):
    rng = np.random.default_rng(seed)
    return [(round(float(a), 1), round(float(b), 1)) for a, b in rng.uniform((x0, y0), (x1, y1), (n, 2))]


def sun(x, y, q):
    """The rays are wide enough to be coloured without touching the round part."""
    return P(star(x, y, q * 1.75, q * 1.2, 8), 'orange') + E(x, y, q * .85, q * .85, 'yellow') + face(x, y - q * .1, q / 28)


def face(x, y, s=1.0, mood='smile', wide=13, cheeks='#ff8fa3'):
    out = [('tint', oval(x + k * (wide + 8) * s, y + 9 * s, 5.5 * s, 3.6 * s), cheeks, 0) for k in (-1, 1)]
    for k in (-1, 1):
        ex = x + k * wide * s
        if mood == 'happy':
            out += L(f'M{ex - 5 * s} {y + 2 * s} Q{ex} {y - 7 * s} {ex + 5 * s} {y + 2 * s}', max(3.4 * s, 1.6))
        else:
            out += ink(oval(ex, y, 4.6 * s, 6.2 * s)) + glint(oval(ex + 1.5 * s, y - 2.3 * s, 1.8 * s, 2.1 * s))
    if mood == 'sing':
        return out + ink(oval(x, y + 13 * s, 4.6 * s, 5.4 * s))
    return out + L(f'M{x - 6 * s} {y + 9 * s} Q{x} {y + 16 * s} {x + 6 * s} {y + 9 * s}', max(3.2 * s, 1.5))


def fir(x, y, s=1.0, c='forest', trunk='brown'):
    return put(R(-5, -8, 10, 14, 1, trunk) + P('M0 -84 Q10 -66 22 -56 L13 -56 Q22 -40 32 -32 L20 -32 Q28 -16 40 -6 Q0 4 -40 -6 Q-28 -16 -20 -32 L-32 -32 Q-22 -40 -13 -56 L-22 -56 Q-10 -66 0 -84Z', c), x, y, s)


def flower(x, y, s=1.0, petals='pink', middle='yellow', n=6, stem=None):
    out = C(f'M0 12 Q3 30 0 {12 + stem}', 5, 'green') if stem else []
    out += blob([(12 * math.cos(math.tau * i / n), 12 * math.sin(math.tau * i / n), 8.6 if n < 7 else 7) for i in range(n)], petals) + E(0, 0, 8.4, 8.4, middle)
    return put(out, x, y, s)


def note(x, y, s, c):
    return put(P('M-4 14 L-4 -20 L22 -26 L22 8 A8 6.5 0 1 1 15 1 L15 -14 L3 -11 L3 14 A8 6.5 0 1 1 -4 8Z', c), x, y, s)


def girl(hair, top, style, skin='skin', skirt=None, boots='white', mood='smile', left='down', right='down', clip=None):
    """The middle of her head is 0, 0 and her feet are at 104."""
    skirt = skirt or top
    out = []
    if style == 'long':
        out += P('M0 -35 Q36 -36 35 4 Q36 38 44 60 Q22 70 0 58 Q-22 70 -44 60 Q-36 38 -35 4 Q-36 -36 0 -35Z', hair)
    elif style == 'bob':
        out += P('M0 -35 Q38 -36 37 6 Q38 26 30 32 Q0 38 -30 32 Q-38 26 -37 6 Q-38 -36 0 -35Z', hair)
    elif style == 'curly':
        out += blob([(0, -20, 24), (-23, -14, 17), (23, -14, 17), (-32, 4, 14), (32, 4, 14), (-28, 21, 12), (28, 21, 12)], hair)
    elif style == 'pony':
        out += P('M18 -30 Q46 -52 62 -22 Q74 8 58 40 Q56 14 44 0 Q30 -10 18 -18Z', hair) + E(0, -3, 34, 32, hair)
    for k, pose in ((-1, left), (1, right)):
        arm = {'down': f'M{k * 11} 38 Q{k * 24} 48 {k * 27} 64', 'up': f'M{k * 11} 38 Q{k * 32} 40 {k * 43} 14',
               'mic': f'M{k * 11} 38 Q{k * 30} 54 {k * 21} 26', 'hip': f'M{k * 11} 38 L{k * 34} 50 L{k * 18} 60', 'front': f'M{k * 11} 40 Q{k * 26} 58 {k * 8} 62'}[pose]
        out += C(arm, 9.5, skin)
    out += C('M-9 64 L-10 90', 10, skin) + C('M9 64 L10 90', 10, skin)
    for k in (-1, 1):
        out += P(f'M{k * 4} 84 L{k * 17} 84 L{k * 17} 95 Q{k * 26} 98 {k * 25} 105 L{k * 4} 105Z', boots)
    out += P('M-15 52 L15 52 Q22 62 32 74 Q0 84 -32 74 Q-22 62 -15 52Z', skirt)
    out += P('M-13 29 Q0 34 13 29 Q18 42 15 55 Q0 59 -15 55 Q-18 42 -13 29Z', top)
    out += E(0, 0, 28, 27, skin) + face(0, 4, .95, mood)
    out += P({'long': 'M-31 4 Q-36 -31 0 -32 Q36 -31 31 4 Q24 -10 14 -15 Q-8 -8 -24 -10 Q-29 -6 -31 4Z',
              'bob': 'M-31 6 Q-36 -31 0 -32 Q36 -31 31 6 Q28 -8 25 -10 Q0 -6 -25 -10 Q-28 -8 -31 6Z',
              'curly': 'M-29 1 Q-38 -14 -24 -22 Q-20 -34 -6 -29 Q6 -38 16 -28 Q32 -26 29 1 Q22 -14 10 -11 Q0 -8 -8 -13 Q-22 -14 -29 1Z',
              'pony': 'M-31 4 Q-36 -31 0 -32 Q36 -31 31 4 Q28 -10 22 -14 Q2 -12 -10 -20 Q-18 -8 -28 -6Z'}[style], hair)
    if clip:
        out += P(star(20, -24, 11, 5.4), clip)
    return out


def mic(x, y, turn=0, c='grey', grip='purple'):
    return put(R(-3.6, 4, 7.2, 22, 3, grip) + E(0, 0, 8, 8.5, c), x, y, 1, turn)


def pup(fur, ears, muzzle='white', vest=None, mood='smile', long_ears=True, tail=True):
    """A sitting puppy from the front. The middle of its head is 0, 0 and it sits on 84."""
    out = C('M22 74 Q44 72 42 52', 9, fur) if tail else []
    out += P('M-20 22 Q-32 52 -28 82 L28 82 Q32 52 20 22Z', vest or fur)
    out += E(-17, 80, 13, 8, fur) + E(17, 80, 13, 8, fur)
    out += E(0, 0, 35, 30, fur) if long_ears else P('M-34 2 Q-36 -28 0 -29 Q36 -28 34 2 Q32 30 0 30 Q-32 30 -34 2Z', fur)
    for k in (-1, 1):
        out += P(f'M{k * 24} -24 Q{k * 50} -24 {k * 46} 14 Q{k * 40} 32 {k * 31} 18 Q{k * 28} -4 {k * 24} -24Z' if long_ears
                 else f'M{k * 12} -26 Q{k * 26} -54 {k * 38} -42 Q{k * 40} -20 {k * 33} -8Z', ears)
    out += E(0, 13, 17, 13, muzzle)
    out += [part for k in (-1, 1) for part in ink(oval(k * 14, -5, 4.6, 6)) + glint(oval(k * 14 + 1.5, -7.3, 1.8, 2.1))]
    out += ink('M-7 5 Q0 2 7 5 Q6 12 0 13 Q-6 12 -7 5Z') + L('M0 12 L0 17 M-7 17 Q-3 22 0 17 Q3 22 7 17', 2)
    return out


def cat(fur, inner, mood='smile', body=None):
    """Only the head, unless it's told what it wears."""
    out = []
    if body:
        out += C('M20 74 Q46 78 46 50 Q46 40 54 36', 8, fur) + P('M-17 22 Q-28 50 -25 80 L25 80 Q28 50 17 22Z', body)
    for k in (-1, 1):
        out += P(f'M{k * 6} -24 L{k * 31} -45 Q{k * 38} -20 {k * 31} -4Z', fur) + P(f'M{k * 14} -26 L{k * 27} -35 Q{k * 31} -22 {k * 28} -14Z', inner)
    out += E(0, 0, 35, 29, fur) + face(0, -2, 1.05, mood, 14)
    return out + ink('M-3.6 4 L3.6 4 L0 8Z') + L('M-24 6 L-38 3 M-24 11 L-37 13 M24 6 L38 3 M24 11 L37 13', 1.8)


def wheel(x, y, q): return E(x, y, q, q, 'grey') + E(x, y, q * .5, q * .5, 'yellow')


def gift(x, y, w, h, c, band):
    return (R(x, y, w, h, 3, c) + R(x + w / 2 - 5, y, 10, h, 0, band) + P(f'M{x + w / 2} {y} Q{x + w / 2 - 26} {y - 4} {x + w / 2 - 17} {y - 17} Q{x + w / 2 - 6} {y - 20} {x + w / 2} {y}Z', band)
            + P(f'M{x + w / 2} {y} Q{x + w / 2 + 26} {y - 4} {x + w / 2 + 17} {y - 17} Q{x + w / 2 + 6} {y - 20} {x + w / 2} {y}Z', band))


# --- The scenes ---

def popstar():
    return [*bg('night'), *bits(sprinkle(1, 40, 0, 0, 360, 130), '#8f9be0'),
            *P('M60 -6 L112 -6 L176 214 L36 214Z', 'purple'), *P('M248 -6 L300 -6 L324 214 L184 214Z', 'purple'),
            *stars([(34, 50, 20), (326, 54, 20), (182, 28, 15), (28, 146, 13), (334, 142, 13)]),
            *E(180, 224, 160, 34, 'blue'), *T(oval(180, 218, 104, 15), '#7fb2ff'),
            *note(88, 104, 1.0, 'pink'), *note(284, 116, 1.0, 'pink'),
            *put(girl('pink', 'yellow', 'pony', skirt='red', mood='sing', left='up', right='mic', clip='white'), 178, 100, 1.2),
            *mic(200, 122, 24, grip='red')]


def trio():
    beams = [part for i in range(5) for part in flat(f'M180 300 L{-70 + i * 110} -10 L{-10 + i * 110} -10Z', 'purple')]
    return [*bg('night'), *beams, *bits(sprinkle(4, 40, 0, 0, 360, 150), '#c9b3ff'),
            *stars([(28, 40, 15), (122, 34, 14), (238, 34, 14), (332, 40, 15)]), *flat('M-6 210 Q180 188 366 210 L366 256 L-6 256Z', 'pink'),
            *put(girl('orange', 'sky', 'curly', skin='tan', skirt='yellow', left='up', right='mic', mood='sing'), 74, 118, 1.05), *mic(94, 136, 24, grip='red'),
            *put(girl('blue', 'red', 'bob', skirt='white', left='mic', right='up', clip='yellow'), 180, 106, 1.14), *mic(158, 127, -24, grip='purple'),
            *put(girl('red', 'yellow', 'pony', skirt='sky', left='hip', right='mic', mood='happy'), 284, 118, 1.05), *mic(304, 136, 24, grip='purple')]


def popcat():
    amp = R(-30, -40, 60, 80, 8, 'night') + E(0, 12, 22, 22, 'grey') + E(0, 12, 9, 9, 'yellow') + E(-13, -26, 7, 7, 'red') + E(13, -26, 7, 7, 'red')
    guitar = (R(-6, -88, 12, 66, 2, 'brown') + P('M-10 -106 Q0 -114 12 -106 L9 -86 L-9 -86Z', 'yellow')
              + P('M0 -26 Q14 -44 34 -40 Q22 -22 26 -8 Q40 12 24 30 Q0 42 -24 30 Q-40 12 -26 -8 Q-22 -22 -34 -40 Q-14 -44 0 -26Z', 'red')
              + E(0, 6, 10, 10, 'white') + R(-13, 21, 26, 7, 2, 'yellow') + L('M-2 -86 L-2 22 M2 -86 L2 22', 1.2))
    return [*bg('purple'), *bits(sprinkle(3, 50, 0, 0, 360, 170), '#c5a3ff', 2),
            *stars([(120, 34, 16), (240, 30, 16), (180, 20, 10)]), *flat('M-6 196 L366 196 L366 256 L-6 256Z', 'pink'), *T('M-6 214 L366 214 L366 218 L-6 218Z M-6 234 L366 234 L366 238 L-6 238Z', '#ff72ad'),
            *put(amp, 46, 160, 1.15), *put(amp, 314, 160, 1.15), *note(54, 70, 1.0, 'yellow'), *note(296, 68, 1.0, 'yellow'),
            *put(cat('orange', 'rose', 'happy', 'sky'), 180, 96, 1.42), *put(guitar, 186, 178, .98, 58),
            *C('M154 134 Q132 160 160 178', 13, 'orange'), *C('M206 134 Q240 140 236 154', 13, 'orange')]


def firedog():
    helmet = P('M-36 -14 Q-32 -46 0 -48 Q32 -46 36 -14 Q46 -12 44 -4 Q0 -20 -44 -4 Q-46 -12 -36 -14Z', 'yellow') + P(star(0, -30, 9, 4.6), 'white')
    ladder = P('M-86 -7 L86 -7 L86 7 L-86 7Z', 'grey') + L(' '.join(f'M{x} -7 L{x} 7' for x in range(-70, 80, 20)), 2.2)
    return [*bg('sky'), *sun(38, 40, 17), *cloud(110, 34, .95), *cloud(312, 34, 1.0),
            *flat('M-6 150 Q60 118 130 146 Q230 176 366 130 L366 214 L-6 214Z', 'green'), *flower(24, 172, .8, 'pink'), *flower(338, 158, .8, 'white'),
            *flat('M-6 206 L366 206 L366 256 L-6 256Z', 'grey'), *T('M20 230 h44 v5 h-44Z M110 230 h44 v5 h-44Z M200 230 h44 v5 h-44Z M290 230 h44 v5 h-44Z', '#ffffff'),
            *put(ladder, 130, 98, 1, -9), *R(40, 116, 180, 88, 10, 'red'), *P('M212 68 Q214 62 222 62 L276 62 Q290 62 296 78 L310 126 Q324 128 324 142 L324 204 L212 204Z', 'red'),
            *P('M226 76 L272 76 Q280 76 284 88 L296 134 L226 134Z', 'white'), *R(58, 134, 62, 34, 5, 'grey'), *L('M58 145 L120 145 M58 156 L120 156', 2.2),
            *E(162, 152, 22, 22, 'yellow'), *E(162, 152, 11, 11, 'grey'), *R(238, 50, 26, 13, 5, 'blue'),
            *put(pup('brown', 'dark', 'tan', 'yellow', tail=False)[1:] + helmet, 255, 106, .78),
            *P('M212 134 L300 134 Q324 136 324 146 L324 204 L212 204Z', 'red'), *R(304, 152, 20, 16, 5, 'yellow'), *R(226, 146, 26, 9, 4, 'white'),
            *wheel(88, 204, 23), *wheel(262, 204, 23)]


def helicat():
    head = cat('grey', 'rose') + P('M-37 -4 Q-38 -36 0 -37 Q38 -36 37 -4 Q20 -16 0 -16 Q-20 -16 -37 -4Z', 'red') + P(star(0, -26, 8, 4), 'yellow')
    return [*bg('sky'), *sun(316, 40, 18), *cloud(46, 44, 1.0), *cloud(60, 128, .8), *cloud(322, 128, .8),
            *flat('M-6 214 L44 150 L84 194 L132 142 L190 206 L190 256 L-6 256Z', 'purple'), *P('M44 150 L27 172 L38 178 L46 172 L56 178 L61 169Z', 'white'), *P('M132 142 L112 164 L124 172 L133 165 L144 172 L153 165Z', 'white'),
            *ground('green', 214, 9), *fir(276, 224, .62), *fir(318, 230, .74), *fir(236, 232, .56),
            *P('M206 96 L298 88 L300 104 L212 128Z', 'yellow'), *P('M288 60 Q304 58 308 72 L306 118 Q296 126 288 116 L294 92Z', 'red'),
            *R(166, 36, 9, 26, 2, 'grey'), *P('M76 32 Q170 20 264 32 Q268 38 264 42 Q170 48 76 42 Q72 38 76 32Z', 'blue'),
            *C('M136 166 L132 186 M196 166 L200 186', 5, 'grey'), *C('M104 188 L226 188 Q236 188 238 180', 7, 'grey'),
            *P('M92 112 Q96 58 168 56 Q232 58 234 110 Q234 168 168 168 Q94 166 92 112Z', 'yellow'),
            *P('M104 110 Q108 68 160 68 L160 128 L106 128 Q103 120 104 110Z', 'white'), *R(172, 74, 40, 40, 9, 'white'),
            *P('M94 134 Q160 144 233 128 Q226 168 168 168 Q104 167 94 134Z', 'red'), *P('M186 138 l7 0 l0 7 l7 0 l0 7 l-7 0 l0 7 l-7 0 l0 -7 l-7 0 l0 -7 l7 0Z', 'white'),
            *put(head, 134, 102, .72)]


def vetpup():
    cap = P('M-26 -22 Q-28 -46 0 -46 Q28 -46 26 -22 Q0 -32 -26 -22Z', 'white') + P('M0 -28 C-12 -34 -8 -43 -2 -42 Q0 -41 0 -39 Q0 -41 2 -42 C8 -43 12 -34 0 -28Z', 'red')
    return [*bg('sky'), *cloud(56, 36, 1.0), *cloud(300, 38, 1.05), *flat('M-6 164 Q100 142 200 160 Q300 174 366 150 L366 256 L-6 256Z', 'green'),
            *flat('M-6 214 Q180 200 366 214 L366 256 L-6 256Z', 'grey'),
            *fir(338, 172, .8), *R(24, 74, 142, 128, 12, 'white'), *P('M160 100 L200 100 Q212 100 218 114 L230 146 Q240 148 240 160 L240 202 L160 202Z', 'white'),
            *P('M172 112 L198 112 Q204 112 207 120 L217 146 L172 146Z', 'blue'), *R(84, 60, 30, 15, 6, 'blue'), *P('M24 160 L240 160 L240 178 L24 178Z', 'red'),
            *P('M94 150 C52 128 58 96 78 94 Q90 94 94 106 Q98 94 110 94 C130 96 136 128 94 150Z', 'red'), *P('M90 106 l9 0 l0 9 l9 0 l0 9 l-9 0 l0 9 l-9 0 l0 -9 l-9 0 l0 -9 l9 0Z', 'white'),
            *wheel(66, 202, 21), *wheel(194, 202, 21), *R(226, 164, 14, 10, 4, 'yellow'),
            *put(pup('tan', 'brown', 'white', 'sky') + cap, 288, 142, 1.12), *C('M274 172 Q276 194 290 194 Q304 194 304 172', 4.5, 'purple'), *E(290, 198, 7.5, 7.5, 'yellow'),
            *flower(346, 226, .75, 'pink')]


def snow(seed, n=60, low=200): return bits(sprinkle(seed, n, 4, 4, 356, low), '#ffffff', 1.9)


def tomte():
    lantern = L('M-9 -14 Q0 -32 9 -14', 2.6) + P('M-13 -14 L13 -14 L10 -5 L-10 -5Z', 'red') + R(-11, -5, 22, 26, 3, 'yellow') + R(-14, 20, 28, 7, 2, 'red') + P('M0 -1 Q8 8 0 16 Q-8 8 0 -1Z', 'orange')
    return [*bg('night'), *snow(5), *stars([(44, 36, 14), (130, 26, 11), (312, 92, 11)]), *E(306, 42, 24, 24, 'yellow'), *T(oval(300, 36, 5, 4) + oval(314, 48, 4, 3), '#f2b92a'),
            *fir(48, 200, 1.35), *fir(318, 200, 1.2), *ground('white', 200, 9),
            *P('M130 214 Q124 150 146 128 L214 128 Q236 150 230 214 Q180 226 130 214Z', 'red'), *E(152, 218, 23, 11, 'dark'), *E(208, 218, 23, 11, 'dark'),
            *C('M144 150 Q118 166 112 182', 17, 'red'), *E(110, 186, 10, 10, 'green'), *C('M216 150 Q242 158 250 166', 17, 'red'), *E(254, 170, 10, 10, 'green'),
            *put(lantern, 256, 196, 1.0),
            *E(180, 104, 34, 28, 'skin'), *P('M144 110 Q150 122 160 119 Q170 108 180 116 Q190 108 200 119 Q210 122 216 110 Q228 160 180 202 Q132 160 144 110Z', 'white'), *L('M168 142 Q164 160 172 176 M192 142 Q196 160 188 176', 2),
            *ink(oval(166, 98, 4, 5.4)), *ink(oval(194, 98, 4, 5.4)), *glint(oval(167.4, 96, 1.5, 1.8)), *glint(oval(195.4, 96, 1.5, 1.8)), *E(180, 107, 10, 8.4, 'pink'),
            *P('M140 92 Q148 40 206 14 Q222 10 226 24 Q206 36 220 92 Q180 76 140 92Z', 'red'), *P('M138 86 Q180 68 222 86 Q228 96 220 101 Q180 84 140 101 Q132 96 138 86Z', 'white'), *E(226, 26, 11, 11, 'white')]


def gran():
    balls = [(158, 92, 'red'), (204, 98, 'blue'), (180, 122, 'yellow'), (142, 146, 'purple'), (218, 150, 'red'), (182, 164, 'blue')]
    return [*bg('rose'), *T(' '.join(f'M{x} 0 h8 v196 h-8Z' for x in range(10, 360, 30)), '#ffc2d9'), *flat('M-6 196 L366 196 L366 256 L-6 256Z', 'brown'), *E(180, 222, 148, 24, 'red'),
            *R(24, 34, 86, 104, 5, 'white'), *R(33, 43, 32, 40, 2, 'night'), *R(69, 43, 32, 40, 2, 'night'), *R(33, 88, 32, 41, 2, 'night'), *R(69, 88, 32, 41, 2, 'night'), *bits([(42, 54), (56, 72), (80, 50), (92, 66), (44, 100), (58, 118), (84, 98), (94, 116)], '#ffffff', 2),
            *P('M286 62 L330 62 L330 98 Q334 104 346 106 Q354 112 346 122 L306 122 Q290 118 286 104Z', 'red'), *R(281, 52, 54, 17, 7, 'white'), *L('M308 52 Q308 40 316 36', 2.4),
            *R(168, 194, 24, 24, 3, 'dark'),
            *P('M180 26 Q194 52 216 68 L202 68 Q216 94 238 108 L222 108 Q236 134 262 148 L240 150 Q252 174 276 188 Q180 212 84 188 Q108 174 120 150 L98 148 Q124 134 138 108 L122 108 Q144 94 158 68 L144 68 Q166 52 180 26Z', 'forest'),
            *L('M152 78 Q180 92 208 76 M130 124 Q180 146 230 122 M108 172 Q180 196 252 170', 2.2),
            *[q for x, y, c in balls for q in E(x, y, 11, 11, c)], *E(112, 180, 10, 10, 'yellow'), *E(246, 182, 10, 10, 'purple'), *P(star(180, 24, 21, 10), 'yellow'),
            *gift(56, 200, 48, 34, 'blue', 'yellow'), *gift(114, 210, 38, 28, 'yellow', 'red'), *gift(218, 206, 44, 32, 'purple', 'rose'), *gift(276, 198, 48, 36, 'forest', 'red')]


def pepparkakshus():
    def cane(x, y, s, flip): return put(C('M0 60 L0 8 Q0 -10 15 -10 Q29 -10 29 6', 12, 'white') + [('tint', 'M-6 44 L6 34 L6 44 L-6 54Z M-6 22 L6 12 L6 22 L-6 32Z M4 -14 L12 -15 L8 -4 L2 0Z', '#ef4b5f', 0)] + L('M-6 48 L6 38 M-6 34 L6 24 M-6 20 L6 10', 2), x, y, s, 0, flip)
    man = P('M0 -40 A17 17 0 0 1 13 -12 L32 -12 Q42 -4 32 5 L14 6 L24 32 Q22 46 8 40 L0 24 L-8 40 Q-22 46 -24 32 L-14 6 L-32 5 Q-42 -4 -32 -12 L-13 -12 A17 17 0 0 1 0 -40Z', 'orange') + face(0, -25, .6) + E(0, -2, 3.6, 3.6, 'red') + E(0, 10, 3.6, 3.6, 'red')
    return [*bg('night'), *snow(7), *stars([(40, 40, 13), (318, 34, 14), (92, 22, 9)]), *fir(42, 196, 1.15), *fir(330, 196, 1.15), *ground('white', 196, 8),
            *R(222, 46, 24, 46, 3, 'orange'), *P('M216 40 Q234 32 252 40 Q256 50 246 52 L222 52 Q212 50 216 40Z', 'white'),
            *P('M104 106 L256 106 L256 212 L104 212Z', 'orange'),
            *P('M180 28 L282 112 Q276 130 262 124 Q254 134 244 124 Q236 134 226 124 Q216 134 206 124 Q196 134 186 124 Q176 134 166 124 Q156 134 146 124 Q136 134 126 124 Q116 134 106 124 Q86 130 78 112Z', 'white'),
            *P('M180 42 L254 104 L106 104Z', 'brown'), *E(180, 80, 12, 12, 'yellow'), *E(150, 92, 6.5, 6.5, 'red'), *E(210, 92, 6.5, 6.5, 'green'), 
            *P('M160 212 L160 168 Q160 148 180 148 Q200 148 200 168 L200 212Z', 'brown'), *P('M180 182 C168 174 170 164 176 164 Q180 164 180 168 Q180 164 184 164 C190 164 192 174 180 182Z', 'red'),
            *R(118, 144, 30, 32, 4, 'yellow'), *L('M133 144 L133 176 M118 160 L148 160', 2.2), *R(212, 144, 30, 32, 4, 'yellow'), *L('M227 144 L227 176 M212 160 L242 160', 2.2),
            *E(133, 194, 7.5, 7.5, 'green'), *E(227, 194, 7.5, 7.5, 'red'), *cane(92, 154, 1.05, True), *cane(268, 154, 1.05, False), *put(man, 318, 206, .92), *put(man, 40, 210, .82)]


def snowman():
    bird = P('M-18 2 Q-14 -16 4 -14 Q18 -12 18 4 Q14 18 -4 16 L-24 18Z', 'red') + P('M16 -4 L28 0 L17 5Z', 'orange') + ink(oval(9, -4, 2, 2.6)) + P('M-12 4 Q-2 -4 4 4 Q-2 14 -12 4Z', 'yellow')
    return [*bg('sky'), *snow(8, 70), *cloud(54, 34, 1.0), *cloud(300, 32, 1.1), *flat('M-6 158 Q80 118 170 150 Q270 178 366 132 L366 256 L-6 256Z', 'blue'), *fir(48, 186, 1.2), *fir(322, 190, 1.35), *fir(92, 178, .7), *ground('white', 196, 8),
            *C('M136 128 Q104 116 92 92 M100 104 L82 102', 5.5, 'brown'), *C('M224 128 Q254 116 266 94 M258 106 L276 106', 5.5, 'brown'),
            *E(180, 190, 58, 46, 'white'), *E(180, 128, 45, 38, 'white'), *E(180, 76, 34, 31, 'white'),
            *face(180, 72, 1.1, 'smile', 14), *P('M180 78 Q206 80 218 90 Q200 94 180 90 Q174 84 180 78Z', 'orange'),
            *P('M202 106 L226 160 L208 168 L188 112Z', 'red'), *P('M148 96 Q180 116 212 96 Q220 104 212 112 Q180 130 148 112 Q140 104 148 96Z', 'red'), *T('M206 122 l12 -5 l3 7 l-12 5Z M212 138 l12 -5 l3 7 l-12 5Z', '#ffd23f'),
            *E(180, 140, 5, 5, 'night'), *E(180, 174, 6, 6, 'night'), *E(180, 200, 6, 6, 'night'),
            *P('M152 48 L156 10 Q180 2 204 10 L208 48Z', 'night'), *P('M154 32 Q180 40 206 32 L208 46 Q180 54 152 46Z', 'red'), *P('M134 48 Q180 64 226 48 Q234 56 224 60 Q180 74 136 60 Q126 56 134 48Z', 'night'),
            *put(bird, 268, 84, 1.05, 0, True), *gift(24, 206, 46, 32, 'yellow', 'red'), *fir(330, 238, .5)]


def reindeer():
    def antler(k): return C(f'M{k * 16} -34 Q{k * 30} -58 {k * 54} -72 M{k * 28} -52 Q{k * 26} -70 {k * 32} -82 M{k * 42} -65 Q{k * 58} -56 {k * 66} -58', 8, 'brown')
    head = (antler(-1) + antler(1) + P('M-24 -20 Q-56 -30 -58 -12 Q-46 4 -26 -6Z', 'tan') + P('M24 -20 Q56 -30 58 -12 Q46 4 26 -6Z', 'tan')
            + P('M-28 -20 Q-26 -42 0 -42 Q26 -42 28 -20 Q30 8 24 24 Q0 42 -24 24 Q-30 8 -28 -20Z', 'tan') + E(0, 20, 25, 18, 'white') + face(0, -10, 1.0, 'smile', 13)[:-1] + E(0, 12, 11, 9.4, 'dark') + L('M-8 28 Q0 35 8 28', 2.6))
    lights = L('M94 66 Q138 98 180 78 Q222 98 266 66', 2.2)
    lamps = [q for x, y, c in ((112, 76, 'yellow'), (138, 87, 'blue'), (222, 87, 'yellow'), (248, 76, 'blue')) for q in P(f'M{x} {y} Q{x + 9} {y + 10} {x} {y + 17} Q{x - 9} {y + 10} {x} {y}Z', c)]
    return [*bg('night'), *snow(9), *E(60, 48, 28, 28, 'yellow'), *T(oval(52, 40, 6, 5) + oval(68, 56, 5, 4), '#f2b92a'), *stars([(180, 22, 11), (300, 34, 14), (340, 86, 10)]),
            *flat('M-6 180 Q70 140 160 170 Q260 196 366 150 L366 256 L-6 256Z', 'blue'), *fir(40, 206, 1.15), *fir(324, 206, 1.3), *ground('white', 210, 8),
            *P('M138 156 Q180 140 222 156 Q240 196 226 228 L134 228 Q120 196 138 156Z', 'tan'), *E(180, 200, 24, 27, 'white'), *P('M130 214 L156 214 L158 238 L126 238Z', 'dark'), *P('M204 214 L230 214 L234 238 L202 238Z', 'dark'),
            *put(head, 180, 114, 1.1), *P('M146 146 Q180 166 214 146 Q222 156 214 166 Q180 186 146 166 Q138 156 146 146Z', 'red'), *P('M152 164 L172 172 L164 212 L142 206Z', 'red'), *T('M146 186 l24 6 l-1.5 7 l-24 -6Z', '#ffd23f'), *lights, *lamps]


def lucia():
    def candle(x, y, h): return R(x - 4, y - h, 8, h, 2, 'white') + P(f'M{x} {y - h - 19} Q{x + 9} {y - h - 7} {x} {y - h} Q{x - 9} {y - h - 7} {x} {y - h - 19}Z', 'yellow')
    bun = P('M-12 -2 Q-20 -16 -6 -18 Q8 -18 6 -4 Q4 6 14 4 Q24 0 20 12 Q14 24 2 18 Q-2 14 -2 8 Q-4 0 -12 -2Z', 'orange') + ink(oval(-5, -9, 2.4, 2.4)) + ink(oval(11, 11, 2.4, 2.4))
    window = R(-36, -50, 72, 96, 5, 'brown') + R(-28, -42, 25, 38, 2, 'night') + R(3, -42, 25, 38, 2, 'night') + R(-28, 2, 25, 37, 2, 'night') + R(3, 2, 25, 37, 2, 'night')
    return [*bg('purple'), *T(' '.join(f'M{x} 0 h5 v200 h-5Z' for x in range(8, 360, 26)), '#b28bf2'), *flat('M-6 200 L366 200 L366 256 L-6 256Z', 'brown'), *put(window, 56, 88, 1.08), *put(window, 304, 88, 1.08),
            *P(star(56, 78, 20, 9.6), 'yellow'), *P(star(304, 78, 20, 9.6), 'yellow'),
            *P('M180 28 Q216 28 216 70 Q218 116 232 140 Q180 160 128 140 Q142 116 144 70 Q144 28 180 28Z', 'yellow'),
            *P('M158 106 Q180 114 202 106 Q232 168 242 236 Q180 252 118 236 Q128 168 158 106Z', 'white'), *P('M142 154 Q180 168 218 154 L222 168 Q180 182 138 168Z', 'red'), *P('M188 170 L206 168 L214 226 L196 230Z', 'red'),
            *C('M156 120 Q134 142 152 156', 13, 'white'), *C('M204 120 Q226 142 208 156', 13, 'white'),
            *P('M132 156 L228 156 Q226 170 212 170 L148 170 Q134 170 132 156Z', 'blue'), *put(bun, 158, 143, .8), *put(bun, 201, 143, .8), *E(148, 160, 6.5, 6.5, 'skin'), *E(212, 160, 6.5, 6.5, 'skin'),
            *E(180, 76, 29, 28, 'skin'), *face(180, 80, 1.0), *P('M149 80 Q144 46 180 45 Q216 46 211 80 Q204 64 180 62 Q156 64 149 80Z', 'yellow'),
            *candle(156, 52, 18), *candle(172, 48, 22), *candle(188, 48, 22), *candle(204, 52, 18), *P('M146 58 Q180 40 214 58 Q218 66 210 68 Q180 54 150 68 Q142 66 146 58Z', 'green'),
            *flower(40, 224, .8, 'red', n=5), *flower(320, 224, .8, 'red', n=5)]


def unicorn():
    bow = [part for q, c in ((168, 'red'), (150, 'orange'), (132, 'yellow'), (114, 'green'), (96, 'blue')) for part in E(212, 212, q, q, c)]
    return [*bg('sky'), *bow, *E(212, 212, 78, 78, 'sky'), *cloud(48, 38, 1.0), *cloud(326, 40, .8), *ground('green', 204, 9),
            *P('M250 134 Q296 116 304 154 Q312 190 292 206 Q290 178 274 166 Q258 164 248 156Z', 'pink'),
            *C('M152 168 L150 222', 17, 'white'), *C('M182 174 L184 226', 17, 'white'), *C('M226 172 L222 222', 17, 'white'), *C('M250 164 L254 224', 17, 'white'),
            *P('M118 96 Q150 120 176 124 Q236 112 260 136 Q270 178 238 190 Q190 200 156 188 Q132 174 126 126Z', 'white'),
            *P('M130 62 Q176 66 182 116 Q188 144 172 160 Q168 136 150 126 Q136 100 122 88Z', 'pink'),
            *P('M144 46 L160 26 L160 58Z', 'white'), *P('M106 50 L110 2 L132 46Z', 'yellow'), *L('M108 36 L124 30 M109 22 L117 18', 2),
            *P('M100 58 Q124 34 148 52 Q164 76 150 106 Q136 122 118 114 Q104 124 84 122 Q64 116 68 98 Q80 88 88 76Z', 'white'), *P('M68 98 Q82 92 96 102 Q100 114 92 122 Q64 122 68 98Z', 'rose'),
            *P('M112 48 Q128 24 150 44 Q158 58 148 72 Q136 58 122 62 Q112 60 112 48Z', 'purple'),
            *ink(oval(116, 80, 5, 7)), *glint(oval(117.6, 77, 2, 2.4)), *T(oval(124, 98, 7, 4.5), '#ff8fa3'), *ink(oval(78, 104, 1.8, 2.4)), *L('M86 114 Q94 116 98 110', 2.2),
            *stars([(214, 150, 12)], 'yellow'), *flower(32, 216, .9, 'red'), *flower(80, 230, .8, 'purple'), *flower(306, 226, .85, 'orange', 'red'), *flower(340, 208, .75, 'white')]


def fish(c, fin, s=1.0):
    return P('M26 0 L50 -18 Q46 0 50 18Z', fin) + P('M-10 -20 Q6 -38 22 -20Z', fin) + P('M-36 0 Q-14 -28 14 -20 Q30 -12 32 0 Q30 12 14 20 Q-14 28 -36 0Z', c) + P('M2 -1 Q14 -10 20 4 Q10 12 2 7Z', fin) + ink(oval(-18, -5, 3.6, 4.8)) + glint(oval(-17, -7, 1.4, 1.7)) + L('M-30 6 Q-24 10 -20 6', 2)


def weed(x, y, h, c, k=1):
    return P(f'M{x - 7} {y} Q{x - 22 * k} {y - h * .35} {x - 4 * k} {y - h * .55} Q{x + 10 * k} {y - h * .8} {x} {y - h} Q{x + 24 * k} {y - h * .75} {x + 9 * k} {y - h * .5} Q{x - 6 * k} {y - h * .3} {x + 9} {y}Z', c)


def bubbles(places): return [part for x, y, q in places for part in E(x, y, q, q, 'white')]


def mermaid():
    shell = P('M0 14 L-20 -2 Q-22 -14 -13 -14 Q-10 -22 0 -20 Q10 -22 13 -14 Q22 -14 20 -2Z', 'purple') + L('M0 13 L-11 -11 M0 13 L0 -17 M0 13 L11 -11', 2)
    return [*bg('sky'), *T('M-6 -6 L366 -6 L366 30 Q300 44 240 28 Q170 12 110 30 Q50 44 -6 28Z', '#c4ecff'), *ground('tan', 214, 8), *weed(24, 224, 110, 'forest'), *weed(50, 230, 70, 'green', -1), *weed(338, 224, 120, 'forest', -1), *weed(310, 230, 74, 'green'),
            *P('M176 98 Q214 116 222 154 Q228 190 262 188 Q256 200 266 210 Q238 214 226 206 Q180 220 158 172 Q146 130 152 98Z', 'pink'), 
            *P('M256 184 Q264 156 296 154 Q306 172 290 188 Q312 194 310 214 Q284 226 262 206 Q250 196 256 184Z', 'purple'), *L('M170 134 Q182 142 194 134 M176 152 Q190 160 204 150 M186 172 Q200 178 214 168', 2.2),
            *P('M166 22 Q210 18 210 62 Q212 100 230 118 Q204 130 186 112 L146 112 Q126 130 100 116 Q122 96 122 62 Q122 18 166 22Z', 'brown'),
            *C('M152 100 Q122 108 108 82', 11, 'skin'), *C('M178 100 Q208 108 224 84', 11, 'skin'), *P('M150 88 L180 88 Q188 108 182 124 Q166 132 150 124 Q144 108 150 88Z', 'skin'), *P('M146 102 Q156 94 165 103 Q174 94 184 102 Q184 116 174 116 Q166 114 165 108 Q164 114 156 116 Q146 116 146 102Z', 'yellow'),
            *E(166, 62, 31, 30, 'skin'), *face(166, 66, 1.05), *P('M133 68 Q128 30 166 29 Q204 30 199 68 Q192 50 178 46 Q160 54 142 50 Q135 56 133 68Z', 'brown'), *P(star(190, 38, 12, 6), 'yellow'),
            *put(fish('orange', 'yellow'), 48, 66, .85), *put(fish('purple', 'orange'), 306, 84, .9, 0, True), *put(shell, 96, 218, 1.1), *P(star(178, 232, 15, 8), 'orange'),
            *bubbles([(238, 40, 8), (254, 60, 5.5), (96, 34, 7), (232, 18, 5.5), (30, 34, 6)])]


def dragon():
    return [*bg('sky'), *sun(318, 40, 18), *cloud(48, 34, .95), *cloud(236, 32, .9), *flat('M-6 170 Q60 120 140 152 Q240 186 366 132 L366 256 L-6 256Z', 'forest'), *ground('green', 208, 8),
            *P('M34 96 L46 96 L46 106 L56 106 L56 96 L68 96 L68 106 L78 106 L78 96 L90 96 L90 160 L34 160Z', 'grey'), *P('M54 160 L54 140 Q62 128 70 140 L70 160Z', 'brown'),
            *P('M210 128 Q240 60 296 72 Q282 88 292 104 Q274 106 272 124 Q254 120 244 140 Q226 136 212 150Z', 'orange'), *P('M150 128 Q120 60 64 72 Q78 88 68 104 Q86 106 88 124 Q106 120 116 140 Q134 136 148 150Z', 'orange'),
            *P('M218 190 Q270 206 294 174 Q302 160 316 162 L308 148 L334 146 L326 172 L318 166 Q318 224 250 226 Q224 226 210 214Z', 'purple'),
            *P('M136 146 Q180 124 224 146 Q244 190 224 224 L136 224 Q116 190 136 146Z', 'purple'), *P('M156 152 Q180 142 204 152 Q216 190 202 222 L158 222 Q144 190 156 152Z', 'yellow'), *L('M152 172 Q180 180 208 172 M150 190 Q180 198 210 190 M152 208 Q180 216 208 208', 2.2),
            *E(142, 224, 22, 11, 'purple'), *E(218, 224, 22, 11, 'purple'), *C('M140 160 Q118 174 128 188', 13, 'purple'), *C('M220 160 Q242 174 232 188', 13, 'purple'),
            *P('M150 60 Q144 34 154 22 Q166 36 170 54Z', 'yellow'), *P('M210 60 Q216 34 206 22 Q194 36 190 54Z', 'yellow'), *P('M172 50 L180 32 L188 50Z', 'orange'),
            *P('M134 88 Q134 48 180 48 Q226 48 226 88 Q236 104 224 122 Q206 140 180 140 Q154 140 136 122 Q124 104 134 88Z', 'purple'), *P('M144 108 Q180 96 216 108 Q222 134 180 134 Q138 134 144 108Z', 'pink'),
            *ink(oval(160, 84, 6.4, 8.6)), *glint(oval(162.4, 80, 2.4, 3)), *ink(oval(200, 84, 6.4, 8.6)), *glint(oval(202.4, 80, 2.4, 3)), *ink(oval(170, 110, 2.2, 2.8)), *ink(oval(190, 110, 2.2, 2.8)), *L('M162 119 Q180 130 198 119', 2.8), *T(oval(144, 100, 7, 4.5) + oval(216, 100, 7, 4.5), '#ff8fa3'),
            *flower(28, 220, .85, 'red'), *flower(80, 230, .75, 'white'), *flower(340, 226, .8, 'pink')]


def butterfly():
    def wing(k): return (P(f'M{180 + k * 6} 128 Q{180 + k * 70} 126 {180 + k * 86} 154 Q{180 + k * 84} 194 {180 + k * 50} 190 Q{180 + k * 18} 176 {180 + k * 6} 142Z', 'orange')
                         + P(f'M{180 + k * 6} 122 Q{180 + k * 14} 54 {180 + k * 74} 32 Q{180 + k * 128} 26 {180 + k * 122} 78 Q{180 + k * 110} 126 {180 + k * 50} 130 Q{180 + k * 22} 130 {180 + k * 6} 122Z', 'pink')
                         + E(180 + k * 82, 70, 22, 20, 'yellow') + E(180 + k * 42, 100, 13, 12, 'purple') + E(180 + k * 56, 162, 13, 12, 'yellow') + E(180 + k * 82, 110, 7, 7, 'white'))
    return [*bg('sky'), *cloud(40, 30, .8), *cloud(320, 28, .8), *ground('green', 200, 9), *flower(36, 156, 1.35, 'red', stem=60), *flower(324, 150, 1.35, 'purple', stem=66), *flower(92, 204, 1.0, 'white', stem=40), *flower(270, 206, 1.0, 'yellow', 'orange', stem=40),
            *wing(-1), *wing(1), *L('M172 74 Q166 44 148 38 M188 74 Q194 44 212 38', 3), *ink(oval(147, 37, 4, 4)), *ink(oval(213, 37, 4, 4)),
            *P('M180 96 Q194 100 192 150 Q190 186 180 196 Q170 186 168 150 Q166 100 180 96Z', 'purple'), *L('M169 128 Q180 134 191 128 M168 146 Q180 152 192 146 M171 164 Q180 169 189 164', 2.2), *E(180, 86, 21, 20, 'skin'), *face(180, 86, .8),
            *flower(180, 226, .9, 'orange', 'red'), *P('M24 216 Q10 208 4 224 Q16 232 24 216Z', 'green')]


def castle():
    def tower(x, y, w, h, roof, wall='rose'): return R(x, y, w, h, 0, wall) + P(f'M{x - 7} {y + 3} L{x + w / 2} {y - 46} L{x + w + 7} {y + 3}Z', roof) + P(f'M{x + w / 2 - 7} {y + 36} L{x + w / 2 - 7} {y + 22} Q{x + w / 2} {y + 10} {x + w / 2 + 7} {y + 22} L{x + w / 2 + 7} {y + 36}Z', 'yellow')
    def flag(x, y, c): return L(f'M{x} {y} L{x} {y - 22}', 2.6) + P(f'M{x} {y - 23} L{x + 20} {y - 16} L{x} {y - 8}Z', c)
    return [*bg('sky'), *sun(38, 40, 17), *cloud(306, 34, 1.05), *cloud(108, 44, .7), *flat('M-6 180 Q70 138 160 168 Q260 190 366 146 L366 256 L-6 256Z', 'forest'), *ground('green', 206, 8),
            *flag(180, 26, 'orange'), *tower(158, 70, 44, 90, 'purple'), *flag(98, 60, 'red'), *tower(76, 104, 44, 108, 'pink', 'white'), *flag(262, 60, 'red'), *tower(240, 104, 44, 108, 'pink', 'white'),
            *P('M116 212 L116 138 L130 138 L130 148 L146 148 L146 138 L160 138 L160 148 L172 148 L172 138 L188 138 L188 148 L200 148 L200 138 L214 138 L214 148 L230 148 L230 138 L244 138 L244 212Z', 'rose'),
            *P('M156 212 L156 182 Q180 150 204 182 L204 212Z', 'brown'), *L('M180 166 L180 212', 2.2), *ink(oval(174, 194, 2, 2)), *ink(oval(186, 194, 2, 2)), *P('M126 178 C116 170 118 162 124 162 Q126 162 128 165 Q130 162 134 162 C140 164 138 172 128 180Z', 'red'), *P('M230 178 C220 170 222 162 228 162 Q230 162 232 165 Q234 162 238 162 C244 164 242 172 232 180Z', 'red'),
            *P('M158 212 L202 212 Q214 232 250 256 L110 256 Q146 232 158 212Z', 'tan'), *blob([(32, 200, 15), (50, 192, 17), (62, 206, 13)], 'green'), *blob([(306, 200, 15), (324, 192, 17), (338, 206, 13)], 'green'),
            *flower(44, 232, .8, 'red'), *flower(92, 236, .7, 'yellow', 'orange'), *flower(312, 234, .8, 'purple'), *flower(270, 230, .7, 'white')]


def dino():
    palm = C('M0 60 Q8 20 0 -10', 11, 'brown') + [q for k, a in ((-1, 0), (1, 0)) for q in P(f'M0 -10 Q{k * 26} -34 {k * 50} -12 Q{k * 28} -14 0 -4Z', 'forest') + P(f'M0 -10 Q{k * 26} -8 {k * 40} 18 Q{k * 18} 8 0 -4Z', 'forest')] + P('M-4 -8 Q-12 -34 4 -46 Q14 -30 5 -8Z', 'forest')
    return [*bg('sky'), *cloud(38, 32, .8), *cloud(180, 28, .8), *blob([(304, 36, 13), (290, 26, 11), (318, 22, 12), (306, 14, 10)], 'grey'), *P('M236 170 L286 62 Q300 56 316 62 L366 160 L366 190 L236 190Z', 'brown'), *P('M280 76 L286 62 Q300 56 316 62 L324 78 Q318 96 310 82 Q304 108 296 84 Q288 96 280 76Z', 'red'),
            *flat('M-6 176 Q90 150 190 172 Q280 190 366 160 L366 256 L-6 256Z', 'green'), *put(palm, 40, 142, 1.1),
            *P('M242 178 Q290 192 330 160 Q340 160 338 168 Q310 218 236 212Z', 'purple'),
            *C('M156 196 L154 226', 24, 'purple'), *C('M226 196 L228 226', 24, 'purple'),
            *P('M90 46 Q124 34 134 62 Q138 100 152 120 Q190 108 230 128 Q266 150 254 196 Q238 216 190 214 Q142 216 130 176 Q110 130 104 92 Q88 96 72 88 Q58 74 70 60 Q78 50 90 46Z', 'purple'),
            *P('M126 126 Q142 176 178 180 Q216 184 240 200 Q222 216 190 214 Q142 216 130 176 Q122 150 118 132Z', 'yellow'),
            *P('M130 50 L148 52 L135 70Z', 'orange'), *P('M136 78 L156 82 L142 98Z', 'orange'), *P('M146 106 L166 100 L166 116 L152 120Z', 'orange'), *P('M180 113 L192 94 L204 116Z', 'orange'), *P('M216 121 L234 106 L240 134Z', 'orange'),
            *E(196, 148, 9, 8, 'pink'), *E(222, 164, 9, 8, 'pink'), *E(172, 152, 7, 6.5, 'pink'), *C('M190 200 L188 230', 24, 'purple'), 
            *ink(oval(102, 64, 5, 7)), *glint(oval(103.6, 61, 2, 2.4)), *ink(oval(74, 68, 1.8, 2.2)), *L('M72 82 Q84 88 96 80', 2.6), *T(oval(112, 78, 6, 4), '#ff8fa3'),
            *P('M284 226 Q282 200 300 198 Q318 200 316 226 Q300 234 284 226Z', 'white'), *E(296, 212, 5, 5, 'orange'), *E(306, 220, 4.4, 4.4, 'orange'), *flower(76, 226, .8, 'red'), *flower(116, 238, .7, 'white'), *flower(342, 214, .75, 'yellow', 'orange')]


def rocket():
    alien = C('M-12 -26 L-20 -44 M12 -26 L20 -44', 4, 'green') + E(-21, -47, 6, 6, 'yellow') + E(21, -47, 6, 6, 'yellow') + E(0, 26, 17, 16, 'blue') + E(0, 0, 33, 27, 'green') + face(0, -2, 1.1, 'smile', 14)
    return [*bg('night'), *bits(sprinkle(12, 70, 4, 4, 356, 200), '#ffffff', 1.3), *stars([(34, 34, 13), (112, 92, 10), (242, 30, 12), (338, 104, 11), (120, 26, 9), (246, 122, 9)]),
            *E(304, 56, 26, 26, 'orange'), *T('M280 48 Q304 60 329 50 L330 58 Q304 70 278 56Z', '#ffb760'), *P('M268 74 Q256 88 276 84 Q318 74 344 44 Q352 30 332 38 Q346 44 326 58 Q300 78 268 74Z', 'yellow'),
            *E(56, 100, 23, 23, 'red'), *T(oval(48, 92, 5, 4) + oval(64, 106, 6, 5) + oval(54, 114, 3, 3), '#c93650'),
            *flat('M-6 214 Q90 186 180 202 Q270 220 366 192 L366 256 L-6 256Z', 'grey'), *E(56, 226, 21, 8, 'white'), *E(236, 234, 24, 8, 'white'), *E(322, 216, 17, 6.5, 'white'), *E(130, 236, 14, 5.6, 'white'),
            *P('M160 160 Q152 190 166 214 Q174 204 180 222 Q186 204 194 214 Q208 190 200 160Z', 'orange'), *P('M169 160 Q166 180 180 198 Q194 180 191 160Z', 'yellow'),
            *P('M148 112 Q120 126 122 168 Q136 154 154 154Z', 'red'), *P('M212 112 Q240 126 238 168 Q224 154 206 154Z', 'red'),
            *P('M180 14 Q222 56 212 124 Q210 146 202 162 L158 162 Q150 146 148 124 Q138 56 180 14Z', 'white'), *P('M180 14 Q198 34 206 60 Q180 70 154 60 Q162 34 180 14Z', 'red'), *E(180, 94, 21, 21, 'yellow'), *E(180, 94, 14.5, 14.5, 'sky'), *P('M150 134 Q180 144 210 134 L207 150 Q180 158 153 150Z', 'blue'),
            *put(alien, 294, 170, 1.05)]


def octopus():
    legs = [('M140 140 Q104 160 84 144 Q70 132 60 146', 17), ('M150 156 Q120 194 88 186 Q74 182 70 196', 17), ('M168 162 Q160 206 134 212', 17), ('M192 162 Q200 206 226 212', 17), ('M210 156 Q240 194 272 186 Q286 182 290 196', 17), ('M220 140 Q256 160 276 144 Q290 132 300 146', 17)]
    chest = P('M-32 0 L32 0 L32 28 L-32 28Z', 'brown') + P('M-32 0 Q-32 -24 0 -24 Q32 -24 32 0Z', 'brown') + P('M-32 -5 L32 -5 L32 4 L-32 4Z', 'yellow') + R(-7, -7, 14, 17, 3, 'yellow') + ink(oval(0, 2, 2, 3))
    coral = C('M0 40 L0 -6 M0 22 Q-20 16 -20 -8 M0 14 Q20 8 20 -14', 11, 'pink')
    return [*bg('blue'), *T('M-6 -6 L366 -6 L366 22 Q300 38 240 22 Q170 8 110 24 Q50 38 -6 22Z', '#6ba6ff'), *bits(sprinkle(14, 30, 0, 30, 360, 200), '#7db4ff', 2.2), *ground('yellow', 212, 8), *weed(20, 222, 96, 'green'), *weed(342, 220, 116, 'green', -1), *put(coral, 322, 184, .95, 0, True),
            *[q for d, w in legs for q in C(d, w, 'purple')], *P('M180 24 Q242 26 240 88 Q238 116 226 134 Q232 164 180 168 Q128 164 134 134 Q122 116 120 88 Q118 26 180 24Z', 'purple'),
            *E(144, 58, 9, 8, 'pink'), *E(216, 58, 9, 8, 'pink'), *E(180, 44, 11, 8.5, 'pink'), *face(180, 98, 1.6), 
            *put(fish('orange', 'red'), 56, 66, 1.05), *put(fish('yellow', 'orange'), 306, 62, 1.05, 0, True), *put(fish('red', 'yellow'), 300, 112, .7, 0, True), *put(chest, 52, 214, .95), *P(star(180, 232, 15, 8), 'red'), *P(star(296, 232, 12, 6.4), 'orange'),
            *bubbles([(94, 34, 7), (104, 52, 5), (254, 30, 7), (264, 90, 5.5), (28, 116, 6)])]


SCENES = [popstar, trio, popcat, firedog, helicat, vetpup, tomte, gran, pepparkakshus, snowman, reindeer, lucia,
          unicorn, mermaid, dragon, butterfly, castle, dino, rocket, octopus]


# Which parts of a scene make the thing, first and last. Count again if the scene changes.
FIGURES = {
    'castle': (castle, 14, 35), 'dragon': (dragon, 16, 38), 'gran': (gran, 13, 24), 'lucia': (lucia, 15, 47), 'reindeer': (reindeer, 13, 38),
    'rocket': (rocket, 18, 26), 'snowman': (snowman, 12, 33), 'tomte': (tomte, 12, 34), 'unicorn': (unicorn, 10, 28),
    'palm': (dino, 7, 12), 'gift': (gran, 25, 28), 'shell': (mermaid, 39, 40),
}


# --- Making the files ---

def figure(name):
    scene, first, last = FIGURES[name]
    parts = scene()[first:last + 1]
    boxes = [SvgPath(d).bbox() for _, d, _, _ in parts]
    x0, y0 = (min(b[i] for b in boxes) for i in (0, 1))
    x1, y1 = (max(b[i] for b in boxes) for i in (2, 3))
    size = max(x1 - x0, y1 - y0)
    # Lines as thick as in the other small pictures.
    more = max(size * .022 / LINE, 1)
    edge = LINE * more / 2 + size * .01
    svg = ''
    for kind, d, c, w in parts:
        if w:
            svg += f'<path d="{d}" fill="{"none" if kind == "line" else COLORS[c]}" stroke="{INK}" stroke-width="{w * more:.2f}" stroke-linejoin="round" stroke-linecap="round"/>'
        else:
            svg += f'<path d="{d}" fill="{c}"/>'
    w, h = x1 - x0 + edge * 2, y1 - y0 + edge * 2
    k = 400 / max(w, h)
    folder = ROOT / 'games/words/art'
    folder.mkdir(parents=True, exist_ok=True)
    (folder / f'{name}.svg').write_text(
        f'<svg xmlns="http://www.w3.org/2000/svg" width="{round(w * k)}" height="{round(h * k)}" viewBox="{x0 - edge:.1f} {y0 - edge:.1f} {w:.1f} {h:.1f}">{shade(svg)}</svg>\n', encoding='utf-8', newline='\n')



def rings(d, scale):
    area = outline_of('path', {'d': d})
    for poly in getattr(area, 'geoms', [area]):
        if poly.geom_type == 'Polygon' and not poly.is_empty:
            yield poly


def paint(draw, poly, color, scale):
    """PIL can't make holes, so they are left for what's underneath: nothing here has holes that matter."""
    draw.polygon([(x * scale, y * scale) for x, y in poly.exterior.coords], fill=color)


def stroke(draw, d, w, color, scale):
    for pts in samples(d):
        shape = LineString(pts).buffer(w / 2)
        base = Image.new('L', draw.im.size, 0) if shape.interiors else None
        if base is None:
            paint(draw, shape, color, scale)
        else:
            hole = ImageDraw.Draw(base)
            paint(hole, shape, 255, scale)
            for ring in shape.interiors:
                hole.polygon([(x * scale, y * scale) for x, y in ring.coords], fill=0)
            draw.bitmap((0, 0), base, fill=color)


def make(scene):
    name, parts = scene.__name__, scene()
    fine = K * SMOOTH
    lines = Image.new('L', (W * fine, H * fine), 0)
    lined = ImageDraw.Draw(lines)
    shapes = Image.new('I', (W * K, H * K), 0)
    shaped = ImageDraw.Draw(shapes)
    fills, flats = [], []
    svg = ''
    for kind, d, c, w in parts:
        if kind in ('area', 'flat'):
            fills.append(c)
            flats.append(kind == 'flat')
            for poly in rings(d, fine):
                paint(lined, poly, 0, fine)
                paint(shaped, poly, len(fills), K)
            stroke(lined, SvgPath(d).d() if d.rstrip().endswith('Z') else d + 'Z', w, 255, fine)
            outline = f'stroke="{INK}" stroke-width="{w}" stroke-linejoin="round" stroke-linecap="round"/>'
            svg += f'<path d="{d}" fill="{COLORS[c]}" {outline}' if kind == 'area' else f'<path d="{d}" fill="{COLORS[c]}"/><path d="{d}" fill="none" {outline}'
        elif kind == 'line':
            stroke(lined, d, w, 255, fine)
            svg += f'<path d="{d}" fill="none" stroke="{INK}" stroke-width="{w:.2f}" stroke-linejoin="round" stroke-linecap="round"/>'
        else:
            if kind != 'tint':
                for poly in rings(d, fine):
                    paint(lined, poly, 255 if kind == 'ink' else 0, fine)
            svg += f'<path d="{d}" fill="{c}"/>'
    lines = lines.resize((W * K, H * K), Image.LANCZOS)

    # Every connected piece of a shape is an area of its own, if there's room to colour it.
    shapes = np.array(shapes)
    inked = np.array(lines) > 100
    pieces, owners, slivers = np.zeros(shapes.shape, np.int32), [0], []
    for i in np.unique(shapes):
        if i == 0:
            continue
        labels, n = ndimage.label(shapes == i)
        depth = ndimage.distance_transform_edt(np.pad(labels > 0, 1))[1:-1, 1:-1]
        deepest = ndimage.maximum(depth, labels, range(1, n + 1))
        for j in range(1, n + 1):
            if deepest[j - 1] >= 13:
                owners.append(int(i))
                pieces[labels == j] = len(owners) - 1
            else:
                slivers.append((int(i), labels == j))
    # The rest goes to a larger piece of the same shape, or else to a thing it touches,
    # of the same colour if there is one, rather than to the background.
    joined = pieces.copy()
    for i, sliver in slivers:
        around = pieces[ndimage.binary_dilation(sliver, iterations=2) & ~sliver]
        beside = np.bincount(around, minlength=len(owners))
        beside[0] = 0
        whole = [k for k in range(1, len(owners)) if owners[k] == i]
        things = [k for k in range(1, len(owners)) if beside[k] and not flats[owners[k] - 1]]
        if whole:
            away = ndimage.distance_transform_edt(~sliver)
            joined[sliver] = min(whole, key=lambda k: away[pieces == k].min())
        elif things:
            joined[sliver] = max(things, key=lambda k: (fills[owners[k] - 1] == fills[i - 1], beside[k]))
    pieces = joined
    # Only colours that something should have.
    colors = [c for c in dict.fromkeys(fills) if c in {fills[i - 1] for i in owners[1:]}]
    numbers = [0, *[colors.index(fills[i - 1]) + 1 for i in owners[1:]]]
    nearest = ndimage.distance_transform_edt(pieces == 0, return_distances=False, return_indices=True)
    pieces = pieces[tuple(nearest)]
    assert len(numbers) < 250, (name, len(numbers))
    depth = np.zeros(pieces.shape)
    places, tight, widest = [], 0, [0]
    for i in range(1, len(numbers)):
        mine = pieces == i
        rows, cols = np.any(mine, 1).nonzero()[0], np.any(mine, 0).nonzero()[0]
        view = np.s_[rows[0]:rows[-1] + 1, cols[0]:cols[-1] + 1]
        inside = ndimage.distance_transform_edt(np.pad(mine[view], 1))[1:-1, 1:-1]
        depth[view] = np.maximum(depth[view], inside)
        widest.append(int(min(inside.max(), 255)))
        free = ndimage.distance_transform_edt(np.pad(mine[view] & ~inked[view], 1))[1:-1, 1:-1]
        # Large areas have their number in up to three places.
        for again in range(3):
            y, x = np.unravel_index(free.argmax(), free.shape)
            room = free[y, x]
            if again and room < 45:
                break
            if room < 13:
                tight += 1
            places.append((int(x + cols[0]), int(y + rows[0]), numbers[i], int(min(max(room * 1.7, 28), 66) * (.8 if numbers[i] > 9 else 1))))
            yy, xx = np.ogrid[:free.shape[0], :free.shape[1]]
            free[(yy - y) ** 2 + (xx - x) ** 2 < 420 ** 2] = 0

    out = ROOT / 'games/coloring/art'
    out.mkdir(parents=True, exist_ok=True)
    (ROOT / 'games/puzzle/art').mkdir(parents=True, exist_ok=True)
    rgba = Image.new('RGBA', lines.size, INK)
    rgba.putalpha(lines)
    rgba.save(out / f'{name}_lines.png', optimize=True)
    small = Image.new('RGB', lines.size, '#ffffff')
    small.paste(rgba, mask=lines.filter(ImageFilter.MaxFilter(5)))
    small.resize((480, round(480 * H / W)), Image.LANCZOS).save(out / f'{name}_small.png', optimize=True)
    Image.fromarray(np.dstack([pieces, np.clip(depth, 0, 255), np.zeros_like(pieces)]).astype(np.uint8)).save(out / f'{name}_areas.png', optimize=True)
    svg = shade(svg)
    for ending, width in (('', W * K), ('_small', 480)):
        (ROOT / 'games/puzzle/art' / f'{name}{ending}.svg').write_text(
            f'<svg xmlns="http://www.w3.org/2000/svg" width="{width}" height="{round(width * H / W)}" viewBox="0 0 {W} {H}">{svg}</svg>\n', encoding='utf-8', newline='\n')
    print(f'{name:14} {len(colors)} colours, {len(numbers) - 1} areas, {tight} with little room')
    # White paint isn't quite white: that's how the game knows it from bare paper.
    return name, ['#fafafa' if c == 'white' else COLORS[c] for c in colors], places, widest


def main():
    from concurrent.futures import ProcessPoolExecutor
    wanted = sys.argv[1:]
    for name in FIGURES:
        if not wanted or name in wanted or 'figures' in wanted:
            figure(name)
    with ProcessPoolExecutor(6) as pool:
        made = list(pool.map(make, [s for s in SCENES if not wanted or s.__name__ in wanted]))
    if wanted:
        return
    text = 'class_name StencilData\n## Made by tools/make_scenes.py. Don\'t edit it here.\n## numbers: x, y, which colour (from 1) and how tall it is, on a page of %d x %d.\n## depths: how far it is from the middle of each area to its edge.\n\nconst ALL: Array[Dictionary] = [\n' % (W * K, H * K)
    for name, colors, places, widest in made:
        text += '\t{\n\t\t"id": "%s",\n\t\t"colors": [%s],\n\t\t"numbers": [%s],\n\t\t"depths": %s,\n\t},\n' % (
            name, ', '.join(f'"{c}"' for c in colors), ', '.join(f'[{x}, {y}, {n}, {s}]' for x, y, n, s in places), widest)
    (ROOT / 'games/coloring/stencil_data.gd').write_text(text + ']\n', encoding='utf-8', newline='\n')


if __name__ == '__main__':
    main()
