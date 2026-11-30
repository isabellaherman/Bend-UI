# Glyph: a glyph's outline (TTF.bend) made into the coverage mask the painter stamps (MASK.bend), and
# the cache that keeps every mask made, so a frame only places masks. FACE.bend chooses the font,
# the glyph and the pen; this file knows nothing of faces or text.
#
# How a mask is made (all in whole numbers, so laws can compute it):
# - The glyph's points in font units are scaled to 1/64 pixel ("subpixels") for a size px and one of 4
#   quarter pixel positions of the pen (`sub`, 0..3: the pen is sub/4 pixel right of a whole pixel),
#   rounded to the nearest subpixel, y down from the mask's top; only then are they made into curves,
#   so an on-curve point implied between two control points is placed at 1/128 pixel.
# - A quadratic curve becomes n = 1 + isqrt(dev / 4) straight edges (at most 64), dev = |x0 - 2cx +
#   x2| + |y0 - 2cy + y2| in subpixels: each edge stays within 1/64 pixel of the curve (`flat.count`).
# - Coverage follows the non-zero winding rule. For most glyphs each edge adds to the cells it crosses
#   (FreeType's "cover and area" method): a pixel's coverage is (the covers so far in its row x 128 -
#   its area) / 8192, exact for straight edges. That sum counts twice where two contours winding the
#   same way overlap, so a glyph with two such contours whose boxes meet (ç's cedilla on its c, ł, œ,
#   and Inter's many glyphs drawn with overlapping parts) takes the careful path instead: 32 sample
#   lines per pixel row, on each the exact spans where the winding number is not 0 (`careful`).
#   Against an independent reference (exact spans, 64 lines a row) over every face, the sizes 11 to
#   56, the four quarters and 57,456 glyph masks: mean 0.4 to 1.0 /255, p99 4, at most 9.
# - Coverage 0..1 becomes an alpha 0..255 rounded half up (half a pixel is 128), then is lifted
#   (`lift`) and packed in rows of 16 pixels, in strips 16 wide whose union is the mask's box (MASK.bend's
#   contract: x and w on the strip grid, h rows in every strip; `Mask.ok` holds for every mask).
#
# The lift: a mask over a light background in the stored-color blend the painter uses (as a browser
# does by default) makes thin stems look lighter than they are, so for dark text the alpha is raised
# to the power 0.8 (`lift_dark_text`, chosen by looking at 11 to 15 px Inter). Light text on a dark
# background has the opposite bias (stems look heavier), so it is not lifted (`lift_light_text`, the
# power 1.0). Which one a run gets is decided by the ground its fonts are marked for (FACE.bend's
# `on_dark`) and is part of the cache key, so both can live in one cache.
#
# The cache key, one word: glyph id (14 bits, below 16,384) | sub << 14 | px << 16 (8 bits, below 256)
# | face << 24 (3 bits, below 8) | lift << 27 (2 bits). Every text size of TOKENS.bend (11 to 56) fits,
# and so would a 96 or 200 px headline. A glyph id of 16,384 or more or a size of 256 px or more is
# made each time it is drawn, never kept: `get` and `fill` refuse to keep it (a size of 256 would
# otherwise spill into the face's bits and file the mask under another glyph's key), and `keep`
# refuses a key of 2^29 or more.
#
# The cache's size: it holds at most `cap()` (8,192) masks; the mask that would make it hold more
# empties it first (then it fills again with what is drawn next). A long English, Portuguese and code
# session needs about 700 masks for one screen and about 2,800 for 50 screens of varied sizes and
# faces; 8,192 is far from it. The cap bounds the cache, not every mask alive: a mask placed in paint
# items that a layout keeps (its own cache of laid-out parts) stays alive with them after the cache is
# emptied, until those items are dropped.
#
# Limits now:
# - No hinting: stems are not snapped to pixels, so small text is softer than a hinted renderer's.
# - Grayscale coverage only (no subpixel RGB).
# - A glyph larger than 700 pixels on a side would overflow the whole-number area sums (Inter at
#   256 px is about 320 pixels tall).
# - A contour that crosses itself is filled by the cover-and-area sums (no shipped glyph has one).
# - The careful path costs more: about 2 to 3 times a plain mask's time (masks are made once).

import Base
import ./TTF.bend as TTF
import ./MASK.bend as Mask

def pick(c: Bool, a: U32, b: U32) -> U32:
  match c:
    case True{}:
      a
    case False{}:
      b

# ---------- Signed whole numbers ----------

def neg(+n: U32) -> U32:
  (0 - n : U32)

# a / d rounded down (floor), a read as signed, d above 0.
def sdiv(+a: U32, +d: U32) -> U32:
  pick(TTF.is_neg(a), neg(((neg(a) + d - 1) / d : U32)), (a / d : U32))

# a / d rounded up (ceiling), a read as signed, d above 0.
def sceil(+a: U32, +d: U32) -> U32:
  neg(sdiv(neg(a), d))

# |a| for a read as signed.
def sabs(+a: U32) -> U32:
  pick(TTF.is_neg(a), neg(a), a)

# a < b, both read as signed.
def slt(+a: U32, +b: U32) -> Bool:
  (U32.xor(a, 2147483648) < U32.xor(b, 2147483648) : U32)

# v kept within lo..hi (signed).
def sclamp(+v: U32, +lo: U32, +hi: U32) -> U32:
  pick(slt(v, lo), lo, pick(slt(hi, v), hi, v))

# The least k (at most 64) whose (k + 1)^2 is above m: the whole square root of m, capped.
def isqrt.go(n: Nat, +k: U32, +m: U32) -> U32:
  match n:
    case 0n:
      k
    case 1n+j:
      isqrt.go(j, pick(((k + 1) * (k + 1) <= m : U32), (k + 1 : U32), k), m)

def isqrt(+m: U32) -> U32:
  isqrt.go(64n, 0, m)

# ---------- Cells ----------

def is_zero(n: Nat) -> Bool:
  match n:
    case 0n:
      True{}
    case 1n+k:
      False{}

# A cell's cover and area are the words 2i and 2i + 1 of the array, i = row * stride + column.

def add.k(+i: U32, +v: U32, r: Array<U32> & U32) -> Array<U32>:
  (a, old) = r
  Array.set(U32, a, i, (old + v : U32))

def add(a: Array<U32>, +i: U32, +v: U32) -> Array<U32>:
  add.k(i, v, Array.get(U32, a, i))

# A piece of an edge inside cell c of row r: from x fa to x fb (subpixels from the cell's left, 0..64)
# down dy subpixels; dir is 1 or -1 (the edge's winding).
def piece(a: Array<U32>, +r: U32, +c: U32, +stride: U32, +fa: U32, +fb: U32, +dy: U32, +dir: U32) -> Array<U32>:
  +i = ((r * stride + c) * 2 : U32)
  add(add(a, i, (dir * dy : U32)), (i + 1 : U32), (dir * dy * (fa + fb) : U32))

# The pieces of the part of an edge inside one row, from (xp, yp) to (xe, ye), cell after cell; `c`
# is the current cell, `right` the way it goes, n the cells left. The y where it leaves a cell is
# found on the line from (x0, y0) to (xe, ye).
def cells.go(+n: Nat, a: Array<U32>, right: Bool, +c: U32, +xp: U32, +yp: U32, +x0: U32, +y0: U32, +xe: U32, +ye: U32, +r: U32, +stride: U32, +dir: U32) -> Array<U32>:
  match n right:
    case 0n _:
      a
    case 1n+k True{}:
      +bx = U32.min(((c + 1) * 64 : U32), xe)
      +by = pick(is_zero(k), ye, (y0 + (bx - x0) * (ye - y0) / U32.max((xe - x0 : U32), 1) : U32))
      cells.go(k, piece(a, r, c, stride, (xp - c * 64 : U32), (bx - c * 64 : U32), (by - yp : U32), dir), True{}, (c + 1 : U32), bx, by, x0, y0, xe, ye, r, stride, dir)
    case 1n+k False{}:
      +bx = U32.max((c * 64 : U32), xe)
      +by = pick(is_zero(k), ye, (y0 + (x0 - bx) * (ye - y0) / U32.max((x0 - xe : U32), 1) : U32))
      cells.go(k, piece(a, r, c, stride, (xp - c * 64 : U32), (bx - c * 64 : U32), (by - yp : U32), dir), False{}, (c - 1 : U32), bx, by, x0, y0, xe, ye, r, stride, dir)

# The part of an edge inside row r, from (xa, ya) down to (xb, yb) (subpixels, not below 0): the
# cells from the one holding its start to the one holding its end.
def cells(a: Array<U32>, +xa: U32, +ya: U32, +xb: U32, +yb: U32, +r: U32, +stride: U32, +dir: U32) -> Array<U32>:
  +right = (xb > xa : U32)
  +same = U32.is_eq(xa, xb)
  +c0 = pick((right || same), U32.shrn(xa, 6n), U32.shrn((xa - 1 : U32), 6n))
  +n = pick(right, (U32.shrn((xb - 1 : U32), 6n) - U32.shrn(xa, 6n) + 1 : U32),
    pick(same, 1, (U32.shrn((xa - 1 : U32), 6n) - U32.shrn(xb, 6n) + 1 : U32)))
  cells.go(U32.to_nat(n), a, (right || same), c0, xa, ya, xa, ya, xb, yb, r, stride, dir)

# x on the edge from (xs, ys) to (xe, ye) at height y (ys <= y <= ye, ys < ye); x may go either way.
def x_at(+xs: U32, +ys: U32, +xe: U32, +ye: U32, +y: U32) -> U32:
  (xs + sdiv(((xe - xs) * (y - ys) : U32), (ye - ys : U32)) : U32)

# The rows an edge from (xs, ys) down to (xe, ye) crosses, from row r, n of them.
def rows(n: Nat, a: Array<U32>, +r: U32, +xs: U32, +ys: U32, +xe: U32, +ye: U32, +stride: U32, +dir: U32) -> Array<U32>:
  match n:
    case 0n:
      a
    case 1n+k:
      +ya = U32.max(ys, (r * 64 : U32))
      +yb = U32.min(ye, (r * 64 + 64 : U32))
      rows(k, cells(a, x_at(xs, ys, xe, ye, ya), ya, x_at(xs, ys, xe, ye, yb), yb, r, stride, dir), (r + 1 : U32), xs, ys, xe, ye, stride, dir)

def edge.down(down: Bool, a: Array<U32>, +x1: U32, +y1: U32, +x2: U32, +y2: U32, +stride: U32) -> Array<U32>:
  match down:
    case True{}:
      rows(U32.to_nat((U32.shrn((y2 - 1 : U32), 6n) - U32.shrn(y1, 6n) + 1 : U32)), a, U32.shrn(y1, 6n), x1, y1, x2, y2, stride, 1)
    case False{}:
      rows(U32.to_nat((U32.shrn((y1 - 1 : U32), 6n) - U32.shrn(y2, 6n) + 1 : U32)), a, U32.shrn(y2, 6n), x2, y2, x1, y1, stride, 4294967295)

def edge.flat(flat: Bool, down: Bool, a: Array<U32>, +x1: U32, +y1: U32, +x2: U32, +y2: U32, +stride: U32) -> Array<U32>:
  match flat:
    case True{}:
      a
    case False{}:
      edge.down(down, a, x1, y1, x2, y2, stride)

# A straight edge in subpixels of the mask (x right, y down), kept inside the mask (w by h pixels).
def edge(a: Array<U32>, +x1: U32, +y1: U32, +x2: U32, +y2: U32, +w: U32, +h: U32, +stride: U32) -> Array<U32>:
  +cx1 = sclamp(x1, 0, (w * 64 : U32))
  +cy1 = sclamp(y1, 0, (h * 64 : U32))
  +cx2 = sclamp(x2, 0, (w * 64 : U32))
  +cy2 = sclamp(y2, 0, (h * 64 : U32))
  edge.flat(U32.is_eq(cy1, cy2), (cy1 < cy2 : U32), a, cx1, cy1, cx2, cy2, stride)

# ---------- Curves ----------

def flat.steps(n: Nat, a: Array<U32>, +i: U32, +k: U32, +px: U32, +py: U32, +x0: U32, +y0: U32, +cx: U32, +cy: U32, +x2: U32, +y2: U32, +w: U32, +h: U32, +stride: U32) -> Array<U32>:
  match n:
    case 0n:
      a
    case 1n+m:
      +u = (k - i : U32)
      +kk = (k * k : U32)
      +qx = sdiv((x0 * u * u + 2 * cx * i * u + x2 * i * i + kk / 2 : U32), kk)
      +qy = sdiv((y0 * u * u + 2 * cy * i * u + y2 * i * i + kk / 2 : U32), kk)
      flat.steps(m, edge(a, px, py, qx, qy, w, h, stride), (i + 1 : U32), k, qx, qy, x0, y0, cx, cy, x2, y2, w, h, stride)

# How many straight edges a quadratic curve becomes: n = 1 + the whole square root of dev / 4, where
# dev = |x0 - 2cx + x2| + |y0 - 2cy + y2| in subpixels (at least the curve's |p0 - 2c + p2|). A
# quadratic cut in n equal steps of its parameter strays at most |p0 - 2c + p2| / (4 n^2) from its
# chords, and n^2 > dev / 4, so at most 1 subpixel: 1/64 pixel. At most 64 pieces (enough for dev up
# to 15,876 subpixels, a bend of about 250 pixels; past it the bound grows as (dev / 15,876) / 64 px).
def flat.count(+x0: U32, +y0: U32, +cx: U32, +cy: U32, +x2: U32, +y2: U32) -> U32:
  +dev = (sabs((x0 - 2 * cx + x2 : U32)) + sabs((y0 - 2 * cy + y2 : U32)) : U32)
  U32.min((1 + isqrt(U32.shrn(dev, 2n)) : U32), 64)

# A curve in subpixels (signed) as straight edges.
def quad(a: Array<U32>, +x0: U32, +y0: U32, +cx: U32, +cy: U32, +x2: U32, +y2: U32, +w: U32, +h: U32, +stride: U32) -> Array<U32>:
  +k = flat.count(x0, y0, cx, cy, x2, y2)
  flat.steps(U32.to_nat(k), a, 1, k, x0, y0, x0, y0, cx, cy, x2, y2, w, h, stride)

# How a glyph's font units become subpixels of its mask: v * px * 64 / upem rounded, plus (ox, oy);
# y turned down.
type Scale is Data:
  Scale{px: U32, upem: U32, ox: U32, oy: U32, w: U32, h: U32, stride: U32}

def units(+v: U32, +px: U32, +upem: U32) -> U32:
  sdiv((v * px * 64 + U32.shr(upem) : U32), upem)

def curve(c: TTF.Curve, a: Array<U32>, +s: Scale) -> Array<U32>:
  match c:
    case TTF.Line{ax, ay, bx, by}:
      Scale{+px, +upem, +ox, +oy, +w, +h, +stride} = s
      edge(a, (units(ax, px, upem) + ox : U32), (oy - units(ay, px, upem) : U32), (units(bx, px, upem) + ox : U32), (oy - units(by, px, upem) : U32), w, h, stride)
    case TTF.Quad{ax, ay, cx, cy, bx, by}:
      Scale{+px, +upem, +ox, +oy, +w, +h, +stride} = s
      quad(a, (units(ax, px, upem) + ox : U32), (oy - units(ay, px, upem) : U32), (units(cx, px, upem) + ox : U32), (oy - units(cy, px, upem) : U32),
        (units(bx, px, upem) + ox : U32), (oy - units(by, px, upem) : U32), w, h, stride)

def contour(cs: List<&2, TTF.Curve>, a: Array<U32>, +s: Scale) -> Array<U32>:
  match cs:
    case Nil{}:
      a
    case Con{c, rest}:
      contour(rest, curve(c, a, s), s)

def contours(cs: List<&2, List<&2, TTF.Curve>>, a: Array<U32>, +s: Scale) -> Array<U32>:
  match cs:
    case Nil{}:
      a
    case Con{c, rest}:
      contours(rest, contour(c, a, s), s)

# ---------- Reading the cells ----------

# Light text on a dark background: not lifted (mode 0). Dark text on a light background: alpha^0.8
# (mode 1). See the header.
def lift_light_text() -> U32:
  0

def lift_dark_text() -> U32:
  1

def lift.at(linear: Bool, +c: U32) -> U32:
  match linear:
    case True{}:
      c
    case False{}:
      F32.to_u32((F32.pow((U32.to_f32(c) / 255.0 : F32), 0.8) * 255.0 + 0.5 : F32))

def lift(+mode: U32, +c: U32) -> U32:
  lift.at(U32.is_eq(mode, 0), c)

# A pixel's alpha from the covers summed so far in its row (s, signed) and its own area.
def alpha(+s: U32, +area: U32) -> U32:
  U32.min(U32.shrn((sabs((s * 128 - area : U32)) * 255 + 4096 : U32), 13n), 255)

def row_end(end: Bool, +b: U32, row: List<&2, U32>, rows: List<&2, List<&2, U32>>) -> List<&2, List<&2, U32>>:
  match end:
    case True{}:
      TTF.rev(U32, b <> row, Nil{}) <> rows
    case False{}:
      rows

def row_next(end: Bool, +b: U32, row: List<&2, U32>) -> List<&2, U32>:
  match end:
    case True{}:
      Nil{}
    case False{}:
      b <> row

# The rows of alphas (each w long, top row first). The array is read twice per pixel: its cover
# (`area` False: the value just read is a cover), then its area. `s` sums the covers of the row so
# far, `cov` holds the cover just read.
def read(n: Nat, area: Bool, +x: U32, +y: U32, +w: U32, +stride: U32, +s: U32, +cov: U32, +mode: U32, +row: List<&2, U32>, rows: List<&2, List<&2, U32>>, r: Array<U32> & U32) -> List<&2, List<&2, U32>>:
  match n area:
    case 0n _:
      (a, v) = r
      TTF.rev(List<&2, U32>, rows, Nil{})
    case 1n+k False{}:
      (a, +v) = r
      read(k, True{}, x, y, w, stride, s, v, mode, row, rows, Array.get(U32, a, ((y * stride + x) * 2 + 1 : U32)))
    case 1n+k True{}:
      (a, +v) = r
      +sum = (s + cov : U32)
      +b = lift(mode, alpha(sum, v))
      +end = U32.is_eq((x + 1 : U32), w)
      +nx = pick(end, 0, (x + 1 : U32))
      +ny = pick(end, (y + 1 : U32), y)
      read(k, False{}, nx, ny, w, stride, pick(end, 0, sum), 0, mode, row_next(end, b, row), row_end(end, b, row, rows),
        Array.get(U32, a, ((ny * stride + nx) * 2 : U32)))

# ---------- Edges, for the careful path ----------
#
# The cover-and-area sums are exact for one contour, and for contours that do not overlap or that
# wind against each other (a counter, the hole of an "o"). Where two contours winding the same way
# overlap (the cedilla of ç on its c, the bar of ł, the joint of œ), their sum counts the shared part
# twice; capping at full only helps pixels fully inside. For such glyphs `cover` uses sample lines
# instead: 32 horizontal lines per pixel row, and on each the exact spans where the non-zero winding
# number is not 0, each adding its length to the pixels it crosses. Coverage is then exact across
# each line and sampled every 1/32 pixel down a row.

# A straight edge in subpixels of the mask, kept inside it.
type Edge is Data:
  Edge{x1: U32, y1: U32, x2: U32, y2: U32}

def seg.at(flat: Bool, +x1: U32, +y1: U32, +x2: U32, +y2: U32, acc: List<&2, Edge>) -> List<&2, Edge>:
  match flat:
    case True{}:
      acc
    case False{}:
      Edge{x1, y1, x2, y2} <> acc

# The edge from (x1, y1) to (x2, y2) kept inside a w by h mask, in front of acc; a level edge adds
# nothing (it bounds no area and crosses no sample line).
def seg(+x1: U32, +y1: U32, +x2: U32, +y2: U32, +w: U32, +h: U32, acc: List<&2, Edge>) -> List<&2, Edge>:
  +cy1 = sclamp(y1, 0, (h * 64 : U32))
  +cy2 = sclamp(y2, 0, (h * 64 : U32))
  seg.at(U32.is_eq(cy1, cy2), sclamp(x1, 0, (w * 64 : U32)), cy1, sclamp(x2, 0, (w * 64 : U32)), cy2, acc)

def flat.edges(n: Nat, +i: U32, +k: U32, +px: U32, +py: U32, +x0: U32, +y0: U32, +cx: U32, +cy: U32, +x2: U32, +y2: U32, +w: U32, +h: U32, acc: List<&2, Edge>) -> List<&2, Edge>:
  match n:
    case 0n:
      acc
    case 1n+m:
      +u = (k - i : U32)
      +kk = (k * k : U32)
      +qx = sdiv((x0 * u * u + 2 * cx * i * u + x2 * i * i + kk / 2 : U32), kk)
      +qy = sdiv((y0 * u * u + 2 * cy * i * u + y2 * i * i + kk / 2 : U32), kk)
      flat.edges(m, (i + 1 : U32), k, qx, qy, x0, y0, cx, cy, x2, y2, w, h, seg(px, py, qx, qy, w, h, acc))

def curve.edges(c: TTF.Curve, +s: Scale, acc: List<&2, Edge>) -> List<&2, Edge>:
  match c:
    case TTF.Line{ax, ay, bx, by}:
      Scale{+px, +upem, +ox, +oy, +w, +h, _} = s
      seg((units(ax, px, upem) + ox : U32), (oy - units(ay, px, upem) : U32), (units(bx, px, upem) + ox : U32), (oy - units(by, px, upem) : U32), w, h, acc)
    case TTF.Quad{ax, ay, cx, cy, bx, by}:
      Scale{+px, +upem, +ox, +oy, +w, +h, _} = s
      +x0 = (units(ax, px, upem) + ox : U32)
      +y0 = (oy - units(ay, px, upem) : U32)
      +x1 = (units(cx, px, upem) + ox : U32)
      +y1 = (oy - units(cy, px, upem) : U32)
      +x2 = (units(bx, px, upem) + ox : U32)
      +y2 = (oy - units(by, px, upem) : U32)
      +k = flat.count(x0, y0, x1, y1, x2, y2)
      flat.edges(U32.to_nat(k), 1, k, x0, y0, x0, y0, x1, y1, x2, y2, w, h, acc)

def contour.edges(cs: List<&2, TTF.Curve>, +s: Scale, acc: List<&2, Edge>) -> List<&2, Edge>:
  match cs:
    case Nil{}:
      acc
    case Con{c, rest}:
      contour.edges(rest, s, curve.edges(c, s, acc))

# Each contour's edges, in subpixels of the mask.
def edges(cs: List<&2, List<&2, TTF.Curve>>, +s: Scale) -> List<&2, List<&2, Edge>>:
  match cs:
    case Nil{}:
      Nil{}
    case Con{c, rest}:
      contour.edges(c, s, Nil{}) <> edges(rest, s)

# A contour's box and twice its signed area (which way it winds).
type Shape is Data:
  Shape{x0: U32, y0: U32, x1: U32, y1: U32, area: U32}

def shape.go(es: List<&2, Edge>, +x0: U32, +y0: U32, +x1: U32, +y1: U32, +ar: U32) -> Shape:
  match es:
    case Nil{}:
      Shape{x0, y0, x1, y1, ar}
    case Con{Edge{+ax, +ay, +bx, +by}, rest}:
      shape.go(rest, U32.min(x0, U32.min(ax, bx)), U32.min(y0, U32.min(ay, by)), U32.max(x1, U32.max(ax, bx)), U32.max(y1, U32.max(ay, by)), (ar + ax * by - bx * ay : U32))

def shape(es: List<&2, Edge>) -> Shape:
  shape.go(es, 4294967295, 4294967295, 0, 0, 0)

# Whether two contours overlap and wind the same way (both their areas of one sign, not 0).
def clash(+a: Shape, +b: Shape) -> Bool:
  Shape{ax0, ay0, ax1, ay1, +aa} = a
  Shape{bx0, by0, bx1, by1, +ba} = b
  (ax0 < bx1 : U32) && (bx0 < ax1 : U32) && (ay0 < by1 : U32) && (by0 < ay1 : U32) && U32.is_ne(aa, 0) && U32.is_ne(ba, 0)
    && U32.is_eq(TTF.pick(TTF.is_neg(aa), 1, 0), TTF.pick(TTF.is_neg(ba), 1, 0))

def clash.any(+a: Shape, ss: List<&2, Shape>) -> Bool:
  match ss:
    case Nil{}:
      False{}
    case Con{+b, rest}:
      clash(a, b) || clash.any(a, rest)

def clashes(ss: List<&2, Shape>) -> Bool:
  match ss:
    case Nil{}:
      False{}
    case Con{+a, +rest}:
      clash.any(a, rest) || clashes(rest)

def shapes(cs: List<&2, List<&2, Edge>>) -> List<&2, Shape>:
  match cs:
    case Nil{}:
      Nil{}
    case Con{c, rest}:
      shape(c) <> shapes(rest)

# Whether a glyph's contours (as edges) need the careful path.
def careful(+cs: List<&2, List<&2, Edge>>) -> Bool:
  clashes(shapes(cs))

# ---------- Sample lines ----------

# A sample line's crossing: x (subpixels) and the winding it adds (1 or -1).
type Cross is Data:
  Cross{x: U32, d: U32}

def cross.at(on: Bool, +xs: U32, +ys: U32, +xe: U32, +ye: U32, +y: U32, +d: U32, acc: List<&2, Cross>) -> List<&2, Cross>:
  match on:
    case True{}:
      Cross{x_at(xs, ys, xe, ye, y), d} <> acc
    case False{}:
      acc

# Where the edges cross the line at height y (an edge holds its top end, not its bottom).
def crossings(es: List<&2, Edge>, +y: U32, acc: List<&2, Cross>) -> List<&2, Cross>:
  match es:
    case Nil{}:
      acc
    case Con{Edge{+x1, +y1, +x2, +y2}, rest}:
      +down = (y1 < y2 : U32)
      crossings(rest, y, cross.at(((down && (y1 <= y : U32) && (y < y2 : U32)) || (Bool.not(down) && (y2 <= y : U32) && (y < y1 : U32))),
        pick(down, x1, x2), pick(down, y1, y2), pick(down, x2, x1), pick(down, y2, y1), y, pick(down, 1, 4294967295), acc))

def cross_x(+c: Cross) -> U32:
  Cross{x, _} = c
  x

def xpick(c: Bool, a: List<&2, Cross>, b: List<&2, Cross>) -> List<&2, Cross>:
  match c:
    case True{}:
      a
    case False{}:
      b

def insert(xs: List<&2, Cross>, +c: Cross) -> List<&2, Cross>:
  match xs:
    case Nil{}:
      [c]
    case Con{+y, +rest}:
      xpick(slt(cross_x(c), cross_x(y)), c <> y <> rest, y <> insert(rest, c))

def sort(xs: List<&2, Cross>, acc: List<&2, Cross>) -> List<&2, Cross>:
  match xs:
    case Nil{}:
      acc
    case Con{+c, rest}:
      sort(rest, insert(acc, c))

# The span from xa to xb (subpixels, xa < xb, inside the row) added to its pixels: n pixels from c.
def span.go(n: Nat, a: Array<U32>, +c: U32, +xa: U32, +xb: U32, +base: U32) -> Array<U32>:
  match n:
    case 0n:
      a
    case 1n+k:
      +lo = U32.max(xa, (c * 64 : U32))
      +hi = U32.min(xb, (c * 64 + 64 : U32))
      span.go(k, add(a, (base + c : U32), (hi - lo : U32)), (c + 1 : U32), xa, xb, base)

def span(a: Array<U32>, +xa: U32, +xb: U32, +base: U32, +w: U32) -> Array<U32>:
  +lo = U32.min(xa, (w * 64 : U32))
  +hi = U32.min(xb, (w * 64 : U32))
  +c0 = U32.shrn(lo, 6n)
  +n = pick((hi > lo : U32), (U32.shrn((hi - 1 : U32), 6n) - c0 + 1 : U32), 0)
  span.go(U32.to_nat(n), a, c0, lo, hi, base)

# Along a line's crossings in order: where the winding number is not 0, its span is added.
def span.pick(on: Bool, a: Array<U32>, +xa: U32, +xb: U32, +base: U32, +w: U32) -> Array<U32>:
  match on:
    case True{}:
      span(a, xa, xb, base, w)
    case False{}:
      a

# The edges that reach row r (subpixels r * 64 to r * 64 + 64).

def sweep(xs: List<&2, Cross>, a: Array<U32>, +wind: U32, +from: U32, +base: U32, +w: U32) -> Array<U32>:
  match xs:
    case Nil{}:
      a
    case Con{Cross{+x, +d}, rest}:
      sweep(rest, span.pick(U32.is_ne(wind, 0), a, from, x, base, w), (wind + d : U32), x, base, w)

def epick(on: Bool, +e: Edge, acc: List<&2, Edge>) -> List<&2, Edge>:
  match on:
    case True{}:
      e <> acc
    case False{}:
      acc

def in_row(es: List<&2, Edge>, +r: U32, acc: List<&2, Edge>) -> List<&2, Edge>:
  match es:
    case Nil{}:
      acc
    case Con{+e, rest}:
      Edge{+x1, +y1, +x2, +y2} = e
      in_row(rest, r, epick(((U32.min(y1, y2) < r * 64 + 64 : U32) && (U32.max(y1, y2) > r * 64 : U32)), e, acc))

def all_edges(cs: List<&2, List<&2, Edge>>, acc: List<&2, Edge>) -> List<&2, Edge>:
  match cs:
    case Nil{}:
      acc
    case Con{c, rest}:
      all_edges(rest, TTF.cat(Edge, c, acc))

# The 32 sample lines of row r: line j at r * 64 + 2j + 1.
def lines(n: Nat, a: Array<U32>, +es: List<&2, Edge>, +r: U32, +j: U32, +w: U32) -> Array<U32>:
  match n:
    case 0n:
      a
    case 1n+k:
      lines(k, sweep(sort(crossings(es, (r * 64 + j * 2 + 1 : U32), Nil{}), Nil{}), a, 0, 0, (r * w : U32), w), es, r, (j + 1 : U32), w)

def rows.lines(n: Nat, a: Array<U32>, +es: List<&2, Edge>, +r: U32, +w: U32) -> Array<U32>:
  match n:
    case 0n:
      a
    case 1n+k:
      rows.lines(k, lines(32n, a, in_row(es, r, Nil{}), r, 0, w), es, (r + 1 : U32), w)

# The rows of alphas from the summed span lengths (out of 64 x 32 = 2048 a pixel), n pixels left.
def read.lines(n: Nat, +i: U32, +x: U32, +w: U32, +mode: U32, +row: List<&2, U32>, rows: List<&2, List<&2, U32>>, r: Array<U32> & U32) -> List<&2, List<&2, U32>>:
  match n:
    case 0n:
      (a, v) = r
      TTF.rev(List<&2, U32>, rows, Nil{})
    case 1n+k:
      (a, +v) = r
      +b = lift(mode, U32.min(U32.shrn((v * 255 + 1024 : U32), 11n), 255))
      +end = U32.is_eq((x + 1 : U32), w)
      +nx = pick(end, 0, (x + 1 : U32))
      read.lines(k, (i + 1 : U32), nx, w, mode, row_next(end, b, row), row_end(end, b, row, rows), Array.get(U32, a, (i + 1 : U32)))

# ---------- From points ----------
#
# A glyph's points are scaled to subpixels first, and only then made into curves (TTF.curves), so the
# on-curve point implied halfway between two control points is placed at 1/128 pixel, not rounded in
# font units (half a font unit is 0.03 pixel at 56 px of a 1000-unit font).

def pt.sub(p: TTF.Pt, +s: Scale) -> TTF.Pt:
  TTF.Pt{+x, +y, on} = p
  Scale{+px, +upem, +ox, +oy, _, _, _} = s
  TTF.Pt{(units(x, px, upem) + ox : U32), (oy - units(y, px, upem) : U32), on}

def pts.sub.one(ps: List<&2, TTF.Pt>, +s: Scale) -> List<&2, TTF.Pt>:
  match ps:
    case Nil{}:
      Nil{}
    case Con{p, rest}:
      pt.sub(p, s) <> pts.sub.one(rest, s)

def pts.sub(cs: List<&2, List<&2, TTF.Pt>>, +s: Scale) -> List<&2, List<&2, TTF.Pt>>:
  match cs:
    case Nil{}:
      Nil{}
    case Con{c, rest}:
      pts.sub.one(c, s) <> pts.sub(rest, s)

# A curve already in subpixels of a w by h mask, as edges.
def curve.raw(c: TTF.Curve, +w: U32, +h: U32, acc: List<&2, Edge>) -> List<&2, Edge>:
  match c:
    case TTF.Line{+x0, +y0, +x2, +y2}:
      seg(x0, y0, x2, y2, w, h, acc)
    case TTF.Quad{+x0, +y0, +x1, +y1, +x2, +y2}:
      +k = flat.count(x0, y0, x1, y1, x2, y2)
      flat.edges(U32.to_nat(k), 1, k, x0, y0, x0, y0, x1, y1, x2, y2, w, h, acc)

def contour.raw(cs: List<&2, TTF.Curve>, +w: U32, +h: U32, acc: List<&2, Edge>) -> List<&2, Edge>:
  match cs:
    case Nil{}:
      acc
    case Con{c, rest}:
      contour.raw(rest, w, h, curve.raw(c, w, h, acc))

def edges.raw(cs: List<&2, List<&2, TTF.Curve>>, +w: U32, +h: U32) -> List<&2, List<&2, Edge>>:
  match cs:
    case Nil{}:
      Nil{}
    case Con{c, rest}:
      contour.raw(c, w, h, Nil{}) <> edges.raw(rest, w, h)

# The cells' cover and area sums from every edge.
def area.edges(es: List<&2, Edge>, a: Array<U32>, +w: U32, +h: U32, +stride: U32) -> Array<U32>:
  match es:
    case Nil{}:
      a
    case Con{Edge{+x1, +y1, +x2, +y2}, rest}:
      area.edges(rest, edge(a, x1, y1, x2, y2, w, h, stride), w, h, stride)

def area.all(cs: List<&2, List<&2, Edge>>, a: Array<U32>, +w: U32, +h: U32, +stride: U32) -> Array<U32>:
  match cs:
    case Nil{}:
      a
    case Con{c, rest}:
      area.all(rest, area.edges(c, a, w, h, stride), w, h, stride)

# ---------- Coverage ----------

# The alphas by sample lines (the careful path) or by cover and area sums (exact when no two contours
# that wind the same way overlap).
def cover.by(lines: Bool, +es: List<&2, List<&2, Edge>>, +w: U32, +h: U32, +mode: U32) -> List<&2, List<&2, U32>>:
  match lines:
    case True{}:
      a = rows.lines(U32.to_nat(h), Array.new(U32, U32.log2((w * h * 2 : U32)), 0), all_edges(es, Nil{}), 0, w)
      read.lines(U32.to_nat((w * h : U32)), 0, 0, w, mode, Nil{}, Nil{}, Array.get(U32, a, 0))
    case False{}:
      +stride = (w + 1 : U32)
      a = area.all(es, Array.new(U32, U32.log2((stride * h * 4 : U32)), 0), w, h, stride)
      read(U32.to_nat((w * h * 2 : U32)), False{}, 0, 0, w, stride, 0, 0, mode, Nil{}, Nil{}, Array.get(U32, a, 0))

# The alphas of a glyph's contours of points (font units) in a w by h mask scaled by s.
def cover.points(cs: List<&2, List<&2, TTF.Pt>>, +w: U32, +h: U32, +mode: U32, +s: Scale) -> List<&2, List<&2, U32>>:
  +es = edges.raw(TTF.curves(pts.sub(cs, s)), w, h)
  cover.by(careful(es), es, w, h, mode)

# The alphas of a w by h mask from contours of curves in font units scaled by s (lift mode `mode`),
# each row w long, top row first. The whole-number heart of `mask` (which goes from the glyph's points
# instead, `cover.points`), stated by laws.
def cover(cs: List<&2, List<&2, TTF.Curve>>, +w: U32, +h: U32, +mode: U32, +s: Scale) -> List<&2, List<&2, U32>>:
  +es = edges(cs, s)
  cover.by(careful(es), es, w, h, mode)

# ---------- Packing ----------

def drop(n: Nat, xs: List<&2, U32>) -> List<&2, U32>:
  match n xs:
    case 1n+k Con{x, rest}:
      drop(k, rest)
    case _ xs:
      xs

def w4(xs: List<&2, U32>) -> U32:
  match xs:
    case Con{a, Con{b, Con{c, Con{d, rest}}}}:
      (a + b * 256 + c * 65536 + d * 16777216 : U32)
    case Con{a, Con{b, Con{c, Nil{}}}}:
      (a + b * 256 + c * 65536 : U32)
    case Con{a, Con{b, Nil{}}}:
      (a + b * 256 : U32)
    case Con{a, Nil{}}:
      a
    case Nil{}:
      0

# 16 alphas (fewer: zeros after) as a mask row: pixel k in byte k % 4 of word k / 4.
def row16(+xs: List<&2, U32>) -> Mask.Row:
  Mask.Row{w4(xs), w4(drop(4n, xs)), w4(drop(8n, xs)), w4(drop(12n, xs))}

def strip_rows(rows: List<&2, List<&2, U32>>, +s: Nat) -> List<&2, Mask.Row>:
  match rows:
    case Nil{}:
      Nil{}
    case Con{r, rest}:
      row16(drop(s, r)) <> strip_rows(rest, s)

# Rows of alphas as strips 16 pixels wide, the first at (x0, y0).
def strips(n: Nat, +i: U32, +rows: List<&2, List<&2, U32>>, +x0: U32, +y0: U32, +h: U32) -> List<&2, Mask.Strip>:
  match n:
    case 0n:
      Nil{}
    case 1n+k:
      Mask.Strip{(x0 + 16 * i : U32), y0, h, strip_rows(rows, U32.to_nat((16 * i : U32)))} <> strips(k, (i + 1 : U32), rows, x0, y0, h)

# ---------- Masks ----------

def empty() -> Mask.Mask:
  Mask.Mask{0, 0, 0, 0, Nil{}}

def mask.fill(none: Bool, +f: TTF.Font, +g: U32, +mode: U32, +x0: U32, +y0: U32, +w: U32, +h: U32, +s: Scale) -> Mask.Mask:
  match none:
    case True{}:
      empty()
    case False{}:
      Mask.Mask{x0, y0, ((w + 15) / 16 * 16 : U32), h, strips(U32.to_nat(((w + 15) / 16 : U32)), 0, cover.points(TTF.points(f, g), w, h, mode, s), x0, y0, h)}

def mask.box(+f: TTF.Font, +g: U32, +px: U32, +sub: U32, +mode: U32, box: TTF.Box) -> Mask.Mask:
  TTF.Box{+bx0, +by0, +bx1, +by1} = box
  +upem = TTF.units_per_em(f)
  +x0 = sdiv((sdiv((bx0 * px * 64 : U32), upem) + sub * 16 : U32), 64)
  +x1 = sceil((sceil((bx1 * px * 64 : U32), upem) + sub * 16 : U32), 64)
  +y0 = sdiv(neg(sceil((by1 * px * 64 : U32), upem)), 64)
  +y1 = sceil(neg(sdiv((by0 * px * 64 : U32), upem)), 64)
  +w = pick(slt(x0, x1), (x1 - x0 : U32), 0)
  +h = pick(slt(y0, y1), (y1 - y0 : U32), 0)
  +none = (U32.is_eq(w, 0) || U32.is_eq(h, 0) || (U32.is_eq(bx0, bx1) && U32.is_eq(by0, by1)))
  mask.fill(none, f, g, mode, x0, y0, w, h, Scale{px, upem, (sub * 16 - x0 * 64 : U32), neg((y0 * 64 : U32)), w, h, (w + 1 : U32)})

# Glyph g of a font at px pixels, the pen sub/4 pixel right of a whole pixel (sub 0..3), lifted by
# `mode` (lift_dark_text or lift_light_text). An empty glyph (a space) is the empty mask.
def mask(+f: TTF.Font, +g: U32, +px: U32, +sub: U32, +mode: U32) -> Mask.Mask:
  mask.box(f, g, px, sub, mode, TTF.bbox(f, g))

# ---------- The cache ----------

# Masks by key, a binary trie over the key's 29 bits, the highest first.
type Tab is Data:
  TNone{}
  TVal{v: Mask.Mask}
  TBr{lo: Tab, hi: Tab}

def tab_top() -> U32:
  268435456

def tab_set.go(d: Nat, t: Tab, b: Bool, +k: U32, +m: U32, +v: Mask.Mask) -> Tab:
  match d t b:
    case 0n _ _:
      TVal{v}
    case 1n+e TBr{lo, hi} False{}:
      +h = U32.shr(m)
      TBr{tab_set.go(e, lo, U32.is_ne((k .&. h : U32), 0), k, h, v), hi}
    case 1n+e TBr{lo, hi} True{}:
      +h = U32.shr(m)
      TBr{lo, tab_set.go(e, hi, U32.is_ne((k .&. h : U32), 0), k, h, v)}
    case 1n+e _ False{}:
      +h = U32.shr(m)
      TBr{tab_set.go(e, TNone{}, U32.is_ne((k .&. h : U32), 0), k, h, v), TNone{}}
    case 1n+e _ True{}:
      +h = U32.shr(m)
      TBr{TNone{}, tab_set.go(e, TNone{}, U32.is_ne((k .&. h : U32), 0), k, h, v)}

def tab_get.go(t: Tab, b: Bool, +k: U32, +m: U32) -> Maybe<&2, Mask.Mask>:
  match t b:
    case TVal{v} _:
      Some{v}
    case TBr{lo, hi} False{}:
      +h = U32.shr(m)
      tab_get.go(lo, U32.is_ne((k .&. h : U32), 0), k, h)
    case TBr{lo, hi} True{}:
      +h = U32.shr(m)
      tab_get.go(hi, U32.is_ne((k .&. h : U32), 0), k, h)
    case TNone{} _:
      None{}

# The masks made so far and how many.
type Cache is Data:
  Cache{tab: Tab, n: U32}

def cache0() -> Cache:
  Cache{TNone{}, 0}

def cap() -> U32:
  8192

def size(+c: Cache) -> U32:
  Cache{_, n} = c
  n

# A mask's key: glyph id | sub << 14 | px << 16 | face << 24 | lift mode << 27.
def key(+g: U32, +sub: U32, +px: U32, +face: U32, +mode: U32) -> U32:
  (g + sub * 16384 + px * 65536 + face * 16777216 + mode * 134217728 : U32)

# Whether a mask may be kept: glyph id below 16,384, size below 256 px, face below 8, mode below 4.
def keeps(+g: U32, +px: U32, +face: U32, +mode: U32) -> Bool:
  (g < 16384 : U32) && (px < 256 : U32) && (face < 8 : U32) && (mode < 4 : U32)

def find(+c: Cache, +k: U32) -> Maybe<&2, Mask.Mask>:
  Cache{t, _} = c
  tab_get.go(t, U32.is_ne((k .&. tab_top() : U32), 0), k, tab_top())

def keep.at(full: Bool, t: Tab, +n: U32, +k: U32, +m: Mask.Mask) -> Cache:
  match full:
    case True{}:
      Cache{tab_set.go(29n, TNone{}, U32.is_ne((k .&. tab_top() : U32), 0), k, tab_top(), m), 1}
    case False{}:
      Cache{tab_set.go(29n, t, U32.is_ne((k .&. tab_top() : U32), 0), k, tab_top(), m), (n + 1 : U32)}

# The cache with the mask under key k (which it did not hold). Full (cap() masks), it is emptied first.
def keep.ok(ok: Bool, c: Cache, +k: U32, +m: Mask.Mask) -> Cache:
  match ok:
    case False{}:
      c
    case True{}:
      Cache{t, +n} = c
      keep.at((n >= cap() : U32), t, n, k, m)

# Low level: callers pass the key of fields `keeps` accepts (`get` and `fill` do). A key of 2^29 or
# more (not a key at all) is refused: the cache is unchanged.
def keep(c: Cache, +k: U32, +m: Mask.Mask) -> Cache:
  keep.ok((k < 536870912 : U32), c, k, m)

def got(m: Maybe<&2, Mask.Mask>, c: Cache, +f: TTF.Font, +g: U32, +px: U32, +sub: U32, +k: U32, +mode: U32) -> Cache & Mask.Mask:
  match m:
    case Some{v}:
      (c, v)
    case None{}:
      +made = mask(f, g, px, sub, mode)
      (keep(c, k, made), made)

def get.at(keepable: Bool, +c: Cache, +f: TTF.Font, +g: U32, +px: U32, +sub: U32, +face: U32, +mode: U32) -> Cache & Mask.Mask:
  match keepable:
    case True{}:
      +k = key(g, sub, px, face, mode)
      got(find(c, k), c, f, g, px, sub, k, mode)
    case False{}:
      (c, mask(f, g, px, sub, mode))

# Glyph g's mask from the cache, made and kept when missing (or made and not kept, past the key's
# limits), beside the cache. `face` is the font's number in the key (FACE.bend's faces).
def get(+c: Cache, +f: TTF.Font, +g: U32, +px: U32, +sub: U32, +face: U32, +mode: U32) -> Cache & Mask.Mask:
  get.at(keeps(g, px, face, mode), c, f, g, px, sub, face, mode)

# ---------- Filling many at once ----------

# A mask to make: its key, its font, glyph, size, quarter pixel and lift mode.
type Job is Data:
  Job{key: U32, font: TTF.Font, g: U32, px: U32, sub: U32, mode: U32}

# Whether a job may be kept: what `keeps` allows, and its key the key of its own fields (a size of
# 256 px or more would otherwise spill into the face's bits and file the mask under another glyph's
# key). The face is read back from the key's bits 24..26.
def job.ok(+j: Job) -> Bool:
  Job{+k, _, +g, +px, +sub, +mode} = j
  keeps(g, px, (U32.shrn(k, 24n) .&. 7 : U32), mode) && (sub < 4 : U32) && U32.is_eq(k, key(g, sub, px, (U32.shrn(k, 24n) .&. 7 : U32), mode))

def job.key(+j: Job) -> U32:
  Job{k, _, _, _, _, _} = j
  k

def seen.add(new: Bool, +k: U32, t: Tab) -> Tab:
  match new:
    case True{}:
      tab_set.go(29n, t, U32.is_ne((k .&. tab_top() : U32), 0), k, tab_top(), empty())
    case False{}:
      t

def job.add(new: Bool, +j: Job, acc: List<&2, Job>) -> List<&2, Job>:
  match new:
    case True{}:
      j <> acc
    case False{}:
      acc

def is_none(m: Maybe<&2, Mask.Mask>) -> Bool:
  match m:
    case None{}:
      True{}
    case Some{v}:
      False{}

# The jobs whose masks the cache lacks, each key once.
def missing(js: List<&2, Job>, +c: Cache, +seen: Tab, acc: List<&2, Job>) -> List<&2, Job>:
  match js:
    case Nil{}:
      acc
    case Con{+j, rest}:
      +k = job.key(j)
      +new = (job.ok(j) && is_none(find(c, k)) && is_none(tab_get.go(seen, U32.is_ne((k .&. tab_top() : U32), 0), k, tab_top())))
      missing(rest, c, seen.add(new, k, seen), job.add(new, j, acc))

# A made mask and its key.
type Made is Data:
  Made{key: U32, m: Mask.Mask}

def deal(js: List<&2, Job>, a: List<&2, Job>, b: List<&2, Job>) -> List<&2, Job> & List<&2, Job>:
  match js:
    case Nil{}:
      (a, b)
    case Con{j, rest}:
      deal(rest, b, j <> a)

def made.seq(js: List<&2, Job>, acc: List<&2, Made>) -> List<&2, Made>:
  match js:
    case Nil{}:
      acc
    case Con{j, rest}:
      Job{+k, +f, +g, +px, +sub, +mode} = j
      made.seq(rest, Made{k, mask(f, g, px, sub, mode)} <> acc)

def made.cat(xs: List<&2, Made>, ys: List<&2, Made>) -> List<&2, Made>:
  match xs:
    case Nil{}:
      ys
    case Con{x, rest}:
      made.cat(rest, x <> ys)

# The jobs of the pair made on k levels of two-way forks (2^k leaves, each on its own core).
def made.par(+k: Nat, p: List<&2, Job> & List<&2, Job>) -> List<&2, Made>:
  match k:
    case 0n:
      (a, b) = p
      made.seq(a, made.seq(b, Nil{}))
    case 1n+e:
      (a, b) = p
      x y = made.par(e, deal(a, Nil{}, Nil{})) made.par(e, deal(b, Nil{}, Nil{}))
      made.cat(x, y)

def made.keep(ms: List<&2, Made>, c: Cache) -> Cache:
  match ms:
    case Nil{}:
      c
    case Con{m, rest}:
      Made{k, v} = m
      made.keep(rest, keep(c, k, v))

# The cache with the masks of every job in it, those it lacked made on all cores (32 leaves). For a
# first screen: about half the time of making them one by one on this machine (8 to 4 ms).
def fill(+c: Cache, js: List<&2, Job>) -> Cache:
  made.keep(made.par(5n, deal(missing(js, c, TNone{}, Nil{}), Nil{}, Nil{})), c)
