"""Draws the layers of the app's icon into mac/BloodDraw.icon: a drop of blood that is also the nib of a pen, and
the line it has just drawn on a dotted board.

    python3 tools/gen_icon.py

`icon.json` beside the layers says which of them are glass, and macOS adds the light to those. Look at the result with
the `ictool` inside Xcode's Icon Composer, small sizes first:

    ictool mac/BloodDraw.icon --export-image --output-file icon.png --platform macOS --rendition Dark \\
        --width 1024 --height 1024 --scale 1
"""
import math
import os

SIDE = 1024
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "mac", "BloodDraw.icon", "Assets")

# The drop: a round body, and the tip that touches the board.
BODY, RADIUS, TIP = (612, 392), 252, (236, 768)
HOLE, HOLE_AT, SLIT = 54, 30, 26
# The line, from inside the tip on: one gesture of the hand, as cubic curves.
LINE = [
    [(262, 742), (150, 836), (160, 918), (280, 900)],
    [(280, 900), (408, 880), (452, 772), (544, 772)],
    [(544, 772), (642, 772), (600, 892), (698, 888)],
    [(698, 888), (776, 885), (812, 832), (872, 806)],
]


def save(name, body, *defs):
    os.makedirs(OUT, exist_ok=True)
    with open(os.path.join(OUT, name + ".svg"), "w") as f:
        f.write(f'<svg xmlns="http://www.w3.org/2000/svg" width="{SIDE}" height="{SIDE}" viewBox="0 0 {SIDE} {SIDE}">'
                f'{"<defs>" + "".join(defs) + "</defs>" if defs else ""}{body}</svg>\n')


def stops(colors): return "".join(f'<stop offset="{at}" stop-color="{c}" stop-opacity="{o}"/>' for at, c, o in colors)


def linear(name, start, end, colors):
    return (f'<linearGradient id="{name}" gradientUnits="userSpaceOnUse" x1="{start[0]:.1f}" y1="{start[1]:.1f}" '
            f'x2="{end[0]:.1f}" y2="{end[1]:.1f}">{stops(colors)}</linearGradient>')


def radial(name, at, r, colors):
    return f'<radialGradient id="{name}" gradientUnits="userSpaceOnUse" cx="{at[0]:.1f}" cy="{at[1]:.1f}" r="{r:.1f}">{stops(colors)}</radialGradient>'


def on_axis(s, t):
    """The point `s` from the middle of the body towards the tip and `t` to the side of that axis."""
    a = math.atan2(TIP[1] - BODY[1], TIP[0] - BODY[0])
    return BODY[0] + math.cos(a) * s - math.sin(a) * t, BODY[1] + math.sin(a) * s + math.cos(a) * t


def at(s, t): return "{:.1f} {:.1f}".format(*on_axis(s, t))


def bezier(a, b, c, d, n=60):
    for i in range(n):
        t = i / n
        u = 1 - t
        yield tuple(u ** 3 * p + 3 * u * u * t * q + 3 * u * t * t * r + t ** 3 * s for p, q, r, s in zip(a, b, c, d))


LENGTH = math.dist(BODY, TIP)
K = 0.5523 * RADIUS
# In turn from the tip round the body and back. The flanks bend inwards on their way to the tip, as a drop's do.
SIDES = [
    [(LENGTH, 0), (LENGTH * 0.74, RADIUS * 0.17), (RADIUS * 0.72, RADIUS), (0, RADIUS)],
    [(0, RADIUS), (-K, RADIUS), (-RADIUS, K), (-RADIUS, 0)],
    [(-RADIUS, 0), (-RADIUS, -K), (-K, -RADIUS), (0, -RADIUS)],
    [(0, -RADIUS), (RADIUS * 0.72, -RADIUS), (LENGTH * 0.74, -RADIUS * 0.17), (LENGTH, 0)],
]


def drop():
    """The outline, with the breather hole and the slit of a nib cut out of it."""
    outline = f"M{at(*SIDES[0][0])}" + "".join(f"C{at(*b)} {at(*c)} {at(*d)}" for _, b, c, d in SIDES) + "Z"
    half = SLIT / 2
    s = HOLE_AT + math.sqrt(HOLE ** 2 - half ** 2)
    end = LENGTH * 0.9
    return outline + f"M{at(s, half)}L{at(end, 3)}L{at(end, -3)}L{at(s, -half)}A{HOLE} {HOLE} 0 1 0 {at(s, half)}Z"


def ribbon(points, width):
    """A stroke along the points with round ends, `width(0)` to `width(1)` wide."""
    left, right = [], []
    for i, (x, y) in enumerate(points):
        (ax, ay), (bx, by) = points[max(i - 1, 0)], points[min(i + 1, len(points) - 1)]
        long = math.hypot(bx - ax, by - ay)
        h = width(i / (len(points) - 1)) / 2 / long
        left.append((x - (by - ay) * h, y + (bx - ax) * h))
        right.append((x + (by - ay) * h, y - (bx - ax) * h))

    def end(middle, start):
        r, a = math.dist(middle, start), math.atan2(start[1] - middle[1], start[0] - middle[0])
        return [(middle[0] + r * math.cos(a - math.pi * i / 16), middle[1] + r * math.sin(a - math.pi * i / 16)) for i in range(1, 16)]

    edge = left + end(points[-1], left[-1]) + right[::-1] + end(points[0], right[0])
    return "M" + "L".join(f"{x:.1f} {y:.1f}" for x, y in edge) + "Z"


WAY = [p for curve in LINE for p in bezier(*curve)] + [LINE[-1][-1]]


def press(t):
    """How wide the line is: the pen is pressed on the way down and lifted at the end."""
    return 12 + 62 * math.sin(math.pi * min(1, t / 0.45) / 2) - 40 * max(0, (t - 0.45) / 0.55) ** 1.5


def nib():
    whole = drop()
    paint = lambda name: f'<path fill="url(#{name})" fill-rule="evenodd" d="{whole}"/>'
    # Light falls in at the upper left, is lost at the edges and gathers on the far side, as in a bead of liquid.
    save("drop", paint("base") + paint("edge") + paint("tip") + paint("glow"),
         linear("base", (420, 160), (760, 620), [(0, "#ff3a44", 1), (0.5, "#f0082c", 1), (1, "#d00026", 1)]),
         radial("edge", (596, 384), RADIUS * 2.1, [(0.26, "#6d0016", 0), (0.47, "#6d0016", 0.3), (0.7, "#5c0012", 0.5), (1, "#4a0010", 0.62)]),
         linear("tip", on_axis(RADIUS * 0.6, 0), on_axis(LENGTH, 0), [(0, "#5c0013", 0), (1, "#5c0013", 0.35)]),
         radial("glow", (752, 528), RADIUS * 1.15, [(0, "#ff8a6a", 0.95), (0.35, "#ff5548", 0.7), (1, "#ff2a3a", 0)]))


def light():
    outline = [on_axis(*p) for side in SIDES for p in bezier(*side)]
    # Inwards from the outline by a fixed way.
    inner = []
    for i, (x, y) in enumerate(outline):
        (ax, ay), (bx, by) = outline[i - 1], outline[(i + 1) % len(outline)]
        long = math.hypot(bx - ax, by - ay)
        inner.append((x - (by - ay) / long * 44, y + (bx - ax) / long * 44))
    if math.dist(inner[90], BODY) > math.dist(outline[90], BODY):
        inner = [(2 * x - p, 2 * y - q) for (x, y), (p, q) in zip(outline, inner)]
    swell = lambda most: lambda t: 3 + most * math.sin(math.pi * t) ** 0.8
    # The line is still wet, and shines where it turns up to the light.
    sheen = []
    for i in range(92, 158):
        (ax, ay), (bx, by) = WAY[i - 1], WAY[i + 1]
        long, off = math.hypot(bx - ax, by - ay), press(i / (len(WAY) - 1)) * 0.24
        sheen.append((WAY[i][0] + (by - ay) / long * off, WAY[i][1] - (bx - ax) / long * off))
    save("light", f'<path fill="#fff" fill-opacity=".7" d="{ribbon(sheen, lambda t: 1 + 9 * math.sin(math.pi * t))}"/>'
                  f'<path fill="url(#w)" d="{ribbon(inner[36:104], swell(38))}"/>'
                  f'<path fill="#fff" fill-opacity=".85" d="{ribbon(inner[112:119], lambda t: 26)}"/>',
         linear("w", (420, 200), (440, 520), [(0, "#fff", 0.95), (1, "#fff", 0.25)]))


def line():
    save("line", f'<path fill="url(#l)" d="{ribbon(WAY, press)}"/>',
         linear("l", (200, 0), (872, 0), [(0, "#a8001e", 1), (0.3, "#ee0c2e", 1), (1, "#ff3a44", 1)]))


def board():
    dots = "".join(f'<circle cx="{x}" cy="{y}" r="6.5"/>' for x in range(64, SIDE, 128) for y in range(64, SIDE, 128))
    save("board", f'<g fill="#8b8296" fill-opacity=".36">{dots}</g>')


def halo():
    save("halo", f'<circle cx="{BODY[0]}" cy="{BODY[1]}" r="560" fill="url(#h)"/>',
         radial("h", BODY, 560, [(0, "#ff1c3c", 0.42), (0.45, "#c2002a", 0.24), (1, "#7a0020", 0)]))


for layer in (nib, light, line, board, halo): layer()
