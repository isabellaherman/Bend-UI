# Paint: the native drawer's ink. A screen is a list of marks in pixels (x to the right, y down, from
# the window's top left corner), and `image` turns that list into the `Image` a Bend window shows.
# Nothing here knows HTML, CSS or a browser: it is what lets Bend-UI draw in a window Bend opens.
#
# Two painters live here. `image` paints strokes only (`Seg`: every point within `hw` pixels of the
# line from a to b, in one color; text is made of strokes, FONT.bend). `frame` and `patch`, at the end
# of the file, paint a display list of `Item`s: boxes, borders, strokes, clips and offsets.
#
# How a frame is painted: the window reads an Image as a square split in four, again and again. `image`
# walks the same squares and, for each one, keeps only the strokes that reach it. A square no stroke
# reaches is one flat `Pix` of the background, so an empty area costs one step whatever its size. A
# pixel a stroke's edge crosses gets a mix of the two colors, by how much of the pixel the stroke
# covers, so thin lines stay smooth.
#
# Limits now:
# - Colors are opaque 0xRRGGBB. Strokes of one color that overlap count once; a stroke of another
#   color paints over what came before it in the list.
# - The mix is done on the stored color values, as a browser does by default.

import Base
import ./MASK.bend as Mask

type Seg is Data:
  Seg{ax: F32, ay: F32, bx: F32, by: F32, hw: F32, col: U32}

def pick(c: Bool, a: U32, b: U32) -> U32:
  match c:
    case True{}:
      a
    case False{}:
      b

def pick_nat(c: Bool, a: Nat, b: Nat) -> Nat:
  match c:
    case True{}:
      a
    case False{}:
      b

# ---------- Colors ----------

# One hex digit's value: "0".."9", "a".."f" or "A".."F".
def hex_digit(+c: U32) -> U32:
  pick((c >= 97 : U32), (c - 87 : U32), pick((c >= 65 : U32), (c - 55 : U32), (c - 48 : U32)))

def hex.go(s: String, +acc: U32) -> U32:
  match s:
    case SNil{}:
      acc
    case SCon{Chr{+c}, rest}:
      hex.go(rest, pick(U32.is_eq(c, 35), acc, (acc * 16 + hex_digit(c) : U32)))

# A color token as TOKENS.bend writes it ("#1c1b19") as the number a pixel holds (0x1c1b19).
def hex(s: String) -> U32:
  hex.go(s, 0)

def mix_channel(a: U32, b: U32, t: F32) -> U32:
  F32.to_u32((F32.lerp(U32.to_f32(a), U32.to_f32(b), t) + 0.5 : F32))

# Color a with t of color b over it: t 0.0 is a, 1.0 is b.
def mix(+a: U32, +b: U32, +t: F32) -> U32:
  +r = mix_channel((U32.shrn(a, 16n) .&. 255 : U32), (U32.shrn(b, 16n) .&. 255 : U32), t)
  +g = mix_channel((U32.shrn(a, 8n) .&. 255 : U32), (U32.shrn(b, 8n) .&. 255 : U32), t)
  +l = mix_channel((a .&. 255 : U32), (b .&. 255 : U32), t)
  (r * 65536 + g * 256 + l : U32)

# ---------- One pixel ----------

# How far the point p is from the line a to b.
def dist(+px: F32, +py: F32, +ax: F32, +ay: F32, +bx: F32, +by: F32) -> F32:
  +dx = (bx - ax : F32)
  +dy = (by - ay : F32)
  +t = F32.clamp((((px - ax) * dx + (py - ay) * dy) / F32.max((dx * dx + dy * dy : F32), 0.000001) : F32), 0.0, 1.0)
  F32.hypot((px - ax - t * dx : F32), (py - ay - t * dy : F32))

# How much of the pixel centered on p the stroke covers, 0.0 to 1.0.
def cover(s: Seg, +px: F32, +py: F32) -> F32:
  Seg{ax, ay, bx, by, hw, col} = s
  F32.clamp((hw + 0.5 - dist(px, py, ax, ay, bx, by) : F32), 0.0, 1.0)

def seg_col(s: Seg) -> U32:
  Seg{ax, ay, bx, by, hw, col} = s
  col

# The color of the pixel centered on p: `under` is what is painted so far, `ink` the color of the
# strokes being gathered and `cov` how much of the pixel they cover. Strokes of the same color keep
# the largest cover; a new color settles the one before it.
def shade.next(same: Bool, +under: U32, +ink: U32, +cov: F32, +col: U32, +c: F32) -> U32 & U32 & F32:
  match same:
    case True{}:
      (under, ink, F32.max(cov, c))
    case False{}:
      (mix(under, ink, cov), col, c)

def shade.go(segs: List<&2, Seg>, +px: F32, +py: F32, state: U32 & U32 & F32) -> U32:
  match segs:
    case Nil{}:
      (under, ink, cov) = state
      mix(under, ink, cov)
    case Con{+s, rest}:
      (under, +ink, cov) = state
      +col = seg_col(s)
      shade.go(rest, px, py, shade.next(U32.is_eq(col, ink), under, ink, cov, col, cover(s, px, py)))

def shade(segs: List<&2, Seg>, x: U32, y: U32, +bg: U32) -> U32:
  shade.go(segs, (U32.to_f32(x) + 0.5 : F32), (U32.to_f32(y) + 0.5 : F32), (bg, bg, 0.0))

# ---------- Which strokes reach a square ----------

# Whether the stroke can color a pixel of the square centered on c whose corners are r away.
def reaches(s: Seg, +cx: F32, +cy: F32, +r: F32) -> Bool:
  Seg{ax, ay, bx, by, hw, col} = s
  (dist(cx, cy, ax, ay, bx, by) < hw + r + 0.5 : F32)

def keep.one(yes: Bool, s: Seg, rest: List<&2, Seg>) -> List<&2, Seg>:
  match yes:
    case True{}:
      s <> rest
    case False{}:
      rest

# The strokes that reach the square of side `side` whose top left corner is (x0, y0), in order.
def keep.go(segs: List<&2, Seg>, +cx: F32, +cy: F32, +r: F32) -> List<&2, Seg>:
  match segs:
    case Nil{}:
      Nil{}
    case Con{+s, rest}:
      keep.one(reaches(s, cx, cy, r), s, keep.go(rest, cx, cy, r))

def keep(segs: List<&2, Seg>, x0: U32, y0: U32, +side: U32) -> List<&2, Seg>:
  +half = (U32.to_f32(side) * 0.5 : F32)
  keep.go(segs, (U32.to_f32(x0) + half : F32), (U32.to_f32(y0) + half : F32), (half * 1.4143 : F32))

def none(segs: List<&2, Seg>) -> Bool:
  match segs:
    case Nil{}:
      True{}
    case Con{s, rest}:
      False{}

# A square is one flat color when no stroke reaches it or when it lies off the frame.
def is_flat(segs: List<&2, Seg>, x0: U32, y0: U32, w: U32, h: U32) -> Bool:
  none(segs) || (x0 >= w : U32) || (y0 >= h : U32)

# ---------- The frame ----------

# A square of side 2^d, one quarter after another: the last levels, down to each pixel.
def fine(+d: Nat, flat: Bool, +x0: U32, +y0: U32, +w: U32, +h: U32, +bg: U32, +segs: List<&2, Seg>) -> Image:
  match d:
    case 0n:
      Pix{shade(segs, x0, y0, bg)}
    case 1n+e:
      match flat:
        case True{}:
          Pix{bg}
        case False{}:
          +s = U32.shln(1, e)
          +x1 = (x0 + s : U32)
          +y1 = (y0 + s : U32)
          +a = keep(segs, x0, y0, s)
          +b = keep(segs, x1, y0, s)
          +c = keep(segs, x0, y1, s)
          +f = keep(segs, x1, y1, s)
          tl = fine(e, is_flat(a, x0, y0, w, h), x0, y0, w, h, bg, a)
          tr = fine(e, is_flat(b, x1, y0, w, h), x1, y0, w, h, bg, b)
          bl = fine(e, is_flat(c, x0, y1, w, h), x0, y1, w, h, bg, c)
          br = fine(e, is_flat(f, x1, y1, w, h), x1, y1, w, h, bg, f)
          Qua{tl, tr, bl, br}

# A square of side 2^(k + d): k levels whose four quarters are painted at the same time, each on
# its own core, then `fine` for the last d levels.
def tiles(+k: Nat, +d: Nat, flat: Bool, +x0: U32, +y0: U32, +w: U32, +h: U32, +bg: U32, +segs: List<&2, Seg>) -> Image:
  match k:
    case 0n:
      fine(d, flat, x0, y0, w, h, bg, segs)
    case 1n+j:
      match flat:
        case True{}:
          Pix{bg}
        case False{}:
          +s = U32.shln(1, Nat.add(j, d))
          +x1 = (x0 + s : U32)
          +y1 = (y0 + s : U32)
          +a = keep(segs, x0, y0, s)
          +b = keep(segs, x1, y0, s)
          +c = keep(segs, x0, y1, s)
          +f = keep(segs, x1, y1, s)
          tl tr bl br = tiles(j, d, is_flat(a, x0, y0, w, h), x0, y0, w, h, bg, a)
            tiles(j, d, is_flat(b, x1, y0, w, h), x1, y0, w, h, bg, b)
            tiles(j, d, is_flat(c, x0, y1, w, h), x0, y1, w, h, bg, c)
            tiles(j, d, is_flat(f, x1, y1, w, h), x1, y1, w, h, bg, f)
          Qua{tl, tr, bl, br}

# How many times a square of 16 pixels doubles to cover n pixels (16 -> 0, 512 -> 5, 760 -> 6).
def doublings(fuel: Nat, +n: U32, +side: U32) -> Nat:
  match fuel:
    case 0n:
      0n
    case 1n+f:
      Nat.add(pick_nat((side < n : U32), 1n, 0n), doublings(f, n, (side * 2 : U32)))

# The frame of a w by h window: `bg` everywhere, the strokes over it. The square the window reads is
# the smallest power of two that holds the frame, 16 pixels at least.
def image(+w: U32, +h: U32, +bg: U32, +segs: List<&2, Seg>) -> Image:
  tiles(doublings(16n, U32.max(w, h), 16), 4n, is_flat(segs, 0, 0, w, h), 0, 0, w, h, bg, segs)

# ---------- The display list ----------
#
# What a native frame is made of once the layout has placed every box: a list of items, painted in
# order, each over the ones before it. `frame` and `patch` below paint them; `image` above is unchanged.
#
# Coordinates are pixels, x to the right and y down from the top left of whatever holds the item (the
# window, or the `Clip` or `Offset` around it). They are U32 read as signed 32-bit numbers (two's
# complement): an `Offset` that scrolls a block up gives it a y below 0, and a box partly above the
# window starts there. Why U32 and not F32 or a signed type: Bend has no I32, and the checker cannot
# compute F32, so laws about a layout or a display list could not be stated. Adding and subtracting
# wrap around, which is exactly signed arithmetic; only order needs care: compare with `lt_signed`, not
# `<`. Widths, heights, radii and stroke widths are never below 0, so they are plain U32 (any value:
# a far edge past 2^31 - 1 stops there instead of wrapping).
#
# Colors are 0xRRGGBB; `alpha` is how opaque, 0 (not drawn) to 255 (opaque).
#
# - Fill: a rectangle w by h at (x, y) with corners rounded to r.
# - Ring: a border of `width` drawn inside the same rectangle, following its corners (a box's border;
#   for a focus ring outside a box, the layout gives the larger rectangle).
# - Ink: strokes, as `image` draws them (a rule, an icon's lines, the stroke font). Their coordinates
#   are F32 already and are moved by the `Offset`s and cut by the `Clip`s around them. Opaque.
# - InkA: the same with an alpha for the run as a whole (`Ink{segs}` is `InkA{segs, 255}`).
# - Glyphs: text made of glyph masks (MASK.bend): each placed glyph is a pen position (x, y: the whole
#   pixel on the baseline) and its mask, all in one color and one alpha.
# - Clip: the items inside are painted only within the rectangle (its corners rounded to r).
# - Offset: the items inside are painted moved by (dx, dy). A block laid out once is drawn again at
#   another place this way, which is how a scrolled or cached part is reused without walking it again.
#   (The brief named it Move; Base's Event already has a constructor Move, and constructor names
#   cannot repeat Base's.)
#
# Strokes and glyphs blend as runs: a run is the strokes of one color in one `Ink` / `InkA`, or the
# glyphs of one `Glyphs` item, and at a pixel it takes the largest coverage of its marks, then its alpha, once, so a
# letter's joints and two touching glyphs of one text are not painted twice; two items are always
# composited in order ("over"), so to get one run, put the glyphs (or strokes) of one piece of text in
# one item, as the text layer does. A run at a pixel is ended early only by a mark that covers that
# pixel (coverage above 0); a mark of coverage 0 there, inside its box or not, changes nothing.
#
# An item of alpha 0 is not drawn and not read (its strokes and glyphs are skipped); an alpha above
# 255 is taken as 255. A ring's width is taken as at most 2^30.

type Item is Data:
  Fill{x: U32, y: U32, w: U32, h: U32, r: U32, col: U32, alpha: U32}
  Ring{x: U32, y: U32, w: U32, h: U32, r: U32, width: U32, col: U32, alpha: U32}
  Ink{segs: List<&2, Seg>}
  Clip{x: U32, y: U32, w: U32, h: U32, r: U32, items: List<&2, Item>}
  Offset{dx: U32, dy: U32, items: List<&2, Item>}
  InkA{segs: List<&2, Seg>, alpha: U32}
  Glyphs{col: U32, alpha: U32, marks: List<&2, Placed>}

# A glyph placed: its mask with the pen at (x, y) (signed pixels; y is the baseline).
type Placed is Data:
  Placed{x: U32, y: U32, mask: Mask.Mask}

# A coordinate n pixels before 0 (n is how far before it).
def neg(+n: U32) -> U32:
  (0 - n : U32)

# Whether a coordinate is below 0.
def is_neg(+n: U32) -> Bool:
  (n >= 2147483648 : U32)

# a < b, both read as signed coordinates.
def lt_signed(+a: U32, +b: U32) -> Bool:
  (U32.xor(a, 2147483648) < U32.xor(b, 2147483648) : U32)

def to_f32_signed.if(below: Bool, +n: U32) -> F32:
  match below:
    case True{}:
      (0.0 - U32.to_f32(neg(n)) : F32)
    case False{}:
      U32.to_f32(n)

# A signed coordinate as F32 pixels, for the strokes.
def to_f32_signed(+n: U32) -> F32:
  to_f32_signed.if(is_neg(n), n)

# ---------- The painter for the display list ----------
#
# `frame(w, h, bg, items)` paints a display list; `patch` repaints only the squares a change touched.
#
# How it works:
# 1. `gather` walks the items once, adds up the Offsets, cuts by the Clips, and turns what is left into
#    a flat list of marks (`Prim`) in window pixels, each with the box of pixels it can touch (already
#    cut to its clips and to the frame). A Clip whose box misses the frame (or the repainted area) is
#    not entered, a placed glyph whose mask box misses it is not read, and a mark whose box misses it
#    is dropped, so a long scrolled list costs a walk over its items and nothing more. An `Ink` has no
#    box of its own, so its strokes are each looked at.
# 2. The window reads the frame as a square split in four, again and again. Each square keeps only the
#    marks that reach it and sorts them: a mark that covers the whole square evenly (a fill whose
#    straight part holds the square, inside every clip) needs no pixel work, and an opaque one hides
#    every mark before it. A square whose marks all cover it evenly is one `Pix`. The upper levels
#    (down to 16-pixel tiles) run at the same time; inside a tile it is plain loops.
# 3. A 4 by 4 square that is not one color is painted pixel by pixel, each pixel walking that
#    square's short list.
#
# Inside, coordinates are shifted by `bias()` so that everything near the frame is a plain U32 (no
# signed compares in the loops). A rectangle edge far beyond the frame is pulled in to just past it:
# no pixel of the frame changes, and the numbers stay small. Radii are kept doubled (`r2`), so an odd
# side gives a true circle.
#
# Limits:
# - A radius is at most 16384 px (a larger one is drawn as 16384; it shows only on a box whose short
#   side is over 32768 px). Up to that, corner arithmetic stays inside U32.
# - A mark keeps the four innermost rounded clips whose corners reach it. A fifth rounded clip around
#   the same mark, with its corners over it too, cuts it by its rectangle only (square corners there).
#   A clip whose corners do not reach a mark costs that mark nothing.
# - `patch` must be given the image of the last `frame` or `patch` of the SAME w and h; the caller is
#   responsible (a window loop knows its size, and a Bend window is not resizable, so it never
#   changes). As a courtesy `patch` checks the old image's shape along one path and paints the whole
#   frame when that path cannot be from a frame of this size; this check does NOT catch every image
#   of another size.
# - A glyph mask must keep MASK.bend's contract (its box holds all ink; each strip has h rows). Rows
#   past h and ink outside the box may or may not be drawn, and `frame` and `patch` agree only for
#   masks that keep it (`Mask.ok` checks it, for the mask maker's tests; the painter does not).
#
# Coverage is a whole number from 0 (none) to 256 (all); colors are mixed on the stored values with
# whole-number arithmetic (`mix8`).
#
# What costs what (for whoever builds the list):
# - A square every mark covers evenly is one Pix whatever its size: an opaque fill over a panel costs
#   nothing per pixel, and hides every mark under it in the squares it covers.
# - Pixel work happens only in 4 by 4 squares that some edge crosses (a rounded corner, an edge not
#   covering the square, a ring, a stroke, a glyph). There each pixel walks that square's marks: a fill
#   or ring is a few compares (a square root only on the one-pixel band of an arc), a glyph piece a
#   byte read from its words, a stroke about 15 F32 steps plus a square root near it. Every translucent
#   mark that reaches a pixel adds a mix there, and translucent fills do not hide what is under them,
#   so k overlapping translucent fills cost k mixes on every pixel of their overlap and keep their
#   squares split wherever one of them has an edge (thousands stacked: hundreds of ms).
# - Every mark is looked at once per frame (`gather`) and then once per square it reaches, on each
#   level (each look is a pointer kept in a list: marks are shared, never copied). A glyph becomes
#   one mark per 4 rows of each 16-px strip (a 13 px letter: 4 or 5 marks); its rows are read only in
#   `gather`, for the glyphs whose box is in view, and packed into the mark's own words. A mark holds
#   no list (a list inside a mark makes every walk over the marks count references instead of reading
#   them), so the pixel loop only reads. A long list moved by an Offset is walked item by item to cull
#   it (a placed glyph by its mask's box); wrapping each row in a Clip of its own box lets a row off
#   the view be skipped without walking its items at all.
# - A glyph frame costs by how many pixels carry partial coverage: real 13-15 px letters (Inter and
#   JetBrains Mono, 4,600 glyphs over 60 boxes, 1024 by 720) measured 4-7 ms on 10 cores; masks of
#   dense random partial coverage, 15-30 ms. A placed glyph out of view costs about 25 ns to skip (its
#   box only), so hundreds of thousands of them off view are a cost: send the rows in view (the layout
#   does).
# - `patch` paints again only the 16-pixel tiles the dirty rectangle touches, after gathering only the
#   items that reach them.
# - Exactness that is checked: `patch` gives the same pixels as `frame` (a runnable test over random
#   changes, in the build folder: a law at frame size is too big for the checker); PAINT_LAWS.bend
#   states the whole-number rules (edges, coverage ends, runs, mixes).

def bias() -> U32:
  32768

def umin(+a: U32, +b: U32) -> U32:
  pick((a < b : U32), a, b)

def umax(+a: U32, +b: U32) -> U32:
  pick((a < b : U32), b, a)

def fpick(c: Bool, a: F32, b: F32) -> F32:
  match c:
    case True{}:
      a
    case False{}:
      b

def fmin(+a: F32, +b: F32) -> F32:
  fpick((a < b : F32), a, b)

def fmax(+a: F32, +b: F32) -> F32:
  fpick((a < b : F32), b, a)

def fclamp(+x: F32, +lo: F32, +hi: F32) -> F32:
  fmin(fmax(x, lo), hi)

# Color a with t of color b over it, t from 0 (a) to 256 (b), on whole numbers: red and blue in one
# product, green in another, rounded to the nearest.
def mix8(+a: U32, +b: U32, +t: U32) -> U32:
  +u = (256 - t : U32)
  +rb = (U32.shrn(((a .&. 16711935) * u + (b .&. 16711935) * t + 8388736 : U32), 8n) .&. 16711935 : U32)
  +g = (U32.shrn(((a .&. 65280) * u + (b .&. 65280) * t + 32768 : U32), 8n) .&. 65280 : U32)
  (rb .|. g : U32)

# An alpha 0..255 as a coverage 0..256 (255 is 256, all).
def alpha_t(+a: U32) -> U32:
  (a + U32.shrn(a, 7n) : U32)

# a * b / 256 for two coverages.
def times(+a: U32, +b: U32) -> U32:
  U32.shrn((a * b : U32), 8n)

# Whether the squares [ax0, ax1) x [ay0, ay1) and [bx0, bx1) x [by0, by1) share a pixel.
def meets(+ax0: U32, +ay0: U32, +ax1: U32, +ay1: U32, +bx0: U32, +by0: U32, +bx1: U32, +by1: U32) -> Bool:
  ((ax0 < bx1) && (bx0 < ax1) && (ay0 < by1) && (by0 < ay1) : U32)

# Whether [ax0, ax1) x [ay0, ay1) lies inside [bx0, bx1) x [by0, by1).
def within(+ax0: U32, +ay0: U32, +ax1: U32, +ay1: U32, +bx0: U32, +by0: U32, +bx1: U32, +by1: U32) -> Bool:
  ((ax0 >= bx0) && (ax1 <= bx1) && (ay0 >= by0) && (ay1 <= by1) : U32)

# ---------- Rounded rectangles ----------

# A rectangle [x0, x1) x [y0, y1) in shifted pixels with corners of radius r2 / 2; c is how many
# pixels a corner takes on each side ((r2 + 1) / 2).
type Round is Data:
  Round{x0: U32, y0: U32, x1: U32, y1: U32, r2: U32, c: U32}

# A signed coordinate kept within [lo, hi] (both signed).
def sclamp(+v: U32, +lo: U32, +hi: U32) -> U32:
  pick(lt_signed(v, lo), lo, pick(lt_signed(hi, v), hi, v))

def far.k(below: Bool, +x: U32, +n: U32) -> Bool:
  match below:
    case True{}:
      Bool.and(((0 - x) < 2147483648 : U32), (n >= (0 - x) + 2147483648 : U32))
    case False{}:
      (n >= 2147483648 - x : U32)

# The far edge of a signed start x and a plain size n: x + n, or 2^31 - 1 when the exact sum is past
# it (where the 32-bit sum would wrap to a coordinate below 0).
def far(+x: U32, +n: U32) -> U32:
  pick(far.k(is_neg(x), x, n), 2147483647, (x + n : U32))

# A signed edge as a shifted one, pulled in to at most c + 2 pixels past the frame (0 to f).
def edge(+v: U32, +c: U32, +f: U32) -> U32:
  (sclamp(v, neg((c + 2 : U32)), (f + c + 2 : U32)) + bias() : U32)

# The rounded rectangle at signed (x, y), w by h, with a doubled radius r2 (at most the short side
# and 32768).
def round2(+x: U32, +y: U32, +w: U32, +h: U32, +r2: U32, +fw: U32, +fh: U32) -> Round:
  +c = U32.shrn((r2 + 1 : U32), 1n)
  Round{edge(x, c, fw), edge(y, c, fh), edge(far(x, w), c, fw), edge(far(y, h), c, fh), r2, c}

# The same with a radius in pixels: past half the short side it is a capsule or a circle.
def round_of(+x: U32, +y: U32, +w: U32, +h: U32, +r: U32, +fw: U32, +fh: U32) -> Round:
  round2(x, y, w, h, umin((umin(r, 16384) * 2 : U32), umin(w, h)), fw, fh)

def round_x0(+s: Round) -> U32:
  Round{x0, y0, x1, y1, r2, c} = s
  x0

def round_y0(+s: Round) -> U32:
  Round{x0, y0, x1, y1, r2, c} = s
  y0

def round_x1(+s: Round) -> U32:
  Round{x0, y0, x1, y1, r2, c} = s
  x1

def round_y1(+s: Round) -> U32:
  Round{x0, y0, x1, y1, r2, c} = s
  y1

def round_r2(+s: Round) -> U32:
  Round{x0, y0, x1, y1, r2, c} = s
  r2

# Whether the square [a0, a1) x [b0, b1) lies in the straight part of the rounded rectangle (the
# cross its corners leave), where every pixel is fully inside.
def in_cross(+s: Round, +a0: U32, +b0: U32, +a1: U32, +b1: U32) -> Bool:
  Round{+x0, +y0, +x1, +y1, r2, +c} = s
  within(a0, b0, a1, b1, (x0 + c : U32), y0, (x1 - c : U32), y1) || within(a0, b0, a1, b1, x0, (y0 + c : U32), x1, (y1 - c : U32))

# Coverage of a pixel in a corner, from d2: the squared distance, in half pixels, from the corner's
# center to the pixel's center. Only the band one pixel wide along the arc needs a square root.
def corner.d(full: Bool, none: Bool, +d2: U32, +r2: U32) -> U32:
  match full none:
    case True{} _:
      256
    case False{} True{}:
      0
    case False{} False{}:
      F32.to_u32(((U32.to_f32(r2) + 1.0 - F32.sqrt(U32.to_f32(d2))) * 128.0 + 0.5 : F32))

def corner.in(zone: Bool, l: Bool, t: Bool, +x0: U32, +y0: U32, +x1: U32, +y1: U32, +r2: U32, +px: U32, +py: U32) -> U32:
  match zone:
    case False{}:
      256
    case True{}:
      +a = pick(l, (x0 * 2 + r2 - px * 2 - 1 : U32), (px * 2 + 1 + r2 - x1 * 2 : U32))
      +b = pick(t, (y0 * 2 + r2 - py * 2 - 1 : U32), (py * 2 + 1 + r2 - y1 * 2 : U32))
      +d2 = (a * a + b * b : U32)
      corner.d((d2 <= (r2 - 1) * (r2 - 1) : U32), (d2 >= (r2 + 1) * (r2 + 1) : U32), d2, r2)

# Coverage of the pixel (px, py), known to be inside the rectangle: 256 away from the corners.
def corner(+s: Round, +px: U32, +py: U32) -> U32:
  Round{+x0, +y0, +x1, +y1, +r2, +c} = s
  +l = (px < x0 + c : U32)
  +t = (py < y0 + c : U32)
  corner.in(Bool.and(Bool.or(l, (px >= x1 - c : U32)), Bool.or(t, (py >= y1 - c : U32))), l, t, x0, y0, x1, y1, r2, px, py)

def round_cov.in(inside: Bool, +s: Round, +px: U32, +py: U32) -> U32:
  match inside:
    case False{}:
      0
    case True{}:
      corner(s, px, py)

# Coverage of the pixel (px, py) by the rounded rectangle, 0 to 256.
def round_cov(+s: Round, +px: U32, +py: U32) -> U32:
  round_cov.in(within(px, py, (px + 1 : U32), (py + 1 : U32), round_x0(s), round_y0(s), round_x1(s), round_y1(s)), s, px, py)

# A clip that cuts nothing: every pixel is in it, and it has no corners.
def no_clip() -> Round:
  Round{0, 0, 4294967295, 4294967295, 0, 0}

# The rounded clips of a mark (those whose corners reach it), innermost first, `no_clip()` in the
# slots left. NoClips when there are none. ClipsOf is never made: a type that holds itself is passed
# as one pointer, so a mark carries one word for its clips, and marks share one Clips.
type Clips is Data:
  NoClips{}
  Clips4{a: Round, b: Round, c: Round, d: Round}
  ClipsOf{cl: Clips}

def clips_cross(+cl: Clips, +a0: U32, +b0: U32, +a1: U32, +b1: U32) -> Bool:
  match cl:
    case NoClips{}:
      True{}
    case Clips4{a, b, c, d}:
      in_cross(a, a0, b0, a1, b1) && in_cross(b, a0, b0, a1, b1) && in_cross(c, a0, b0, a1, b1) && in_cross(d, a0, b0, a1, b1)
    case ClipsOf{x}:
      True{}

# Coverage cov cut by a mark's rounded clips.
def clipped(+cl: Clips, +px: U32, +py: U32, +cov: U32) -> U32:
  match cl:
    case NoClips{}:
      cov
    case Clips4{a, b, c, d}:
      times(times(times(times(cov, round_cov(a, px, py)), round_cov(b, px, py)), round_cov(c, px, py)), round_cov(d, px, py))
    case ClipsOf{x}:
      cov

# ---------- Marks ----------

# One mark in shifted pixels; (x0, y0, x1, y1) is the box of pixels it can touch, already cut to the
# rectangles of its clips; cl its rounded clips. t is an alpha as a coverage 0..256; `key` is a run's
# color with its alpha (0..255) in the top byte, `id` the number of the item the run belongs to.
# - PFill: the rounded rectangle s.
# - PRing: what is in o and not in i.
# - PSeg: a stroke from (ax, ay) along (dx, dy), in plain F32 pixels; inv is 1 / its squared length,
#   hwp its half width plus half a pixel, lim2 that squared.
# - PMask: 4 rows of a glyph strip, 16 pixels wide, its top-left pixel at (x, y) (y a multiple of 4,
#   so the rows are the rows of one 4 by 4 square); w0..w3 the first row (16 bytes of coverage, pixel
#   0 in the low byte of w0), w4..w7 the second, and so on.
# - PNone: never made: it makes the type hold itself, so a mark is passed as one pointer instead of
#   its words and kept in a list without being copied.
type Prim is Data:
  PFill{x0: U32, y0: U32, x1: U32, y1: U32, s: Round, col: U32, t: U32, cl: Clips}
  PRing{x0: U32, y0: U32, x1: U32, y1: U32, o: Round, i: Round, col: U32, t: U32, cl: Clips}
  PSeg{x0: U32, y0: U32, x1: U32, y1: U32, ax: F32, ay: F32, dx: F32, dy: F32, inv: F32, lim2: F32, hwp: F32, key: U32, id: U32, cl: Clips}
  PMask{x0: U32, y0: U32, x1: U32, y1: U32, x: U32, y: U32, key: U32, id: U32, w0: U32, w1: U32, w2: U32, w3: U32, w4: U32, w5: U32, w6: U32, w7: U32, w8: U32, w9: U32, w10: U32, w11: U32, w12: U32, w13: U32, w14: U32, w15: U32, cl: Clips}
  PNone{ps: List<&2, Prim>}

def prim_col(+p: Prim) -> U32:
  match p:
    case PFill{x0, y0, x1, y1, s, col, t, cl}:
      col
    case PRing{x0, y0, x1, y1, o, i, col, t, cl}:
      col
    case PSeg{x0, y0, x1, y1, ax, ay, dx, dy, inv, lim2, hwp, key, id, cl}:
      (key .&. 16777215 : U32)
    case PMask{x0, y0, x1, y1, x, y, key, id, w0, w1, w2, w3, w4, w5, w6, w7, w8, w9, w10, w11, w12, w13, w14, w15, cl}:
      (key .&. 16777215 : U32)
    case PNone{ps}:
      0

# The alpha of a fill (only fills ever cover a square evenly).
def prim_t(+p: Prim) -> U32:
  match p:
    case PFill{x0, y0, x1, y1, s, col, t, cl}:
      t
    case PRing{x0, y0, x1, y1, o, i, col, t, cl}:
      t
    case PSeg{x0, y0, x1, y1, ax, ay, dx, dy, inv, lim2, hwp, key, id, cl}:
      0
    case PMask{x0, y0, x1, y1, x, y, key, id, w0, w1, w2, w3, w4, w5, w6, w7, w8, w9, w10, w11, w12, w13, w14, w15, cl}:
      0
    case PNone{ps}:
      0

# ---------- Which marks reach a square ----------
#
# A square hands its marks to its four quarters in one walk over its list. For each quarter a mark is
# out, in part, all over it, or all over it and opaque; an opaque one hides what is under it, so the
# quarter's list starts again from it (its color becomes the quarter's `base`). The walk goes either in
# paint order or top first and each quarter's list comes out in the other order (a list is built by
# putting in front); `fwd` says which. Walking top first, an opaque mark ends the quarter's list.

# What a quarter keeps: the color under its marks, whether every kept mark covers all of it (then col
# is its one color), and the marks.
type Kid is Data:
  Kid{base: U32, one: Bool, col: U32, ps: List<&2, Prim>}

type Split is Data:
  Split{a: Kid, b: Kid, c: Kid, d: Kid}

def word(c: Bool, a: U32, b: U32) -> U32:
  match c:
    case True{}:
      a
    case False{}:
      b

def code.full(full: Bool, +t: U32) -> U32:
  match full:
    case True{}:
      word(U32.is_eq(t, 256), 3, 2)
    case False{}:
      1

def route.box(+x0: U32, +y0: U32, +x1: U32, +y1: U32, +xm: U32, +ym: U32) -> U32:
  +l = (x0 < xm : U32)
  +r = (x1 > xm : U32)
  +t = (y0 < ym : U32)
  +b = (y1 > ym : U32)
  (word(l && t, 1, 0) + word(r && t, 2, 0) + word(l && b, 4, 0) + word(r && b, 8, 0) : U32)

# Whether a stroke can color a pixel of the 4 by 4 square at (a0, b0): its distance from the square's
# center is under its reach plus the half diagonal (2.83).
def seg_near(+ax: F32, +ay: F32, +dx: F32, +dy: F32, +inv: F32, +hwp: F32, +a0: U32, +b0: U32) -> Bool:
  +qx = (U32.to_f32((a0 - bias() : U32)) + 2.0 - ax : F32)
  +qy = (U32.to_f32((b0 - bias() : U32)) + 2.0 - ay : F32)
  +t = fclamp(((qx * dx + qy * dy) * inv : F32), 0.0, 1.0)
  +ex = (qx - t * dx : F32)
  +ey = (qy - t * dy : F32)
  +r = (hwp + 2.83 : F32)
  (ex * ex + ey * ey < r * r : F32)

def code.seg(fine: Bool, +ax: F32, +ay: F32, +dx: F32, +dy: F32, +inv: F32, +hwp: F32, +a0: U32, +b0: U32) -> U32:
  match fine:
    case False{}:
      1
    case True{}:
      word(seg_near(ax, ay, dx, dy, inv, hwp, a0, b0), 1, 0)

# How the mark meets the square [a0, a1) x [b0, b1), which its box is known to reach: 0 not at all,
# 1 in part, 2 all over it, 3 all over it and opaque. `fine` (4 by 4 squares) tests a stroke by its
# distance, not its box.
def code(+p: Prim, fine: Bool, +a0: U32, +b0: U32, +a1: U32, +b1: U32) -> U32:
  match p:
    case PFill{x0, y0, x1, y1, s, col, t, cl}:
      code.full(within(a0, b0, a1, b1, x0, y0, x1, y1) && in_cross(s, a0, b0, a1, b1) && clips_cross(cl, a0, b0, a1, b1), t)
    case PRing{x0, y0, x1, y1, o, i, col, t, cl}:
      word(in_cross(i, a0, b0, a1, b1), 0, 1)
    case PSeg{x0, y0, x1, y1, ax, ay, dx, dy, inv, lim2, hwp, key, id, cl}:
      code.seg(fine, ax, ay, dx, dy, inv, hwp, a0, b0)
    case PMask{x0, y0, x1, y1, x, y, key, id, w0, w1, w2, w3, w4, w5, w6, w7, w8, w9, w10, w11, w12, w13, w14, w15, cl}:
      1
    case PNone{ps}:
      0

# Which quarters of a square split at (xm, ym) the mark's box reaches, as bits (1 top left, 2 top
# right, 4 bottom left, 8 bottom right), for a mark that reaches the square.
def route(+p: Prim, +xm: U32, +ym: U32) -> U32:
  match p:
    case PFill{x0, y0, x1, y1, s, col, t, cl}:
      route.box(x0, y0, x1, y1, xm, ym)
    case PRing{x0, y0, x1, y1, o, i, col, t, cl}:
      route.box(x0, y0, x1, y1, xm, ym)
    case PSeg{x0, y0, x1, y1, ax, ay, dx, dy, inv, lim2, hwp, key, id, cl}:
      route.box(x0, y0, x1, y1, xm, ym)
    case PMask{x0, y0, x1, y1, x, y, key, id, w0, w1, w2, w3, w4, w5, w6, w7, w8, w9, w10, w11, w12, w13, w14, w15, cl}:
      route.box(x0, y0, x1, y1, xm, ym)
    case PNone{ps}:
      0

# The code for a quarter: 0 when the mark's box does not reach it (bit off) or the quarter's list is
# ended (done).
def code_d(on: Bool, done: Bool, +p: Prim, fine: Bool, +a0: U32, +b0: U32, +a1: U32, +b1: U32) -> U32:
  match on done:
    case True{} False{}:
      code(p, fine, a0, b0, a1, b1)
    case _ _:
      0

def k_list.k(add: Bool, reset: Bool, +p: Prim, l: List<&2, Prim>) -> List<&2, Prim>:
  match add reset:
    case True{} _:
      p <> l
    case False{} True{}:
      Nil{}
    case False{} False{}:
      l

# A quarter's list after a mark of code c.
def k_list(+fwd: Bool, +c: U32, +p: Prim, l: List<&2, Prim>) -> List<&2, Prim>:
  k_list.k(((c > 0) && (c < 3) : U32), Bool.and(U32.is_eq(c, 3), fwd), p, l)

def k_one(+fwd: Bool, +c: U32, o: Bool) -> Bool:
  Bool.and(U32.is_eq(c, 3), fwd) || Bool.and(o, U32.is_ne(c, 1))

def k_done(+fwd: Bool, +c: U32, d: Bool) -> Bool:
  d || Bool.and(U32.is_eq(c, 3), Bool.not(fwd))

# The one color of marks that all cover a square, in paint order over k (fold), or top first (fold_rev).
def fold(ps: List<&2, Prim>, +k: U32) -> U32:
  match ps:
    case Nil{}:
      k
    case Con{+p, rest}:
      fold(rest, mix8(k, prim_col(p), prim_t(p)))

def fold_rev(ps: List<&2, Prim>, +k: U32) -> U32:
  match ps:
    case Nil{}:
      k
    case Con{+p, rest}:
      mix8(fold_rev(rest, k), prim_col(p), prim_t(p))

def kid.col(one: Bool, +fwd: Bool, +b: U32, +l: List<&2, Prim>) -> U32:
  match one fwd:
    case False{} _:
      b
    case True{} True{}:
      fold_rev(l, b)
    case True{} False{}:
      fold(l, b)

def kid(+fwd: Bool, +b: U32, +one: Bool, +l: List<&2, Prim>) -> Kid:
  Kid{b, one, kid.col(one, fwd, b, l), l}

def split.go(ps: List<&2, Prim>, +fwd: Bool, +fine: Bool, +x0: U32, +y0: U32, +xm: U32, +ym: U32, +x1: U32, +y1: U32,
  +ba: U32, oa: Bool, +da: Bool, la: List<&2, Prim>, +bb: U32, ob: Bool, +db: Bool, lb: List<&2, Prim>,
  +bc: U32, oc: Bool, +dc: Bool, lc: List<&2, Prim>, +bd: U32, od: Bool, +dd: Bool, ld: List<&2, Prim>) -> Split:
  match ps:
    case Nil{}:
      Split{kid(fwd, ba, oa, la), kid(fwd, bb, ob, lb), kid(fwd, bc, oc, lc), kid(fwd, bd, od, ld)}
    case Con{+p, rest}:
      +m = route(p, xm, ym)
      +ca = code_d(U32.is_ne((m .&. 1 : U32), 0), da, p, fine, x0, y0, xm, ym)
      +cb = code_d(U32.is_ne((m .&. 2 : U32), 0), db, p, fine, xm, y0, x1, ym)
      +cc = code_d(U32.is_ne((m .&. 4 : U32), 0), dc, p, fine, x0, ym, xm, y1)
      +cd = code_d(U32.is_ne((m .&. 8 : U32), 0), dd, p, fine, xm, ym, x1, y1)
      +col = prim_col(p)
      split.go(rest, fwd, fine, x0, y0, xm, ym, x1, y1,
        word(U32.is_eq(ca, 3), col, ba), k_one(fwd, ca, oa), k_done(fwd, ca, da), k_list(fwd, ca, p, la),
        word(U32.is_eq(cb, 3), col, bb), k_one(fwd, cb, ob), k_done(fwd, cb, db), k_list(fwd, cb, p, lb),
        word(U32.is_eq(cc, 3), col, bc), k_one(fwd, cc, oc), k_done(fwd, cc, dc), k_list(fwd, cc, p, lc),
        word(U32.is_eq(cd, 3), col, bd), k_one(fwd, cd, od), k_done(fwd, cd, dd), k_list(fwd, cd, p, ld))

# The quarters (side h) of the square at (x, y) whose marks over base are ps; fwd says ps is in paint
# order. The quarters' lists come out in the other order.
def split4(ps: List<&2, Prim>, +fwd: Bool, +x: U32, +y: U32, +h: U32, +base: U32) -> Split:
  split.go(ps, fwd, U32.is_eq(h, 4), x, y, (x + h : U32), (y + h : U32), (x + h * 2 : U32), (y + h * 2 : U32),
    base, True{}, False{}, Nil{}, base, True{}, False{}, Nil{}, base, True{}, False{}, Nil{}, base, True{}, False{}, Nil{})

# ---------- One pixel ----------

def box_cov(inside: Bool, +s: Round, +px: U32, +py: U32) -> U32:
  match inside:
    case False{}:
      0
    case True{}:
      corner(s, px, py)

def ring_cov(inside: Bool, +o: Round, +i: Round, +px: U32, +py: U32) -> U32:
  match inside:
    case False{}:
      0
    case True{}:
      +a = corner(o, px, py)
      +b = round_cov(i, px, py)
      pick((a > b : U32), (a - b : U32), 0)

def seg_cov.d(far: Bool, +d2: F32, +hwp: F32) -> U32:
  match far:
    case True{}:
      0
    case False{}:
      F32.to_u32((fclamp((hwp - F32.sqrt(d2) : F32), 0.0, 1.0) * 256.0 + 0.5 : F32))

def seg_cov(inside: Bool, +ax: F32, +ay: F32, +dx: F32, +dy: F32, +inv: F32, +lim2: F32, +hwp: F32, +px: U32, +py: U32) -> U32:
  match inside:
    case False{}:
      0
    case True{}:
      +qx = (U32.to_f32((px - bias() : U32)) + 0.5 - ax : F32)
      +qy = (U32.to_f32((py - bias() : U32)) + 0.5 - ay : F32)
      +t = fclamp(((qx * dx + qy * dy) * inv : F32), 0.0, 1.0)
      +ex = (qx - t * dx : F32)
      +ey = (qy - t * dy : F32)
      +d2 = (ex * ex + ey * ey : F32)
      seg_cov.d((d2 >= lim2 : F32), d2, hwp)

def in_box(+x0: U32, +y0: U32, +x1: U32, +y1: U32, +px: U32, +py: U32) -> Bool:
  ((px >= x0) && (px < x1) && (py >= y0) && (py < y1) : U32)

# One of four words by two bits (hi, lo).
def sel4(hi: Bool, lo: Bool, +a: U32, +b: U32, +c: U32, +d: U32) -> U32:
  match hi lo:
    case False{} False{}:
      a
    case False{} True{}:
      b
    case True{} False{}:
      c
    case True{} True{}:
      d

# Byte k % 4 of a word, by two bits (hi, lo).
def lane(hi: Bool, lo: Bool, +w: U32) -> U32:
  match hi lo:
    case False{} False{}:
      (w .&. 255 : U32)
    case False{} True{}:
      (U32.shrn(w, 8n) .&. 255 : U32)
    case True{} False{}:
      (U32.shrn(w, 16n) .&. 255 : U32)
    case True{} True{}:
      U32.shrn(w, 24n)

# The word of row r (bits rh, rl) and column group g (bits gh, gl) of a mark's 16 words.
def sel16(rh: Bool, rl: Bool, gh: Bool, gl: Bool, +w0: U32, +w1: U32, +w2: U32, +w3: U32, +w4: U32, +w5: U32, +w6: U32, +w7: U32, +w8: U32, +w9: U32, +w10: U32, +w11: U32, +w12: U32, +w13: U32, +w14: U32, +w15: U32) -> U32:
  match rh rl:
    case False{} False{}:
      sel4(gh, gl, w0, w1, w2, w3)
    case False{} True{}:
      sel4(gh, gl, w4, w5, w6, w7)
    case True{} False{}:
      sel4(gh, gl, w8, w9, w10, w11)
    case True{} True{}:
      sel4(gh, gl, w12, w13, w14, w15)

def bit(+v: U32, +m: U32) -> Bool:
  U32.is_ne((v .&. m : U32), 0)

# The coverage (0..256) of pixel (px, py) by a glyph piece at (x, y).
def mask_cov(inside: Bool, +x: U32, +y: U32, +w0: U32, +w1: U32, +w2: U32, +w3: U32, +w4: U32, +w5: U32, +w6: U32, +w7: U32, +w8: U32, +w9: U32, +w10: U32, +w11: U32, +w12: U32, +w13: U32, +w14: U32, +w15: U32, +px: U32, +py: U32) -> U32:
  match inside:
    case False{}:
      0
    case True{}:
      +r = (py - y : U32)
      +k = (px - x : U32)
      alpha_t(lane(bit(k, 2), bit(k, 1), sel16(bit(r, 2), bit(r, 1), bit(k, 8), bit(k, 4), w0, w1, w2, w3, w4, w5, w6, w7, w8, w9, w10, w11, w12, w13, w14, w15)))

# The run settled: its color over `under` by its largest coverage times its alpha.
def settle(+under: U32, +key: U32, +cov: U32) -> U32:
  mix8(under, (key .&. 16777215 : U32), times(cov, alpha_t(U32.shrn(key, 24n))))

# The pixel (px, py) under the marks ps (paint order). `under` is what is painted so far; `ink` the
# key (color and alpha) of the run being gathered, `iid` the item it belongs to, and `cov` the largest
# coverage of that run here. A run is the strokes or glyph pieces of one item and one key: a mark of
# another item or key (or not a stroke or glyph) that covers the pixel (coverage above 0) settles the run first; a mark
# that does not cover the pixel changes nothing. A fill or ring mixes its color by its coverage times
# its alpha.
def shade8(ps: List<&2, Prim>, +px: U32, +py: U32, +under: U32, +ink: U32, +iid: U32, +cov: U32) -> U32:
  match ps:
    case Nil{}:
      settle(under, ink, cov)
    case Con{PSeg{+x0, +y0, +x1, +y1, +ax, +ay, +dx, +dy, +inv, +lim2, +hwp, +key, +id, +cl}, rest}:
      +c = clipped(cl, px, py, seg_cov(in_box(x0, y0, x1, y1, px, py), ax, ay, dx, dy, inv, lim2, hwp, px, py))
      +hit = (c > 0 : U32)
      +same = Bool.and(U32.is_eq(id, iid), U32.is_eq(key, ink))
      +moves = Bool.and(hit, Bool.not(same))
      shade8(rest, px, py, pick(moves, settle(under, ink, cov), under), pick(moves, key, ink), pick(moves, id, iid), pick(hit, pick(same, umax(cov, c), c), cov))
    case Con{PMask{+x0, +y0, +x1, +y1, +x, +y, +key, +id, +w0, +w1, +w2, +w3, +w4, +w5, +w6, +w7, +w8, +w9, +w10, +w11, +w12, +w13, +w14, +w15, +cl}, rest}:
      +c = clipped(cl, px, py, mask_cov(in_box(x0, y0, x1, y1, px, py), x, y, w0, w1, w2, w3, w4, w5, w6, w7, w8, w9, w10, w11, w12, w13, w14, w15, px, py))
      +hit = (c > 0 : U32)
      +same = Bool.and(U32.is_eq(id, iid), U32.is_eq(key, ink))
      +moves = Bool.and(hit, Bool.not(same))
      shade8(rest, px, py, pick(moves, settle(under, ink, cov), under), pick(moves, key, ink), pick(moves, id, iid), pick(hit, pick(same, umax(cov, c), c), cov))
    case Con{PFill{+x0, +y0, +x1, +y1, +s, +col, +t, +cl}, rest}:
      +c = clipped(cl, px, py, box_cov(in_box(x0, y0, x1, y1, px, py), s, px, py))
      +hit = (c > 0 : U32)
      shade8(rest, px, py, pick(hit, mix8(settle(under, ink, cov), col, times(c, t)), under), ink, iid, pick(hit, 0, cov))
    case Con{PRing{+x0, +y0, +x1, +y1, +o, +i, +col, +t, +cl}, rest}:
      +c = clipped(cl, px, py, ring_cov(in_box(x0, y0, x1, y1, px, py), o, i, px, py))
      +hit = (c > 0 : U32)
      shade8(rest, px, py, pick(hit, mix8(settle(under, ink, cov), col, times(c, t)), under), ink, iid, pick(hit, 0, cov))
    case Con{PNone{qs}, rest}:
      shade8(rest, px, py, under, ink, iid, cov)

def img_pick(c: Bool, a: Image, b: Image) -> Image:
  match c:
    case True{}:
      a
    case False{}:
      b

# Four pixels as one Pix when they are one color.
def four(+a: U32, +b: U32, +c: U32, +d: U32) -> Image:
  img_pick((U32.is_eq(a, b) && U32.is_eq(b, c) && U32.is_eq(c, d)), Pix{a}, Qua{Pix{a}, Pix{b}, Pix{c}, Pix{d}})

def quad2(+ps: List<&2, Prim>, +base: U32, +x: U32, +y: U32) -> Image:
  +x1 = (x + 1 : U32)
  +y1 = (y + 1 : U32)
  four(shade8(ps, x, y, base, base, 4294967295, 0), shade8(ps, x1, y, base, base, 4294967295, 0), shade8(ps, x, y1, base, base, 4294967295, 0),
    shade8(ps, x1, y1, base, base, 4294967295, 0))

# The image, after walking the list to its end: the pixels only read the list (no counts), and this
# walk is the one that frees it.
def fin(img: Image, ps: List<&2, Prim>) -> Image:
  match ps:
    case Nil{}:
      img
    case Con{p, rest}:
      fin(img, rest)

# A 4 by 4 square, pixel by pixel.
def block(+ps: List<&2, Prim>, +base: U32, +x: U32, +y: U32) -> Image:
  +x1 = (x + 2 : U32)
  +y1 = (y + 2 : U32)
  fin(Qua{quad2(ps, base, x, y), quad2(ps, base, x1, y), quad2(ps, base, x, y1), quad2(ps, base, x1, y1)}, ps)

def rev(ps: List<&2, Prim>, acc: List<&2, Prim>) -> List<&2, Prim>:
  match ps:
    case Nil{}:
      acc
    case Con{+p, rest}:
      rev(rest, p <> acc)

def in_order(fwd: Bool, ps: List<&2, Prim>) -> List<&2, Prim>:
  match fwd:
    case True{}:
      ps
    case False{}:
      rev(ps, Nil{})

# ---------- A 16-pixel tile ----------
#
# The squares of a tile are straight-line code: 16 -> four 8 -> four 4 -> pixels. `fwd` says whether
# the lists in hand are in paint order.

def t4(kid: Kid, +fwd: Bool, +x: U32, +y: U32) -> Image:
  match kid:
    case Kid{b, one, k, qs}:
      match one:
        case True{}:
          Pix{k}
        case False{}:
          block(in_order(fwd, qs), b, x, y)

def t8.k(s: Split, +fwd: Bool, +x: U32, +y: U32) -> Image:
  match s:
    case Split{a, b, c, d}:
      +x1 = (x + 4 : U32)
      +y1 = (y + 4 : U32)
      Qua{t4(a, fwd, x, y), t4(b, fwd, x1, y), t4(c, fwd, x, y1), t4(d, fwd, x1, y1)}

def t8(kid: Kid, +fwd: Bool, +x: U32, +y: U32) -> Image:
  match kid:
    case Kid{b, one, k, qs}:
      match one:
        case True{}:
          Pix{k}
        case False{}:
          t8.k(split4(qs, fwd, x, y, 4, b), Bool.not(fwd), x, y)

# ---------- The upper levels ----------

def node.go(on: Bool, one: Bool, +b: U32, +k: U32, qs: List<&2, Prim>, +fwd: Bool, +x: U32, +y: U32, +h: U32, f: Split -> Image) -> Image:
  match on one:
    case False{} _:
      Pix{b}
    case True{} True{}:
      Pix{k}
    case True{} False{}:
      f(split4(qs, fwd, x, y, U32.shrn(h, 1n), b))

# The square of side h at (x, y) with its marks (kid): one Pix when it is off the frame or one color,
# else its quarters go to f. Called as a parallel call, so the split runs on the square's own core.
def node.in(kid: Kid, +fwd: Bool, +x: U32, +y: U32, +h: U32, +fx: U32, +fy: U32, f: Split -> Image) -> Image:
  match kid:
    case Kid{b, one, k, qs}:
      node.go(((x < fx) && (y < fy) : U32), one, b, k, qs, fwd, x, y, h, f)

# A square of side 16 << k whose quarters are s: four squares at the same time, down to the tiles.
def node(+k: Nat, s: Split, +fwd: Bool, +x: U32, +y: U32, +fx: U32, +fy: U32) -> Image:
  match k:
    case 0n:
      match s:
        case Split{a, b, c, d}:
          +x1 = (x + 8 : U32)
          +y1 = (y + 8 : U32)
          Qua{t8(a, fwd, x, y), t8(b, fwd, x1, y), t8(c, fwd, x, y1), t8(d, fwd, x1, y1)}
    case 1n+j:
      match s:
        case Split{a, b, c, d}:
          +h = U32.shln(16, j)
          +x1 = (x + h : U32)
          +y1 = (y + h : U32)
          +nf = Bool.not(fwd)
          tl tr bl br = node.in(a, fwd, x, y, h, fx, fy, ss => node(j, ss, nf, x, y, fx, fy))
            node.in(b, fwd, x1, y, h, fx, fy, ss => node(j, ss, nf, x1, y, fx, fy))
            node.in(c, fwd, x, y1, h, fx, fy, ss => node(j, ss, nf, x, y1, fx, fy))
            node.in(d, fwd, x1, y1, h, fx, fy, ss => node(j, ss, nf, x1, y1, fx, fy))
          Qua{tl, tr, bl, br}

# ---------- From items to marks ----------

def round_pick(c: Bool, a: Round, b: Round) -> Round:
  match c:
    case True{}:
      a
    case False{}:
      b

# The n-th (from 0) of the rounded clips cs (innermost first) whose corners reach the box
# (x0, y0, x1, y1), or no_clip().
def nth_clip(cs: List<&2, Round>, +n: U32, +x0: U32, +y0: U32, +x1: U32, +y1: U32) -> Round:
  match cs:
    case Nil{}:
      no_clip()
    case Con{+r, rest}:
      +hit = Bool.not(in_cross(r, x0, y0, x1, y1))
      round_pick(hit && U32.is_eq(n, 0), r, nth_clip(rest, pick(hit, (n - 1 : U32), n), x0, y0, x1, y1))

def clips_of.k(none: Bool, +cs: List<&2, Round>, +a: Round, +x0: U32, +y0: U32, +x1: U32, +y1: U32) -> Clips:
  match none:
    case True{}:
      NoClips{}
    case False{}:
      Clips4{a, nth_clip(cs, 1, x0, y0, x1, y1), nth_clip(cs, 2, x0, y0, x1, y1), nth_clip(cs, 3, x0, y0, x1, y1)}

# The Clips of a mark with the box (x0, y0, x1, y1) inside the rounded clips cs.
def clips_of(+cs: List<&2, Round>, +x0: U32, +y0: U32, +x1: U32, +y1: U32) -> Clips:
  +a = nth_clip(cs, 0, x0, y0, x1, y1)
  clips_of.k(U32.is_eq(round_r2(a), 0), cs, a, x0, y0, x1, y1)

# Whether a box is not empty and meets the view (the pixels being painted).
def seen(+x0: U32, +y0: U32, +x1: U32, +y1: U32, +v0x: U32, +v0y: U32, +v1x: U32, +v1y: U32) -> Bool:
  ((x0 < x1) && (y0 < y1) : U32) && meets(x0, y0, x1, y1, v0x, v0y, v1x, v1y)

def put_fill.k(on: Bool, +x0: U32, +y0: U32, +x1: U32, +y1: U32, +s: Round, +col: U32, +alpha: U32, +clips: List<&2, Round>, acc: List<&2, Prim>) -> List<&2, Prim>:
  match on:
    case False{}:
      acc
    case True{}:
      PFill{x0, y0, x1, y1, s, col, alpha_t(alpha), clips_of(clips, x0, y0, x1, y1)} <> acc

def put_fill(+s: Round, +col: U32, +alpha: U32, +s0x: U32, +s0y: U32, +s1x: U32, +s1y: U32, +clips: List<&2, Round>, +v0x: U32, +v0y: U32, +v1x: U32, +v1y: U32, acc: List<&2, Prim>) -> List<&2, Prim>:
  +x0 = umax(round_x0(s), s0x)
  +y0 = umax(round_y0(s), s0y)
  +x1 = umin(round_x1(s), s1x)
  +y1 = umin(round_y1(s), s1y)
  put_fill.k((alpha > 0 : U32) && seen(x0, y0, x1, y1, v0x, v0y, v1x, v1y), x0, y0, x1, y1, s, col, alpha, clips, acc)

def put_ring.k(on: Bool, +x0: U32, +y0: U32, +x1: U32, +y1: U32, +o: Round, +i: Round, +col: U32, +alpha: U32, +clips: List<&2, Round>, acc: List<&2, Prim>) -> List<&2, Prim>:
  match on:
    case False{}:
      acc
    case True{}:
      PRing{x0, y0, x1, y1, o, i, col, alpha_t(alpha), clips_of(clips, x0, y0, x1, y1)} <> acc

def inner.k(empty: Bool, +x: U32, +y: U32, +w: U32, +h: U32, +width: U32, +r2: U32, +fw: U32, +fh: U32) -> Round:
  match empty:
    case True{}:
      Round{0, 0, 0, 0, 0, 0}
    case False{}:
      round2((x + width : U32), (y + width : U32), (w - width * 2 : U32), (h - width * 2 : U32), pick((r2 > width * 2 : U32), (r2 - width * 2 : U32), 0), fw, fh)

def put_ring(+x: U32, +y: U32, +w: U32, +h: U32, +r: U32, +width0: U32, +col: U32, +alpha: U32, +s0x: U32, +s0y: U32, +s1x: U32, +s1y: U32, +clips: List<&2, Round>, +v0x: U32, +v0y: U32, +v1x: U32, +v1y: U32, +fw: U32, +fh: U32, acc: List<&2, Prim>) -> List<&2, Prim>:
  +width = umin(width0, 1073741824)
  +o = round_of(x, y, w, h, r, fw, fh)
  +i = inner.k(((width * 2 >= w) || (width * 2 >= h) : U32), x, y, w, h, width, round_r2(o), fw, fh)
  +x0 = umax(round_x0(o), s0x)
  +y0 = umax(round_y0(o), s0y)
  +x1 = umin(round_x1(o), s1x)
  +y1 = umin(round_y1(o), s1y)
  put_ring.k((alpha > 0 : U32) && (width > 0 : U32) && seen(x0, y0, x1, y1, v0x, v0y, v1x, v1y), x0, y0, x1, y1, o, i, col, alpha, clips, acc)

# A plain F32 coordinate as a shifted pixel, kept within 2 pixels of the frame (0 to hi - 2).
def fpix(+v: F32, +hi: F32) -> U32:
  F32.to_u32((F32.floor(fclamp(v, (0.0 - 2.0 : F32), hi)) + U32.to_f32(bias()) : F32))

def put_seg.k(on: Bool, +x0: U32, +y0: U32, +x1: U32, +y1: U32, +ax: F32, +ay: F32, +bx: F32, +by: F32, +hw: F32, +key: U32, +id: U32, +clips: List<&2, Round>, acc: List<&2, Prim>) -> List<&2, Prim>:
  match on:
    case False{}:
      acc
    case True{}:
      +dx = (bx - ax : F32)
      +dy = (by - ay : F32)
      +hwp = (hw + 0.5 : F32)
      PSeg{x0, y0, x1, y1, ax, ay, dx, dy, (1.0 / fmax((dx * dx + dy * dy : F32), 0.000001) : F32), (hwp * hwp : F32), hwp, key, id, clips_of(clips, x0, y0, x1, y1)} <> acc

def put_seg(+ax: F32, +ay: F32, +bx: F32, +by: F32, +hw: F32, +key: U32, +id: U32, +s0x: U32, +s0y: U32, +s1x: U32, +s1y: U32, +clips: List<&2, Round>, +v0x: U32, +v0y: U32, +v1x: U32, +v1y: U32, +hx: F32, +hy: F32, acc: List<&2, Prim>) -> List<&2, Prim>:
  +x0 = umax(fpix((fmin(ax, bx) - hw - 1.0 : F32), hx), s0x)
  +y0 = umax(fpix((fmin(ay, by) - hw - 1.0 : F32), hy), s0y)
  +x1 = umin((fpix((fmax(ax, bx) + hw + 1.0 : F32), hx) + 1 : U32), s1x)
  +y1 = umin((fpix((fmax(ay, by) + hw + 1.0 : F32), hy) + 1 : U32), s1y)
  put_seg.k(seen(x0, y0, x1, y1, v0x, v0y, v1x, v1y), x0, y0, x1, y1, ax, ay, bx, by, hw, key, id, clips, acc)

# The strokes of an Ink, each with the run key (color, and the alpha in the top byte).
def put_segs(segs: List<&2, Seg>, +ox: F32, +oy: F32, +alpha: U32, +id: U32, +s0x: U32, +s0y: U32, +s1x: U32, +s1y: U32, +clips: List<&2, Round>, +v0x: U32, +v0y: U32, +v1x: U32, +v1y: U32, +hx: F32, +hy: F32, acc: List<&2, Prim>) -> List<&2, Prim>:
  match segs:
    case Nil{}:
      acc
    case Con{Seg{+ax, +ay, +bx, +by, +hw, +col}, rest}:
      put_segs(rest, ox, oy, alpha, id, s0x, s0y, s1x, s1y, clips, v0x, v0y, v1x, v1y, hx, hy,
        put_seg((ax + ox : F32), (ay + oy : F32), (bx + ox : F32), (by + oy : F32), hw, ((col .&. 16777215 : U32) + U32.shln(alpha, 24n) : U32), id, s0x, s0y, s1x, s1y, clips, v0x, v0y, v1x, v1y, hx, hy, acc))

# ---------- Glyph masks into marks ----------

def any16(+w0: U32, +w1: U32, +w2: U32, +w3: U32, +w4: U32, +w5: U32, +w6: U32, +w7: U32, +w8: U32, +w9: U32, +w10: U32, +w11: U32, +w12: U32, +w13: U32, +w14: U32, +w15: U32) -> Bool:
  U32.is_ne((w0 .|. w1 .|. w2 .|. w3 .|. w4 .|. w5 .|. w6 .|. w7 .|. w8 .|. w9 .|. w10 .|. w11 .|. w12 .|. w13 .|. w14 .|. w15 : U32), 0)

def put_piece.k(on: Bool, +x0: U32, +y0: U32, +x1: U32, +y1: U32, +x: U32, +y: U32, +key: U32, +id: U32, +w0: U32, +w1: U32, +w2: U32, +w3: U32, +w4: U32, +w5: U32, +w6: U32, +w7: U32, +w8: U32, +w9: U32, +w10: U32, +w11: U32, +w12: U32, +w13: U32, +w14: U32, +w15: U32, +clips: List<&2, Round>, acc: List<&2, Prim>) -> List<&2, Prim>:
  match on:
    case False{}:
      acc
    case True{}:
      PMask{x0, y0, x1, y1, x, y, key, id, w0, w1, w2, w3, w4, w5, w6, w7, w8, w9, w10, w11, w12, w13, w14, w15, clips_of(clips, x0, y0, x1, y1)} <> acc

# Four rows of a strip at shifted (x, y), as a mark when some pixel is covered and its box is in view.
def put_piece(+x: U32, +y: U32, +key: U32, +id: U32, +w0: U32, +w1: U32, +w2: U32, +w3: U32, +w4: U32, +w5: U32, +w6: U32, +w7: U32, +w8: U32, +w9: U32, +w10: U32, +w11: U32, +w12: U32, +w13: U32, +w14: U32, +w15: U32, +s0x: U32, +s0y: U32, +s1x: U32, +s1y: U32, +clips: List<&2, Round>, +v0x: U32, +v0y: U32, +v1x: U32, +v1y: U32, acc: List<&2, Prim>) -> List<&2, Prim>:
  +x0 = umax(x, s0x)
  +y0 = umax(y, s0y)
  +x1 = umin((x + 16 : U32), s1x)
  +y1 = umin((y + 4 : U32), s1y)
  put_piece.k(Bool.and(any16(w0, w1, w2, w3, w4, w5, w6, w7, w8, w9, w10, w11, w12, w13, w14, w15), seen(x0, y0, x1, y1, v0x, v0y, v1x, v1y)),
    x0, y0, x1, y1, x, y, key, id, w0, w1, w2, w3, w4, w5, w6, w7, w8, w9, w10, w11, w12, w13, w14, w15, clips, acc)

def put_full(full: Bool, +x: U32, +y: U32, +key: U32, +id: U32, +w0: U32, +w1: U32, +w2: U32, +w3: U32, +w4: U32, +w5: U32, +w6: U32, +w7: U32, +w8: U32, +w9: U32, +w10: U32, +w11: U32, +w12: U32, +w13: U32, +w14: U32, +w15: U32, +s0x: U32, +s0y: U32, +s1x: U32, +s1y: U32, +clips: List<&2, Round>, +v0x: U32, +v0y: U32, +v1x: U32, +v1y: U32, acc: List<&2, Prim>) -> List<&2, Prim>:
  match full:
    case True{}:
      put_piece(x, y, key, id, w0, w1, w2, w3, w4, w5, w6, w7, w8, w9, w10, w11, w12, w13, w14, w15, s0x, s0y, s1x, s1y, clips, v0x, v0y, v1x, v1y, acc)
    case False{}:
      acc

# The rows of a strip at shifted x, cut in pieces of 4 rows on the frame's 4-row grid: the piece being
# filled starts at row y; row i (0..3) of it is next; w0..w15 what it has so far.
def put_rows(rows: List<&2, Mask.Row>, +i: U32, +x: U32, +y: U32, +key: U32, +id: U32, +w0: U32, +w1: U32, +w2: U32, +w3: U32, +w4: U32, +w5: U32, +w6: U32, +w7: U32, +w8: U32, +w9: U32, +w10: U32, +w11: U32, +w12: U32, +w13: U32, +w14: U32, +w15: U32, +s0x: U32, +s0y: U32, +s1x: U32, +s1y: U32, +clips: List<&2, Round>, +v0x: U32, +v0y: U32, +v1x: U32, +v1y: U32, acc: List<&2, Prim>) -> List<&2, Prim>:
  match rows:
    case Nil{}:
      put_piece(x, y, key, id, w0, w1, w2, w3, w4, w5, w6, w7, w8, w9, w10, w11, w12, w13, w14, w15, s0x, s0y, s1x, s1y, clips, v0x, v0y, v1x, v1y, acc)
    case Con{Mask.Row{+a, +b, +c, +d}, rest}:
      +r0 = U32.is_eq(i, 0)
      +r1 = U32.is_eq(i, 1)
      +r2 = U32.is_eq(i, 2)
      +r3 = U32.is_eq(i, 3)
      +n0 = pick(r0, a, w0)
      +n1 = pick(r0, b, w1)
      +n2 = pick(r0, c, w2)
      +n3 = pick(r0, d, w3)
      +n4 = pick(r1, a, w4)
      +n5 = pick(r1, b, w5)
      +n6 = pick(r1, c, w6)
      +n7 = pick(r1, d, w7)
      +n8 = pick(r2, a, w8)
      +n9 = pick(r2, b, w9)
      +n10 = pick(r2, c, w10)
      +n11 = pick(r2, d, w11)
      +n12 = pick(r3, a, w12)
      +n13 = pick(r3, b, w13)
      +n14 = pick(r3, c, w14)
      +n15 = pick(r3, d, w15)
      put_rows(rest, pick(r3, 0, (i + 1 : U32)), x, pick(r3, (y + 4 : U32), y), key, id,
        pick(r3, 0, n0), pick(r3, 0, n1), pick(r3, 0, n2), pick(r3, 0, n3), pick(r3, 0, n4), pick(r3, 0, n5), pick(r3, 0, n6), pick(r3, 0, n7),
        pick(r3, 0, n8), pick(r3, 0, n9), pick(r3, 0, n10), pick(r3, 0, n11), pick(r3, 0, n12), pick(r3, 0, n13), pick(r3, 0, n14), pick(r3, 0, n15),
        s0x, s0y, s1x, s1y, clips, v0x, v0y, v1x, v1y,
        put_full(r3, x, y, key, id, n0, n1, n2, n3, n4, n5, n6, n7, n8, n9, n10, n11, n12, n13, n14, n15, s0x, s0y, s1x, s1y, clips, v0x, v0y, v1x, v1y, acc))

def put_strip.k(on: Bool, +x: U32, +top: U32, rows: List<&2, Mask.Row>, +key: U32, +id: U32, +s0x: U32, +s0y: U32, +s1x: U32, +s1y: U32, +clips: List<&2, Round>, +v0x: U32, +v0y: U32, +v1x: U32, +v1y: U32, acc: List<&2, Prim>) -> List<&2, Prim>:
  match on:
    case False{}:
      acc
    case True{}:
      +xb = (x + bias() : U32)
      +tb = (top + bias() : U32)
      put_rows(rows, (tb .&. 3 : U32), xb, (tb .&. 4294967292 : U32), key, id, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, s0x, s0y, s1x, s1y, clips, v0x, v0y, v1x, v1y, acc)

# A box at signed (x, y), w by h, shifted and kept within a pixel of the frame, against the clip box
# and the view.
def box_seen(+x: U32, +y: U32, +w: U32, +h: U32, +fw: U32, +fh: U32, +s0x: U32, +s0y: U32, +s1x: U32, +s1y: U32, +v0x: U32, +v0y: U32, +v1x: U32, +v1y: U32) -> Bool:
  +x0 = umax((sclamp(x, neg(1), (fw + 1 : U32)) + bias() : U32), s0x)
  +y0 = umax((sclamp(y, neg(1), (fh + 1 : U32)) + bias() : U32), s0y)
  +x1 = umin((sclamp(far(x, w), neg(1), (fw + 1 : U32)) + bias() : U32), s1x)
  +y1 = umin((sclamp(far(y, h), neg(1), (fh + 1 : U32)) + bias() : U32), s1y)
  seen(x0, y0, x1, y1, v0x, v0y, v1x, v1y)

def put_strips(ss: List<&2, Mask.Strip>, +px: U32, +py: U32, +key: U32, +id: U32, +s0x: U32, +s0y: U32, +s1x: U32, +s1y: U32, +clips: List<&2, Round>, +v0x: U32, +v0y: U32, +v1x: U32, +v1y: U32, +fw: U32, +fh: U32, acc: List<&2, Prim>) -> List<&2, Prim>:
  match ss:
    case Nil{}:
      acc
    case Con{Mask.Strip{+sx, +sy, +h, rows}, rest}:
      +x = (px + sx : U32)
      +top = (py + sy : U32)
      put_strips(rest, px, py, key, id, s0x, s0y, s1x, s1y, clips, v0x, v0y, v1x, v1y, fw, fh,
        put_strip.k(box_seen(x, top, 16, h, fw, fh, s0x, s0y, s1x, s1y, v0x, v0y, v1x, v1y), x, top, rows, key, id, s0x, s0y, s1x, s1y, clips, v0x, v0y, v1x, v1y, acc))

def put_glyph.k(on: Bool, +px: U32, +py: U32, ss: List<&2, Mask.Strip>, +key: U32, +id: U32, +s0x: U32, +s0y: U32, +s1x: U32, +s1y: U32, +clips: List<&2, Round>, +v0x: U32, +v0y: U32, +v1x: U32, +v1y: U32, +fw: U32, +fh: U32, acc: List<&2, Prim>) -> List<&2, Prim>:
  match on:
    case False{}:
      acc
    case True{}:
      put_strips(ss, px, py, key, id, s0x, s0y, s1x, s1y, clips, v0x, v0y, v1x, v1y, fw, fh, acc)

# The placed glyphs of a Glyphs item; one whose mask box is out of view is not read further.
def put_glyphs(gs: List<&2, Placed>, +ox: U32, +oy: U32, +key: U32, +id: U32, +s0x: U32, +s0y: U32, +s1x: U32, +s1y: U32, +clips: List<&2, Round>, +v0x: U32, +v0y: U32, +v1x: U32, +v1y: U32, +fw: U32, +fh: U32, acc: List<&2, Prim>) -> List<&2, Prim>:
  match gs:
    case Nil{}:
      acc
    case Con{Placed{+gx, +gy, Mask.Mask{+mx, +my, +mw, +mh, ss}}, rest}:
      +px = (gx + ox : U32)
      +py = (gy + oy : U32)
      put_glyphs(rest, ox, oy, key, id, s0x, s0y, s1x, s1y, clips, v0x, v0y, v1x, v1y, fw, fh,
        put_glyph.k(box_seen((px + mx : U32), (py + my : U32), mw, mh, fw, fh, s0x, s0y, s1x, s1y, v0x, v0y, v1x, v1y), px, py, ss, key, id, s0x, s0y, s1x, s1y, clips, v0x, v0y, v1x, v1y, fw, fh, acc))

def pick_clips(on: Bool, +r: Round, cs: List<&2, Round>) -> List<&2, Round>:
  match on:
    case True{}:
      r <> cs
    case False{}:
      cs

# The clips inside a Clip: the old ones and, when its corners are round, its own.
def add_clip(+r: Round, cs: List<&2, Round>) -> List<&2, Round>:
  pick_clips((round_r2(r) > 0 : U32), r, cs)

# What gathering has made so far: the number of Ink, InkA and Glyphs items met (each item's strokes or
# glyph pieces carry its number, so a run never spans two items) and the marks, top first.
type Gat is Data:
  Gat{n: U32, ps: List<&2, Prim>}

def gat_ps(g: Gat) -> List<&2, Prim>:
  match g:
    case Gat{n, ps}:
      ps

# An InkA or Glyphs item with alpha 0 is not drawn: its strokes or glyphs are not read at all.
def put_segs.on(on: Bool, segs: List<&2, Seg>, +ox: F32, +oy: F32, +alpha: U32, +id: U32, +s0x: U32, +s0y: U32, +s1x: U32, +s1y: U32, +clips: List<&2, Round>, +v0x: U32, +v0y: U32, +v1x: U32, +v1y: U32, +hx: F32, +hy: F32, acc: List<&2, Prim>) -> List<&2, Prim>:
  match on:
    case True{}:
      put_segs(segs, ox, oy, alpha, id, s0x, s0y, s1x, s1y, clips, v0x, v0y, v1x, v1y, hx, hy, acc)
    case False{}:
      acc

def put_glyphs.on(on: Bool, gs: List<&2, Placed>, +ox: U32, +oy: U32, +key: U32, +id: U32, +s0x: U32, +s0y: U32, +s1x: U32, +s1y: U32, +clips: List<&2, Round>, +v0x: U32, +v0y: U32, +v1x: U32, +v1y: U32, +fw: U32, +fh: U32, acc: List<&2, Prim>) -> List<&2, Prim>:
  match on:
    case True{}:
      put_glyphs(gs, ox, oy, key, id, s0x, s0y, s1x, s1y, clips, v0x, v0y, v1x, v1y, fw, fh, acc)
    case False{}:
      acc

# The marks of items, top first, in front of acc. (ox, oy) is the sum of the Offsets around them;
# (s0x, s0y)-(s1x, s1y) the box every Clip around them leaves (shifted), clips the rounded ones among
# them; (v0x, v0y)-(v1x, v1y) the pixels being painted; fw, fh the frame. `on` False skips the items:
# a Clip that leaves nothing in view is not entered.
def gather(items: List<&2, Item>, on: Bool, +ox: U32, +oy: U32, +s0x: U32, +s0y: U32, +s1x: U32, +s1y: U32, +clips: List<&2, Round>, +v0x: U32, +v0y: U32, +v1x: U32, +v1y: U32, +fw: U32, +fh: U32, acc: Gat) -> Gat:
  match items on:
    case _ False{}:
      acc
    case Nil{} True{}:
      acc
    case Con{Fill{+x, +y, +w, +h, +r, +col, +alpha}, rest} True{}:
      Gat{n, ps} = acc
      gather(rest, True{}, ox, oy, s0x, s0y, s1x, s1y, clips, v0x, v0y, v1x, v1y, fw, fh,
        Gat{n, put_fill(round_of((x + ox : U32), (y + oy : U32), w, h, r, fw, fh), col, umin(alpha, 255), s0x, s0y, s1x, s1y, clips, v0x, v0y, v1x, v1y, ps)})
    case Con{Ring{+x, +y, +w, +h, +r, +width, +col, +alpha}, rest} True{}:
      Gat{n, ps} = acc
      gather(rest, True{}, ox, oy, s0x, s0y, s1x, s1y, clips, v0x, v0y, v1x, v1y, fw, fh,
        Gat{n, put_ring((x + ox : U32), (y + oy : U32), w, h, r, width, col, umin(alpha, 255), s0x, s0y, s1x, s1y, clips, v0x, v0y, v1x, v1y, fw, fh, ps)})
    case Con{Ink{segs}, rest} True{}:
      Gat{+n, ps} = acc
      gather(rest, True{}, ox, oy, s0x, s0y, s1x, s1y, clips, v0x, v0y, v1x, v1y, fw, fh,
        Gat{(n + 1 : U32), put_segs(segs, to_f32_signed(ox), to_f32_signed(oy), 255, n, s0x, s0y, s1x, s1y, clips, v0x, v0y, v1x, v1y, (U32.to_f32(fw) + 2.0 : F32), (U32.to_f32(fh) + 2.0 : F32), ps)})
    case Con{InkA{segs, +alpha}, rest} True{}:
      Gat{+n, ps} = acc
      gather(rest, True{}, ox, oy, s0x, s0y, s1x, s1y, clips, v0x, v0y, v1x, v1y, fw, fh,
        Gat{(n + 1 : U32), put_segs.on((alpha > 0 : U32), segs, to_f32_signed(ox), to_f32_signed(oy), umin(alpha, 255), n, s0x, s0y, s1x, s1y, clips, v0x, v0y, v1x, v1y, (U32.to_f32(fw) + 2.0 : F32), (U32.to_f32(fh) + 2.0 : F32), ps)})
    case Con{Glyphs{+col, +alpha, gs}, rest} True{}:
      Gat{+n, ps} = acc
      gather(rest, True{}, ox, oy, s0x, s0y, s1x, s1y, clips, v0x, v0y, v1x, v1y, fw, fh,
        Gat{(n + 1 : U32), put_glyphs.on((alpha > 0 : U32), gs, ox, oy, ((col .&. 16777215 : U32) + U32.shln(umin(alpha, 255), 24n) : U32), n, s0x, s0y, s1x, s1y, clips, v0x, v0y, v1x, v1y, fw, fh, ps)})
    case Con{Clip{+x, +y, +w, +h, +r, kids}, rest} True{}:
      +cr = round_of((x + ox : U32), (y + oy : U32), w, h, r, fw, fh)
      +n0x = umax(round_x0(cr), s0x)
      +n0y = umax(round_y0(cr), s0y)
      +n1x = umin(round_x1(cr), s1x)
      +n1y = umin(round_y1(cr), s1y)
      gather(rest, True{}, ox, oy, s0x, s0y, s1x, s1y, clips, v0x, v0y, v1x, v1y, fw, fh,
        gather(kids, seen(n0x, n0y, n1x, n1y, v0x, v0y, v1x, v1y), ox, oy, n0x, n0y, n1x, n1y, add_clip(cr, clips), v0x, v0y, v1x, v1y, fw, fh, acc))
    case Con{Offset{+dx, +dy, kids}, rest} True{}:
      gather(rest, True{}, ox, oy, s0x, s0y, s1x, s1y, clips, v0x, v0y, v1x, v1y, fw, fh,
        gather(kids, True{}, (ox + dx : U32), (oy + dy : U32), s0x, s0y, s1x, s1y, clips, v0x, v0y, v1x, v1y, fw, fh, acc))

# The marks of a w by h frame whose painted pixels are (v0x, v0y)-(v1x, v1y) (shifted), top first.
def marks(items: List<&2, Item>, +w: U32, +h: U32, +v0x: U32, +v0y: U32, +v1x: U32, +v1y: U32) -> List<&2, Prim>:
  +b = bias()
  gat_ps(gather(items, True{}, 0, 0, b, b, (b + w : U32), (b + h : U32), Nil{}, v0x, v0y, v1x, v1y, w, h, Gat{0, Nil{}}))

# The frame of a w by h window: bg everywhere, the items over it in order (a later item is over an
# earlier one). The square is the one `image` paints: the smallest power of two that holds the frame,
# 16 pixels at least.
def frame(+w: U32, +h: U32, +bg: U32, items: List<&2, Item>) -> Image:
  +b = bias()
  +k = doublings(16n, U32.max(w, h), 16)
  +fx = (b + w : U32)
  +fy = (b + h : U32)
  node.in(Kid{bg, False{}, bg, marks(items, w, h, b, b, fx, fy)}, False{}, b, b, U32.shln(16, k), fx, fy, ss => node(k, ss, True{}, b, b, fx, fy))

# ---------- Repainting part of a frame ----------

# A rectangle of the window: x, y (signed), w by h.
type Area is Data:
  Area{x: U32, y: U32, w: U32, h: U32}

type Four is Data:
  Four{a: Image, b: Image, c: Image, d: Image}

# The four quarters of the old image (a Pix opens into four of itself).
def open4(old: Image) -> Four:
  match old:
    case Pix{+c}:
      Four{Pix{c}, Pix{c}, Pix{c}, Pix{c}}
    case Qua{a, b, c, d}:
      Four{a, b, c, d}

def pnode.split(kid: Kid, +fwd: Bool, +x: U32, +y: U32, +h: U32, old: Image, f: Split -> Four -> Image) -> Image:
  match kid:
    case Kid{b, one, k, qs}:
      f(split4(qs, fwd, x, y, U32.shrn(h, 1n), b), open4(old))

def pnode.pick(touch: Bool, inside: Bool, kid: Kid, +fwd: Bool, +x: U32, +y: U32, +h: U32, +fx: U32, +fy: U32, old: Image, g: Split -> Image, f: Split -> Four -> Image) -> Image:
  match touch inside:
    case False{} _:
      old
    case True{} True{}:
      node.in(kid, fwd, x, y, h, fx, fy, g)
    case True{} False{}:
      pnode.split(kid, fwd, x, y, h, old, f)

# A square when patching: one that misses the dirty pixels is the old one; one inside the view (the
# dirty pixels widened to whole tiles) is painted as `frame` paints it (g); one across the view's edge
# is split, never made one Pix, since its marks were gathered for the view only (f).
def pnode.in(kid: Kid, +fwd: Bool, +x: U32, +y: U32, +h: U32, +fx: U32, +fy: U32, +d0x: U32, +d0y: U32, +d1x: U32, +d1y: U32, +v0x: U32, +v0y: U32, +v1x: U32, +v1y: U32, old: Image, g: Split -> Image, f: Split -> Four -> Image) -> Image:
  +x1 = (x + h : U32)
  +y1 = (y + h : U32)
  pnode.pick(meets(x, y, x1, y1, d0x, d0y, d1x, d1y), within(x, y, x1, y1, v0x, v0y, v1x, v1y), kid, fwd, x, y, h, fx, fy, old, g, f)

def pnode(+k: Nat, s: Split, +fwd: Bool, +x: U32, +y: U32, +fx: U32, +fy: U32, +d0x: U32, +d0y: U32, +d1x: U32, +d1y: U32, +v0x: U32, +v0y: U32, +v1x: U32, +v1y: U32, old: Four) -> Image:
  match k:
    case 0n:
      node(0n, s, fwd, x, y, fx, fy)
    case 1n+j:
      match s old:
        case Split{a, b, c, d} Four{oa, ob, oc, od}:
          +h = U32.shln(16, j)
          +x1 = (x + h : U32)
          +y1 = (y + h : U32)
          +nf = Bool.not(fwd)
          tl tr bl br = pnode.in(a, fwd, x, y, h, fx, fy, d0x, d0y, d1x, d1y, v0x, v0y, v1x, v1y, oa,
              ss => node(j, ss, nf, x, y, fx, fy), ss => oo => pnode(j, ss, nf, x, y, fx, fy, d0x, d0y, d1x, d1y, v0x, v0y, v1x, v1y, oo))
            pnode.in(b, fwd, x1, y, h, fx, fy, d0x, d0y, d1x, d1y, v0x, v0y, v1x, v1y, ob,
              ss => node(j, ss, nf, x1, y, fx, fy), ss => oo => pnode(j, ss, nf, x1, y, fx, fy, d0x, d0y, d1x, d1y, v0x, v0y, v1x, v1y, oo))
            pnode.in(c, fwd, x, y1, h, fx, fy, d0x, d0y, d1x, d1y, v0x, v0y, v1x, v1y, oc,
              ss => node(j, ss, nf, x, y1, fx, fy), ss => oo => pnode(j, ss, nf, x, y1, fx, fy, d0x, d0y, d1x, d1y, v0x, v0y, v1x, v1y, oo))
            pnode.in(d, fwd, x1, y1, h, fx, fy, d0x, d0y, d1x, d1y, v0x, v0y, v1x, v1y, od,
              ss => node(j, ss, nf, x1, y1, fx, fy), ss => oo => pnode(j, ss, nf, x1, y1, fx, fy, d0x, d0y, d1x, d1y, v0x, v0y, v1x, v1y, oo))
          Qua{tl, tr, bl, br}

# A signed coordinate kept within [0, f], shifted.
def inside_at(+v: U32, +f: U32) -> U32:
  (sclamp(v, 0, f) + bias() : U32)

# Whether old can be the image of a w by h frame, read along the path of bottom-right quarters from
# the root (the square of side s at (o, o), unshifted). A frame makes every square wholly past its
# right or bottom edge one Pix, so a Qua there means old is from a frame of another size (a smaller
# or larger root square, mostly). A Pix that is not past the edge can be anything, so the walk stops.
def fits(n: Nat, img: Image, +o: U32, +s: U32, +w: U32, +h: U32) -> Bool:
  match n img:
    case 0n _:
      True{}
    case 1n+m Pix{c}:
      True{}
    case 1n+m Qua{a, b, c, d}:
      Bool.and(Bool.not(((o >= w) || (o >= h) : U32)), fits(m, d, (o + U32.shrn(s, 1n) : U32), U32.shrn(s, 1n), w, h))

def patch.go(ok: Bool, +w: U32, +h: U32, +bg: U32, items: List<&2, Item>, +dx: U32, +dy: U32, +dw: U32, +dh: U32, old: Image) -> Image:
  match ok:
    case False{}:
      frame(w, h, bg, items)
    case True{}:
      +b = bias()
      +k = doublings(16n, U32.max(w, h), 16)
      +fx = (b + w : U32)
      +fy = (b + h : U32)
      +d0x = inside_at(dx, w)
      +d0y = inside_at(dy, h)
      +d1x = inside_at(far(dx, dw), w)
      +d1y = inside_at(far(dy, dh), h)
      +v0x = (d0x .&. 4294967280 : U32)
      +v0y = (d0y .&. 4294967280 : U32)
      +v1x = ((d1x + 15) .&. 4294967280 : U32)
      +v1y = ((d1y + 15) .&. 4294967280 : U32)
      pnode.in(Kid{bg, False{}, bg, marks(items, w, h, v0x, v0y, v1x, v1y)}, False{}, b, b, U32.shln(16, k), fx, fy, d0x, d0y, d1x, d1y, v0x, v0y, v1x, v1y, old,
        ss => node(k, ss, True{}, b, b, fx, fy), ss => o => pnode(k, ss, True{}, b, b, fx, fy, d0x, d0y, d1x, d1y, v0x, v0y, v1x, v1y, o))

# The frame `frame(w, h, bg, items)` gives, made from `old` (the previous frame, the same size,
# consumed): only the 16-pixel tiles that touch `dirty` are painted again, the rest is taken from
# old as it is. Right when every pixel outside dirty is the same in the old items and the new ones.
# When old is seen not to be a frame of this size (`fits`), the whole frame is painted instead.
def patch(+w: U32, +h: U32, +bg: U32, items: List<&2, Item>, dirty: Area, +old: Image) -> Image:
  Area{+dx, +dy, +dw, +dh} = dirty
  patch.go(fits(Nat.add(doublings(16n, U32.max(w, h), 16), 5n), old, 0, U32.shln(16, doublings(16n, U32.max(w, h), 16)), w, h), w, h, bg, items, dx, dy, dw, dh, old)
