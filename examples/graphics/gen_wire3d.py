#!/usr/bin/env python3
"""Generate universal 2-char base-64 vertex and polygon strings for wire3d.pas.

Includes classic polyhedra, sci-fi/retro tribute silhouettes, a procedural
Death Star, an upright Torus/Donut, and Martin Newell & Jim Blinn's 1975
public-domain University of Utah bicubic Bezier teapot.

Examples:
  python3 pasta84/examples/gen_wire3d.py
  python3 pasta84/examples/gen_wire3d.py --teapot-sides 6 --teapot-handle 2d
  python3 pasta84/examples/gen_wire3d.py --torus-major 10 --torus-minor 6
"""

import argparse
import math

B64 = "0123456789abcdefghijklmnopqrstuvwxyz?@ABCDEFGHIJKLMNOPQRSTUVWXYZ"
assert len(B64) == 64
OFFSET = 2048  # 32 * 64

# Quarter-wave sine table matching wire3d.pas (for overflow & clip checks)
SINQ = [
      0,   3,   6,   9,  13,  16,  19,  22,
     25,  28,  31,  34,  37,  40,  43,  46,
     49,  52,  55,  58,  60,  63,  66,  69,
     71,  74,  76,  79,  81,  84,  86,  89,
     91,  93,  95,  97,  99, 101, 103, 105,
    107, 109, 110, 112, 113, 115, 116, 118,
    119, 120, 121, 122, 123, 124, 125, 125,
    126, 127, 127, 127, 128, 128, 128, 128,
]

# Martin Newell & Jim Blinn (1975) public-domain Utah Teapot Bezier data
# Extracted verbatim from University of Utah Graphics Lab `teapot_bezier`.
NEWELL_LID_KNOB = [(0.01, 3.0), (0.8, 3.0), (0.0, 2.7), (0.2, 2.55)]
NEWELL_LID_DOME = [(0.2, 2.55), (0.4, 2.4), (1.3, 2.4), (1.3, 2.25)]
NEWELL_RIM = [(1.4, 2.25), (1.3375, 2.38125), (1.4375, 2.38125), (1.5, 2.25)]
NEWELL_UPPER_BODY = [(1.5, 2.25), (1.75, 1.725), (2.0, 1.2), (2.0, 0.75)]
NEWELL_LOWER_BODY = [(2.0, 0.75), (2.0, 0.3), (1.5, 0.075), (1.5, 0.0)]

NEWELL_HANDLE_TOP = [
    [(-1.6, 1.875, 0.0), (-2.3, 1.875, 0.0), (-2.7, 1.875, 0.0), (-2.7, 1.65, 0.0)],
    [(-1.6, 1.875, 0.3), (-2.3, 1.875, 0.3), (-2.7, 1.875, 0.3), (-2.7, 1.65, 0.3)],
    [(-1.5, 2.1, 0.3), (-2.5, 2.1, 0.3), (-3.0, 2.1, 0.3), (-3.0, 1.65, 0.3)],
    [(-1.5, 2.1, 0.0), (-2.5, 2.1, 0.0), (-3.0, 2.1, 0.0), (-3.0, 1.65, 0.0)],
]
NEWELL_HANDLE_BOT = [
    [(-2.7, 1.65, 0.0), (-2.7, 1.425, 0.0), (-2.5, 0.975, 0.0), (-2.0, 0.75, 0.0)],
    [(-2.7, 1.65, 0.3), (-2.7, 1.425, 0.3), (-2.5, 0.975, 0.3), (-2.0, 0.75, 0.3)],
    [(-3.0, 1.65, 0.3), (-3.0, 1.2, 0.3), (-2.65, 0.7875, 0.3), (-1.9, 0.45, 0.3)],
    [(-3.0, 1.65, 0.0), (-3.0, 1.2, 0.0), (-2.65, 0.7875, 0.0), (-1.9, 0.45, 0.0)],
]

NEWELL_SPOUT_MAIN = [
    [(1.7, 1.275, 0.0), (2.6, 1.275, 0.0), (2.3, 1.95, 0.0), (2.7, 2.25, 0.0)],
    [(1.7, 1.275, 0.66), (2.6, 1.275, 0.66), (2.3, 1.95, 0.25), (2.7, 2.25, 0.25)],
    [(1.7, 0.45, 0.66), (3.1, 0.675, 0.66), (2.4, 1.875, 0.25), (3.3, 2.25, 0.25)],
    [(1.7, 0.45, 0.0), (3.1, 0.675, 0.0), (2.4, 1.875, 0.0), (3.3, 2.25, 0.0)],
]
NEWELL_SPOUT_TIP = [
    [(2.7, 2.25, 0.0), (2.8, 2.325, 0.0), (2.9, 2.325, 0.0), (2.8, 2.25, 0.0)],
    [(2.7, 2.25, 0.25), (2.8, 2.325, 0.25), (2.9, 2.325, 0.15), (2.8, 2.25, 0.15)],
    [(3.3, 2.25, 0.25), (3.525, 2.34375, 0.25), (3.45, 2.3625, 0.15), (3.2, 2.25, 0.15)],
    [(3.3, 2.25, 0.0), (3.525, 2.34375, 0.0), (3.45, 2.3625, 0.0), (3.2, 2.25, 0.0)],
]


def bern3(t):
    u = 1.0 - t
    return (u * u * u, 3.0 * u * u * t, 3.0 * u * t * t, t * t * t)


def eval_curve2(pts, t):
    b = bern3(t)
    r = sum(b[i] * pts[i][0] for i in range(4))
    y = sum(b[i] * pts[i][1] for i in range(4))
    return (r, y)


def eval_patch(grid, u, v):
    bu = bern3(u)
    bv = bern3(v)
    x = y = z = 0.0
    for i in range(4):
        for j in range(4):
            w = bu[i] * bv[j]
            px, py, pz = grid[i][j]
            x += w * px
            y += w * py
            z += w * pz
    return (x, y, z)


def newell_to_wire3d(nx, ny, nz, scale):
    """Map Newell (Y-up, X-spout) to wire3d (Y-down, Z-into-screen), preserving handedness."""
    return (nx * scale, -(ny - 1.5) * scale, -nz * scale)


def enc_coord2(v):
    d = int(round(v)) + OFFSET
    assert 0 <= d < 64 * 64, f"coord {v} out of 2-char base-64 range ({d})"
    return B64[d >> 6] + B64[d & 63]


def dec_coord2(s, idx):
    return (B64.index(s[idx]) << 6) + B64.index(s[idx + 1]) - OFFSET


def enc_idx(i, w=2):
    if w == 1:
        assert 0 <= i < 64, f"index {i} out of 1-char base-64 range (0..63)"
        return B64[i]
    assert 0 <= i < 255, f"index {i} out of Byte vertex range (0..254)"
    return B64[i >> 6] + B64[i & 63]


def isin(a):
    a &= 255
    if a < 64:
        return SINQ[a]
    if a < 128:
        return SINQ[127 - a]
    if a < 192:
        return -SINQ[a - 128]
    return -SINQ[255 - a]


def icos(a):
    return isin(a + 64)


def sar7(v):
    return -((-v) >> 7) if v < 0 else (v >> 7)


def check_bounds(qverts):
    """Check 16-bit arithmetic bounds (at 60% of 240p) and 640x480 60%-zoom clipping."""
    max_abs_dot = 0
    max_abs_sc16 = 0
    sx, cx = isin(16), icos(16)
    sc16 = (((232 * 6) // 10) * 17) // 20  # 60% of 232 (worst-case 16-bit 320x240 target)
    sc60 = (((472 * 6) // 10) * 17) // 20  # 60% of 472 (24/32/64-bit 640x480)
    minx = miny = 9999
    maxx = maxy = -9999
    for ay in range(256):
        sy, cy = isin(ay), icos(ay)
        r00, r01, r02 = cy, 0, sy
        r10, r11, r12 = sar7(sx * sy), cx, -sar7(sx * cy)
        r20, r21, r22 = -sar7(cx * sy), sx, sar7(cx * cy)
        for x, y, z in qverts:
            for a, b, c in ((r00, r01, r02), (r10, r11, r12), (r20, r21, r22)):
                p1 = x * a
                p2 = p1 + y * b
                p3 = p2 + z * c
                max_abs_dot = max(max_abs_dot, abs(p1), abs(p2), abs(p3))
            rx = sar7(x * r00 + y * r01 + z * r02)
            ry = sar7(x * r10 + y * r11 + z * r12)
            rz = sar7(x * r20 + y * r21 + z * r22)
            max_abs_sc16 = max(max_abs_sc16, abs(rx * sc16), abs(ry * sc16))
            zd = max(40, 180 + (rz // 2))
            px = 320 + (rx * sc60) // zd
            py = 236 + (ry * sc60) // zd
            minx = min(minx, px)
            maxx = max(maxx, px)
            miny = min(miny, py)
            maxy = max(maxy, py)
    assert max_abs_dot <= 32767, f"16-bit dot overflow: {max_abs_dot}"
    assert max_abs_sc16 <= 32767, f"16-bit scale overflow: {max_abs_sc16}"
    assert 0 <= minx and maxx < 640 and 0 <= miny and maxy < 472, (
        f"60% clip on 640x480: X=[{minx},{maxx}] Y=[{miny},{maxy}]"
    )
    return max_abs_dot, max_abs_sc16, (minx, maxx, miny, maxy)


def orient_poly_outward(verts, poly, ref_center):
    """Ensure polygon has outward normal -(b-a)x(c-a) pointing away from ref_center."""
    a, b, c = poly[0], poly[1], poly[2]
    ax, ay, az = verts[a]
    bx, by, bz = verts[b]
    cx, cy, cz = verts[c]
    ux, uy, uz = bx - ax, by - ay, bz - az
    vx, vy, vz = cx - ax, cy - ay, cz - az
    nx = -(uy * vz - uz * vy)
    ny = -(uz * vx - ux * vz)
    nz = -(ux * vy - uy * vx)
    n = float(len(poly))
    mx = sum(verts[i][0] for i in poly) / n - ref_center[0]
    my = sum(verts[i][1] for i in poly) / n - ref_center[1]
    mz = sum(verts[i][2] for i in poly) / n - ref_center[2]
    if nx * mx + ny * my + nz * mz < 0:
        return tuple([poly[0]] + list(reversed(poly[1:])))
    return tuple(poly)


def add_box(verts, polys, x0, x1, y0, y1, z0, z1, skip_faces=()):
    """Append an axis-aligned box with outward-facing quads."""
    base = len(verts)
    pts = [
        (x0, y0, z0), (x1, y0, z0), (x1, y0, z1), (x0, y0, z1),
        (x0, y1, z0), (x1, y1, z0), (x1, y1, z1), (x0, y1, z1),
    ]
    verts.extend(pts)
    ctr = ((x0 + x1) * 0.5, (y0 + y1) * 0.5, (z0 + z1) * 0.5)
    faces = {
        "top":    (0, 1, 2, 3),
        "bottom": (4, 7, 6, 5),
        "back":   (0, 4, 5, 1),
        "front":  (2, 6, 7, 3),
        "left":   (0, 3, 7, 4),
        "right":  (1, 5, 6, 2),
    }
    for name, f in faces.items():
        if name not in skip_faces:
            polys.append(orient_poly_outward(verts, tuple(base + i for i in f), ctr))
    return base


def build_tetrahedron(radius=48.0):
    """Regular tetrahedron (4v, 4f, 6e) centered at origin with apex up (-Y)."""
    r_base = radius * math.sqrt(8.0 / 9.0)
    y_base = radius / 3.0
    verts = [(0.0, -radius, 0.0)]
    for k in range(3):
        ang = 2.0 * math.pi * k / 3.0
        verts.append((-r_base * math.sin(ang), y_base, -r_base * math.cos(ang)))
    raw = [(0, 1, 2), (0, 2, 3), (0, 3, 1), (1, 3, 2)]
    polys = [orient_poly_outward(verts, f, (0.0, 0.0, 0.0)) for f in raw]
    return verts, polys


def build_icosahedron(radius=48.0):
    phi = (1.0 + math.sqrt(5.0)) * 0.5
    raw = [
        (-1,  phi, 0), ( 1,  phi, 0), (-1, -phi, 0), ( 1, -phi, 0),
        ( 0, -1,  phi), ( 0,  1,  phi), ( 0, -1, -phi), ( 0,  1, -phi),
        ( phi, 0, -1), ( phi, 0,  1), (-phi, 0, -1), (-phi, 0,  1),
    ]
    norm = math.sqrt(1.0 + phi * phi)
    verts = [(x * radius / norm, y * radius / norm, z * radius / norm) for x, y, z in raw]
    tris = [
        (0, 11, 5), (0, 5, 1), (0, 1, 7), (0, 7, 10), (0, 10, 11),
        (1, 5, 9), (5, 11, 4), (11, 10, 2), (10, 7, 6), (7, 1, 8),
        (3, 9, 4), (3, 4, 2), (3, 2, 6), (3, 6, 8), (3, 8, 9),
        (4, 9, 5), (2, 4, 11), (6, 2, 10), (8, 6, 7), (9, 8, 1),
    ]
    polys = [orient_poly_outward(verts, t, (0.0, 0.0, 0.0)) for t in tris]
    return verts, polys


def build_cobra_mk3():
    """Clean-room Cobra Mk III tribute: watertight faceted wedge, cockpit, twin engines, nose laser."""
    verts = [
        # 0..3: blunt trapezoidal nose at z = +50
        (-11, -3,  50), ( 11, -3,  50), ( 11,  4,  50), (-11,  4,  50),
        # 4..7: mid-hull dorsal/ventral shoulder at z = +4
        (-22, -13,  4), ( 22, -13,  4), ( 22, 10,   4), (-22, 10,   4),
        # 8..11: beveled outer wingtips (left & right)
        (-56,  2, -20), (-50,  2, -36), ( 56,  2, -20), ( 50,  2, -36),
        # 12..17: hexagonal rear transom at z = -38
        (-22, -11, -38), ( 22, -11, -38), ( 34,  2, -38),
        ( 22,  11, -38), (-22,  11, -38), (-34,  2, -38),
        # 18..25: twin rectangular exhaust ports on rear transom (z = -39)
        (-18, -5, -39), (-5, -5, -39), (-5,  5, -39), (-18,  5, -39),
        (  5, -5, -39), (18, -5, -39), (18,  5, -39), (  5,  5, -39),
        # 26..29: dorsal cockpit canopy trapezoid on forward upper deck
        ( -7, -7,  34), ( 7, -7,  34), ( 12, -11, 14), (-12, -11, 14),
        # 30..31: nose laser barrel
        (  0,  0,  50), ( 0,  0,  60),
    ]
    hull_ctr = (0.0, 0.0, 0.0)
    hull_faces = [
        # Nose
        (0, 1, 2, 3),
        # Leading-edge wing side triangles (close nose to wingtips)
        (0, 3, 8), (1, 2, 10),
        # Dorsal hull
        (0, 4, 5, 1), (4, 12, 13, 5),
        # Left upper wing
        (0, 8, 4), (4, 8, 9, 12), (12, 9, 17),
        # Right upper wing
        (1, 5, 10), (5, 13, 11, 10), (13, 14, 11),
        # Ventral hull
        (3, 2, 6, 7), (7, 6, 15, 16),
        # Left lower wing
        (3, 7, 8), (7, 16, 9, 8), (16, 17, 9),
        # Right lower wing
        (2, 10, 6), (6, 10, 11, 15), (15, 11, 14),
        # Rear transom
        (12, 17, 16, 15, 14, 13),
    ]
    # Verify closed 2-manifold hull (every hull edge shared by exactly 2 faces)
    edge_cnt = {}
    for f in hull_faces:
        for i in range(len(f)):
            a, b = f[i], f[(i + 1) % len(f)]
            if a > b:
                a, b = b, a
            edge_cnt[(a, b)] = edge_cnt.get((a, b), 0) + 1
    assert all(c == 2 for c in edge_cnt.values()), f"Cobra hull not watertight: {edge_cnt}"

    polys = [orient_poly_outward(verts, f, hull_ctr) for f in hull_faces]
    # Rear exhaust quads (facing -Z) and dorsal cockpit canopy (facing +Z/-Y)
    polys.append(orient_poly_outward(verts, (18, 21, 20, 19), hull_ctr))
    polys.append(orient_poly_outward(verts, (22, 25, 24, 23), hull_ctr))
    polys.append(orient_poly_outward(verts, (26, 29, 28, 27), hull_ctr))
    # Nose laser line
    polys.append((30, 31))
    return verts, polys


def build_battlezone_tank():
    """Authentic 1980 Atari Battlezone enemy tank: flared hovercraft skirt, wedge turret, slim barrel."""
    # Exact proportions of the classic 1980 arcade enemy tank (no radar stub):
    # (x right, y up, z forward) mapped to wire3d (x right, y down, z forward).
    scale = 3.5
    z_mid = 1.4
    y_mid = 4.6

    def pt(x, y, z):
        return (x * scale, -(y - y_mid) * scale, (z - z_mid) * scale)

    verts = [
        # 0..3: lower base (y = 0.0)
        pt( 6.4, 0.0,  -9.2), pt(-6.4, 0.0,  -9.2),
        pt(-6.4, 0.0,  12.1), pt( 6.4, 0.0,  12.1),
        # 4..7: wide flared hovercraft skirt (y = 2.8)
        pt( 7.1, 2.8, -12.8), pt(-7.1, 2.8, -12.8),
        pt(-7.1, 2.8,  15.6), pt( 7.1, 2.8,  15.6),
        # 8..11: inward-sloped upper deck (y = 5.0)
        pt( 4.3, 5.0,  -8.5), pt(-4.3, 5.0,  -8.5),
        pt(-4.3, 5.0,   8.5), pt( 4.3, 5.0,   8.5),
        # 12..13: sleek wedge turret top ridge (y = 9.2, z = -6.4)
        pt( 2.1, 9.2,  -6.4), pt(-2.1, 9.2,  -6.4),
        # 14..21: slim horizontal gun barrel emerging from turret slope to z = 14.0
        pt( 0.5, 7.8,  -1.6), pt(-0.5, 7.8,  -1.6),
        pt(-0.5, 6.8,   1.6), pt( 0.5, 6.8,   1.6),
        pt(-0.5, 7.8,  14.0), pt(-0.5, 6.8,  14.0),
        pt( 0.5, 7.8,  14.0), pt( 0.5, 6.8,  14.0),
    ]

    hull_ctr = pt(0.0, 3.5, 0.0)
    hull_faces = [
        # Bottom
        (0, 1, 2, 3),
        # Lower flared hovercraft skirt (4 planar trapezoids)
        (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7),
        # Upper sloped hull (4 planar trapezoids)
        (4, 5, 9, 8), (5, 6, 10, 9), (6, 7, 11, 10), (7, 4, 8, 11),
        # Sleek triangular-wedge turret (2 planar trapezoids + 2 cheek triangles)
        (10, 11, 12, 13),  # long sloped front glacis
        (8, 9, 13, 12),    # sloped rear
        (9, 10, 13),       # left cheek
        (8, 12, 11),       # right cheek
    ]

    # Verify watertight 2-manifold hull + turret
    edge_cnt = {}
    for f in hull_faces:
        for i in range(len(f)):
            a, b = f[i], f[(i + 1) % len(f)]
            if a > b:
                a, b = b, a
            edge_cnt[(a, b)] = edge_cnt.get((a, b), 0) + 1
    assert all(c == 2 for c in edge_cnt.values()), f"Tank hull not watertight: {edge_cnt}"

    polys = [orient_poly_outward(verts, f, hull_ctr) for f in hull_faces]

    # Slim 4-sided gun barrel (14=TR_back, 15=TL_back, 16=BL_back, 17=BR_back,
    #                          18=TL_front, 19=BL_front, 20=TR_front, 21=BR_front)
    bctr = pt(0.0, 7.3, 7.0)
    for f in (
        (14, 15, 18, 20),  # top
        (16, 17, 21, 19),  # bottom
        (15, 16, 19, 18),  # left
        (14, 20, 21, 17),  # right
        (18, 19, 21, 20),  # muzzle
    ):
        polys.append(orient_poly_outward(verts, f, bctr))

    return verts, polys


def build_star_destroyer():
    """Clean-room Imperial Star Destroyer: dagger wedge, terraced deck, hammerhead bridge."""
    verts = []
    polys = []

    # 1. Main wedge hull (0 = bow tip, 1..6 = stern hexagon)
    verts.extend([
        (  0,  4,  58),  # 0: needle bow
        (  0, -5, -42),  # 1: dorsal spine stern
        ( 40,  3, -42),  # 2: starboard wing stern
        ( 35,  8, -42),  # 3: starboard lower rim stern
        (  0, 14, -42),  # 4: ventral keel stern
        (-35,  8, -42),  # 5: port lower rim stern
        (-40,  3, -42),  # 6: port wing stern
    ])
    hull_ctr = (0.0, 4.0, -8.0)
    for f in (
        (0, 6, 1),       # dorsal port
        (0, 1, 2),       # dorsal starboard
        (0, 2, 3),       # starboard trench rim
        (0, 3, 4),       # ventral starboard
        (0, 4, 5),       # ventral port
        (0, 5, 6),       # port trench rim
        (1, 6, 5, 4, 3, 2),  # flat stern
    ):
        polys.append(orient_poly_outward(verts, f, hull_ctr))

    # 2. Terraced superstructure (2 stepped triangular tiers on rear dorsal deck)
    # Tier 1: z = +10..-36, y = -3..-11
    t1 = len(verts)
    verts.extend([
        (  0,  -2,  10), (-22,  -4, -36), ( 22,  -4, -36),
        (  0, -10,   2), (-16, -11, -36), ( 16, -11, -36),
    ])
    c1 = (0.0, -6.5, -18.0)
    for f in ((3, 4, 5), (0, 1, 4, 3), (0, 3, 5, 2), (1, 2, 5, 4)):
        polys.append(orient_poly_outward(verts, tuple(t1 + i for i in f), c1))

    # Tier 2: z = -2..-36, y = -11..-17
    t2 = len(verts)
    verts.extend([
        (  0, -11,  -2), (-13, -11, -36), ( 13, -11, -36),
        (  0, -16,  -8), (-10, -17, -36), ( 10, -17, -36),
    ])
    c2 = (0.0, -14.0, -24.0)
    for f in ((3, 4, 5), (0, 1, 4, 3), (0, 3, 5, 2), (1, 2, 5, 4)):
        polys.append(orient_poly_outward(verts, tuple(t2 + i for i in f), c2))

    # 3. Command bridge tower neck + wide hammerhead bridge
    add_box(verts, polys, -5, 5, -26, -16, -34, -26, skip_faces=("top", "bottom"))
    add_box(verts, polys, -18, 18, -32, -26, -35, -25)

    # 4. Twin shield-generator crests on top of bridge (unculled crisp icons)
    for sx in (-10, 10):
        d = len(verts)
        verts.extend([
            (sx - 3, -32, -30), (sx + 3, -32, -30), (sx, -37, -30),
        ])
        polys.append((d, d + 2))
        polys.append((d + 1, d + 2))

    return verts, polys


def build_torus(major_segs=8, minor_segs=6, major_r=33.0, minor_r=14.0):
    """Upright Torus / Donut standing in the XY plane (hole facing along Z)."""
    verts = []
    polys = []
    for i in range(major_segs):
        u = 2.0 * math.pi * i / major_segs
        cu, su = math.cos(u), math.sin(u)
        for j in range(minor_segs):
            v = 2.0 * math.pi * j / minor_segs
            cv, sv = math.cos(v), math.sin(v)
            rr = major_r + minor_r * cv
            verts.append((rr * cu, rr * su, minor_r * sv))

    for i in range(major_segs):
        ni = (i + 1) % major_segs
        u_mid = 2.0 * math.pi * (i + 0.5) / major_segs
        # Reference point on tube centerline for outward normal check
        tube_ctr = (major_r * math.cos(u_mid), major_r * math.sin(u_mid), 0.0)
        for j in range(minor_segs):
            nj = (j + 1) % minor_segs
            q = (
                i * minor_segs + j,
                ni * minor_segs + j,
                ni * minor_segs + nj,
                i * minor_segs + nj,
            )
            polys.append(orient_poly_outward(verts, q, tube_ctr))
    return verts, polys


def build_death_star(sides=8):
    verts = [(0.0, -50.0, 0.0)]
    rings = [(24, -44), (41, -28), (50, -4), (50, 4), (41, 28), (24, 44)]
    for r, y in rings:
        for k in range(sides):
            ang = 2.0 * math.pi * k / sides
            verts.append((-r * math.sin(ang), float(y), -r * math.cos(ang)))
    south = len(verts)
    verts.append((0.0, 50.0, 0.0))
    dish0 = len(verts)
    verts.append((-14.0, -20.0, -34.0))
    for cu, cv in ((15, 0), (7, 13), (-7, 13), (-15, 0), (-7, -13), (7, -13)):
        verts.append((
            -16.0 + (cu * 118 - cv * 23) / 128.0,
            -23.0 + (cv * 113) / 128.0,
            -39.0 - (cu * 49 + cv * 56) / 128.0,
        ))
    polys = []
    for k in range(sides):
        kn = (k + 1) % sides
        r0 = 1
        r1 = 1 + sides
        r2 = 1 + 2 * sides
        r3 = 1 + 3 * sides
        r4 = 1 + 4 * sides
        r5 = 1 + 5 * sides
        polys.append((0, r0 + k, r0 + kn))
        polys.append((r0 + k, r1 + k, r1 + kn, r0 + kn))
        polys.append((r1 + k, r2 + k, r2 + kn, r1 + kn))
        # Open double equatorial trench between r2 and r3
        polys.append((r3 + k, r4 + k, r4 + kn, r3 + kn))
        polys.append((r4 + k, r5 + k, r5 + kn, r4 + kn))
        polys.append((r5 + k, south, r5 + kn))
    polys.append((dish0, dish0 + 1, dish0 + 2, dish0 + 3))
    polys.append((dish0, dish0 + 3, dish0 + 4, dish0 + 5))
    polys.append((dish0, dish0 + 5, dish0 + 6, dish0 + 1))
    return verts, polys


def build_newell_teapot(sides=8, lid_ring=False, handle_mode="3d", scale=17.5):
    """Tessellate Martin Newell & Jim Blinn's 1975 Bezier teapot patches."""
    verts = []
    polys = []

    verts.append(newell_to_wire3d(0.0, 3.0, 0.0, scale))

    ring_specs = [
        eval_curve2(NEWELL_LID_KNOB, 0.45),
        eval_curve2(NEWELL_LID_KNOB, 1.00),
    ]
    if lid_ring:
        ring_specs.append(eval_curve2(NEWELL_LID_DOME, 0.50))
    ring_specs.extend([
        eval_curve2(NEWELL_UPPER_BODY, 0.00),
        eval_curve2(NEWELL_UPPER_BODY, 0.50),
        eval_curve2(NEWELL_UPPER_BODY, 1.00),
        eval_curve2(NEWELL_LOWER_BODY, 1.00),
    ])

    num_rings = len(ring_specs)
    for r, ny in ring_specs:
        for k in range(sides):
            ang = 2.0 * math.pi * k / sides
            nx = -r * math.sin(ang)
            nz = r * math.cos(ang)
            verts.append(newell_to_wire3d(nx, ny, nz, scale))

    for k in range(sides):
        kn = (k + 1) % sides
        polys.append((0, 1 + k, 1 + kn))
        for ri in range(num_rings - 1):
            a = 1 + ri * sides
            b = 1 + (ri + 1) * sides
            polys.append((a + k, b + k, b + kn, a + kn))

    base0 = 1 + (num_rings - 1) * sides
    polys.append(tuple([base0] + [base0 + sides - 1 - k for k in range(sides - 1)]))

    spout_samples = [
        (NEWELL_SPOUT_MAIN, 0.00),
        (NEWELL_SPOUT_MAIN, 0.45),
        (NEWELL_SPOUT_MAIN, 0.88),
        (NEWELL_SPOUT_TIP, 0.55),
    ]
    spout_base = len(verts)
    spout_centers = []
    for grid, v in spout_samples:
        top = eval_patch(grid, 0.0, v)
        sp = eval_patch(grid, 0.5, v)
        bot = eval_patch(grid, 1.0, v)
        sm = (sp[0], sp[1], -sp[2])
        ring_pts = [newell_to_wire3d(*p, scale) for p in (top, sp, bot, sm)]
        verts.extend(ring_pts)
        spout_centers.append(tuple(sum(p[j] for p in ring_pts) * 0.25 for j in range(3)))

    for ri in range(len(spout_samples) - 1):
        r0 = spout_base + ri * 4
        r1 = spout_base + (ri + 1) * 4
        mid_c = tuple((spout_centers[ri][j] + spout_centers[ri + 1][j]) * 0.5 for j in range(3))
        for k in range(4):
            kn = (k + 1) % 4
            polys.append(orient_poly_outward(verts, (r0 + k, r1 + k, r1 + kn, r0 + kn), mid_c))

    handle_samples = [
        (NEWELL_HANDLE_TOP, 0.00),
        (NEWELL_HANDLE_TOP, 0.50),
        (NEWELL_HANDLE_TOP, 1.00),
        (NEWELL_HANDLE_BOT, 0.50),
        (NEWELL_HANDLE_BOT, 1.00),
    ]
    handle_base = len(verts)
    if handle_mode == "3d":
        handle_centers = []
        for grid, v in handle_samples:
            inner = eval_patch(grid, 0.0, v)
            sp = eval_patch(grid, 0.5, v)
            outer = eval_patch(grid, 1.0, v)
            sm = (sp[0], sp[1], -sp[2])
            ring_pts = [newell_to_wire3d(*p, scale) for p in (inner, sp, outer, sm)]
            verts.extend(ring_pts)
            handle_centers.append(tuple(sum(p[j] for p in ring_pts) * 0.25 for j in range(3)))
        for ri in range(len(handle_samples) - 1):
            r0 = handle_base + ri * 4
            r1 = handle_base + (ri + 1) * 4
            mid_c = tuple((handle_centers[ri][j] + handle_centers[ri + 1][j]) * 0.5 for j in range(3))
            for k in range(4):
                kn = (k + 1) % 4
                polys.append(orient_poly_outward(verts, (r0 + k, r1 + k, r1 + kn, r0 + kn), mid_c))
    else:
        for grid, v in handle_samples:
            verts.append(newell_to_wire3d(*eval_patch(grid, 1.0, v), scale))
        for grid, v in handle_samples:
            verts.append(newell_to_wire3d(*eval_patch(grid, 0.0, v), scale))
        n = len(handle_samples)
        for k in range(n - 1):
            polys.append((handle_base + k, handle_base + k + 1))
            polys.append((handle_base + n + k, handle_base + n + k + 1))

    return verts, polys


def encode_model(model_id, name, color_rgb, verts, polys, verify_outward=True):
    sverts = [(x * 2.0, y * 2.0, z * 2.0) for (x, y, z) in verts]
    xs = "".join(enc_coord2(x) for (x, _, _) in sverts)
    ys = "".join(enc_coord2(y) for (_, y, _) in sverts)
    zs = "".join(enc_coord2(z) for (_, _, z) in sverts)
    assert len(xs) <= 255 and len(ys) <= 255 and len(zs) <= 255

    qverts = [(dec_coord2(xs, 2 * i), dec_coord2(ys, 2 * i), dec_coord2(zs, 2 * i))
              for i in range(len(verts))]
    max_dot, max_sc16, bbox70 = check_bounds(qverts)

    faces = []
    edges = []
    edge_map = {}
    for poly in polys:
        if len(poly) == 2:
            a, b = poly[0], poly[1]
            if a > b:
                a, b = b, a
            if (a, b) not in edge_map:
                edge_map[(a, b)] = len(edges)
                edges.append([a, b, 255, 255])
        else:
            fidx = len(faces)
            faces.append((poly[0], poly[1], poly[2]))
            for i in range(len(poly)):
                a, b = poly[i], poly[(i + 1) % len(poly)]
                if a > b:
                    a, b = b, a
                if (a, b) in edge_map:
                    edges[edge_map[(a, b)]][3] = fidx
                else:
                    edge_map[(a, b)] = len(edges)
                    edges.append([a, b, fidx, fidx])

    bad = 0
    if verify_outward:
        cx_all = sum(v[0] for v in qverts) / len(qverts)
        cy_all = sum(v[1] for v in qverts) / len(qverts)
        cz_all = sum(v[2] for v in qverts) / len(qverts)
        for a, b, c in faces:
            ax, ay, az = qverts[a]
            bx, by, bz = qverts[b]
            cx, cy, cz = qverts[c]
            ux, uy, uz = bx - ax, by - ay, bz - az
            vx, vy, vz = cx - ax, cy - ay, cz - az
            nx = -(uy * vz - uz * vy)
            ny = -(uz * vx - ux * vz)
            nz = -(ux * vy - uy * vx)
            mx = (ax + bx + cx) / 3.0 - cx_all
            my = (ay + by + cy) / 3.0 - cy_all
            mz = (az + bz + cz) / 3.0 - cz_all
            if nx * mx + ny * my + nz * mz <= 0:
                bad += 1

    # Emit 1-char base-64 for polygons using only verts 0..63, 2-char for any touching >= 64
    pchunks = []
    for w, group in (
        (1, [p for p in polys if all(i < 64 for i in p)]),
        (2, [p for p in polys if any(i >= 64 for i in p)]),
    ):
        cur = ""
        for poly in group:
            tok = "".join(enc_idx(idx, w) for idx in poly)
            if cur and len(cur) + 1 + len(tok) > 200:
                pchunks.append((w, cur))
                cur = tok
            else:
                cur = (cur + " " + tok) if cur else tok
        if cur:
            pchunks.append((w, cur))

    proc_name = "Load" + "".join(ch for ch in name if ch.isalnum())
    lines = [
        f"procedure {proc_name};",
        "begin",
        f"  ShipColor := RGBToColor({color_rgb[0]}, {color_rgb[1]}, {color_rgb[2]});",
        "  AddVerts(",
        f"    '{xs}',",
        f"    '{ys}',",
        f"    '{zs}');",
    ]
    for w, pc in pchunks:
        lines.append(f"  AddPolys({w}, '{pc}');")
    lines.append("end;")

    stats = {
        "name": name,
        "proc": proc_name,
        "verts": len(verts),
        "faces": len(faces),
        "edges": len(edges),
        "max_dot": max_dot,
        "max_sc16": max_sc16,
        "bbox70": bbox70,
        "inward": bad,
    }
    return "\n".join(lines), stats


def main():
    ap = argparse.ArgumentParser(description="Generate wire3d.pas model strings.")
    ap.add_argument("--ds-sides", type=int, default=8, help="Death Star latitude segments (default: 8)")
    ap.add_argument("--torus-major", type=int, default=8, help="Donut ring segments (default: 8)")
    ap.add_argument("--torus-minor", type=int, default=6, help="Donut tube segments (default: 6)")
    ap.add_argument("--teapot-sides", type=int, default=8, help="Teapot body segments (default: 8)")
    ap.add_argument("--teapot-lid-ring", action="store_true", help="Include mid lid-dome latitude ring")
    ap.add_argument("--teapot-handle", choices=("2d", "3d"), default="3d", help="Teapot handle geometry (default: 3d)")
    ap.add_argument("--teapot-scale", type=float, default=17.5, help="Teapot scale factor (default: 17.5)")
    args = ap.parse_args()

    # Models ordered by ascending edge count
    specs = [
        ("Tetrahedron", (255, 255, 0), *build_tetrahedron(), True),
        ("Cube", (255, 85, 255),
         [(34, -34, -34), (-34, -34, -34), (-34, -34, 34), (34, -34, 34),
          (34, 34, -34), (-34, 34, -34), (-34, 34, 34), (34, 34, 34)],
         [(0, 4, 5, 1), (1, 5, 6, 2), (2, 6, 7, 3), (3, 7, 4, 0), (0, 1, 2, 3), (4, 7, 6, 5)], True),
        ("Dart", (255, 255, 255),
         [(0, 0, 58), (0, -8, -4), (0, 8, -4), (-12, 2, -10), (12, 2, -10),
          (0, 0, -44), (-50, 8, -38), (50, 8, -38), (0, -32, -40)],
         [(0, 4, 1), (0, 2, 4), (0, 3, 2), (0, 1, 3),
          (5, 1, 4), (5, 4, 2), (5, 2, 3), (5, 3, 1),
          (3, 6), (5, 6), (4, 7), (5, 7), (1, 8), (5, 8)], False),
        ("Rocket", (255, 255, 0),
         [(0, -54, 0), (0, -2, 14), (14, -2, 0), (0, -2, -14), (-14, -2, 0),
          (0, 42, 0), (0, 54, 38), (38, 54, 0), (0, 54, -38), (-38, 54, 0)],
         [(0, 2, 3), (0, 3, 4), (0, 4, 1), (0, 1, 2),
          (5, 3, 2), (5, 4, 3), (5, 1, 4), (5, 2, 1),
          (1, 6), (5, 6), (2, 7), (5, 7), (3, 8), (5, 8), (4, 9), (5, 9)], True),
        ("Delta Wedge", (0, 255, 255),
         [(0, 0, 60), (-24, -10, 18), (24, -10, 18), (-60, 4, -36), (60, 4, -36),
          (-24, -12, -44), (24, -12, -44), (-44, 14, -44), (44, 14, -44), (0, 14, 28)],
         [(0, 2, 1), (1, 2, 6, 5), (0, 1, 3), (1, 5, 3), (0, 4, 2), (2, 4, 6),
          (0, 3, 9), (0, 9, 4), (9, 7, 8), (3, 7, 9), (4, 9, 8), (5, 6, 8, 7),
          (3, 5, 7), (4, 8, 6)], False),
        ("Icosahedron", (255, 85, 255), *build_icosahedron(), True),
        ("Battlezone Tank", (85, 255, 85), *build_battlezone_tank(), False),
        ("Cobra Mk3", (0, 255, 255), *build_cobra_mk3(), False),
        ("Donut", (255, 255, 0), *build_torus(args.torus_major, args.torus_minor), False),
        ("Death Star", (170, 170, 170), *build_death_star(args.ds_sides), True),
        ("Utah Teapot", (255, 85, 85),
         *build_newell_teapot(args.teapot_sides, args.teapot_lid_ring, args.teapot_handle, args.teapot_scale), False),
    ]

    max_v = max_f = max_e = 0
    blocks = []
    cases = []
    for mid, (name, rgb, verts, polys, chk) in enumerate(specs):
        blk, st = encode_model(mid, name, rgb, verts, polys, chk)
        max_v = max(max_v, st["verts"])
        max_f = max(max_f, st["faces"])
        max_e = max(max_e, st["edges"])
        bx = st["bbox70"]
        print(f"# Model {mid:2d} ({name:15s}): {st['verts']:2d}v {st['faces']:2d}f {st['edges']:3d}e "
              f"dot<={st['max_dot']:5d} sc16<={st['max_sc16']:5d} 60%=[{bx[0]}..{bx[1]},{bx[2]}..{bx[3]}] inw={st['inward']}")
        blocks.append(blk)
        cases.append(f"    {mid}: {st['proc']};")

    print(f"# NumModels = {len(specs)}; MaxVerts = {max_v}; MaxFaces = {max_f}; MaxEdges = {max_e};")
    print()
    print("\n\n".join(blocks))
    print()
    print("procedure LoadModel(Id: Integer);")
    print("begin")
    print("  EraseShip;")
    print("  NumVerts := 0;")
    print("  NumFaces := 0;")
    print("  NumEdges := 0;")
    print()
    print("  case Id of")
    print("\n".join(cases))
    print("  end;")
    print("end;")


if __name__ == "__main__":
    main()
