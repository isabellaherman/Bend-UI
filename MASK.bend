# Mask: a glyph's coverage as the painter stamps it. The mask maker (FACE.bend, from TTF.bend's
# outlines) and the painter (PAINT.bend's `Glyphs` item) both import this file and nothing of each
# other. A mask is made once per (face, glyph, pixel size, quarter-pixel x position) and kept; a frame
# only places it.
#
# Coordinates are pixels, x to the right and y down, read as signed 32-bit numbers (two's complement,
# as in PAINT.bend), relative to the pen: the whole pixel where the glyph's origin sits on the baseline.
# The quarter-pixel part of the pen's x is already in the mask (that is why there are four masks per
# glyph and size).
#
# - Row: 16 pixels of coverage, 8 bits each (0 none .. 255 all), pixel 0 in the low byte of `a`,
#   pixel 4 in the low byte of `b`, and so on: pixel k is byte k % 4 of word k / 4.
# - Strip: a band 16 pixels wide whose top-left pixel is (x, y) from the pen; `rows` top to bottom,
#   `h` of them. A glyph wider than 16 pixels is several strips side by side (most are one). Pixels
#   of a strip past the glyph's ink are 0.
# - Mask: the box (x, y, w, h) from the pen that holds every pixel of every strip with coverage, and
#   the strips. The painter culls a placed glyph by this box without reading its rows. An empty glyph
#   (a space) is w = 0, h = 0 and no strips.
#
# The contract: the box holds all ink, and a strip has exactly `h` rows. The painter does not check
# it (that would cost every frame): rows past `h` and ink outside the box may or may not be drawn,
# depending on what is in view, and `frame` and `patch` agree only for masks that keep it. `ok` checks
# the contract (each strip's whole 16 by h rectangle inside the box, and h rows), for the mask
# maker's tests.

import Base

type Row is Data:
  Row{a: U32, b: U32, c: U32, d: U32}

type Strip is Data:
  Strip{x: U32, y: U32, h: U32, rows: List<&2, Row>}

type Mask is Data:
  Mask{x: U32, y: U32, w: U32, h: U32, strips: List<&2, Strip>}

# a <= b, both read as signed.
def le_s(+a: U32, +b: U32) -> Bool:
  (U32.xor(a, 2147483648) <= U32.xor(b, 2147483648) : U32)

def rows_n(rs: List<&2, Row>, +n: U32) -> U32:
  match rs:
    case Nil{}:
      n
    case Con{r, rest}:
      rows_n(rest, (n + 1 : U32))

def ok.strips(ss: List<&2, Strip>, +x0: U32, +y0: U32, +x1: U32, +y1: U32) -> Bool:
  match ss:
    case Nil{}:
      True{}
    case Con{Strip{+x, +y, +h, rows}, rest}:
      le_s(x0, x) && le_s((x + 16 : U32), x1) && le_s(y0, y) && le_s((y + h : U32), y1) && U32.is_eq(rows_n(rows, 0), h) && ok.strips(rest, x0, y0, x1, y1)

# Whether the mask keeps the contract: every strip's 16 by h rectangle in the box, and h rows.
def ok(m: Mask) -> Bool:
  match m:
    case Mask{+x, +y, +w, +h, ss}:
      ok.strips(ss, x, y, (x + w : U32), (y + h : U32))
