# /// script
# requires-python = ">=3.11"
# dependencies = ["svgelements", "shapely>=2"]
# ///
"""Draws all pictures in the game. Run: uv run tools/make_art.py

Everything is written as flat shapes with an outline. shade() then gives every shape a
shadow at the bottom right and a gloss at the top left, so it all looks like one cartoon.
Icons and stamps are read from tools/flat_art/. Don't edit the finished .svg files: they are overwritten.

Things that get cracked, chopped or eaten have no faces. Their packages, tools and bowls do.
"""
import math
import re
from pathlib import Path

from shapely.affinity import rotate, translate
from shapely.geometry import Point, Polygon, box
from shapely.ops import unary_union
from svgelements import Circle, Ellipse, Path as SvgPath, Rect

ROOT = Path(__file__).resolve().parent.parent
INK = '#4a4063'
S = f'stroke="{INK}" stroke-width="6" stroke-linejoin="round" stroke-linecap="round"'
N = ''  # no outline


# --- Shapes ---

def e(x, y, rx, ry, f, s=S): return f'<ellipse cx="{x}" cy="{y}" rx="{rx}" ry="{ry}" fill="{f}" {s}/>'
def r(x, y, w, h, q, f, s=S): return f'<rect x="{x}" y="{y}" width="{w}" height="{h}" rx="{q}" fill="{f}" {s}/>'
def p(d, f, s=S): return f'<path d="{d}" fill="{f}" {s}/>'
def l(d, c, w=6): return f'<path d="{d}" fill="none" stroke="{c}" stroke-width="{w}" stroke-linecap="round" stroke-linejoin="round"/>'
def line(color, w): return f'stroke="{color}" stroke-width="{w}" stroke-linejoin="round" stroke-linecap="round"'


def star(cx, cy, R, q, n=5):
    pts = []
    for i in range(2 * n):
        a = math.pi * i / n - math.pi / 2
        d = R if i % 2 == 0 else q
        pts.append(f'{cx + d * math.cos(a):.1f} {cy + d * math.sin(a):.1f}')
    return 'M' + ' L'.join(pts) + 'Z'


def face(x, y, s=1.0, mood='smile', cheeks='#ff8fa3'):
    """Eyes 26 apart, smile below. s=1 is about 50 wide."""
    out = [f'<ellipse cx="{x + k * 22 * s:.1f}" cy="{y + 9 * s:.1f}" rx="{6 * s:.1f}" ry="{4 * s:.1f}" fill="{cheeks}" fill-opacity="0.75"/>' for k in (-1, 1)]
    for k in (-1, 1):
        ex = x + k * 13 * s
        if mood == 'happy':  # closed, laughing eyes
            out.append(l(f'M{ex - 5 * s:.1f} {y + 2 * s:.1f} Q{ex:.1f} {y - 7 * s:.1f} {ex + 5 * s:.1f} {y + 2 * s:.1f}', INK, 3.6 * s))
        else:
            out.append(e(f'{ex:.1f}', y, f'{4.6 * s:.1f}', f'{6 * s:.1f}', INK, N))
            out.append(e(f'{ex + 1.4 * s:.1f}', f'{y - 2.2 * s:.1f}', f'{1.8 * s:.1f}', f'{2.1 * s:.1f}', '#ffffff', N))
    if mood == 'open':
        out.append(p(f'M{x - 7 * s:.1f} {y + 7 * s:.1f} L{x + 7 * s:.1f} {y + 7 * s:.1f} Q{x + 6 * s:.1f} {y + 18 * s:.1f} {x:.1f} {y + 18 * s:.1f} Q{x - 6 * s:.1f} {y + 18 * s:.1f} {x - 7 * s:.1f} {y + 7 * s:.1f}Z', '#c9304f', line(INK, 2.6 * s)))
    elif mood == 'sad':
        out.append(l(f'M{x - 6 * s:.1f} {y + 14 * s:.1f} Q{x:.1f} {y + 7 * s:.1f} {x + 6 * s:.1f} {y + 14 * s:.1f}', INK, 3.4 * s))
        out += [l(f'M{x + k * 18 * s:.1f} {y - 9 * s:.1f} L{x + k * 9 * s:.1f} {y - 12 * s:.1f}', INK, 3 * s) for k in (-1, 1)]
    else:
        out.append(l(f'M{x - 6 * s:.1f} {y + 8 * s:.1f} Q{x:.1f} {y + 15 * s:.1f} {x + 6 * s:.1f} {y + 8 * s:.1f}', INK, 3.4 * s))
    return '<g class="face">' + ''.join(out) + '</g>'


# --- Cartoon shading ---

def mix(a, b, share):
    pair = [[int(c[i:i + 2], 16) for i in (1, 3, 5)] for c in (a, b)]
    return '#' + ''.join(f'{round(u + (v - u) * share):02x}' for u, v in zip(*pair))


def outline_of(tag, attrs):
    """The shape as a polygon, holes included."""
    num = lambda k: float(attrs.get(k, 0))
    if tag == 'rect':
        path = SvgPath(Rect(num('x'), num('y'), num('width'), num('height'), num('rx'), num('rx')))
    elif tag == 'ellipse':
        path = SvgPath(Ellipse(cx=num('cx'), cy=num('cy'), rx=num('rx'), ry=num('ry')))
    elif tag == 'circle':
        path = SvgPath(Circle(cx=num('cx'), cy=num('cy'), r=num('r')))
    elif tag == 'polygon':
        n = re.findall(r'-?[\d.]+', attrs['points'])
        path = SvgPath('M' + ' L'.join(f'{a} {b}' for a, b in zip(n[::2], n[1::2])) + 'Z')
    else:
        path = SvgPath(attrs['d'])
    area = Polygon()
    for sub in path.as_subpaths():
        pts = []
        for seg in SvgPath(sub):
            if type(seg).__name__ in ('Move', 'Line', 'Close'):
                if seg.end is not None:
                    pts.append((seg.end.x, seg.end.y))
            else:
                pts += [(q.x, q.y) for q in (seg.point(i / 36) for i in range(1, 37))]
        if len(pts) > 2:
            area = area.symmetric_difference(Polygon(pts).buffer(0))
    return area


def to_path(area):
    d = ''
    for poly in getattr(area, 'geoms', [area]):
        if poly.is_empty or poly.geom_type != 'Polygon' or poly.area < 2.5:
            continue
        for ring in [poly.exterior, *poly.interiors]:
            d += 'M' + ' L'.join(f'{x:.1f} {y:.1f}' for x, y in list(ring.simplify(0.08).coords)[:-1]) + 'Z'
    return d


def largest(area):
    """Only the main streak, with soft ends."""
    parts = [q for q in getattr(area, 'geoms', [area]) if q.geom_type == 'Polygon']
    if not parts:
        return Polygon()
    best = max(parts, key=lambda q: q.area)
    thick = best.area / max(best.length / 2, 0.1)
    return best.buffer(-thick * 0.3).buffer(thick * 0.3)


def rounded(area, by):
    return area.buffer(-by).buffer(by)


def shadow_of(fill, stroke):
    """Shadows lean towards a neighbouring colour: grey would look dirty."""
    red, green, blue = (int(fill[i:i + 2], 16) for i in (1, 3, 5))
    if fill == '#ffffff':
        return '#e8dccb' if stroke == '#b9a08a' else '#d9d3ec'
    if red > 200 and green > 130 and blue < 150:
        return mix(fill, '#f0600a', 0.28)
    if green > red and green > blue:
        return mix(fill, '#0a7a6a', 0.3)
    return mix(fill, '#6a2f9c', 0.2)


def shade_shape(found):
    text, tag = found.group(0), found.group(1)
    attrs = dict(re.findall(r'([\w-]+)="([^"]*)"', text))
    fill, stroke = attrs.get('fill', 'none'), attrs.get('stroke')
    if not re.fullmatch('#[0-9a-f]{6}', fill) or not stroke:
        return text
    area = outline_of(tag, attrs)
    if area.is_empty:
        return text
    x0, y0, x1, y1 = area.bounds
    small = min(x1 - x0, y1 - y0)
    if small < 14:
        return text
    width = float(attrs['stroke-width'])
    by = min(small * 0.1, 8.5)
    dark = shadow_of(fill, stroke)
    out = [re.sub(r' ?stroke[\w-]*="[^"]*"', '', text)]
    shadow = rounded(area.difference(translate(area, -by, -by)), 0.4)
    out.append(f'<path d="{to_path(shadow)}" fill="{dark}"/>')
    if small > 25 and fill != INK:
        inner = area.buffer(-width / 2 - small * 0.055)
        gloss = inner.difference(translate(inner, small * 0.06, small * 0.075))
        gloss = largest(gloss.intersection(box(x0, y0, x0 + (x1 - x0) * 0.52, y0 + (y1 - y0) * 0.5)))
        out.append(f'<path d="{to_path(gloss)}" fill="#ffffff" fill-opacity="{0.9 if fill == "#ffffff" else 0.6}"/>')
    out.append(re.sub(r'fill="[^"]*"', 'fill="none"', text))
    return ''.join(out)


def shade(svg):
    # The faces stay flat.
    parts = re.split(r'(<g class="face">.*?</g>)', svg)
    for i in range(0, len(parts), 2):
        parts[i] = re.sub(r'<(path|rect|ellipse|circle|polygon)\b[^>]*/>', shade_shape, parts[i])
    return ''.join(parts).replace(' class="face"', '')


def save(folder, name, svg):
    (ROOT / folder).mkdir(parents=True, exist_ok=True)
    (ROOT / folder / (name + '.svg')).write_text(svg, encoding='utf-8', newline='\n')


def art(name, *parts, w=128, h=128, k=2.5, folder='games/cooking/art'):
    save(folder, name, shade(f'<svg xmlns="http://www.w3.org/2000/svg" width="{round(w * k)}" height="{round(h * k)}" viewBox="0 0 {w} {h}">{"".join(parts)}</svg>') + '\n')


HEART = 'M64 114 C6 74 4 38 24 22 C42 9 58 20 64 36 C70 20 86 9 104 22 C124 38 122 74 64 114Z'


def kitchen():
    # Baking things
    art('egg', p('M64 8 C94 8 112 54 112 76 A48 44 0 0 1 16 76 C16 54 34 8 64 8Z', '#ffe3c2'), e(84, 84, 5, 4, '#f5c99a', N), e(94, 68, 4, 3, '#f5c99a', N), e(70, 98, 4, 3, '#f5c99a', N))
    art('shell_top', p('M17 66 C22 40 38 8 64 8 C90 8 106 40 111 66 L96 56 L83 70 L70 56 L57 70 L45 56 L32 70Z', '#ffe3c2'))
    art('shell_bottom', p('M16 70 L32 80 L45 66 L57 80 L70 66 L83 80 L96 66 L112 72 L112 78 A48 44 0 0 1 16 78Z', '#ffe3c2'))
    art('yolk', p('M20 62 Q14 38 40 40 Q58 24 78 38 Q104 32 108 56 Q126 74 104 88 Q92 108 66 100 Q36 108 28 88 Q8 80 20 62Z', '#fffdf5'), e(64, 66, 27, 24, '#ffb703'))
    sack = 'M26 36 Q18 24 30 12 Q46 18 64 12 Q82 18 98 12 Q110 24 102 36 Q116 76 106 114 Q64 124 22 114 Q12 76 26 36Z'
    art('flour', p(sack, '#fff3dc'), l('M27 37 Q64 45 101 37', INK), *[e(64 + s * 7, 52 + i * 8, 6, 3.6, '#f2b632', N) for i in range(2) for s in (-1, 1)], e(64, 47, 4, 6, '#f2b632', N), face(64, 80, 1.15))
    art('sugar', p(sack, '#ffb3d1'), l('M27 37 Q64 45 101 37', INK), face(64, 62, 1.15), r(36, 90, 20, 20, 5, '#ffffff', line(INK, 4)), r(58, 92, 20, 20, 5, '#ffffff', line(INK, 4)))
    art('cocoa', r(20, 30, 88, 86, 20, '#a86a43'), r(14, 12, 100, 26, 12, '#7d4a2f'), r(32, 52, 64, 50, 16, '#ffe3c2', line(INK, 4)), face(64, 72, 1.15))
    art('butter', p('M8 88 Q64 96 120 88 Q118 110 100 112 L28 112 Q10 110 8 88Z', '#8ecdf7'), p('M20 62 Q22 40 44 40 L98 40 Q112 42 110 58 L110 74 Q108 90 92 92 L28 92 Q18 90 20 78Z', '#ffe066'), l('M22 62 Q56 68 90 62 Q100 58 108 50 M91 64 L91 88', '#d9a91c', 5))
    art('milk', p('M24 50 L42 22 L86 22 L104 50 L104 108 Q104 120 92 120 L36 120 Q24 120 24 108Z', '#ffffff'), r(38, 6, 52, 20, 8, '#36b8f0'), p('M24 50 L104 50 L104 64 Q94 74 84 64 Q74 76 64 64 Q54 76 44 64 Q34 74 24 64Z', '#5ccaf7'), face(64, 88, 1.2))
    art('water', l('M94 40 Q126 42 118 74 Q112 96 92 94', INK, 13), l('M94 40 Q126 42 118 74 Q112 96 92 94', '#d6f1fd', 4), p('M22 20 Q14 14 24 12 L92 12 Q102 14 98 24 L92 110 Q90 118 80 118 L42 118 Q32 118 30 110Z', '#e6f7ff'), p('M26 46 Q44 38 61 46 Q78 54 95 46 L90 108 Q88 116 80 116 L42 116 Q34 116 32 108Z', '#79cffb', line('#4a9fd8', 3)), face(61, 78, 1.15))
    art('yeast', r(14, 30, 100, 72, 18, '#ffcb52'), p('M15 78 L113 78 L113 88 Q111 101 98 101 L30 101 Q17 101 15 88Z', '#5ccaf7', line(INK, 4)), face(64, 52, 1.05))
    art('oil', p('M50 14 L78 14 L78 36 Q104 48 104 72 L104 104 Q104 120 88 120 L40 120 Q24 120 24 104 L24 72 Q24 48 50 36Z', '#cfe06a'), r(44, 4, 40, 18, 7, '#a86a43'), face(64, 74, 1.2), p('M64 92 Q78 106 64 112 Q50 106 64 92Z', '#7a9e3b', N))
    art('pasta_bag', p('M24 30 L16 12 L38 18 L64 10 L90 18 L112 12 L104 30 Q116 76 106 114 Q64 124 22 114 Q12 76 24 30Z', '#ffe39a'), p('M24 30 Q64 40 104 30 L108 60 Q64 70 20 60Z', '#f2495c'), face(64, 46, 0.85, 'smile', '#ffc2cc'),
        *[p(f'M{x} {y} l22 -10 l6 10 l-22 10Z', '#ffbe3d', line('#c98a1b', 3)) for x, y in ((28, 82), (68, 84), (40, 102), (72, 104))])
    art('tomato_jar', r(20, 28, 88, 92, 24, '#f2495c'), r(24, 6, 80, 28, 11, '#ffd08a'), r(30, 48, 68, 56, 18, '#fff6e5', line(INK, 4)), face(64, 70, 1.05), l('M64 56 L64 50', '#55a630', 5))
    art('cheese', p('M8 76 Q8 70 14 67 L88 26 Q120 38 120 74 L120 98 Q120 106 112 106 L16 106 Q8 106 8 98Z', '#ffd23f'), l('M10 74 L118 74', INK, 5), e(38, 90, 9, 7, '#e8a800', N), e(84, 92, 11, 7, '#e8a800', N), e(88, 54, 12, 9, '#e8a800', N), e(58, 62, 6, 5, '#e8a800', N))

    # Vegetables, lying down for the cutting board
    art('carrot', p('M168 34 Q180 2 208 8 Q216 12 208 22 Q236 18 234 34 Q232 46 214 46 Q236 56 226 70 Q216 82 200 74 Q180 78 168 60Z', '#63b83b'), p('M176 18 Q200 47 176 76 Q88 94 14 56 Q4 47 14 38 Q88 0 176 18Z', '#ff9a1f'), l('M58 28 Q64 34 62 42 M98 21 Q104 28 102 36 M80 73 Q86 67 85 60 M126 77 Q132 71 131 63 M144 20 Q150 26 148 34', '#dd6f00', 5), w=240, h=94)
    art('leek', p('M128 14 Q186 0 230 6 Q240 14 214 32 Q242 40 236 50 Q230 58 212 60 Q240 76 230 86 Q186 94 128 80Z', '#5bb537'), p('M22 22 Q90 8 150 18 Q164 47 150 76 Q90 86 22 72 Q8 47 22 22Z', '#f3fadb'), l('M60 30 Q100 26 138 31 M50 47 L144 47 M60 64 Q100 68 138 63', '#a7d46f', 5), l('M14 38 L4 32 M12 48 L2 48 M14 58 L4 64', '#cbb68b', 5), w=240, h=94)
    art('potato', p('M24 36 Q56 2 122 12 Q180 20 174 66 Q164 108 98 106 Q20 104 10 72 Q8 48 24 36Z', '#e0ab68'), *[l(f'M{x} {y} q6 5 12 0', '#a87439', 4) for x, y in ((52, 50), (112, 40), (132, 72), (78, 82), (88, 58))], w=184, h=112)
    art('tomato', p('M64 30 Q92 14 112 36 Q130 66 106 100 Q88 122 64 118 Q40 122 22 100 Q-2 66 16 36 Q36 14 64 30Z', '#ff4d57'), p('M64 42 Q50 48 40 40 Q44 30 34 22 Q48 20 56 26 Q58 12 68 6 L74 12 Q68 18 70 26 Q82 18 94 22 Q84 30 88 40 Q76 48 64 42Z', '#5bb537', line(INK, 5)))
    art('onion', p('M58 8 Q66 14 70 8 Q68 28 90 36 Q124 52 116 84 Q106 118 64 118 Q22 118 12 84 Q4 52 38 36 Q60 28 58 8Z', '#f0bf5a'), l('M60 36 Q28 72 56 112 M68 36 Q100 72 72 112', '#c98a2a', 5), l('M54 119 L50 125 M64 120 L64 126 M74 119 L78 125', '#c98a2a', 4))
    art('paprika', p('M64 34 Q92 14 112 36 Q126 60 106 98 Q92 122 78 114 Q64 122 50 114 Q36 122 22 98 Q2 60 16 36 Q36 14 64 34Z', '#ffb703'), p('M54 38 Q56 18 44 12 Q46 2 58 4 Q74 12 74 38 Q64 44 54 38Z', '#5bb537'), l('M44 46 Q36 74 48 104 M84 46 Q92 74 80 104', '#dd8e00', 5))

    # Tools
    wires = 'M64 100 Q10 150 34 200 Q64 230 94 200 Q118 150 64 100 M64 100 Q40 160 64 214 M64 100 Q88 160 64 214'
    art('whisk', l(wires, INK, 12), l(wires, '#dfe7ef', 6), r(48, 4, 32, 100, 16, '#ff7fa5'), e(64, 18, 4, 4, INK, N), w=128, h=226)
    art('spoon', p('M52 14 Q64 -2 76 14 L76 146 Q104 160 100 190 Q94 224 64 224 Q34 224 28 190 Q24 160 52 146Z', '#e3a765'), e(64, 188, 21, 23, '#c78443', N), w=128, h=226)
    art('fork', p('M54 214 Q64 230 74 214 L77 102 Q98 90 98 62 L96 12 Q90 2 84 12 L82 54 L73 54 L71 12 Q64 2 57 12 L55 54 L46 54 L44 12 Q38 2 32 12 L30 62 Q30 90 51 102Z', '#dfe7ef'), w=128, h=228)
    art('knife', p('M42 14 Q44 2 56 10 Q92 48 88 146 L40 146Z', '#eef3f8'), r(34, 138, 58, 96, 24, '#ff7fa5'), e(63, 166, 5, 5, '#ffe3ec', N), e(63, 206, 5, 5, '#ffe3ec', N), w=128, h=240)
    art('pin', r(4, 26, 292, 36, 18, '#ff7fa5'), r(46, 5, 208, 78, 28, '#eebc7c'), face(150, 38, 1.15), w=300, h=88)
    art('hand', p('M42 14 Q56 2 64 18 L72 60 L104 68 Q122 76 118 96 L110 130 Q104 148 86 148 L62 148 Q48 148 40 134 L12 100 Q6 84 20 80 Q32 78 38 86 L46 92 L34 28 Q32 18 42 14Z', '#ffd9b3'), l('M80 66 L82 84 M96 70 L97 86', '#e0a878', 5), w=128, h=152)

    # Cookie shapes: white, tinted by the game
    c = line('#b9a08a', 6)
    art('cookie_heart', p(HEART, '#ffffff', c))
    art('cookie_star', p('M64 8 Q72 10 80 40 Q116 42 121 50 Q120 60 94 78 Q104 110 98 116 Q90 118 64 100 Q38 118 30 116 Q24 110 34 78 Q8 60 7 50 Q12 42 48 40 Q56 10 64 8Z', '#ffffff', c))
    art('cookie_round', e(64, 64, 54, 54, '#ffffff', c))
    art('cookie_man', p('M64 6 A24 24 0 0 1 85 41 L106 42 Q124 52 112 68 L86 72 L102 104 Q100 126 80 120 L64 96 L48 120 Q28 126 26 104 L42 72 L16 68 Q4 52 22 42 L43 41 A24 24 0 0 1 64 6Z', '#ffffff', c), e(56, 27, 3.4, 4.4, '#7a5a42', N), e(72, 27, 3.4, 4.4, '#7a5a42', N), l('M58 36 Q64 41 70 36', '#7a5a42', 3), e(64, 62, 3.4, 3.4, '#7a5a42', N), e(64, 76, 3.4, 3.4, '#7a5a42', N))

    # Toppings
    t = 1.6
    art('strawberry', p('M64 120 C18 92 4 50 24 32 C42 20 56 28 64 34 C72 28 86 20 104 32 C124 50 110 92 64 120Z', '#ff4766'), p('M64 42 Q48 46 32 32 Q40 22 50 22 Q50 8 64 4 Q78 8 78 22 Q88 22 96 32 Q80 46 64 42Z', '#5bb537', line(INK, 5)), *[e(x, y, 3.4, 4.8, '#ffe169', N) for x, y in ((36, 56), (64, 60), (92, 56), (48, 78), (80, 78), (64, 98))], k=t)
    art('cherry', l('M44 74 Q54 32 92 12 M86 76 Q92 40 92 12', INK, 11), l('M44 74 Q54 32 92 12 M86 76 Q92 40 92 12', '#63b83b', 5), e(40, 88, 30, 30, '#e8173d'), e(90, 92, 30, 30, '#e8173d'), k=t)
    art('blueberry', e(64, 66, 50, 50, '#4a6cf7'), p(star(66, 52, 21, 10), '#2b3a99', line('#2b3a99', 5)), k=t)
    art('candle', p('M64 2 Q86 28 64 44 Q42 28 64 2Z', '#ffb703'), e(64, 32, 5, 7, '#fff3b0', N), r(46, 46, 36, 78, 12, '#ffffff'), l('M50 74 L78 62 M50 94 L78 82 M52 112 L78 102', '#36b8f0', 8), k=t)
    art('sprinkles', *[l(f'M{x} {y} l{a} {b}', INK, 17) + l(f'M{x} {y} l{a} {b}', c2, 11) for x, y, a, b, c2 in ((24, 30, 14, 10, '#ff4d6d'), (62, 18, 16, -4, '#4cc9f0'), (102, 36, 6, 16, '#ffb703'), (34, 68, 16, -8, '#8ac926'), (74, 58, 14, 12, '#b36bf0'), (18, 98, 16, 6, '#ffb703'), (58, 106, 8, -14, '#4cc9f0'), (94, 98, 16, -6, '#ff4d6d'))], k=t)
    art('chocolate', p(HEART, '#9a5f3c'), k=t)
    art('mushroom', p('M44 68 L42 100 Q46 118 64 118 Q82 118 86 100 L84 68Z', '#fff3e2'), p('M10 64 Q10 10 64 10 Q118 10 118 64 Q118 78 102 78 L26 78 Q10 78 10 64Z', '#e8c49b'), e(76, 36, 8, 6, '#fff3e2', N), e(98, 54, 5, 5, '#fff3e2', N), k=t)
    art('olive', f'<path d="M64 18 A46 46 0 1 0 64.1 18Z M64 46 A18 18 0 1 1 63.9 46Z" fill="#6b9433" fill-rule="evenodd" {S}/>', k=t)
    art('paprika_ring', f'<path d="M64 12 Q94 4 108 32 Q126 58 108 86 Q94 118 64 110 Q34 118 20 86 Q2 58 20 32 Q34 4 64 12Z M64 36 Q48 30 42 44 Q30 58 42 74 Q48 90 64 84 Q80 90 86 74 Q98 58 86 44 Q80 30 64 36Z" fill="#ffb703" fill-rule="evenodd" {S}/>', k=t)
    art('basil', p('M64 116 Q4 80 24 28 Q46 8 64 8 Q82 8 104 28 Q124 80 64 116Z', '#5bb537'), l('M64 26 L64 104 M64 50 L46 40 M64 50 L82 40 M64 76 L42 64 M64 76 L86 64', '#2f8a26', 5), k=t)
    art('salami', e(64, 64, 53, 53, '#ef5866'), *[e(x, y, a, a, '#ffc2c7', N) for x, y, a in ((44, 46, 7), (74, 38, 5), (92, 64, 7), (60, 68, 5), (40, 86, 6), (76, 92, 7))], k=t)
    art('cheese_bits', *[l(f'M{x} {y} l{a} {b}', '#d99a00', 15) + l(f'M{x} {y} l{a} {b}', '#ffe169', 9) for x, y, a, b in ((22, 34, 30, 14), (70, 24, 30, 10), (24, 74, 14, -20), (54, 62, 34, 0), (98, 58, 6, 30), (28, 102, 34, -10), (70, 96, 28, 12))], k=t)

    # Pictures of the finished dishes, and a few icons
    art('dish_cake', e(64, 108, 60, 15, '#ffffff'), p('M14 56 L14 96 Q64 122 114 96 L114 56Z', '#ffd27d'), p('M12 54 Q12 32 64 32 Q116 32 116 54 L116 66 Q106 82 96 68 Q88 84 78 72 Q68 86 58 72 Q48 86 40 70 Q28 84 12 66Z', '#ff93bf'), p('M64 46 C44 34 46 16 56 14 C61 13 64 18 64 20 C64 18 67 13 72 14 C82 16 84 34 64 46Z', '#f23a4f', line(INK, 5)), face(64, 88, 0.95))
    art('dish_muffins', p('M24 66 L104 66 L94 112 Q92 121 84 121 L44 121 Q36 121 34 112Z', '#ff9fc4'), p('M18 70 Q2 48 26 40 Q28 16 64 16 Q100 16 102 40 Q126 48 110 70 Q64 84 18 70Z', '#9a5f3c'), e(64, 15, 12, 12, '#e8173d', line(INK, 5)), *[l(f'M{x} {y} l6 4', c2, 6) for x, y, c2 in ((40, 42, '#4cc9f0'), (56, 34, '#ffb703'), (84, 40, '#8ac926'), (32, 60, '#ff8fab'), (72, 56, '#ffffff'), (94, 60, '#ffb703'))], face(64, 94, 1.0))
    art('dish_cookies', e(50, 50, 44, 44, '#e8a75e'), *[e(x, y, 6, 6, '#7d4a2f', N) for x, y in ((28, 32), (54, 20), (76, 32), (16, 56), (32, 78))], face(48, 46, 0.95), p('M86 42 Q92 44 97 66 Q124 68 125 76 Q124 82 106 93 Q113 116 107 121 Q100 122 85 110 Q68 122 62 120 Q57 114 65 92 Q48 80 48 73 Q51 66 74 66 Q80 44 86 42Z', '#ffc985'), e(76, 82, 5, 5, '#ff4d6d', N), e(96, 82, 5, 5, '#4cc9f0', N), e(86, 98, 5, 5, '#8ac926', N))
    art('dish_pasta', p('M4 74 Q8 120 64 120 Q120 120 124 74Z', '#8fd3fb'), e(64, 74, 60, 22, '#ffffff'), p('M18 72 Q20 48 40 52 Q48 38 64 44 Q82 38 90 52 Q110 50 110 72 Q90 88 64 86 Q38 88 18 72Z', '#ffd35c'), l('M30 74 Q34 60 46 66 M92 78 Q104 74 100 62 M52 80 Q64 70 76 81', '#dd9a1a', 5), p('M38 58 Q38 32 64 34 Q90 32 90 58 Q80 74 64 66 Q48 74 38 58Z', '#f2495c'), p('M64 38 Q46 30 54 12 Q76 14 64 38Z', '#5bb537', line(INK, 5)), face(64, 101, 0.8))
    art('dish_soup', p('M8 58 L120 58 Q116 118 64 118 Q12 118 8 58Z', '#8fd3fb'), e(64, 58, 57, 20, '#ffb23e'), r(36, 50, 16, 11, 5, '#ff7b00', N), r(76, 54, 16, 11, 5, '#ff7b00', N), e(60, 67, 9, 5, '#63b83b', N), e(64, 48, 9, 5, '#fff3b0', N), l('M44 32 Q36 22 44 10 M64 32 Q56 22 64 10 M84 32 Q76 22 84 10', '#ffffff', 7), face(64, 90, 1.05))
    art('dish_pizza', p('M10 36 Q64 8 118 36 L72 116 Q64 126 56 116Z', '#ffd23f'), p('M4 38 Q2 24 16 20 Q64 -2 112 20 Q126 24 124 38 Q120 50 108 46 Q64 22 20 46 Q8 50 4 38Z', '#e8a75e'), e(38, 56, 10, 9, '#ef5866', line(INK, 4)), e(90, 56, 10, 9, '#ef5866', line(INK, 4)), e(64, 98, 9, 8, '#ef5866', line(INK, 4)), face(64, 64, 0.95))
    hat = p('M30 72 Q0 66 8 40 Q18 18 42 27 Q50 6 68 8 Q88 8 92 27 Q116 20 121 44 Q122 68 98 72 L98 108 Q96 118 86 118 L42 118 Q32 118 30 108Z', '#ffffff')
    art('chef_hat', hat, l('M46 34 Q48 46 44 54 M88 34 Q84 46 88 54', '#b8aed6', 5), face(64, 72, 1.2), l('M32 98 Q64 104 96 98', INK, 5))
    art('step_bowl', p('M8 52 L120 52 Q116 114 64 114 Q12 114 8 52Z', '#8fd3fb'), e(64, 52, 57, 18, '#ffe39a'), face(64, 84, 1.1))
    art('step_oven', r(10, 8, 108, 108, 24, '#8fe0c0'), r(26, 54, 76, 48, 14, '#ffb347'), face(64, 28, 1.0))
    art('step_stove', p('M18 48 L110 48 L106 88 Q104 98 94 98 L34 98 Q24 98 22 88Z', '#ff7fa5'), e(64, 48, 47, 14, '#8fd8ff'), l('M20 62 L8 62 M108 62 L120 62', INK, 9), face(64, 76, 0.9), p('M36 124 Q28 112 38 102 Q50 112 44 124Z M66 124 Q56 112 66 100 Q78 112 72 124Z M92 124 Q84 112 94 102 Q106 112 100 124Z', '#ff9f1c', N))
    # For the menu
    art('spark', p('M32 4 Q36 6 40 23 Q58 24 60 28 Q60 32 47 41 Q51 56 47 59 Q43 60 32 50 Q21 60 17 59 Q13 56 17 41 Q4 32 4 28 Q6 24 24 23 Q28 6 32 4Z', '#ffffff', N), w=64, h=64, k=1)
    art('crumb', e(32, 32, 30, 30, '#ffffff', N), w=64, h=64, k=1)
    art('brush', p('M100 8 Q112 2 120 9 Q127 17 120 29 Q104 52 86 66 L62 42 Q78 24 100 8Z', '#ffcf3a'), p('M44 50 Q74 54 79 86 Q76 122 10 120 Q2 118 8 108 Q18 98 14 82 Q16 54 44 50Z', '#38c1f5'), l('M14 110 Q24 106 28 98 M28 113 Q38 110 43 104', '#1f8fd0', 5), p('M62 40 L88 66 L80 86 L43 49Z', '#dfe7ef'), face(45, 80, 1.1, 'open'), k=3, folder='menu')
    save('.', 'icon', shade(f'<svg xmlns="http://www.w3.org/2000/svg" width="432" height="432" viewBox="0 0 128 128"><rect width="128" height="128" rx="28" fill="#ff9dbb"/><circle cx="30" cy="28" r="26" fill="#ffb3cb"/><circle cx="104" cy="100" r="30" fill="#ffb3cb"/><g transform="translate(17 17) scale(0.73)">') + re.search(r'<svg[^>]*>(.*)</svg>', (ROOT / 'menu/brush.svg').read_text(encoding='utf-8')).group(1) + '</g></svg>\n')


# --- The meadow: softer outlines in each thing's own colour, so it stays in the background ---

def blobs(circles, fill, edge, w):
    """Overlapping circles as one shape."""
    return p(to_path(unary_union([Point(x, y).buffer(q, 24) for x, y, q in circles])), fill, line(edge, w))


def meadow():
    put = dict(folder='core/meadow', k=2)
    stem = l('M60 60 Q68 130 60 198', '#2f8a3a', 13) + l('M60 60 Q68 130 60 198', '#58b84a', 7)
    leaves = p('M63 156 Q66 118 104 114 Q108 150 63 156Z', '#6bc957', line('#2f8a3a', 4)) + p('M60 180 Q18 180 16 140 Q58 138 60 180Z', '#6bc957', line('#2f8a3a', 4))
    around = lambda n, d, q, turn=0.0: [(60 + d * math.cos(turn + math.tau * i / n), 56 + d * math.sin(turn + math.tau * i / n), q) for i in range(n)]
    art('flower_1', stem, leaves, blobs(around(6, 29, 20), '#ff8fbd', '#d1508a', 4), e(60, 56, 23, 23, '#ffd84d', line('#dd9a1a', 3)), face(60, 53, 0.72), w=120, h=200, **put)
    art('flower_2', stem, leaves, blobs(around(9, 33, 13.5), '#ffffff', '#a9a3d6', 4), e(60, 56, 22, 22, '#ffc72e', line('#dd8e12', 3)), w=120, h=200, **put)
    art('flower_3', stem, leaves, p('M20 30 Q24 20 40 36 Q50 14 60 12 Q70 14 80 36 Q96 20 100 30 Q108 96 60 98 Q12 96 20 30Z', '#ff6673', line('#c9304f', 4)), l('M40 38 Q38 66 48 82 M80 38 Q82 66 72 82', '#d9415a', 4), w=120, h=200, **put)
    art('flower_4', stem, leaves, blobs(around(5, 27, 23, -math.pi / 2), '#ae8dff', '#7450d6', 4), e(60, 56, 22, 22, '#fff0a8', line('#d9b340', 3)), face(60, 53, 0.7, 'happy'), w=120, h=200, **put)
    art('grass', p('M40 80 Q34 44 8 26 Q4 16 16 18 Q34 24 42 40 Q40 18 52 4 Q58 -1 60 8 Q66 24 62 42 Q72 26 88 22 Q98 22 92 32 Q70 50 66 80Z', '#5cba48', line('#2f8a3a', 4)), w=100, h=80, **put)
    puff = [(48, 82, 28), (84, 60, 34), (128, 46, 38), (170, 64, 32), (200, 86, 24), (110, 84, 26), (150, 86, 24)]
    cloud = unary_union([Point(x, y).buffer(q, 24) for x, y, q in puff])
    d = to_path(cloud)
    lit = to_path(cloud.intersection(unary_union([Point(x - 5, y - 12).buffer(q, 24) for x, y, q in puff])))
    art('cloud', f'<path d="{d}" fill="#d3e8fa"/>', f'<path d="{lit}" fill="#ffffff"/>', l(d, '#9cc6ea', 4), w=240, h=120, **put)
    rays = ''
    for i in range(12):
        a, long = math.tau * i / 12, 61 if i % 2 else 56
        at = lambda q, turn: f'{64 + q * math.cos(a + turn):.1f} {64 + q * math.sin(a + turn):.1f}'
        rays += f'<path d="M{at(44, -0.17)} L{at(long, 0)} L{at(44, 0.17)}Z" fill="#ffb930" {line("#ffb930", 5)}/>'.replace('fill="#ffb930" stroke', 'stroke-opacity="1" fill="#ffb930" stroke')
    art('sun', '<g class="face">' + rays + '</g>', e(64, 64, 40, 40, '#ffdc4a', line('#f2a41f', 4)), k=3, folder='core/meadow')
    for i, (top, low, dot, edge) in enumerate((('#ff85b0', '#ffc0d6', '#fff0f5', '#c9407c'), ('#ffb21a', '#ffdc7a', '#fff6d6', '#c97a00'), ('#8a7bff', '#c3bbff', '#f0eeff', '#4f3fc4')), 1):
        o = line(edge, 4)
        art(f'butterfly_{i}', p('M58 72 Q18 66 20 94 Q28 122 60 88Z', low, o), p('M70 72 Q110 66 108 94 Q100 122 68 88Z', low, o),
            p('M60 70 Q50 14 22 12 Q2 16 6 44 Q12 72 60 74Z', top, o), p('M68 70 Q78 14 106 12 Q126 16 122 44 Q116 72 68 74Z', top, o),
            e(30, 38, 10, 10, dot, N), e(98, 38, 10, 10, dot, N), e(36, 92, 6, 6, dot, N), e(92, 92, 6, 6, dot, N),
            l('M58 34 Q56 18 46 12 M70 34 Q72 18 82 12', INK, 4), e(46, 12, 3.6, 3.6, INK, N), e(82, 12, 3.6, 3.6, INK, N),
            r(55, 48, 18, 58, 9, '#7d6aa8', line(INK, 3)), e(64, 44, 15, 14, '#ffe3c2', line(INK, 3)), face(64, 42, 0.5), **put)


def writing():
    """Icons for the writing games."""
    def pen(d, color, w=9):
        return l(d, INK, w + 7) + l(d, color, w)
    paper = r(6, 14, 116, 100, 18, '#fffdf8') + r(12, 58, 104, 32, 2, '#d5ecfa', N) + l('M12 90 L116 90', '#8fb8de', 4)
    art('letters', paper, pen('M42 30 L20 90 M42 30 L62 90 M28 70 L56 70', '#ff5d8f'),
        pen('M101 62 C92 52 76 58 75 75 C75 92 94 92 101 66 M103 58 L101 90', '#2b9fe6'), k=3, folder='menu')
    tiles = ''.join(r(4 + 42 * i, 72, 36, 46, 10, '#fffdf8') for i in range(3))
    art('words', e(64, 36, 27, 27, '#ffdc4a'), *[l(f'M{64 + 35 * math.cos(a):.1f} {36 + 35 * math.sin(a):.1f} L{64 + 44 * math.cos(a):.1f} {36 + 44 * math.sin(a):.1f}', '#f79a1b', 7) for a in (0, -.6, .55, math.pi, math.pi + .6, math.pi - .55)],
        face(64, 34, 0.95), tiles, l('M29 88 C24 80 14 83 16 91 C18 97 29 96 28 103 C26 111 17 110 14 105', '#ff5d8f', 6), e(64, 95, 9, 11, 'none', line('#2fae6b', 6)),
        l('M104 80 L103 104 Q103 111 110 108', '#8a63e8', 6), k=3, folder='menu')
    art('numbers', paper, pen('M27 36 L24 88', '#ff5d8f'), pen('M44 44 C48 32 68 32 68 47 C68 60 54 70 43 88 L69 88', '#2b9fe6'),
        pen('M85 41 C91 32 105 35 104 47 C103 56 95 59 91 59 C99 59 107 64 106 74 C104 90 89 92 82 83', '#2fae6b'), k=3, folder='menu')
    def sign(x, y, fill, d):
        return r(x, y, 54, 54, 14, fill) + l(d, INK, 15) + l(d, '#ffffff', 8)
    art('sums', sign(7, 9, '#ff8fab', 'M34 22 L34 50 M20 36 L48 36'), sign(67, 9, '#7cc6f5', 'M80 36 L108 36'),
        sign(7, 69, '#8fd672', 'M20 89 L48 89 M20 103 L48 103'), sign(67, 69, '#ffcf3a', 'M84 84 C89 77 103 79 102 87 C101 94 94 95 91 95 C97 95 105 98 104 104 C102 114 89 114 83 108'), k=3, folder='menu')
    flower = blobs([(50 + 21 * math.cos(math.tau * i / 6), 56 + 21 * math.sin(math.tau * i / 6), 14.5) for i in range(6)], '#ffffff', INK, 6)
    half = to_path(unary_union([Point(50 + 21 * math.cos(math.tau * i / 6), 56 + 21 * math.sin(math.tau * i / 6)).buffer(14.5, 24) for i in range(6)]).intersection(box(0, 0, 50, 128)))
    art('coloring', r(6, 8, 98, 112, 16, '#fffdf8'), flower, p(half, '#ff8fc0', N), l(half, INK), e(50, 56, 14, 14, '#ffd23f'), l('M30 104 L70 104', '#cfc3e8', 6),
        p('M112 38 L124 50 L84 102 L68 108 L70 92Z', '#4a8df0'), p('M70 92 L84 102 L68 108Z', '#ffe3c2', line(INK, 5)), k=3, folder='menu')
    art('reading', r(4, 8, 76, 40, 12, '#fffdf8'), l('M16 40 L26 17 L36 40 M20 32 L32 32 M46 17 L46 40 M46 17 C60 16 60 28 47 28 C62 28 62 41 46 40', '#8a63e8', 5.5),
        l('M42 58 C36 96 70 60 62 92 C60 100 66 102 72 100', INK, 15), l('M42 58 C36 96 70 60 62 92 C60 100 66 102 72 100', '#ff8fab', 8),
        p(star(96, 92, 31, 16), '#ffd23f'), face(96, 90, 0.8), k=3, folder='menu')
    knob = lambda x, y: Point(x, y).buffer(11, 24)
    one = unary_union([box(10, 34, 62, 86), knob(68, 60), knob(36, 28)]).difference(knob(36, 82))
    two = box(66, 56, 118, 108).difference(knob(70, 82)).union(knob(92, 50))
    art('puzzle', p(to_path(one), '#ff8fab'), face(33, 54, 0.8), p(to_path(two), '#7cc6f5'), face(97, 80, 0.8, 'happy'), k=3, folder='menu')
    art('pencil', p('M94 10 Q100 4 108 11 L117 20 Q124 28 118 34 L108 44 L84 20Z', '#ff8fb0'), p('M84 20 L108 44 L44 108 L20 84Z', '#ffcf3a'), l('M96 32 L32 96', '#f0a81e', 5),
        p('M20 84 L44 108 L10 118Z', '#ffe3c2'), p('M15 101 L27 113 L10 118Z', INK), k=3, folder='core/icons')


def city():
    """The city for the fire engine and the police car. Vehicles are seen from above and point to the right."""
    put = dict(k=1.5, folder='games/city/art')
    glass, tyre = '#bfe8ff', '#5a5270'

    def tyres(*places):
        return ''.join(r(x, y, 22, 10, 4, tyre) for x, y in places)

    def look(x, y, apart=11):
        """Eyes on the windscreen, looking ahead."""
        return '<g class="face">' + ''.join(e(x, y + k * apart, 5.5, 5, INK, N) + e(x + 2, y + k * apart - 1.5, 1.9, 1.9, '#ffffff', N) for k in (-1, 1)) + '</g>'

    art('fire_engine', tyres((22, 3), (102, 3), (22, 59), (102, 59)), r(6, 8, 100, 56, 9, '#f0485c'), r(92, 8, 50, 56, 14, '#f0485c'),
        l('M16 27 L88 27 M16 45 L88 45', INK, 9), ''.join(l(f'M{x} 27 L{x} 45', INK, 8) for x in range(24, 88, 14)),
        l('M16 27 L88 27 M16 45 L88 45', '#f3f0ff', 4), ''.join(l(f'M{x} 27 L{x} 45', '#f3f0ff', 3.5) for x in range(24, 88, 14)),
        r(116, 15, 17, 42, 7, glass), look(124, 36), l('M12 14 L84 14 M12 58 L84 58', '#ffd23f', 4), w=148, h=72, **put)
    checks = ''.join(r(28 + 12 * i, y, 12, 8, 0, '#2f7de8' if (i + k) % 2 else '#ffd23f', N) for i in range(5) for k, y in enumerate((10, 50)))
    art('police_car', tyres((20, 2), (86, 2), (20, 56), (86, 56)), r(6, 7, 118, 54, 20, '#ffffff'), checks, l('M28 18 L88 18 M28 50 L88 50', INK, 2.5),
        r(24, 20, 14, 28, 5, glass, line(INK, 4)), r(80, 17, 18, 34, 7, glass), look(89, 34, 9), l('M112 18 L116 22 M112 50 L116 46', '#ffd23f', 6), w=130, h=68, **put)
    art('racer', tyres((20, 2), (86, 2), (20, 56), (86, 56)), p('M10 10 Q60 2 100 9 Q126 14 126 34 Q126 54 100 59 Q60 66 10 58Z', '#8a63e8'),
        l('M12 29 L122 29 M12 39 L122 39', '#ffd23f', 6), r(2, 6, 14, 56, 6, '#ff8a1f'), r(30, 19, 14, 30, 5, glass, line(INK, 4)), r(74, 16, 20, 36, 8, glass), look(84, 34, 9), w=130, h=68, **put)

    def robber(arms, mood):
        shirt = r(40, 62, 48, 40, 14, '#fffdf8')
        stripes = l('M44 74 L84 74 M44 86 L84 86', INK, 6)
        return (r(44, 96, 16, 24, 7, '#5b7fc7') + r(68, 96, 16, 24, 7, '#5b7fc7') + arms + shirt + stripes
                + e(64, 42, 25, 24, '#ffd9b8') + p('M38 36 Q40 10 64 10 Q88 10 90 36 Q64 26 38 36Z', '#4bb58a') + e(64, 9, 7, 6, '#4bb58a')
                + '<g class="face">' + r(41, 35, 46, 14, 7, INK, N)
                + ''.join(e(x, 42, 5, 5.2, '#ffffff', N) + e(x + 1.5, 42, 2.6, 3, INK, N) for x in (54, 74))
                + (l('M56 56 Q64 62 72 56', INK, 3.5) if mood else l('M57 58 Q64 53 71 58', INK, 3.5)) + '</g>')
    sack = p('M92 58 Q86 50 94 46 L108 46 Q114 50 108 58 Q126 72 120 94 Q114 106 98 104 Q80 102 80 84 Q80 66 92 58Z', '#d9a066') + p(star(100, 82, 13, 6), '#ffd23f', line(INK, 3))
    arm = lambda d: l(d, INK, 17) + l(d, '#fffdf8', 9)
    art('robber', arm('M46 72 L30 88') + sack, robber(arm('M82 72 L94 60'), True), **put)
    art('robber_caught', robber(arm('M46 74 L24 48') + arm('M82 74 L104 48'), False), **put)
    art('sack', p('M56 48 Q50 40 58 36 L72 36 Q78 40 72 48 Q90 62 84 84 Q78 96 62 94 Q44 92 44 74 Q44 56 56 48Z', '#d9a066'), p(star(64, 72, 13, 6), '#ffd23f', line(INK, 3)), **put)

    def window(x, y, w=18, h=20):
        return r(x, y, w, h, 3, '#ffe9a0', line(INK, 4)) + l(f'M{x + w / 2} {y + 2} L{x + w / 2} {y + h - 2}', INK, 2.5)
    door = lambda x, y, c: r(x, y, 24, 120 - y, 5, c) + e(x + 18, (y + 122) / 2, 2.4, 2.4, INK, N)
    art('house_1', r(20, 54, 88, 66, 5, '#ffe3a6'), p('M8 60 L60 14 Q64 10 68 14 L120 60 Q120 66 114 66 L14 66 Q8 66 8 60Z', '#ff8a5c'), door(52, 84, '#7cc6f5'), window(27, 78), window(83, 78), e(64, 44, 9, 9, '#ffe9a0', line(INK, 4)), **put)
    art('house_2', r(22, 14, 84, 106, 7, '#a9c9f5'), r(15, 8, 98, 16, 6, '#7a93e0'), *[window(x, y, 16, 16) for x in (30, 56, 82) for y in (32, 58)], door(52, 86, '#ff8fab'), window(29, 88, 15, 16), window(84, 88, 15, 16), **put)
    awning = ''.join(p(f'M{14 + 20 * i} 44 L{34 + 20 * i} 44 L{34 + 20 * i} 60 Q{24 + 20 * i} 72 {14 + 20 * i} 60Z', '#ff8fab' if i % 2 == 0 else '#fffdf8', line(INK, 4)) for i in range(5))
    art('house_3', r(16, 18, 96, 102, 7, '#c9b6f2'), r(38, 6, 52, 24, 7, '#fffdf8'), p(HEART, '#ff5d8f', N).replace('<path', '<path transform="translate(54 8) scale(0.155)"'), awning, r(24, 78, 46, 28, 4, glass, line(INK, 4)), door(78, 78, '#ffd23f'), **put)
    art('house_4', r(24, 48, 80, 72, 5, '#d9534f'), l('M27 52 L27 117 M101 52 L101 117', '#fffdf8', 6), p('M12 52 L36 18 L92 18 L116 52Z', '#5d6b8a'), r(80, 6, 16, 24, 3, '#c98a6b', line(INK, 5)), door(52, 82, '#fffdf8'), window(31, 66), window(79, 66), **put)
    tree = lambda x, y, s, c: r(x - 6 * s, y + 18 * s, 12 * s, 32 * s, 4, '#b07b4f', line(INK, 5)) + blobs([(x, y - 16 * s, 24 * s), (x - 20 * s, y + 4 * s, 21 * s), (x + 20 * s, y + 4 * s, 21 * s), (x, y + 10 * s, 20 * s)], c, INK, 5)
    art('park_1', tree(42, 48, 1, '#5cba48'), tree(90, 70, 0.85, '#7ccf5a'), **put)
    art('park_2', e(64, 78, 52, 36, '#c9b48a'), e(64, 76, 42, 27, '#7cc6f5'), p('M50 70 Q48 56 60 56 Q72 56 70 68 L88 66 Q90 84 70 86 Q48 86 50 70Z', '#ffd23f', line(INK, 4)), p('M50 62 L40 66 L50 70Z', '#ff8a1f', line(INK, 3)), e(59, 64, 2.4, 2.8, INK, N), **put)
    art('tree', r(54, 74, 20, 48, 6, '#b07b4f'), blobs([(64, 30, 27), (36, 50, 25), (92, 50, 25), (64, 64, 26)], '#5cba48', INK, 6), **put)
    fur, inner = '#ff9f45', '#ffd9b8'
    art('cat', p('M92 104 Q122 100 114 72 Q110 62 104 70 Q108 88 88 90Z', fur), e(64, 92, 32, 28, fur), e(64, 98, 17, 19, '#fff3e0', N), p('M34 44 L32 8 Q34 4 40 8 L58 24Z', fur), p('M94 44 L96 8 Q94 4 88 8 L70 24Z', fur),
        e(64, 46, 36, 30, fur), l('M64 18 L64 28 M54 20 L56 28 M74 20 L72 28', '#e0702a', 5), e(50, 117, 10, 6, fur, line(INK, 4)), e(78, 117, 10, 6, fur, line(INK, 4)), face(64, 45, 1.25, 'open', '#ff7d6b'), l('M24 46 L38 49 M25 58 L38 56 M104 46 L90 49 M103 58 L90 56', INK, 2.5), **put)
    art('flame', p('M64 6 Q74 30 92 46 Q112 68 104 92 Q96 122 64 122 Q32 122 24 92 Q18 70 36 52 Q40 66 48 66 Q46 34 64 6Z', '#ff7a2f'), p('M66 52 Q86 74 84 96 Q80 116 64 116 Q46 116 44 96 Q44 82 54 76 Q58 84 62 82 Q62 66 66 52Z', '#ffd23f', N), **put)
    art('drop', p('M64 10 Q104 62 104 84 Q102 120 64 120 Q26 120 24 84 Q24 62 64 10Z', '#6fd0ff', line('#2b9fe6', 8)), k=0.4, folder='games/city/art')
    art('puff', e(64, 64, 58, 58, '#ffffff', N), k=0.6, folder='games/city/art')
    rungs = ''.join(l(f'M{x} 8 L{x} 32', INK, 9) + l(f'M{x} 8 L{x} 32', '#f3f0ff', 4) for x in range(16, 160, 18))
    rail = 'M6 8 L154 8 M6 32 L154 32'
    art('ladder', rungs, l(rail, INK, 11), l(rail, '#f3f0ff', 5), w=160, h=40, **put)

    # For the menu: seen from the front.
    def front(body, *more):
        return (r(18, 96, 24, 26, 8, tyre) + r(86, 96, 24, 26, 8, tyre) + p('M26 58 Q28 22 42 22 L86 22 Q100 22 102 58Z', body) + p('M35 56 Q37 31 46 31 L82 31 Q91 31 93 56Z', glass)
                + r(10, 54, 108, 54, 18, body) + ''.join(more) + face(64, 74, 1.35) + ''.join(e(x, 76, 10, 10, '#fff1a8') for x in (26, 102)))
    lights = lambda c: r(46, 8, 16, 15, 5, c) + r(66, 8, 16, 15, 5, c)
    art('fire', r(18, 100, 26, 22, 8, tyre), r(84, 100, 26, 22, 8, tyre), r(26, 8, 20, 14, 5, '#4a8df0'), r(82, 8, 20, 14, 5, '#4a8df0'), l('M54 6 L54 20 M74 6 L74 20 M54 12 L74 12', INK, 11), l('M54 6 L54 20 M74 6 L74 20 M54 12 L74 12', '#f3f0ff', 5),
        r(14, 20, 100, 90, 15, '#f0485c'), r(24, 29, 80, 28, 8, glass), face(64, 75, 1.35), e(28, 78, 9, 9, '#fff1a8'), e(100, 78, 9, 9, '#fff1a8'), l('M22 101 L106 101', '#ffd23f', 6), k=3, folder='menu')
    grid = ''.join(r(28 + 12 * i, y, 12, 6, 0, '#2f7de8' if (i + k) % 2 else '#ffd23f', N) for i in range(6) for k, y in enumerate((94, 100)))
    art('police', lights('#4a8df0'), front('#ffffff', grid), k=3, folder='menu')


def ambulance():
    """The ambulance, whoever needs it, and what's in its bag. A heart is its sign: the red cross is protected by law."""
    folder = 'games/city/art'
    put = dict(k=1.5, folder=folder)
    glass, tyre, yellow = '#bfe8ff', '#5a5270', '#ffe14d'
    heart = lambda x, y, s, c='#ff4d6d', edge=N: f'<g transform="translate({x - 64 * s:.2f} {y - 62 * s:.2f}) scale({s})">' + p(HEART, c, edge) + '</g>'

    # From above, pointing to the right.
    checks = ''.join(r(14 + 12 * i, y, 12, 7, 0, '#2f7de8' if (i + k) % 2 else '#4bb58a', N) for i in range(7) for k, y in enumerate((10, 55)))
    look = '<g class="face">' + ''.join(e(122, 36 + k * 10, 5.5, 5, INK, N) + e(124, 34.5 + k * 10, 1.9, 1.9, '#ffffff', N) for k in (-1, 1)) + '</g>'
    art('ambulance', ''.join(r(x, y, 22, 10, 4, tyre) for x, y in ((20, 2), (96, 2), (20, 60), (96, 60))), r(90, 9, 50, 54, 17, yellow), r(5, 7, 98, 58, 10, yellow), checks,
        r(28, 21, 40, 30, 9, '#fffdf8', line(INK, 4)), heart(48, 36, 0.17), r(112, 16, 18, 40, 7, glass), look, w=146, h=72, **put)
    art('ambulance', r(18, 100, 26, 22, 8, tyre), r(84, 100, 26, 22, 8, tyre), r(26, 8, 20, 14, 5, '#4a8df0'), r(82, 8, 20, 14, 5, '#4a8df0'),
        r(14, 18, 100, 92, 17, yellow), r(24, 30, 80, 27, 8, glass), heart(64, 20, 0.15), face(64, 75, 1.35), e(28, 78, 9, 9, '#fffdf8'), e(100, 78, 9, 9, '#fffdf8'),
        ''.join(r(22 + 12 * i, y, 12, 6, 0, '#2f7de8' if (i + k) % 2 else '#4bb58a', N) for i in range(7) for k, y in enumerate((95, 101))), k=3, folder='menu')
    pane = lambda x, y: r(x, y, 17, 16, 3, '#bfe8ff', line(INK, 4))
    art('hospital', r(8, 44, 112, 76, 7, '#fffdf8'), r(34, 20, 60, 100, 7, '#fffdf8'), r(3, 38, 34, 13, 5, '#59c9c0'), r(91, 38, 34, 13, 5, '#59c9c0'), r(28, 13, 72, 14, 6, '#59c9c0'),
        heart(64, 46, 0.28, edge=line(INK, 17)), pane(14, 60), pane(97, 60), pane(14, 88), pane(97, 88), r(46, 78, 36, 42, 5, '#59c9c0'), l('M64 80 L64 118', INK, 4), **put)

    # Whoever needs help. Knees, arms and forehead are at the same place on all of them.
    looks = {
        1: ('#ffd9b8', '#ffcf4a', '#5b8def', lambda: p('M96 40 Q124 30 116 74 Q104 70 92 56Z', '#9a5b34') , lambda: p('M35 44 Q32 12 64 12 Q96 12 93 44 Q84 24 58 28 Q42 30 35 44Z', '#9a5b34') + e(97, 42, 5, 6, '#ff5d8f', line(INK, 4))),
        2: ('#a9704a', '#4bb58a', '#ff9f45', lambda: '', lambda: blobs([(42, 27, 11), (54, 18, 12), (69, 16, 12), (83, 24, 11), (62, 24, 12)], '#3d3450', INK, 5)),
        3: ('#ffe0c4', '#a98bea', '#8a7a68', lambda: blobs([(35, 42, 10), (93, 42, 10), (36, 32, 8), (92, 32, 8)], '#e8e4f2', INK, 5), lambda: l('M42 44 L36 41 M86 44 L92 41', INK, 3)),
        4: ('#f0b98d', '#ff8fab', '#7a6fd0', lambda: p('M32 74 Q24 8 64 8 Q104 8 96 74 Q88 80 80 74 L48 74 Q40 80 32 74Z', '#e0602f'), lambda: p('M35 46 Q36 14 64 14 Q92 14 93 46 Q82 40 74 24 Q60 40 35 46Z', '#e0602f')),
    }
    for n, (skin, shirt, trousers, behind, hair) in looks.items():
        limb = lambda d: l(d, INK, 20) + l(d, skin, 11)
        for mood in ('sad', 'happy', 'smile'):
            up = mood == 'happy'
            legs = ''.join(r(x, 106, 17, 54, 7, skin, line(INK, 5)) + p(f'M{x - 5} 166 Q{x - 5} 154 {x + 8.5} 154 Q{x + 22} 154 {x + 22} 166Z', '#fffdf8', line(INK, 5)) for x in (44, 67))
            extra = '<g class="face">' + ''.join(f'<ellipse cx="{x}" cy="43" rx="10" ry="10" fill="none" stroke="{INK}" stroke-width="3"/>' for x in (52, 76)) + l('M62 42 Q64 40 66 42', INK, 3) + '</g>' if n == 3 else ''
            parts = [behind(), legs, limb('M46 82 L30 112'), limb('M82 82 L108 60') if up else limb('M82 82 L98 112'), r(41, 98, 46, 30, 10, trousers), r(40, 70, 48, 42, 15, shirt),
                     e(64, 44, 30, 28, skin), hair(), face(64, 45, 0.95, 'open' if up else mood, '#ff8f8f'), extra]
            if mood != 'smile':
                art(f'person_{n}_{mood}', *parts, w=128, h=176, **put)
            art(f'patient_{n}_{mood}', *parts, w=128, h=176, k=5, folder=folder)

    big = dict(k=3, folder=folder)
    # Where it hurts. Nothing worse than a scratch.
    art('sore_knee', e(64, 64, 46, 40, '#ff9d9d', N), l('M40 50 L62 70 M58 42 L84 66 M50 78 L68 90', '#e0405a', 9), k=2, folder=folder)
    art('sore_arm', e(64, 64, 44, 44, '#ff9d9d', N), e(64, 64, 26, 26, '#f56f86', N), l('M8 40 L20 46 M4 70 L17 69 M108 40 L120 34 M111 70 L124 73', '#e0405a', 8), k=2, folder=folder)
    art('sore_head', p('M22 104 Q18 40 64 36 Q110 40 106 104 Q64 88 22 104Z', '#ff8b93', line('#e0405a', 7)), p(star(26, 24, 18, 8), '#ffd23f', line(INK, 5)), p(star(100, 20, 16, 7), '#ffd23f', line(INK, 5)), k=2, folder=folder)
    art('sore_tears', *[p(f'M{x} 40 Q{x + 17} 68 {x + 17} 80 A17 17 0 0 1 {x - 17} 80 Q{x - 17} 68 {x} 40Z', '#8fdcff', line('#2b9fe6', 6)) for x in (22, 106)], k=2, folder=folder)
    # What helps.
    art('plaster', '<g transform="rotate(-35 64 64)">' + r(6, 42, 116, 44, 22, '#ffc48f') + r(43, 42, 42, 44, 3, '#ffe6cc', line(INK, 4)) + heart(64, 64, 0.17) + ''.join(e(x, y, 3, 3, '#c98a5c', N) for x in (22, 32, 96, 106) for y in (56, 72)) + '</g>', **big)
    art('bandage', p('M64 96 L118 96 Q124 96 124 102 L124 114 Q124 120 118 120 L60 120Z', '#fffdf8'), e(56, 70, 48, 50, '#fffdf8'), l('M56 38 Q86 40 86 70 Q84 96 56 96 Q32 94 32 70 Q34 52 56 52 Q72 54 72 70 Q70 82 56 82', '#c9bfe0', 6), e(56, 68, 5, 5, INK, N), **big)
    art('bandage_on', '<g transform="rotate(32 64 64)">' + r(26, 26, 76, 76, 14, '#fffdf8') + l('M30 46 L98 56 M30 64 L98 74 M30 82 L98 90', '#c9bfe0', 6) + heart(64, 64, 0.2) + '</g>', **big)
    flake = ''.join(f'<g transform="rotate({a} 64 76)">' + l('M64 52 L64 100 M56 58 L64 65 L72 58 M56 94 L64 87 L72 94', '#ffffff', 5) + '</g>' for a in (0, 60, 120))
    art('ice', r(46, 6, 36, 22, 8, '#4a8df0'), p('M46 30 L82 30 Q88 40 104 48 Q122 60 118 88 Q112 122 64 122 Q16 122 10 88 Q6 60 24 48 Q40 40 46 30Z', '#7fd0ff'), flake, **big)
    brown, light = '#c98a55', '#f3d3a8'
    art('teddy', ''.join(e(x, 22, 15, 15, brown) + e(x, 22, 7, 7, light, N) for x in (36, 92)), ''.join(e(x, 114, 17, 11, brown) for x in (38, 90)), e(64, 90, 34, 31, brown), e(64, 94, 20, 20, light, N),
        e(24, 82, 12, 17, brown), e(104, 82, 12, 17, brown), e(64, 42, 36, 31, brown), e(64, 53, 17, 12, light, N), '<g class="face">' + e(50, 38, 4.5, 5.5, INK, N) + e(78, 38, 4.5, 5.5, INK, N) + e(64, 48, 6, 4.5, INK, N) + l('M56 55 Q64 62 72 55', INK, 3) + '</g>',
        p('M64 74 L48 66 L48 82Z', '#ff5d8f', line(INK, 4)), p('M64 74 L80 66 L80 82Z', '#ff5d8f', line(INK, 4)), **big)
    # What they are thinking of.
    art('bubble', blobs([(64, 40, 30), (36, 52, 26), (92, 52, 26), (48, 74, 27), (80, 74, 27)], '#ffffff', INK, 4), e(104, 106, 9, 8, '#ffffff', line(INK, 4)), e(120, 118, 5, 5, '#ffffff', line(INK, 3.5)), k=3, folder=folder)


def night():
    """Getting ready for bed: three animals, all with the same body so that all clothes fit, and what they need."""
    folder = 'games/night/art'
    pal = dict(w=128, h=176, k=5, folder=folder)
    big = dict(k=3, folder=folder)
    thin = line(INK, 4)
    heart = lambda x, y, s, c='#ff5d8f', edge=N: f'<g transform="translate({x - 64 * s:.2f} {y - 62 * s:.2f}) scale({s})">' + p(HEART, c, edge) + '</g>'
    animals = {
        'bear': ('#d79a5f', '#fbe3c0', '#ff9f8a'),
        'rabbit': ('#e6def3', '#ffffff', '#ffa9c2'),
        'cat': ('#ffae57', '#fff0dc', '#ff9f8a'),
    }

    def ears(name, x, y, s):
        """Behind the head, whose middle this is."""
        fur, light, pink = animals[name]
        if name == 'bear':
            return ''.join(e(x + k * 28 * s, y - 25 * s, 13 * s, 13 * s, fur) + e(x + k * 28 * s, y - 25 * s, 6.5 * s, 6.5 * s, light, N) for k in (-1, 1))
        if name == 'rabbit':
            return ''.join(f'<g transform="rotate({k * 9} {x + k * 17 * s:.1f} {y - 20 * s:.1f})">' + e(x + k * 17 * s, y - 31 * s, 9.5 * s, 18 * s, fur) + e(x + k * 17 * s, y - 30 * s, 4.5 * s, 12 * s, pink, N) + '</g>' for k in (-1, 1))
        return ''.join(p(f'M{x + k * 34 * s:.1f} {y - 6 * s:.1f} L{x + k * 32 * s:.1f} {y - 42 * s:.1f} L{x + k * 8 * s:.1f} {y - 26 * s:.1f}Z', fur)
            + p(f'M{x + k * 28 * s:.1f} {y - 18 * s:.1f} L{x + k * 27 * s:.1f} {y - 33 * s:.1f} L{x + k * 16 * s:.1f} {y - 25 * s:.1f}Z', pink, N) for k in (-1, 1))

    def stripes(name, x, y, s):
        if name != 'cat':
            return ''
        return l(f'M{x} {y - 28 * s:.1f} L{x} {y - 18 * s:.1f} M{x - 9 * s:.1f} {y - 26 * s:.1f} L{x - 8 * s:.1f} {y - 19 * s:.1f} M{x + 9 * s:.1f} {y - 26 * s:.1f} L{x + 8 * s:.1f} {y - 19 * s:.1f}', '#dd7f22', 4 * s)

    for name, (fur, light, pink) in animals.items():
        limb = lambda d, wide=13: l(d, INK, wide + 9) + l(d, fur, wide)
        tail = l('M84 128 Q116 134 112 104 Q110 92 118 88', INK, 17) + l('M84 128 Q116 134 112 104 Q110 92 118 88', fur, 8) if name == 'cat' else ''
        art(name + '_body', tail, limb('M54 126 L54 156'), limb('M74 126 L74 156'), ''.join(e(x, 163, 13, 8.5, fur) for x in (51, 77)),
            limb('M47 95 L29 119'), limb('M81 95 L99 119'), r(42, 80, 44, 56, 20, fur), e(64, 112, 14, 17, light, N), **pal)
        for mood in ('smile', 'happy', 'sleep', 'yawn'):
            parts = [ears(name, 64, 54, 1), e(64, 54, 36, 30, fur), stripes(name, 64, 54, 1), e(64, 65, 17, 12, light, N)]
            look = [e(64 + k * 25, 63, 6, 4, pink, N) for k in (-1, 1)]
            for k in (-1, 1):
                x = 64 + k * 15
                if mood == 'smile':
                    look += [e(x, 52, 4.8, 6.2, INK, N), e(x + 1.5, 49.8, 1.9, 2.2, '#ffffff', N)]
                elif mood == 'happy':
                    look.append(l(f'M{x - 5} 54 Q{x} 45 {x + 5} 54', INK, 3.6))
                else:
                    look.append(l(f'M{x - 5} 51 Q{x} 57 {x + 5} 51', INK, 3.6))
            look.append(e(64, 59.5, 4.6, 3.3, INK, N))
            look.append(e(64, 70, 6.5, 6.5, '#c9304f', line(INK, 3)) if mood == 'yawn' else l('M57 65 Q60.5 70 64 65.5 Q67.5 70 71 65', INK, 3.2))
            if name == 'cat':
                look.append(l('M44 64 L33 62 M44 69 L34 71 M84 64 L95 62 M84 69 L94 71', INK, 2.2))
            art(f'{name}_{mood}', *parts, '<g class="face">' + ''.join(look) + '</g>', **pal)

        # The face up close: saying "iii" to show all its teeth, with water in its cheeks, and with clean teeth.
        # No dark, wide open mouth: that was scary.
        for mood in ('open', 'rinse', 'grin'):
            eyes, cheek = '', (13, 9)
            for k in (-1, 1):
                x = 100 + k * 33
                eyes += e(x, 68, 10, 12.5, INK, N) + e(x + 3.2, 63.5, 4.4, 5, '#ffffff', N) + e(x - 3.5, 73, 2.2, 2.4, '#ffffff', N) if mood == 'open' else l(f'M{x - 10} 72 Q{x} 55 {x + 10} 72', INK, 6)
            if mood == 'rinse':
                cheek = (19, 17)
                mouth = e(100, 118, 8, 6.5, '#e8748a', line(INK, 5))
            else:
                lips = 'M58 102 Q100 114 142 102 Q151 101 150 110 C146 138 127 154 100 154 C73 154 54 138 50 110 Q49 101 58 102Z'
                mouth = p(lips, '#ffffff') + l('M57 126 Q100 139 143 126 M71 110 L73 143 M90 112 L90.5 150 M110 112 L109.5 150 M129 110 L127 143', '#d9d1e8', 2.6) + p(lips, 'none')
            whiskers = l('M34 104 L10 98 M34 116 L11 120 M166 104 L190 98 M166 116 L189 120', INK, 4) if name == 'cat' else ''
            art(f'{name}_{mood}', f'<g transform="translate(0 44)">' + ears(name, 100, 98, 2.15) + e(100, 98, 84, 72, fur) + stripes(name, 100, 94, 2.0) + e(100, 122, 64, 46, light, N) + '<g class="face">' + ''.join(e(100 + k * 61, 95, *cheek, pink, N) for k in (-1, 1)) + eyes + e(100, 82, 9, 6, INK, N) + whiskers + '</g>' + mouth + '</g>', w=200, h=220, k=5, folder=folder)

        # The paws over the basin, seen from above. The sleeves are those of the shirt.
        shirt = {'bear': '#4bb58a', 'rabbit': '#ff8fab', 'cat': '#5b8def'}[name]
        trousers = {'bear': '#5b7fd0', 'rabbit': '#8f7fe0', 'cat': '#e05f6e'}[name]
        art(name + '_paws', ''.join(f'<g transform="rotate({k * -14} {120 + k * 52} 90)">' + r(120 + k * 52 - 25, 70, 50, 100, 12, fur) + e(120 + k * 52, 56, 38, 42, fur)
            + l(f'M{120 + k * 52 - 13} 20 L{120 + k * 52 - 11} 36 M{120 + k * 52 + 13} 20 L{120 + k * 52 + 11} 36', INK, 4) + r(120 + k * 52 - 33, 116, 66, 60, 14, shirt) + '</g>' for k in (-1, 1)), w=240, h=170, k=4, folder=folder)

        # Clothes are cut out of the same picture as the body: 96 x 90, from 16, 76.
        wear = lambda what, *parts: art(what, '<g transform="translate(-16 -76)">' + ''.join(parts) + '</g>', w=96, h=90, k=5, folder=folder)
        sleeve = lambda d, c: l(d, INK, 28) + l(d, c, 18)
        wear(name + '_shirt', sleeve('M48 94 L38 107', shirt), sleeve('M80 94 L90 107', shirt), r(39, 81, 50, 42, 14, shirt), {'bear': lambda: p(star(64, 103, 11, 5), '#ffd23f', line(INK, 3)), 'rabbit': lambda: heart(64, 103, 0.16, '#fffdf8', line(INK, 18)), 'cat': lambda: e(64, 102, 9, 9, '#ffd23f', line(INK, 3))}[name]())
        wear(name + '_trousers', sleeve('M53 126 L53 145', trousers), sleeve('M75 126 L75 145', trousers), r(39, 112, 50, 22, 9, trousers), l('M64 124 L64 138', INK, 4))

    # Pyjamas. All of them fit everybody.
    def pyjamas(n, c, edge, mark):
        sleeve = lambda d: l(d, INK, 28) + l(d, c, 18)
        parts = [sleeve('M53 124 L53 150'), sleeve('M75 124 L75 150'), r(39, 110, 50, 24, 9, c), l('M64 126 L64 144', INK, 4), sleeve('M48 94 L34 113'), sleeve('M80 94 L94 113'), r(38, 81, 52, 46, 14, c),
            p('M52 82 L64 94 L76 82', edge, line(INK, 4)), ''.join(e(64, y, 2.6, 2.6, INK, N) for y in (103, 115)), ''.join(mark(x, y) for x, y in ((50, 101), (78, 101), (49, 117), (79, 117), (53, 143), (75, 143)))]
        art(f'pyjamas_{n}', '<g transform="translate(-16 -76)">' + ''.join(parts) + '</g>', w=96, h=90, k=5, folder=folder)
        art(f'cap_{n}', p('M14 74 Q18 18 62 10 Q104 8 112 62 Q98 46 86 44 Q94 58 98 76Z', c), ''.join(mark(x, y) for x, y in ((40, 48), (62, 30), (70, 58))), r(8, 68, 98, 22, 11, '#fffdf8'), e(112, 68, 13, 13, '#fffdf8'), w=128, h=96, k=3, folder=folder)
    pyjamas(1, '#4f6fd6', '#ffe28a', lambda x, y: p(star(x, y, 6, 2.8), '#ffe14d', N))
    pyjamas(2, '#ff9dbb', '#fffdf8', lambda x, y: heart(x, y, 0.09, '#e8375f'))
    pyjamas(3, '#6fcf97', '#fff1a8', lambda x, y: e(x, y, 4.5, 4.5, '#fffdf8', N))

    # In the bathroom
    art('toothbrush', r(64, 24, 170, 18, 9, '#4aa8f0'), r(150, 24, 60, 18, 9, '#ffd23f', thin), r(6, 24, 74, 18, 9, '#4aa8f0'), r(12, 6, 62, 22, 5, '#fffdf8'), l('M24 10 L24 24 M37 10 L37 24 M50 10 L50 24 M62 10 L62 24', '#a9d8ff', 5), w=240, h=48, **big)
    art('paste', p('M8 30 Q4 16 16 14 Q20 4 32 10 Q42 2 52 10 Q66 6 68 18 Q78 22 72 30Z', '#7fe0c8', thin), l('M20 22 Q32 14 44 22 T64 22', '#ffffff', 5), w=80, h=36, **big)
    art('tube', p('M30 150 L30 132 L70 132 L70 150Z', '#fffdf8'), p('M10 14 L90 14 L82 110 Q80 134 50 134 Q20 134 18 110Z', '#7fe0c8'), r(6, 6, 88, 18, 6, '#ff7fa5'), p('M15 78 Q32 68 50 78 T85 78 L83 98 Q66 108 50 98 T17 98Z', '#fffdf8', N), face(50, 52, 1.0), w=100, h=156, **big)
    art('glass', p('M16 10 L84 10 L74 112 Q72 120 64 120 L36 120 Q28 120 26 112Z', '#e6f7ff'), p('M20 38 Q36 30 50 38 T80 38 L73 108 Q72 115 64 115 L36 115 Q28 115 27 108Z', '#79cffb', N), heart(50, 76, 0.24, '#ff7fa5', line(INK, 14)), w=100, h=128, **big)
    art('dirt_1', p('M20 30 Q30 8 56 18 Q88 8 98 34 Q120 50 100 72 Q92 98 60 90 Q28 100 22 72 Q4 52 20 30Z', '#b7c94a', line('#8b9b2c', 6)), e(48, 46, 8, 7, '#dbe67f', N), e(78, 64, 6, 5, '#8b9b2c', N), w=120, h=104, k=1.5, folder=folder)
    art('dirt_2', p('M18 40 Q22 12 52 16 Q80 4 100 28 Q116 56 92 74 Q80 96 56 86 Q22 92 18 64Z', '#8a5a3c', line('#643d26', 6)), l('M38 40 Q50 30 62 34', '#b98261', 6), w=120, h=104, k=1.5, folder=folder)
    art('dirt_3', p('M50 92 L50 62 L68 62 L68 92Z', '#a5cf6a', line('#4f8a34', 5)), blobs([(36, 48, 20), (60, 34, 24), (84, 48, 20)], '#63b047', '#4f8a34', 5), w=120, h=104, k=1.5, folder=folder)
    art('foam', e(32, 32, 27, 27, '#ffffff', line('#a9cfe8', 4)), e(23, 23, 7, 6, '#e3f5ff', N), w=64, h=64, k=2, folder=folder)
    art('drop', p('M32 4 Q54 32 54 42 A22 20 0 0 1 10 42 Q10 32 32 4Z', '#8fdcff', line('#2b9fe6', 5)), w=64, h=66, k=1, folder=folder)
    bowl = p('M26 124 Q28 172 54 180 L54 194 L106 194 L106 180 Q132 172 134 124Z', '#fffdf8')
    tank = r(28, 16, 104, 112, 14, '#fffdf8')
    art('toilet_closed', tank, face(80, 50, 1.2), bowl, e(80, 122, 56, 20, '#bfe3ff'), l('M40 118 Q80 104 120 118', '#ffffff', 5), w=160, h=200, k=4, folder=folder)
    art('toilet_open', tank, r(34, 34, 92, 92, 40, '#bfe3ff'), bowl, e(80, 124, 56, 21, '#bfe3ff'), e(80, 125, 37, 12, '#79cffb', thin), w=160, h=200, k=4, folder=folder)
    art('flush', r(4, 4, 56, 30, 14, '#ffd23f'), w=64, h=40, **big)
    art('swirl', l('M14 26 Q14 8 50 8 Q88 8 88 26 Q88 42 52 42 Q26 42 26 28 Q28 18 50 18 Q70 18 70 27 Q66 33 52 32', '#ffffff', 6), w=100, h=50, **big)
    art('roll', r(8, 6, 104, 14, 7, '#c9bfe0'), r(18, 20, 84, 66, 18, '#fffdf8'), l('M30 32 L90 32', '#d9d0ea', 5), w=120, h=92, **big)
    art('sheet', p('M10 4 L74 4 L74 84 Q64 92 53 84 Q42 92 32 84 Q20 92 10 84Z', '#fffdf8'), l('M12 32 L72 32 M12 58 L72 58', '#d9d0ea', 4), heart(42, 18, 0.1, '#ffb3c7'), heart(42, 45, 0.1, '#ffb3c7'), heart(42, 71, 0.1, '#ffb3c7'), w=84, h=94, **big)
    art('basin', p('M10 34 L310 34 Q304 150 160 150 Q16 150 10 34Z', '#fffdf8'), e(160, 36, 152, 28, '#fffdf8'), e(160, 38, 128, 19, '#bfe8ff', thin), w=320, h=158, k=4, folder=folder)
    art('faucet', l('M60 116 L60 52 Q60 24 92 24 Q122 24 122 52 L122 66', INK, 32), l('M60 116 L60 52 Q60 24 92 24 Q122 24 122 52 L122 66', '#c9d4e6', 21), r(8, 36, 44, 24, 12, '#ff7fa5'), r(38, 104, 44, 18, 6, '#a9b7d0'), w=144, h=128, **big)
    art('soap', r(8, 16, 112, 72, 30, '#ff9dbb'), e(64, 52, 42, 24, '#ffc2d4', N), face(64, 48, 1.1), w=128, h=100, **big)
    for n, c in ((1, '#9bd15a'), (2, '#b98ae6'), (3, '#ffb347')):
        art(f'germ_{n}', ''.join(l(f'M64 64 L{64 + 52 * math.cos(a):.0f} {64 + 52 * math.sin(a):.0f}', INK, 15) + l(f'M64 64 L{64 + 52 * math.cos(a):.0f} {64 + 52 * math.sin(a):.0f}', c, 6) for a in [math.tau * i / 7 + n for i in range(7)]), e(64, 64, 38, 36, c), face(64, 60, 1.2, 'open'), k=2, folder=folder)
    # The same size, so that the towel hangs right when both are in the same place
    art('towel_rack', r(4, 6, 112, 12, 6, '#c9bfe0'), w=120, h=134, **big)
    art('towel', r(16, 4, 88, 124, 10, '#ffd97a'), l('M20 100 L100 100 M20 110 L100 110', '#ff9f45', 5), heart(60, 56, 0.26, '#ff7fa5'), w=120, h=134, **big)
    art('mirror', r(8, 8, 224, 144, 34, '#ffc48f'), r(24, 22, 192, 116, 22, '#d8f1fb', thin), l('M56 104 L96 54 M80 112 L104 82', '#ffffff', 9), w=240, h=160, **big)
    art('duck', p('M20 74 Q6 58 12 44 Q28 58 46 54 Q36 14 68 12 Q98 12 98 44 Q114 58 108 82 Q100 106 62 106 Q28 106 20 74Z', '#ffd23f'), p('M94 34 L122 40 Q118 54 96 50Z', '#ff9f1c'), '<g class="face">' + e(80, 34, 5, 6.5, INK, N) + e(81.5, 31.5, 2, 2.3, '#ffffff', N) + e(72, 48, 6, 4, '#ff9f45', N) + '</g>', l('M42 76 Q58 92 76 78', '#d99a00', 5), w=128, h=112, **big)

    # In the bedroom
    pane = lambda sky, *inside: [r(8, 8, 184, 184, 26, '#fffdf8'), '<g class="face">' + r(24, 24, 152, 152, 14, sky, thin) + '</g>', *inside, l('M100 26 L100 174 M26 100 L174 100', INK, 11), l('M100 26 L100 174 M26 100 L174 100', '#fffdf8', 5)]
    art('window_evening', *pane('#ff9e8a', r(26, 88, 148, 86, 10, '#ffc48f', N), e(58, 150, 24, 24, '#ffe28a', N), p('M26 160 Q60 132 100 156 Q140 128 174 154 L174 166 Q174 174 166 174 L34 174 Q26 174 26 166Z', '#7a8fc9', N)), w=200, h=200, **big)
    art('window_night', *pane('#27306b', *[p(star(x, y, a, a * .45), '#ffef9e', N) for x, y, a in ((48, 54, 6), (78, 82, 4.5), (84, 44, 3.5), (52, 122, 4.5), (122, 116, 4), (156, 128, 5.5))], p('M26 160 Q60 132 100 156 Q140 128 174 154 L174 166 Q174 174 166 174 L34 174 Q26 174 26 166Z', '#161c47', N)), w=200, h=200, **big)
    art('moon', p('M78 10 A54 54 0 1 0 118 78 A44 44 0 0 1 78 10Z', '#ffe89a'), '<g class="face">' + l('M34 66 Q40 72 46 66 M60 74 Q66 80 72 74', INK, 4) + l('M44 86 Q50 93 57 89', INK, 4) + '</g>', **big)
    wood, dark = '#d99a63', '#b87843'
    art('bed', r(12, 6, 176, 110, 34, wood), heart(100, 34, 0.24, '#ffd9b0', line(INK, 14)), r(20, 72, 160, 158, 20, '#fffdf8'), r(42, 62, 116, 62, 27, '#d6ecff'), l('M58 108 Q100 118 142 108', '#a9cfe8', 4), w=200, h=240, k=4, folder=folder)
    art('bed_foot', r(10, 6, 180, 40, 16, wood), l('M30 26 L170 26', dark, 5), w=200, h=52, k=4, folder=folder)
    patches = ''.join(r(14 + 28 * (i % 6), 32 + 28 * (i // 6), 28, 28, 3, ('#8fb4ff', '#ffc2d4', '#fff1a8', '#a8e6cf')[(i + i // 6 * 3) % 4], line('#ffffff', 3)) for i in range(18))
    art('blanket', r(10, 8, 176, 112, 18, '#8fb4ff'), patches, f'<rect x="10" y="8" width="176" height="112" rx="18" fill="none" {S}/>', r(6, 6, 184, 30, 14, '#fffdf8'), w=196, h=126, k=4, folder=folder)
    art('table', r(14, 20, 100, 90, 12, wood), r(6, 8, 116, 20, 9, '#e8b07a'), r(28, 42, 72, 28, 7, '#e8b07a', thin), e(64, 56, 5, 5, INK, N), l('M28 110 L28 122 M100 110 L100 122', INK, 10), **big)
    for n, shade_color, glow in (('on', '#ffe14d', 1), ('off', '#a99be0', 0)):
        art('lamp_' + n, r(56, 78, 16, 32, 5, '#fffdf8'), r(34, 104, 60, 16, 8, '#ff7fa5'), p('M42 10 L86 10 L112 80 Q64 94 16 80Z', shade_color), face(64, 52, 1.1) if glow else '<g class="face">' + l('M45 52 Q51 58 57 52 M71 52 Q77 58 83 52 M58 62 Q64 68 70 62', INK, 4) + '</g>', **big)
    art('basket', p('M10 40 L150 40 L136 122 Q134 132 124 132 L36 132 Q26 132 24 122Z', '#eebc7c'), l('M18 66 L142 66 M22 92 L138 92 M50 44 L56 128 M80 44 L80 128 M110 44 L104 128', '#c98a4a', 5), r(4, 28, 152, 22, 10, '#e3a765'), w=160, h=138, **big)
    art('rail', r(20, 16, 560, 16, 8, '#c98a4a'), ''.join(e(x, 24, 14, 14, '#ffd23f') for x in (20, 580)), w=600, h=44, **big)
    art('hanger', l('M64 30 Q64 8 78 10 Q88 14 78 26 L64 38 L14 66 L114 66 L64 38', INK, 9), l('M64 30 Q64 8 78 10 Q88 14 78 26 L64 38 L14 66 L114 66 L64 38', '#e3a765', 4), w=128, h=74, **big)
    art('shelf', r(4, 4, 152, 18, 8, wood), w=160, h=26, **big)
    art('rug', e(200, 40, 192, 34, '#ffc8dd'), e(200, 40, 150, 24, '#ffe3ee', N), e(200, 40, 104, 15, '#ffc8dd', N), w=400, h=80, **big)
    art('toy_dino', p('M20 108 Q14 76 38 66 Q40 40 60 30 Q66 6 94 10 Q120 14 118 36 Q114 52 90 52 Q100 78 94 108 L78 108 L76 96 L52 96 L50 108Z', '#6fcf97'), p('M42 58 L30 46 L48 42 L44 26 L62 26', '#ffb347', line(INK, 5)), '<g class="face">' + e(92, 26, 4.5, 5.5, INK, N) + e(93.5, 24, 1.8, 2, '#ffffff', N) + l('M98 40 Q106 42 110 36', INK, 3.4) + e(84, 38, 5, 3.4, '#ff8fa3', N) + '</g>', e(72, 78, 13, 16, '#d6f5dd', N), **big)
    art('toy_octopus', ''.join(l(f'M{x} 74 Q{x + a} 96 {x + b} 112', INK, 22) + l(f'M{x} 74 Q{x + a} 96 {x + b} 112', '#a98bea', 13) for x, a, b in ((38, -16, -20), (54, -6, -4), (74, 6, 4), (90, 16, 20))), e(64, 50, 44, 42, '#a98bea'), face(64, 52, 1.4), e(44, 24, 6, 5, '#d3c2fb', N), e(82, 20, 5, 4, '#d3c2fb', N), **big)

    # How far she has come
    art('step_teeth', p('M22 46 Q20 14 46 16 Q64 24 82 16 Q108 14 106 46 Q104 72 96 100 Q90 122 80 112 L72 84 Q64 74 56 84 L48 112 Q38 122 32 100 Q24 72 22 46Z', '#ffffff'), face(64, 46, 1.15), **big)
    art('step_toilet', r(30, 6, 68, 46, 10, '#fffdf8'), p('M22 64 Q24 98 44 104 L44 120 L84 120 L84 104 Q104 98 106 64Z', '#fffdf8'), e(64, 62, 44, 15, '#79cffb'), face(64, 88, 0.95), **big)
    art('step_hands', r(8, 40, 112, 72, 30, '#ff9dbb'), face(64, 74, 1.2), e(34, 28, 15, 15, '#e3f5ff', thin), e(66, 20, 11, 11, '#e3f5ff', thin), e(94, 30, 13, 13, '#e3f5ff', thin), **big)
    art('step_clothes', '<g transform="translate(-22 -48) scale(1.34)">' + l('M48 60 L30 82', INK, 24) + l('M80 60 L98 82', INK, 24) + l('M48 60 L30 82', '#4f6fd6', 16) + l('M80 60 L98 82', '#4f6fd6', 16) + r(38, 46, 52, 66, 12, '#4f6fd6') + p('M52 47 L64 59 L76 47', '#ffe28a', line(INK, 4)) + ''.join(p(star(x, y, 7, 3.3), '#ffe14d', N) for x, y in ((51, 76), (77, 72), (56, 98), (78, 98))) + '</g>', **big)
    moon = '<g transform="translate(4 4) scale(0.94)">' + p('M78 10 A54 54 0 1 0 118 78 A44 44 0 0 1 78 10Z', '#ffe89a') + '<g class="face">' + l('M34 66 Q40 72 46 66 M60 74 Q66 80 72 74', INK, 4) + l('M44 86 Q50 93 57 89', INK, 4) + '</g></g>'
    art('step_bed', moon, p(star(100, 32, 15, 7), '#ffffff', line(INK, 5)), **big)
    art('night', e(64, 64, 58, 58, '#3b4691'), '<g transform="translate(12 14) scale(0.8)">' + p('M78 10 A54 54 0 1 0 118 78 A44 44 0 0 1 78 10Z', '#ffe89a') + '<g class="face">' + l('M34 66 Q40 72 46 66 M60 74 Q66 80 72 74', INK, 5) + l('M44 86 Q50 93 57 89', INK, 5) + '</g></g>', p(star(94, 40, 13, 6), '#ffffff', line(INK, 4)), k=3, folder='menu')


def shop():
    """The three shops, what they sell, the till and the money. The customers are the people from the ambulance."""
    big = dict(k=3, folder='games/shop/art')
    thin = line(INK, 4)
    metal, wood = '#dfe7ef', '#e3a765'
    group = lambda x, y, s, *parts: f'<g transform="translate({x} {y}) scale({s})">' + ''.join(parts) + '</g>'

    # Ice cream
    pear = p('M64 14 Q82 14 84 42 Q112 62 104 92 Q94 118 64 118 Q34 118 24 92 Q16 62 44 42 Q46 14 64 14Z', '#b5dc5a') + l('M64 16 Q64 4 74 0', '#8a5a34', 9)
    orange = e(64, 66, 50, 50, '#ff9f2e') + p('M64 20 Q80 0 104 10 Q92 30 64 20Z', '#5bb537', line(INK, 5))
    vanilla = ''.join(f'<g transform="rotate({72 * i} 64 64)">' + e(64, 32, 17, 28, '#fffdf8', line(INK, 5)) + '</g>' for i in range(5)) + e(64, 64, 15, 15, '#ffd23f', line(INK, 5))
    strawberry = p('M64 120 C18 92 4 50 24 32 C42 20 56 28 64 34 C72 28 86 20 104 32 C124 50 110 92 64 120Z', '#ff4766') + p('M64 42 Q48 46 32 32 Q40 22 50 22 Q50 8 64 4 Q78 8 78 22 Q88 22 96 32 Q80 46 64 42Z', '#5bb537', line(INK, 5))
    blueberry = e(64, 66, 50, 50, '#4a6cf7') + p(star(66, 52, 21, 10), '#2b3a99', line('#2b3a99', 5))
    chocolate = r(14, 24, 100, 80, 12, '#9a5f3c') + l('M64 26 L64 102 M16 64 L112 64', INK, 5)
    for name, color, sign in (('vanilla', '#fff0b3', vanilla), ('chocolate', '#a56a45', chocolate), ('strawberry', '#ff9dbb', strawberry),
                              ('pear', '#c3e88d', pear), ('blueberry', '#9d8cf0', blueberry), ('orange', '#ffb95e', orange)):
        art('scoop_' + name, p('M10 62 Q10 8 60 8 Q110 8 110 62 Q118 74 108 82 Q100 88 92 80 Q86 94 74 90 Q66 88 62 82 Q54 98 42 90 Q34 86 32 80 Q22 90 12 82 Q2 74 10 62Z', color), w=120, h=100, **big)
        art('tub_' + name, p('M14 52 Q14 30 34 32 Q44 12 66 20 Q86 6 106 22 Q130 16 134 34 Q148 38 146 54Z', color), p('M6 48 L154 48 L146 118 Q145 126 136 126 L24 126 Q15 126 14 118Z', metal), e(80, 88, 28, 28, '#fffdf8', thin), group(57.6, 65.6, 0.35, sign), w=160, h=132, **big)
    art('cone', p('M8 12 L92 12 Q96 14 94 20 L56 126 Q50 134 44 126 L6 20 Q4 14 8 12Z', '#f0bd72'), l('M26 16 L62 104 M50 16 L72 76 M74 16 L38 104 M50 16 L28 76', '#c98a3d', 4), w=100, h=136, **big)
    art('holder', p('M26 20 L114 20 L126 60 Q126 68 118 68 L22 68 Q14 68 14 60Z', '#8fd8ff'), e(70, 20, 46, 13, '#d6f1fd'), e(70, 21, 28, 7, '#5a9fd0', N), w=140, h=76, **big)
    art('top_sauce', p('M14 50 Q14 6 60 6 Q106 6 106 50 Q106 62 98 62 Q90 62 88 50 Q84 74 74 74 Q64 74 64 54 Q56 60 52 54 Q48 66 40 66 Q32 66 30 50 Q28 60 22 60 Q14 60 14 50Z', '#7d4a2f'), w=120, h=80, **big)
    art('top_sprinkles', *[l(f'M{x} {y} l{a} {b}', INK, 11) + l(f'M{x} {y} l{a} {b}', c, 6.5) for x, y, a, b, c in ((24, 40, 6, -8, '#ff4d6d'), (40, 20, 9, 4, '#4cc9f0'), (62, 14, 9, -2, '#ffd23f'), (84, 24, 4, 9, '#8ac926'), (98, 44, 2, 9, '#b36bf0'), (44, 42, 9, 2, '#8ac926'), (66, 34, 5, 8, '#ff4d6d'), (28, 60, 8, 3, '#ffd23f'), (56, 62, 8, -5, '#b36bf0'), (80, 54, 8, 4, '#4cc9f0'))], w=120, h=80, **big)
    art('top_cherry', l('M32 34 Q34 14 50 6', INK, 9), l('M32 34 Q34 14 50 6', '#63b83b', 4), e(32, 50, 24, 23, '#e8173d'), w=64, h=78, **big)
    wafer = r(14, 6, 24, 116, 9, '#f0bd72') + l('M16 34 L36 22 M16 58 L36 46 M16 82 L36 70 M16 106 L36 94', '#a8662f', 5)
    art('top_wafer', wafer, w=52, h=128, **big)
    art('jar_sprinkles', r(20, 40, 88, 94, 18, '#d6f1fd'), *[l(f'M{x} {y} l{a} {b}', c, 8) for x, y, a, b, c in ((34, 112, 8, 6, '#ff4d6d'), (54, 116, 9, -4, '#ffb703'), (76, 112, 8, 5, '#4cc9f0'), (92, 104, 2, -9, '#8ac926'), (36, 98, 9, -3, '#b36bf0'), (62, 100, 8, 5, '#8ac926'), (82, 96, -8, 3, '#ff4d6d'))], p('M20 46 Q20 10 64 10 Q108 10 108 46Z', '#ff7fa5'), *[e(x, y, 4, 4, INK, N) for x, y in ((46, 28), (64, 22), (82, 28))], face(64, 66, 1.0), w=128, h=142, **big)
    art('jar_sauce', p('M56 8 L72 8 L78 40 L50 40Z', '#ffd23f'), r(24, 38, 80, 96, 22, '#7d4a2f'), r(34, 58, 60, 56, 16, '#ffe3c2', thin), face(64, 82, 1.0), w=128, h=142, **big)
    art('jar_cherry', r(16, 34, 96, 100, 20, '#ffe0e8'), *[e(x, y, 14, 14, '#e8173d', thin) for x, y in ((38, 114), (66, 116), (92, 112), (50, 94), (80, 92))], r(22, 10, 84, 28, 10, '#5bb537'), face(64, 60, 1.0), w=128, h=142, **big)
    art('jar_wafer', *[group(x, y, 0.72, f'<g transform="rotate({a} 26 64)">' + wafer + '</g>') for x, y, a in ((20, 0, -10), (70, 2, 12), (46, -2, 0))], p('M18 56 L110 56 L100 126 Q99 134 90 134 L38 134 Q29 134 28 126Z', '#8fd8ff'), face(64, 92, 1.0), w=128, h=142, **big)

    # Vegetables and fruit
    art('cucumber', p('M22 20 Q90 2 168 20 Q184 38 168 56 Q90 74 22 56 Q6 38 22 20Z', '#5fb548'), l('M40 28 L60 25 M84 24 L108 24 M130 27 L150 30 M50 46 L74 49 M100 50 L126 48', '#a6dc7f', 5), w=190, h=76, **big)
    art('apple', p('M64 34 Q92 16 110 36 Q128 62 104 102 Q90 122 64 114 Q38 122 24 102 Q0 62 18 36 Q36 16 64 34Z', '#f2495c'), l('M64 36 Q62 18 72 8', INK, 11), l('M64 36 Q62 18 72 8', '#8a5a34', 5), p('M74 20 Q88 2 108 10 Q100 28 74 20Z', '#5bb537', line(INK, 5)), w=128, h=124, **big)
    art('banana', p('M24 14 Q32 4 42 12 Q44 62 88 78 Q122 86 138 76 Q150 78 146 92 Q124 122 78 112 Q20 94 24 14Z', '#ffd93d'), l('M34 40 Q46 92 100 98', '#dba400', 5), p('M24 14 Q32 4 42 12 L42 22 L24 24Z', '#8a5a34', line(INK, 5)), w=156, h=124, **big)
    art('crate', r(6, 6, 268, 98, 12, wood), l('M10 54 L270 54', INK, 5), *[e(x, y, 4, 4, '#a5713a', N) for x in (22, 258) for y in (30, 80)], w=280, h=110, **big)
    art('basket_back', p('M40 90 Q40 6 150 6 Q260 6 260 90 L240 90 Q240 24 150 24 Q60 24 60 90Z', '#c98a4a'), e(150, 92, 132, 26, '#a5713a'), w=300, h=124, **big)
    art('basket_front', p('M14 8 Q150 48 286 8 L262 112 Q258 126 244 126 L56 126 Q42 126 38 112Z', '#eebc7c'), l('M26 52 Q150 84 274 52 M34 88 Q150 112 266 88 M84 30 L96 122 M150 40 L150 122 M216 30 L204 122', '#c98a4a', 5), w=300, h=132, **big)

    # The grocery store
    art('scanner', r(6, 6, 188, 118, 20, '#8a93a8'), r(26, 24, 148, 82, 12, '#36405a'), l('M40 40 L160 90 M160 40 L40 90', '#5b688a', 5), w=200, h=130, **big)
    art('scale', p('M62 60 L158 60 L170 96 L50 96Z', '#b9c4d6'), r(8, 40, 204, 24, 12, metal), r(24, 92, 172, 72, 18, '#8fe0c0'), r(48, 104, 124, 46, 10, '#2f4858', thin), w=220, h=172, **big)
    art('bag', p('M16 22 L30 8 L46 20 L62 8 L78 20 L94 8 L110 20 L126 8 L144 22 L138 170 Q138 178 130 178 L30 178 Q22 178 22 170Z', '#eec391'), face(80, 100, 1.5), w=160, h=184, **big)
    art('barcode', r(4, 4, 72, 48, 6, '#ffffff', thin), l('M16 14 L16 42 M31 14 L31 42 M56 14 L56 42', INK, 4), l('M24 14 L24 42 M44 14 L44 42 M64 14 L64 42', INK, 7), w=80, h=56, **big)

    # The till and the money. Colours and sizes are like Swedish money, the pictures are our own.
    art('till', p('M34 96 L186 96 L212 176 L8 176Z', '#ff9dbb'), r(4, 172, 212, 56, 12, '#ff7fa5'), r(84, 192, 52, 14, 7, '#ffe3ec', thin), r(92, 74, 36, 30, 4, metal), *[r(x, y, 26, 17, 6, c, thin) for y, row in ((112, ('#ffffff', '#ffffff', '#ffffff', '#ffd23f')), (140, ('#ffffff', '#ffffff', '#ffffff', '#7ed6a5'))) for x, c in zip((50, 82, 114, 146), row)], r(8, 6, 204, 78, 16, '#2f4858'), w=220, h=234, **big)
    art('tray', r(6, 6, 288, 128, 40, '#8fe0c0'), r(24, 22, 252, 96, 28, '#c9f2e2', thin), w=300, h=140, **big)
    for value, size, color, edge in ((1, 60, '#e39a6b', '#b8693c'), (2, 60, '#e39a6b', '#b8693c'), (5, 60, '#ffd257', '#d99a1c'), (10, 60, '#ffd257', '#d99a1c')):
        art(f'coin_{value}', e(64, 64, size, size, color), f'<ellipse cx="64" cy="64" rx="48" ry="48" fill="none" stroke="{edge}" stroke-width="4"/>', w=128, h=128, k=2, folder='games/shop/art')
    flower = ''.join(f'<g transform="rotate({72 * i} 64 64)">' + e(64, 34, 17, 26, '#ffffff', line(INK, 5)) + '</g>' for i in range(5)) + e(64, 64, 14, 14, '#ffd23f', line(INK, 5))
    fish = p('M86 64 L116 38 L116 90Z', '#ff7b54', line(INK, 5)) + e(58, 64, 44, 30, '#ffd166', line(INK, 5)) + '<g class="face">' + e(36, 58, 5, 6, INK, N) + '</g>'
    crown = p('M16 98 L10 40 L40 62 L64 24 L88 62 L118 40 L112 98Z', '#ffd23f', line(INK, 6))
    for value, wide, color, pale, sign in ((20, 240, '#b79be8', '#dccdf7', flower), (50, 252, '#ffb074', '#ffdcbf', fish), (100, 266, '#86bdf2', '#cde4fb', crown)):
        art(f'note_{value}', r(4, 4, wide - 8, 124, 12, color), r(16, 16, wide - 32, 100, 8, pale, N), group(wide - 104, 24, 0.66, sign), w=wide, h=132, k=2, folder='games/shop/art')

    # The shops, for the menu and to choose from
    def front(color, stripe, *goods):
        roof = ''.join(p(f'M{8 + 28 * i} 10 L{36 + 28 * i} 10 L{36 + 28 * i} 44 A14 14 0 0 1 {8 + 28 * i} 44Z', stripe if i % 2 else '#fffdf8', line(INK, 5)) for i in range(5))
        return r(16, 30, 124, 112, 8, color) + ''.join(goods) + r(4, 104, 148, 46, 10, wood) + face(78, 122, 1.25) + roof
    top = lambda name, x, y, s: group(x, y, s, name)
    art('shop_ice', front('#d6f1fd', '#ff9dbb', group(56, 50, 0.46, p('M8 62 L92 62 L50 150Z', '#f0bd72'), e(50, 44, 42, 38, '#ff9dbb')), group(24, 66, 0.3, e(64, 64, 56, 50, '#c3e88d')), group(100, 66, 0.3, e(64, 64, 56, 50, '#a56a45'))), w=156, h=156, k=4, folder='games/shop/art')
    carrot = p('M20 10 L44 10 Q50 60 32 92 Q14 60 20 10Z', '#ff9a1f', line(INK, 7)) + l('M32 10 L22 -10 M32 10 L32 -14 M32 10 L44 -10', '#5bb537', 8)
    art('shop_vegetables', front('#e2f5c9', '#7ccf6b', group(28, 64, 0.5, carrot), group(56, 58, 0.36, e(64, 72, 52, 48, '#ff4d57'), p(star(64, 34, 24, 10), '#5bb537', line(INK, 6))), group(100, 62, 0.33, e(64, 64, 54, 50, '#ffb703'), l('M64 16 L64 2', '#5bb537', 14))), w=156, h=156, k=4, folder='games/shop/art')
    art('shop_grocery', front('#ffe9bd', '#5cb8f0', group(28, 58, 0.36, p('M24 50 L42 22 L86 22 L104 50 L104 120 L24 120Z', '#ffffff'), r(24, 62, 80, 22, 0, '#36b8f0', N)), group(64, 60, 0.36, r(20, 20, 88, 100, 20, '#f2495c'), r(24, 6, 80, 26, 8, '#ffd08a')), group(98, 60, 0.34, p('M24 14 Q32 4 42 12 Q44 62 88 78 Q122 86 138 76 Q150 78 146 92 Q124 122 78 112 Q20 94 24 14Z', '#ffd93d'))), w=156, h=156, k=4, folder='games/shop/art')
    art('shop', front('#ffe9bd', '#ff7fa5', group(30, 60, 0.36, e(64, 72, 52, 48, '#ff4d57'), p(star(64, 34, 24, 10), '#5bb537', line(INK, 6))), group(66, 56, 0.44, p('M8 52 L92 52 L50 130Z', '#f0bd72'), e(50, 40, 40, 34, '#9d8cf0')), group(102, 62, 0.28, e(64, 64, 56, 56, '#ffd257', line(INK, 9)))), w=156, h=156, k=2.5, folder='menu')


def words():
    """Pictures that only the words need (core/words.gd). The figures from the puzzles come from make_scenes.py."""
    own = dict(folder='games/words/art')
    scoop = lambda x, y, c: f'<g transform="translate({x} {y}) scale(0.62)">' + p('M10 62 Q10 8 60 8 Q110 8 110 62 Q118 74 108 82 Q100 88 92 80 Q86 94 74 90 Q66 88 62 82 Q54 98 42 90 Q34 86 32 80 Q22 90 12 82 Q2 74 10 62Z', c, line(INK, 9)) + '</g>'
    art('ice_cream', p('M32 72 L96 72 L68 134 Q64 140 60 134Z', '#f0bd72'), l('M44 76 L72 122 M64 76 L78 100 M84 76 L56 122 M64 76 L50 100', '#c98a3d', 3.5), scoop(14, 32, '#ff9dbb'), scoop(40, 32, '#a56a45'), scoop(27, 2, '#fff0b3'), w=128, h=144, k=3, **own)
    rail, rungs = 'M40 8 L40 136 M88 8 L88 136', 'M40 28 L88 28 M40 54 L88 54 M40 80 L88 80 M40 106 L88 106'
    art('ladder', '<g transform="translate(64 72) rotate(12) scale(0.9) translate(-64 -72)">', l(rungs, INK, 13), l(rungs, '#f0bd72', 5), l(rail, INK, 17), l(rail, '#e3a765', 8), '</g>', w=128, h=144, k=3, **own)
    art('shirt', p('M44 14 Q64 28 84 14 L104 22 L124 56 L102 68 L98 60 L98 112 Q98 118 92 118 L36 118 Q30 118 30 112 L30 60 L26 68 L4 56 L24 22Z', '#4bb58a'), l('M44 14 Q64 34 84 14', INK, 5), p(star(64, 74, 20, 9), '#ffd23f', line(INK, 5)), k=3, **own)
    art('trousers', p('M30 10 L98 10 L110 112 Q110 118 104 118 L78 118 Q73 118 72 112 L64 54 L56 112 Q55 118 50 118 L24 118 Q18 118 18 112Z', '#5b7fd0'), l('M29 27 L99 27 M64 27 L64 54', INK, 5), l('M36 40 Q38 50 46 52 M92 40 Q90 50 82 52', '#3f5fae', 5), e(64, 19, 3.5, 3.5, '#ffd23f', N), k=3, **own)
    bar = ''.join(r(20 + 30 * i, 14 + 27 * j, 28, 25, 5, '#9a5f3c', line(INK, 4)) for i in range(3) for j in range(4))
    art('chocolate', '<g transform="translate(66 72) rotate(12) translate(-64 -72)">', r(12, 6, 104, 132, 10, '#7d4a2f'), bar, p('M8 74 L20 66 L32 74 L44 66 L56 74 L68 66 L80 74 L92 66 L104 74 L120 66 L120 134 Q120 142 112 142 L16 142 Q8 142 8 134Z', '#ff7fa5'), r(24, 90, 80, 32, 10, '#fffdf8', line(INK, 5)), p('M64 116 C46 104 50 94 57 94 Q63 94 64 100 Q65 94 71 94 C78 94 82 104 64 116Z', '#e8173d', N), '</g>', w=132, h=150, k=3, **own)
    legs = 'M58 104 L58 124 M50 126 L58 122 L66 126 M80 104 L80 124 M72 126 L80 122 L88 126'
    art('bird', l(legs, INK, 9), l(legs, '#ff9f2e', 3.5), p('M96 76 L124 62 L122 88 L98 98Z', '#c93650'), p('M26 48 L6 58 L28 66Z', '#ff9f2e'), p('M24 52 Q26 20 58 20 Q84 22 90 52 Q100 62 106 78 Q98 108 68 108 Q30 106 24 52Z', '#ef4b5f'), p('M56 66 Q78 58 92 76 Q84 94 66 92 Q54 84 56 66Z', '#ffd23f'), '<g class="face">' + e(44, 46, 5, 6.4, INK, N) + e(45.6, 43.6, 1.9, 2.2, '#ffffff', N) + e(42, 62, 6, 4, '#ff9fb0', N) + '</g>', w=130, h=132, k=3, **own)
    # The head from the bedtime game, without the body's space around it.
    svg = (ROOT / 'games/night/art/rabbit_smile.svg').read_text(encoding='utf-8')
    save(own['folder'], 'rabbit', re.sub(r'width="\d+" height="\d+" viewBox="[^"]+"', 'width="400" height="400" viewBox="18 0 92 92"', svg, count=1))


def icons_and_stamps():
    teeth = [rotate(box(53, 6, 75, 40), 45 * i, origin=(64, 64)) for i in range(8)]
    wheel = unary_union([Point(64, 64).buffer(42, 24), *teeth]).buffer(-4).buffer(8).buffer(-4)
    gear = wheel.difference(Point(64, 64).buffer(17, 24))
    art('settings', f'<path d="{to_path(gear)}" fill="#a99be0" fill-rule="evenodd" {S}/>', k=3, folder='core/icons')
    for name, turn in (('next', 0), ('previous', 180)):
        art(name, f'<g transform="rotate({turn} 64 64)">' + p('M18 48 L60 48 L60 24 Q62 14 72 20 L114 56 Q122 64 114 72 L72 108 Q62 114 60 104 L60 80 L18 80 Q10 80 10 70 L10 58 Q10 48 18 48Z', '#ffb347') + '</g>', k=2, folder='core/icons')
    for source, folder in (('icons', 'core/icons'), ('stamps', 'games/drawing/stamps')):
        for flat in sorted((ROOT / 'tools/flat_art' / source).glob('*.svg')):
            save(folder, flat.stem, shade(flat.read_text(encoding='utf-8')))


if __name__ == '__main__':
    kitchen()
    meadow()
    writing()
    city()
    ambulance()
    night()
    shop()
    words()
    icons_and_stamps()
